# DeskBar - Catalina Edition

![DeskBar - Catalina Edition on macOS 10.15 Catalina](docs/images/screenshot.png)

A Windows-style taskbar for macOS **10.15 Catalina**, with one button per window, a Start button, a clock and a desktop button.

This edition is made for people who run Catalina on Macs that Apple no longer supports, using [Catalina Patcher](http://dosdude1.com/catalina/) (dosdude1). It works just as well on Macs that run Catalina officially. The original [DeskBar](https://github.com/rajeshgoli/deskbar) by rajeshgoli needs macOS 14 Sonoma or newer. This edition is a port of it that builds and runs on Catalina, plus a number of new features.

![macOS 10.15+](https://img.shields.io/badge/macOS-10.15%2B-blue) ![Swift](https://img.shields.io/badge/Swift-5.3-orange) ![License](https://img.shields.io/badge/license-MIT-green)

## Download

**[⬇ Download DeskBar - Catalina Edition v0.1.0 (.zip, 2 MB)](https://github.com/Thermoptic/DeskbarCatalina/raw/main/releases/DeskBar-Catalina-Edition-v0.1.0.zip)**

1. Unzip it and move **DeskBar.app** to your Applications folder.
2. **The first time, right-click DeskBar.app and choose Open**, then click **Open** in the dialog. The app is signed with a local certificate, not by Apple, so Gatekeeper blocks a normal double-click the first time.
3. Grant the Accessibility permission when asked (see [First launch](#first-launch)).

If macOS still refuses to open it, run this once in Terminal:

```bash
xattr -dr com.apple.quarantine /Applications/DeskBar.app
```

Older and newer builds are in the [releases](releases) folder. You can also build it yourself, see [Install](#install-build-from-source).

## Requirements

- **macOS 10.15 Catalina or later.** That is the minimum, and the code will not run on Mojave (10.14) or earlier. It is tested on 10.15.7, on both patched (Catalina Patcher) and officially supported Macs.
- **Xcode 12.4 or the Command Line Tools for Xcode 12.4** (Swift 5.3), to build it. The full Xcode is not needed.
- No external dependencies, only the system frameworks.

## New in the Catalina Edition

Everything below is new compared with the original DeskBar.

### Catalina support
- **It builds on Catalina** with Xcode 12.4 / Swift 5.3, using `scripts/build-catalina.sh`, which calls swiftc directly. SwiftPM does not work with only the Command Line Tools installed, so the script avoids it.
- **APIs that are missing on 10.15 are replaced or loaded at runtime:**
  - the screen-recording permission check
  - libproc
  - SF Symbols, which get drawn fallbacks
- **Crash fixes**, and a time limit with automatic backoff for apps that don't answer Accessibility requests (for example Activity Monitor), so the bar never freezes.
- **The permissions survive rebuilds.** `scripts/setup-signing.sh` creates a local signing certificate once, so the Accessibility permission doesn't have to be granted again after every rebuild.

### Windows-style taskbar
- **Click the active window to minimize it.** Click again to bring it back, like on Windows.
- **Minimized windows keep their button** in the taskbar, dimmed, instead of moving to the tray.
- **Optional: hide instead of minimize.** The window disappears instantly, with no animation (works like Cmd-H), and its button stays in the taskbar.
- **Icon-only buttons** when "Show titles" is off.
- **Icon size** setting for the window buttons, 16–32 pt.

### Layouts and themes
- **Centered Tasks** layout. The bar spans the full width, the Start button stays on the left, and the tray, clock and desktop button stay on the right. Only the window buttons are centered on the screen, like Windows 11.
- **Three themes:**
  - **Light glass**: light, translucent and Dock-like.
  - **macOS grey**: a title-bar-style grey gradient with light buttons.
  - **Dark glass**: the original look.
- **Dock-style outline**, with a dark outer hairline and a light inner rim.
- **Even outer margins.** The separator lines next to the Start button and tray are hidden by default and can be turned on.

### Widgets
- **Start button.**
  - Icon: Launchpad, four squares, dots, the Apple logo, or your own image.
  - Action: Launchpad, Applications menu, Spotlight, and more.
  - It can be hidden.
- **Clock.**
  - 24-hour (default) or 12-hour.
  - Your choice of font and size, with an optional date in several formats.
  - Click it to open Calendar.
- **Desktop button** at the far right, like on Windows.
  - Icon: monitor, stacked windows, a thin strip, or the Apple logo.
  - Action: minimize all windows, hide all apps, hide other apps, Show Desktop, or Mission Control.
  - Minimize and hide work as toggles, so a second click brings everything back.

### Shortcuts
- A new **Shortcuts** tab where you choose what left, middle and right click do (plus double-click on the empty taskbar area) on:
  - **window buttons**: activate/minimize, maximize/restore, close, minimize, hide, quit, new window, show all windows, window menu;
  - **the empty taskbar area**: Start menu, Launchpad, Spotlight, Mission Control, minimize all, show desktop, lock screen, Settings, and more;
  - **the Start button**.

### Settings
- The Start button, Clock and Desktop button are in the **Widgets** tab, each in its own group.
- The long tabs scroll.
- The Session Manager plugin from the original is turned off. It needs newer macOS versions.

## Install (build from source)

```bash
git clone https://github.com/Thermoptic/DeskbarCatalina.git
cd DeskbarCatalina

# Once: local signing certificate, so permissions survive rebuilds
bash scripts/setup-signing.sh

# Build, package and start
bash scripts/build-catalina.sh
bash scripts/package.sh
open .build/release/DeskBar.app
```

To update later:

```bash
pkill -x DeskBar; git pull && bash scripts/build-catalina.sh && bash scripts/package.sh && open .build/release/DeskBar.app
```

To install it permanently, copy it to Applications with `ditto` (not `cp -r`), so the signature stays intact:

```bash
ditto .build/release/DeskBar.app /Applications/DeskBar.app
```

There is a step-by-step guide in Swedish, including troubleshooting, in [CATALINA.md](CATALINA.md).

## First launch

1. **Accessibility permission.** An amber banner appears. Click it, then add DeskBar under System Preferences → Security & Privacy → Privacy → Accessibility.
2. **Screen Recording permission** (optional, for hover thumbnails). Add DeskBar under System Preferences → Security & Privacy → Privacy → Screen Recording.
3. **The gear icon** in the menu bar opens Settings, or quits DeskBar.

If you need to start over with the permissions:

```bash
tccutil reset Accessibility com.deskbar.app
tccutil reset ScreenCapture com.deskbar.app
```

## Usage

These are the default actions. Most mouse actions can be changed in **Settings → Shortcuts**.

| Action | What happens |
|--------|-------------|
| **Click** a window button | Raises that window. Click the active window again to minimize it (or hide it). |
| **Middle-click** a window button | Closes the window |
| **Right-click** a window button | Window menu: windows, Show All Windows, Hide, Pin to Launcher, Blacklist, Quit |
| **Click** the Start button | Runs the Start button action (Launchpad by default) |
| **Right-click** the Start button | Quick menu to change what the Start button opens |
| **Click** the clock | Opens Calendar |
| **Click** the desktop button | Minimizes all windows. Click again to restore them. |
| **Click** a pinned (launcher) icon | Activates the app, or launches it if it isn't running |
| **Click** a tray icon | Activates the app, or reopens it if it has no windows |
| **Option+Tab** | Window switcher (Shift+Option+Tab goes backwards) |
| **Hover** a window button | Live thumbnail (needs Screen Recording) |
| **Drag** window buttons | Reorder them |

## Settings

Open them from the gear icon in the menu bar.

| Tab | Options |
|-----|---------|
| General | Start at login, Dock mode |
| Appearance | Theme, layout (Full Width, Full Width Glass, Centered Tasks, Compact Glass), taskbar height, title font size, icon size, max button width, show titles, separator lines, thumbnail size |
| Behavior | Hover delay, window grouping, drag reorder, hide instead of minimize, attention/progress indicators, activity mode, show over full-screen apps, multi-monitor, Option-Tab switcher, Apps launcher shortcut |
| Widgets | Start button, Clock, Desktop button, System resources |
| Shortcuts | Left/middle/right click on window buttons, the empty taskbar area (plus double-click) and the Start button |
| Launcher | Pinned apps (right-click an app and choose **Pin to Launcher**) |
| Tray | Hide individual apps from the tray |
| Blacklist | Apps that never appear in the taskbar |

## Code signing

macOS remembers the Accessibility and Screen Recording permissions by the app's signature. An ad-hoc signature changes with every build, so macOS would ask again each time. `scripts/setup-signing.sh` creates a self-signed certificate called **"WinDock Local Signing"** in your login keychain, and writes it to `config/signing.env`. After that, `scripts/package.sh` signs every build with it. You only need to run the setup once per Mac.

## Credits

This is based on [DeskBar](https://github.com/rajeshgoli/deskbar) by Rajesh Goli. The architecture, window tracking, window switcher, thumbnails, tray and launcher all come from the original. The Catalina port and the features listed above are by [Thermoptic](https://github.com/Thermoptic).

## License

MIT
