# DeskBar - Catalina Edition

<p align="center">
  <img src="docs/images/screenshot.png" alt="DeskBar - Catalina Edition on macOS 10.15 Catalina">
</p>

A Windows-style taskbar for macOS **10.15 Catalina**, with one button per window, a Start button, a system tray (volume, network, Bluetooth and more), a clock and a desktop button.

<p align="center">
  <b><a href="MANUAL.md">📖 Read the full user manual</a></b> &nbsp;·&nbsp;
  <a href="#download">⬇ Download</a> &nbsp;·&nbsp;
  <a href="#whats-new">What's new</a>
</p>

This edition is made for people who run Catalina on Macs that Apple no longer supports, using [Catalina Patcher](http://dosdude1.com/catalina/) (dosdude1). It works just as well on Macs that run Catalina officially. The original [DeskBar](https://github.com/rajeshgoli/deskbar) by rajeshgoli needs macOS 14 Sonoma or newer. This edition is a port of it that builds and runs on Catalina, plus a number of new features.

<p align="center">
  <img src="https://img.shields.io/badge/macOS-10.15%2B-blue" alt="macOS 10.15+">
  <img src="https://img.shields.io/badge/Swift-5.3-orange" alt="Swift 5.3">
  <img src="https://img.shields.io/badge/license-MIT-green" alt="MIT license">
</p>

## Download

**[⬇ Download DeskBar - Catalina Edition v0.6.0 (.zip, 2.4 MB)](https://github.com/Thermoptic/DeskbarCatalina/raw/main/releases/DeskBar-Catalina-Edition-v0.6.0.zip)**

1. Unzip it and move **DeskBar.app** to your Applications folder.
2. **The first time, right-click DeskBar.app and choose Open**, then click **Open** in the dialog. The app is signed with a local certificate, not by Apple, so Gatekeeper blocks a normal double-click the first time.
3. Grant the Accessibility permission when asked (see [First launch](#first-launch)).

If macOS still refuses to open it, run this once in Terminal:

```bash
xattr -dr com.apple.quarantine /Applications/DeskBar.app
```

The **[user manual](MANUAL.md)** explains every feature and setting. Older builds are in the [releases](releases) folder. See [What's new](#whats-new) for the changes in each version. You can also build it yourself, see [Install](#install-build-from-source).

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
- **Minimize or hide.** In Behavior, *Click active window* has two buttons: **Minimize** and **Hide (instant)**. Hide works like Cmd-H: there is no animation, the button stays in the taskbar, and a click brings the app back. The choice is linked to the left click in the Shortcuts tab.
- **Icon-only buttons** when "Show titles" is off.
- **Size presets: Small, Medium and Large** in Appearance. Small (16 pt icons, a 32 pt bar) gives the most screen space on a small MacBook screen. Medium (24 pt icons, a 40 pt bar) is the standard size, and Large uses 32 pt icons. Each preset sets the height, icons, title and clock text, button width and thumbnails together.
- **Hover** settings, at the bottom of Appearance:
  - Turn the hover window off, or set the delay from Instant to 2 seconds.
  - Choose what it shows: a live preview, a preview with close and minimize buttons, an info card (full title, CPU and memory) or just the full title.
  - All windows of the app side by side.
  - **Peek** (experimental): the window shown in place over a dimmed screen.
  - Media controls for Music and Spotify.
- **macOS accent colour for themes**: Yellow Tab, Brushed Metal, Bondi Blue and Aero Glass can use the accent colour from System Preferences (a box under Theme; greyed out for themes that do not support it).
- **Menu bar mode** in General: **Auto-Hide Menu Bar**, next to Dock mode. DeskBar puts it back as it was when it quits.
- **Hide desktop icons**: a button in General and a shortcut action (for example Start button → Middle click), like "Hide desktop icons" on Windows.
- **App Tray tab** (renamed from Tray): turn the whole app tray off, and choose which apps are shown from a searchable list of running apps. The clicks on the tray icons (left, middle, right) are set in Shortcuts → App tray icon, with extra actions such as Quit app.
- **The desktop button has its own Shortcuts section**, with left, middle and right click and the full action list.
- **Window button style** in Appearance: **Rounded** (a rounded tile with a thin outline), **Rounded Flat** (no outline, and only the active window has a shade; the others light up on hover) or **Straight Flat** (the same, with square corners and a shade that fills the taskbar from top to bottom, like Windows 10).
- **Icon size** setting for the window buttons, 16–40 pt. The buttons grow with large icons.
- **Maximized windows stop above the taskbar.** Double-click a title bar or press the green button, and the window fills the screen down to the taskbar, not behind it. This works wherever the Dock is.
- **Pinned apps sit close together**, about as tightly as the system tray icons, with a separator on each side.

### Downloads stack
DeskBar has its own version of the Dock's **Downloads stack**: the pop-up list of your most recent downloads. It lists the 20 newest files with their icons, newest first. Click a file to open it, or hold **Option** to show it in Finder instead. **Open in Finder** opens the whole Downloads folder.

<p align="center">
  <img src="docs/images/downloads-stack.png" alt="The Downloads stack, opened from the taskbar">
</p>

There are two ways to open it:

- **As an icon in the taskbar.** Turn on **Settings → Launcher → Show Downloads**. A Downloads folder icon appears after your pinned apps, next to the Start button. Click it to open the stack.
- **From a mouse shortcut.** In **Settings → Shortcuts**, set any click to **Show Downloads**, for example a middle click on the Start button, or a double-click on the empty taskbar area. The stack then opens where the pointer is, even if the Downloads icon is hidden.

### Quick Folders
Pin any folder to the launcher, like a Dock stack for your own folders. The quickest way is to **drag a folder from Finder onto the launcher**. For more choices, use **Settings → Launcher → Add Quick Folder…**:

| Setting | Options |
|---------|---------|
| **Type** | **Folder**, or **Smart Folder** (see below). |
| **Name** | Any name. It defaults to the folder's name. |
| **Folder** | The folder to show. For a smart folder, this is where it searches. |
| **Icon** | A coloured folder (blue, green, red, orange, yellow, purple, pink or graphite), the folder's own icon, or your own image. Smart folders get a magnifier on the coloured folder. |
| **Show as** | **List**: a menu of the contents, where subfolders open as submenus. **Stack**: a grid of large icons. **Folder**: opens it in Finder. |
| **Sort by** | Name, Date Modified, Date Added, Date Created or Kind, and **Folders first** on or off. |
| **Badge** | Off by default. When on, a red badge shows how many items are new since you last opened the folder, and it updates as files arrive. |

**Drag and drop.** Drop files on a Quick Folder icon to put them in the folder. As in Finder, a drop moves the files on the same disk and copies them to another disk, and holding **Option** always copies. If a name is taken, the new file gets a number ("Report 2.pdf").

**Smart Folders** use Spotlight and update live. Choose what to find:
- **Find**: any file, documents, PDF files, images, movies, music, archives (zip, dmg…) or applications.
- **Changed**: today, in the last 7 or 30 days, in the last year, or any time.
- **Name contains**: optional text, for example "invoice".

For example, *Find: Documents, Changed: The last 7 days, Search in: Home* gives you a **Recent Documents** folder.

**Middle-click** a Quick Folder to open it directly in Finder. Right-click it to change **Show as**, **Sort by** and the badge, to open it in Finder, to edit it in Settings, or to remove it.

### Themes and layouts
DeskBar comes with **11 themes** and **4 layouts**. Choose them in **Settings → Appearance → Theme** and **DeskBar layout**, and combine them however you like. The exception is Porcelain, which sets its own shape: Full A and Full B always run edge to edge, and Free floats above the bottom edge (the Compact layout still works with Free).

<p align="center">
  <img src="docs/images/themes.png" alt="Seven DeskBar taskbars stacked on a white background, in dark, light grey and Porcelain looks">
</p>
<p align="center"><sub>A selection of looks. The last three are Porcelain Full A, Full B and Free.</sub></p>

<p align="center">
  <img src="docs/images/taskbar-dark-glass.png" alt="Dark Glass theme with the Full Width Rounded layout">
</p>
<p align="center"><sub>Dark Glass with Full Width Rounded</sub></p>

**Themes**

| Theme | Inspired by | Look |
|-------|-------------|------|
| **Light Glass** | The Catalina Dock | Light, translucent and Dock-like. Follows Light/Dark mode. |
| **macOS Grey** | Catalina title bars | Grey title-bar gradient with light toolbar-style buttons. |
| **Dark Glass** | Windows 10/11 dark taskbar | Always dark: smoky glass, near-white text, light icons, a soft light pill behind the active window. |
| **Brushed Metal** | Mac OS X Tiger | Brushed aluminium with an Aqua-blue active window. |
| **Yellow Tab** | BeOS / Haiku | Light grey square tabs, with the yellow tab for the active window. |
| **Aero Glass** | Windows 7 | Blue-tinted glass with a glossy top half, white text and glass tiles. |
| **Bondi Blue** | iMac G3 (1998) | Translucent teal plastic with fine ribs, light text and icons, and a deep-blue candy gel for the active window |
| **Bondi Crystal** | iMac G3, without colour | The same ribbed plastic, frosted and clear, with an ice-gel active window. |
| **Porcelain Full A** | Matte porcelain | Edge to edge, off-white and teal, with the widgets in recessed trays. |
| **Porcelain Full B** | Matte porcelain | Edge to edge with raised keys. |
| **Porcelain Free** | Matte porcelain | Like Full A, as a rounded bar floating above the bottom edge. |

**Layouts**

| Layout | What it does |
|--------|--------------|
| **Full Width** | Edge to edge across the bottom of the screen. Window buttons start from the left, like Windows 10. |
| **Full Width Rounded** | Almost the full width, with a small margin on each side. The top corners are rounded like the Dock's, and the bar runs straight down to the screen edge. |
| **Centered Tasks** | Edge to edge, with the Start button on the left and the tray, clock and desktop button on the right. Only the window buttons are centered on the screen, like Windows 11. |
| **Compact** | A narrow bar centered on the bottom edge, just as wide as its content, like the Dock. Rounded top corners. |

In the rounded layouts the bar draws its own translucent background, clipped to the shape, so the corners are really round. On Catalina the system blur is always square.

**Details**
- **Dock-style outline**, with a dark outer hairline and a light inner rim.
- **Even outer margins.** There are optional separator lines around the pinned apps, around the system tray and in front of System resources. They are short (icon height) and light, with space around them. **Show separator lines** in Appearance turns them on or off, and doing so doesn't move anything. There is no line next to the Start button.

### System tray
A notification area left of the clock, like on Windows. Each icon is turned on or off in **Settings → Widgets → System tray**. There is also a **Turn All Off / Turn All On** button.

<p align="center">
  <img src="docs/images/system-tray.png" alt="System tray with Bluetooth, Wi-Fi and volume next to the clock">
</p>

| Icon | What it does | Default |
|------|-------------|---------|
| **Volume** | The speaker shows the level or mute. Click for the sound panel: what is playing (Spotify, Music, or a video in the browser) with previous, play/pause and next, the output devices, and the volume slider. Right-click for the classic menu. Scroll over the icon to change the volume, middle-click to mute, ⌥-click for just the outputs. | on |
| **Network** | Wi-Fi signal bars or Ethernet, dimmed when offline. Click for the network name, Wi-Fi on/off and Network Preferences. | on |
| **Bluetooth** | Dimmed when off. Click to turn it on or off, and click a paired device to connect or disconnect it. | on |
| **Battery** | Level and charging state. Only shown on Macs with a battery. | on |
| **Keyboard language** | Shows the current input source (SV, EN and so on). Click to switch. | off |
| **Eject** | Only shown while a USB drive, external disk or disk image is mounted. Click to eject it. | on |

### Widgets
- **Start button.**
  - Icon: Launchpad, four squares, dots, the Apple logo, or your own image.
  - Action: Launchpad, Applications menu, Spotlight, and more.
  - It can be hidden.
- **Clock.**
  - 24-hour (default) or 12-hour.
  - Your choice of font and size, with an optional date in several formats.
  - Click it to open Calendar, hover for the full date and week number, ⌥-click to copy today's date.
- **Desktop button** at the far right, like on Windows.
  - Icon: monitor, stacked windows, a thin strip, or the Apple logo.
  - A click minimizes all windows by default, and a second click brings them back. Its left, middle and right click can each be set to any action in **Shortcuts → Desktop button**.
- **Slider widgets**: System resources, Screen capture, Quick commands, Now playing and Desktops. See [Slider widgets](#slider-widgets).

### Slider widgets
<p align="center">
  <img src="docs/images/slider-widgets.png" alt="The slider widgets: Screen capture unfolded, with a label above the button under the pointer, and its settings">
</p>
<p align="center"><sub>Screen capture unfolded, with the label above the button under the pointer, and its box in Settings → Widgets</sub></p>

Five small widgets sit in the taskbar, left of the app tray. Each one **folds in to a single button** and **unfolds to a row of buttons**, using the arrow at its right end.

**How they work**
- **Together.** The widgets you have switched on form one group, with one separator line before it and one after it. Nothing is doubled when you turn one on or off.
- **Folded in at first start.** An unfolded widget gets its own separator line on both sides, so you can see which one is open.
- **A label above every button.** Hover a button and a small text appears above it that says what it does, such as *Record* or *Capture an area*. This is the same for every slider widget, including future ones.
- **Fold in after use** (off by default). Each widget has a setting to fold in again as soon as you press one of its buttons, for example after you press *Record*.
- **One box per widget** in **Settings → Widgets**, with the parts divided by thin lines.
- Right-click a widget for the same actions as a menu, to open its settings, or to hide it.

**The widgets**

| Widget | What you can do |
|--------|-----------------|
| **System resources** | Small bars for memory pressure, CPU, GPU and network speed. Pick the ones you want, and place the widget in the taskbar or the menu bar. Click a bar to open Activity Monitor. Folded in, it is one button that shows the current figures. |
| **Screen capture** | Capture a selected area, a window or the whole screen, with an optional timer. **Record the screen**, with a red button and a running time. **Copy text from the screen** (OCR). A **colour picker** that copies HEX or RGB. A **recent captures box** above the widget: click a picture to copy it, Option-click for its path, drag it into any app, right-click for more. Settings for the folder, format, timer, pointer, shadow and sound. |
| **Quick commands** | Buttons you make yourself, each with a name, an icon from a set of 44 minimalist drawings and one of five actions: open an app, file or folder; open a web address; run a shell command; run an AppleScript; or paste a piece of text. Commands that run code ask first. Start from ready-made examples such as Restart Finder, Toggle Dark Mode, Empty Trash and Stay Awake. |
| **Now playing** | Previous, play/pause and next, with the artist and title. Works with Music, Spotify, and music or video in a browser. Folded in, it is a music-note button that lights up while something plays. It can hide itself when nothing is playing. |
| **Desktops** | One button per desktop (Space) with the number of windows on it, and the current one highlighted. Hover to see which windows are there, click to go to that desktop. New and removed desktops show up by themselves. |

### Shortcuts
<p align="center">
  <img src="docs/images/settings-shortcuts.png" alt="Settings > Shortcuts">
</p>

- A new **Shortcuts** tab where you choose what left, middle and right click do (plus double-click on the empty taskbar area) on:
  - **window buttons**: activate/minimize, maximize/restore, close, minimize, hide, quit, new window, show all windows, window menu;
  - **the empty taskbar area**: Start menu, Launchpad, Spotlight, Mission Control, minimize all, show desktop, lock screen, System Preferences, Terminal, Settings, and more;
  - **the Start button**;
  - **the desktop button**: its own box with left, middle and right click, and every action in the list.
- **Hide / show desktop icons** is one of the actions, a toggle that hides all icons on the desktop and shows them again. It is also a button in **General**.

### Settings
Open them by right-clicking a free spot on the taskbar and choosing **Settings…**.

| Tab | What you set there |
|-----|--------------------|
| **General** | **Start at login**. **Dock mode** (Independent, Auto-Hide Dock, Hide Dock) and **menu bar mode**, including Auto-Hide Menu Bar. **Hide / show desktop icons**. **Export and import** of all settings, pinned apps and Quick Folders. |
| **Appearance** | **Theme**, macOS accent colour, **window button style** (Rounded, Rounded Flat, Straight Flat) and **layout**. **Size** (Small, Medium, Large), taskbar height, title font size, icon size, max button width and **Dynamic Resize**. Titles and separator lines. **Hover** window: on/off, delay, content, animation, preview size, all windows, highlight, Peek, media controls and names on the taskbar. |
| **Behavior** | **Window grouping** (Never, Automatic, Always), drag reorder, and what a click on the active window does (Minimize or Hide). Attention flashing, progress indicators and Activity mode. Show over full-screen apps and on all monitors. The **window switcher** and the **Apps launcher** shortcut. |
| **Widgets** | One box each for the **Start button**, **Clock**, **Desktop button**, **System tray**, **Screen capture**, **Quick commands**, **Now playing**, **Desktops** and **System resources**. Each slider widget can have its **own colour**. |
| **Shortcuts** | What left, middle and right click do on window buttons, the empty taskbar, the Start button, the desktop button and app tray icons, and the entries of the **taskbar menu**. |
| **Launcher** | Pinned apps, **Quick Folders** and the Downloads stack. |
| **App Tray** | The app tray on or off, and which apps it shows. |
| **Blacklist** | Apps that should never appear in the taskbar. |

**First-launch defaults:** the macOS grey theme, the Apple-logo Start button that opens the Applications menu, and ready-made mouse shortcuts (empty taskbar: middle click hides all apps, double-click hides the others; Start button: middle click opens Mission Control, right click opens Launchpad). The Session Manager plugin from the original is turned off, because it needs newer macOS versions.

### Fixes
- The small app icon (16/32 px, Finder list view) is stored in a format Catalina draws correctly.

## What's new

### Newer than the v0.6.0 download (in the source, not yet in a zip)
- **New window switcher look:** Option-Tab now shows the windows in a grid drawn in the colours of your taskbar theme.
- **Dynamic Resize:** an option in Appearance that keeps all window buttons equally wide and shrinks them together as more windows open.
- **Porcelain themes:** three new matte, off-white themes with a teal accent. *Porcelain Full A* (edge to edge, widgets in recessed trays), *Porcelain Full B* (edge to edge, raised keys) and *Porcelain Free* (a rounded bar floating above the bottom edge).
- **Widget colours:** each slider widget can have its own light colour on the taskbar (Own colour in its settings).
- **Smaller fold-in arrow:** the arrow that folds in a slider widget is now half as wide as a button.
- **Screenshots:** click saves to the desktop, middle-click copies to the clipboard only, with a note above the button.
- **Sound panel:** clicking the volume icon now shows what is playing (with previous, play/pause and next), the output devices and the volume slider.
- **Desktops widget:** a slider widget with one button per desktop (Space), showing the number of windows on each. Hover to list them, click to switch.

### v0.6.0
- **Taskbar menu:** the right-click menu on a free spot of the taskbar is now yours to build, in Shortcuts. Add entries with a name and any action from the shortcut list (including the new Log out, Sleep, Restart and Shut down), rename them, remove them, and drag them into the order you want. Settings… is always there.
- **Log out, Sleep, Restart and Shut down** as shortcut actions.
- **Launcher settings:** Quick Folders are now listed in the same table as the pinned apps, marked **Quick Folder** with their path, with **Edit…** and **Remove** at the right end of each row.
- **Tidier settings:** the App Tray list starts at the top, and the Launcher table has even margins and no empty strips.

### v0.5.0
- **Slider widgets:** Screen capture, Quick commands and Now playing, plus System resources, grouped between shared separators, folded in by default, with a label above each button and a setting to fold in after use.
- **macOS accent colour** for Yellow Tab, Brushed Metal, Bondi Blue and Aero Glass.
- **Menu bar mode** (Auto-Hide Menu Bar) and **Hide / show desktop icons**, in General and as a shortcut action.
- **Desktop button shortcuts:** left, middle and right click in their own Shortcuts section.
- **App Tray tab:** switch the whole app tray off, pick the apps from a searchable list, and set the clicks on its icons in Shortcuts.
- **Size presets, window button styles, Hover settings, About window** and one box per widget in Settings.
- Updated [manual](MANUAL.md).

### v0.4.0
- **Five new themes:** Brushed Metal (Mac OS X Tiger), Yellow Tab (BeOS), Aero Glass (Windows 7), and two iMac G3 themes, Bondi Blue and Bondi Crystal. There are now 8 themes in all.
- **Dark Glass reworked** to look like the Windows 10/11 dark taskbar, with light text and icons.
- **Quick Folders:** pin any folder to the launcher as a list, a stack or a Finder shortcut, with coloured or custom icons.
  - Drag a folder onto the launcher to add it.
  - Drop files on a Quick Folder to move or copy them in.
  - Sort order per folder.
  - An optional badge for new items.
  - **Smart Folders**, which are live Spotlight searches.
  - Middle-click a Quick Folder to open it in Finder.
- **Export / Import Settings** in General, to move your whole setup to another Mac or keep a backup.
- **Clock:** hover for the full date and week number; ⌥-click copies today's date.
- **Volume icon:** middle-click mutes; ⌥-click shows only the outputs; scrolling on a trackpad or Magic Mouse is smooth instead of jumping.
- **New shortcut actions:** System Preferences and Terminal.
- The menu bar icon is the DeskBar hexagon instead of a gear.
- A complete **[user manual](MANUAL.md)**.

### v0.3.0
- **Compact** (formerly Compact Glass) and **Full Width Rounded** (formerly Full Width Glass) now rest on the bottom edge. Only their top corners are rounded, with a Dock-like radius, and the corners are really round, including with Light Glass.
- The **Light glass (Dock)** theme is renamed **Light Glass**.
- **Downloads** button in the launcher, plus a **Show Downloads** action for every mouse shortcut.
- Pinned apps sit closer together, with separators on both sides.
- The System resources widget uses the same separator, and it follows **Show separator lines**.
- The README now mentions that maximized windows stop above the taskbar.

### v0.2.0
- **System tray** with volume, network, Bluetooth, battery, keyboard language and eject, plus a Turn All Off button.
- **Click active window: Minimize | Hide** in Behavior, linked to Settings → Shortcuts, with the new shortcut action "Activate / hide window (instant)".
- New first-launch defaults: the macOS grey theme, the Apple-logo Start button and ready-made mouse shortcuts.
- Shorter, lighter separator lines on each side of the system tray. The line next to the Start button is gone.
- The settings use grouped boxes, and there is a new Icon size setting.
- Fixed: the small app icon showed up as noise on Catalina.

### v0.1.0
- First release: the Catalina port, Windows-style taskbar, themes, Centered Tasks, Start button, clock, desktop button and Shortcuts.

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
2. **Screen Recording permission** (optional, for hover previews and Peek). Add DeskBar under System Preferences → Security & Privacy → Privacy → Screen Recording.
3. **The DeskBar hexagon** in the menu bar opens Settings, quits DeskBar, or shows **About DeskBar…** (version, build date and credits).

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
| **Click** the Start button | Runs the Start button action (Applications menu by default) |
| **Middle-click** the Start button | Mission Control |
| **Right-click** the Start button | Launchpad. Control-click instead opens a quick menu to change what the Start button opens. |
| **Middle-click** the empty taskbar area | Hides all apps |
| **Hover over** the clock | Full date and week number |
| **⌥-click** the clock | Copies today's date (2026-12-19) |
| **Scroll** on the volume icon | Volume up/down |
| **Middle-click** the volume icon | Mute on/off |
| **Middle-click** a screenshot button | Copy to the clipboard only (a click saves a file) |
| **⌥-click** the volume icon | Choose output: speakers, headphones, AirPlay… |
| **Drag a folder** onto the launcher | Adds it as a Quick Folder |
| **Middle-click** a Quick Folder | Opens it in Finder |
| **Double-click** the empty taskbar area | Hides all other apps |
| **Right-click** the empty taskbar area | DeskBar menu |
| **Click** a system tray icon | Opens its menu (sound panel, Wi-Fi, Bluetooth devices, keyboard language, eject) |
| **Click** the clock | Opens Calendar |
| **Click** the desktop button | Minimizes all windows. Click again to restore them. |
| **Click** a pinned (launcher) icon | Activates the app, or launches it if it isn't running |
| **Click** a tray icon | Activates the app, or reopens it if it has no windows |
| **Option+Tab** | Window switcher (Shift+Option+Tab goes backwards) |
| **Hover** a window button | Live thumbnail (needs Screen Recording) |
| **Drag** window buttons | Reorder them |

## Settings

Open them from the DeskBar hexagon in the menu bar. Every setting is explained in the [manual](MANUAL.md#15-settings-tab-by-tab).

| Tab | Options |
|-----|---------|
| General | Start at login, Dock mode, Menu bar mode, Desktop icons (hide / show), Export / Import Settings |
| Appearance | Theme, macOS accent colour (for the themes that support it), layout (Full Width, Full Width Rounded, Centered Tasks, Compact), window button style, size preset (Small / Medium / Large), taskbar height, title font size, icon size, max button width, show titles, separator lines, thumbnail size |
| Behavior | Window grouping, drag reorder, click active window (Minimize / Hide), attention/progress indicators, activity mode, show over full-screen apps, multi-monitor, Option-Tab switcher, Apps launcher shortcut |
| Hover | On/off, delay, what to show (live preview, preview with buttons, info card, title), animation, preview size, all windows of the app, Peek, media controls, button highlight, names on taskbar items |
| Widgets | Start button, Clock, Desktop button (show and icon), System tray (Volume, Network, Bluetooth, Battery, Keyboard language, Eject), System resources, Screen capture, Quick commands, Now playing, each in one box |
| Shortcuts | Left/middle/right click on window buttons, the empty taskbar area (plus double-click), the Start button, the app tray icons and the desktop button |
| Launcher | Pinned apps (right-click an app and choose **Pin to Launcher**), Show Downloads, Quick Folders |
| App Tray | Show or hide the whole app tray, and a list of apps with a tick box each to choose which ones are shown |
| Blacklist | Apps that never appear in the taskbar |

### Moving your setup to another Mac
**Settings → General → Export Settings…** saves everything to one `.deskbarsettings` file: theme, layout, shortcuts, pinned apps, Quick Folders, tray and widget options. On the other Mac, choose **Import Settings…** and pick the file. DeskBar restarts with your setup. Start at login and screen-specific widget positions are left as they are on each Mac.

## Code signing

macOS remembers the Accessibility and Screen Recording permissions by the app's signature. An ad-hoc signature changes with every build, so macOS would ask again each time. `scripts/setup-signing.sh` creates a self-signed certificate called **"WinDock Local Signing"** in your login keychain, and writes it to `config/signing.env`. After that, `scripts/package.sh` signs every build with it. You only need to run the setup once per Mac.

## Credits

This is based on [DeskBar](https://github.com/rajeshgoli/deskbar) by Rajesh Goli. The architecture, window tracking, window switcher, thumbnails, tray and launcher all come from the original. The Catalina port and the features listed above are by [Thermoptic](https://github.com/Thermoptic).

## License

MIT
