# DeskWallPlayer

Play Apple’s built-in animated and Aerial wallpapers as live wallpapers on your Mac desktop, behind application windows and desktop icons.

Bring a little movement to your desktop. Watch a city come to life, glide over the Golden Gate, wander among the giant sequoias, or let the Macintosh wallpaper surprise you with a new scene. DeskWallPlayer plays your selected built-in wallpaper for a moment, then lets it gently settle back into place while you keep using your Mac.

DeskWallPlayer is a native macOS command-line tool that temporarily animates the wallpaper already selected on your Mac. Choose a duration from 1 to 300 seconds and continue using your desktop while the wallpaper comes to life.

Unlike live wallpaper apps that play custom videos, DeskWallPlayer brings your selected built-in macOS wallpaper to life using Apple’s own wallpaper renderer—the same animation experience you see on the Lock Screen and in Screen Saver mode.

## How it works

1. The program loads Apple's private `LoginUIKit` framework at runtime.
2. It uses the Objective-C runtime to find `LUI2WallpaperController` and its `takeLockedAssertionWithCompletion:` class method.
3. It requests a wallpaper presentation assertion associated with the `locked` presentation mode. In a successful test, the callback returned a `Wallpaper.WallpaperPresentationModeAssertion` object.
4. It retains the assertion for the requested interval. In the observed tests, the native renderer animated the selected wallpaper while the assertion was held.
5. It releases the assertion. The tested wallpapers then eased back to their normal resting desktop state.

The request affects the wallpaper's presentation mode. **It does not lock or unlock the user session.** The exact internal semantics of this private API are not documented.

### Observed system behavior

During an actual screen lock, `WallpaperAgent` logs showed a `locked` assertion being acquired and the presentation mode changing from `default` to `locked`. The Macintosh wallpaper extension then logged:

```text
PixelsRenderer: resume display link
```

After unlocking, the presentation mode changed back to `default`, and the renderer later logged:

```text
PixelsRenderer: pause display link
```

Requesting the assertion from the test program produced the desired visible animation on the unlocked desktop. A log also indicated that some internal desktop-effects calculations were disabled in `locked` presentation mode, but their purpose was not established. Mission Control and window minimization animations nevertheless appeared unchanged in the tests.

### Why use an assertion?

The aim is to animate the currently selected Apple wallpaper using its own native renderer, without playing a separate video or placing a separate window over the desktop.

An earlier `killall WallpaperAgent` experiment produced another random Macintosh wallpaper variant but caused a visible flash while the agent restarted. The assertion-based approach did not restart `WallpaperAgent` and no flash was observed in the successful tests.

## Tested environment and wallpapers

The initial investigation and successful tests were performed on an Apple Silicon Mac mini. The reported `sw_vers` output was:

```text
ProductVersion: 27.3.1
BuildVersion:   26C91
```

Tested with:

- Macintosh
- Sequoia
- Sonoma
- Tahoe
- Several built-in Aerial wallpapers, including London and Golden Gate

Every Aerial tried so far worked. These results do not guarantee compatibility with every wallpaper or macOS version. Earlier macOS versions, Intel Macs, and multiple-display setups have not been verified by the reported tests.

During Macintosh playback, the wallpaper can change scenes and, when its color scheme is set to **Random**, colors. In another manual test, changing the selected wallpaper while playback was running caused the newly selected wallpaper to animate too.

## Requirements

- A macOS installation with the private `LoginUIKit` framework and the controller method described below.
- A supported built-in animated wallpaper selected in System Settings.
- Xcode Command Line Tools, including `xcrun` and `clang`, for building.
- Administrator authorization for installation in `/usr/local/bin`.

A minimum supported macOS version has not yet been established.

## Build and install

If Xcode Command Line Tools are not installed, request their installation:

```sh
xcode-select --install
```

Follow the macOS installation prompt and wait for it to finish. Full Xcode is
not required for this build. The build script checks for a usable developer
toolchain and macOS SDK; if unavailable, it can open Apple's installer after
your confirmation. Complete the installer dialog before returning to the script.
In a non-interactive session, it stops instead of opening the installer.

Clone the repository and run the self-contained build script:

```sh
git clone https://github.com/voodooprojects/DeskWallPlayer.git
cd DeskWallPlayer
bash install.sh
```

The installer runs `build-deskwallplay.sh`, which writes its embedded Objective-C source to a temporary directory, compiles it, and installs the executable at `/usr/local/bin/deskwallplay` with `sudo`. After a successful build, the installer also copies `deskwallplay-schedule` to `/usr/local/bin`. The temporary build directory is removed when the build script exits. Installation does not enable or change a schedule.

