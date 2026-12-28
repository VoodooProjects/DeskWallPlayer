# DeskWallPlayer

Temporarily play the currently selected built-in macOS animated wallpaper on your desktop, behind application windows and desktop icons.

macOS normally lets these wallpapers settle into a still desktop state after an animated transition. DeskWallPlayer briefly brings the animation back using the wallpaper's native renderer. In the initial tests, the desktop remained usable, and Mission Control and window minimization transitions appeared to work normally. When playback ended, the tested wallpapers eased back to their resting desktop state.

A small native command-line tool, DeskWallPlayer lets you enjoy a moment of motion whenever you choose. Set the duration, start it, and keep using your Mac while the wallpaper comes to life.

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
bash build-deskwallplay.sh
```

The script writes its embedded Objective-C source to a temporary directory, compiles it, and installs the executable at `/usr/local/bin/deskwallplay` with `sudo`. The temporary directory is removed when the script exits.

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
- Scheduling and lock-state checks are not implemented. The build script does not install a scheduler or background service.
- Overlapping instances, unexpected termination, sleep and wake, execution while locked, and multiple displays have not been verified in the reported tests.
- The relationship between the observed desktop-effects log and other visual effects remains unknown.

## Uninstall

```sh
sudo rm /usr/local/bin/deskwallplay
```

Remove any automation you configured separately.

## Contributing

Issues, suggestions, and pull requests are welcome. When reporting behavior, include your macOS version, Mac model, selected wallpaper, and reproduction steps. Review logs for private information before sharing them.

## License

DeskWallPlayer is available under the [MIT License](LICENSE).
