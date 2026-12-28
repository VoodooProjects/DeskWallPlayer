#!/bin/bash
# Build DeskWallPlayer from the embedded Objective-C source and install it.
# The installed command temporarily animates supported macOS wallpapers on
# the desktop; applications and desktop icons remain usable above it.
# LoginUIKit is a private Apple framework, so future macOS updates may
# change or remove the behavior used here.

# Stop on errors or unset variables rather than installing an incomplete build.
set -eu

# Build in a private temporary directory and remove it when this script exits.
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

# Write the self-contained source to the temporary build directory. Quoting
# the heredoc delimiter preserves its contents without shell expansion.
cat > "$WORK/deskwallplay.m" <<'OBJC'
// Temporarily animate the selected built-in wallpaper behind the desktop.
// The current interface accepts 1-300 seconds and defaults to 10 seconds.
// Tested examples include Macintosh, Sequoia, Tahoe, Sonoma, and Aerials
// including London and Golden Gate; this is not a compatibility guarantee.
// During Macintosh playback, scenes and Random-mode colors can change.
// Unlike the earlier WallpaperAgent restart experiment, this approach avoided
// the observed desktop flash in testing.
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <dlfcn.h>
#import <errno.h>
#import <stdlib.h>

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        long duration = 10;

        // Validate the optional duration before requesting any system state.
        if (argc > 2) {
            fprintf(stderr, "Usage: deskwallplay [seconds: 1-300]\n");
            return 1;
        }
        if (argc == 2) {
            char *end = NULL;
            errno = 0;
            duration = strtol(argv[1], &end, 10);
            if (errno || end == argv[1] || *end != '\0' ||
                duration < 1 || duration > 300) {
                fprintf(stderr, "Duration must be between 1 and 300 seconds.\n");
                return 1;
            }
        }

        // Load the private framework at runtime and check for the observed
        // controller method. These undocumented interfaces may change.
        const char *path = "/System/Library/PrivateFrameworks/"
                           "LoginUIKit.framework/Versions/A/LoginUIKit";
        if (!dlopen(path, RTLD_LAZY | RTLD_LOCAL)) {
            fprintf(stderr, "Cannot load LoginUIKit: %s\n", dlerror());
            return 2;
        }

        Class controller = objc_getClass("LUI2WallpaperController");
        SEL selector = sel_registerName("takeLockedAssertionWithCompletion:");
        if (!controller || !class_getClassMethod(controller, selector)) {
            fprintf(stderr, "Wallpaper animation API is unavailable.\n");
            return 3;
        }

        // Lock/unlock observations showed WallpaperAgent switching between
        // locked/default presentation modes. The Macintosh extension resumed
        // its Metal display link in locked mode and paused it after returning
        // to default. This request affects wallpaper presentation; it does not
        // claim to lock or unlock the user session.
        //
        // In successful tests, the callback returned a
        // Wallpaper.WallpaperPresentationModeAssertion. Keep the result alive
        // while animation is wanted, and process the run loop for the callback.
        __block id assertion = nil;
        __block BOOL completed = NO;
        void (^completion)(id) = ^(id result) {
            assertion = result;
            completed = YES;
        };

        ((void (*)(id, SEL, id))objc_msgSend)((id)controller, selector, completion);

        // Wait at most 10 seconds for the asynchronous completion.
        NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:10];
        while (!completed && [deadline timeIntervalSinceNow] > 0) {
            [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.1]];
        }
        if (!completed || !assertion) {
            fprintf(stderr, "Could not obtain a wallpaper assertion.\n");
            return 4;
        }

        // Keep the assertion alive for the requested interval.
        printf("Wallpaper animation: %ld seconds\n", duration);
        fflush(stdout);
        NSDate *endTime = [NSDate dateWithTimeIntervalSinceNow:duration];
        while ([endTime timeIntervalSinceNow] > 0) {
            [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.1]];
        }

        // Releasing the assertion allowed tested wallpapers to slow back down
        // to their desktop resting state.
        assertion = nil;
        printf("Done.\n");
    }
    return 0;
}
OBJC

# Compile with the active Xcode command-line tools. ARC keeps the assertion
# referenced until the source explicitly releases it; blocks support is needed
# for the completion callback.
xcrun clang -fobjc-arc -fblocks -framework Foundation \
    "$WORK/deskwallplay.m" -o "$WORK/deskwallplay"

# Install the executable for all users. /usr/local/bin may require elevated
# permissions; install also creates the directory if it is missing.
sudo install -d -m 755 /usr/local/bin
sudo install -m 755 "$WORK/deskwallplay" /usr/local/bin/deskwallplay

# Report the destination after installation succeeds.
printf 'Installed: /usr/local/bin/deskwallplay\n'