To build and install only the player, run `bash build-deskwallplay.sh` directly.

The repository also contains `deskwallplay.m`, a readable copy of the Objective-C source. The build script compiles its own embedded copy, so changes to the separate file alone do not change what the script builds.

## Usage

```sh
deskwallplay        # Play for the default 10 seconds
deskwallplay 30     # Play for 30 seconds
```

The optional argument must be an integer from **1 to 300 seconds**. The process stays running while it holds the presentation assertion and exits when the requested duration has elapsed. If `/usr/local/bin` is not in your `PATH`, use the full path:

```sh
/usr/local/bin/deskwallplay 10
```

## Schedule playback

The optional `deskwallplay-schedule` script manages a LaunchAgent for the
current user. It requires the installed player and Python 3 (provided by the
Xcode Command Line Tools). After installation, run:

```sh
deskwallplay-schedule set 900 30  # Set a 15-minute interval and 30-second playback
deskwallplay-schedule status      # Show configuration and launchd state
deskwallplay-schedule remove      # Stop and remove the schedule
```

Both values are in seconds. The interval must be positive, and the playback
duration must be 1–300 seconds. On the tested Mac, the next playback starts
after the previous playback finishes and the configured interval has elapsed.
For example, a 30-second playback with a 900-second interval results in
approximately 15 minutes and 30 seconds between starts.

Setting a schedule reloads the agent; this
can stop a playback already in progress. The scheduler uses the logged-in
user's session, and does not check whether the screen is locked or the screen
saver is active. The script refuses to replace a customized agent with the same
label. Manual invocations of `deskwallplay` remain independent.

## Error handling and troubleshooting

The command writes errors to standard error and returns a nonzero exit status:

| Status | Meaning |
| --- | --- |
| 1 | Too many arguments, or a duration that is not an integer in the 1–300 range. |
| 2 | `LoginUIKit` could not be loaded. |
| 3 | The wallpaper controller class or required method is unavailable. |
| 4 | The callback did not return an assertion within the 10-second wait, or returned no assertion. |

- **Command not found:** check that installation succeeded and `/usr/local/bin` is in your `PATH`, or use the full path shown above.
- **Cannot load LoginUIKit** or **Wallpaper animation API is unavailable:** the private framework or method may differ on your macOS version.
- **Could not obtain a wallpaper assertion:** try running from a terminal in your logged-in desktop session. The required runtime conditions are not fully established.
- **The wallpaper does not animate:** check that a supported animated Apple wallpaper is selected. Compatibility has not been established for all wallpaper types and macOS versions.

## Limitations and open questions

- Apple does not document or support the private framework and assertion method. Future macOS updates can change their behavior or remove them.
- Lock-state checks are not implemented. Installing the scheduler does not enable a schedule automatically.
- Overlapping instances, unexpected termination, sleep and wake, execution while locked, and multiple displays have not been verified in the reported tests.
- The relationship between the observed desktop-effects log and other visual effects remains unknown.

## Frequently asked questions

### How can I play an Apple Aerial wallpaper on the Mac desktop?

Select a supported built-in Aerial wallpaper in System Settings, install DeskWallPlayer, and run `deskwallplay` from a terminal in your logged-in desktop session. The default playback duration is 10 seconds; pass a duration from 1 to 300 seconds to change it. Support for every Aerial or macOS version is not guaranteed.

### Does DeskWallPlayer play the macOS Macintosh wallpaper animation?

The Macintosh wallpaper was tested successfully, along with Sequoia, Sonoma, Tahoe, and several Aerials. Scene changes and Random-mode color changes were observed during Macintosh playback.

### Does it play custom videos as desktop wallpaper?

No. DeskWallPlayer requests animation of the currently selected supported built-in wallpaper using its native renderer; it does not import videos or provide a separate video player.

### Does it keep the wallpaper moving continuously or run on a schedule?

Each invocation requests playback for up to 300 seconds. The optional scheduler can repeat playback; automatic lock-state checks are not implemented.

## Uninstall

```sh
deskwallplay-schedule remove
sudo rm -f /usr/local/bin/deskwallplay /usr/local/bin/deskwallplay-schedule
```

Remove any other automation you configured separately. If no schedule was set,
the first command reports that no schedule file was found.

## Contributing

Issues, suggestions, and pull requests are welcome. When reporting behavior, include your macOS version, Mac model, selected wallpaper, and reproduction steps. Review logs for private information before sharing them.

## License

DeskWallPlayer is available under the [MIT License](LICENSE).
