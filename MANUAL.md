# DeskBar - Catalina Edition: User Manual

This manual covers everything in DeskBar - Catalina Edition, from the first launch to every setting. It matches **v0.7.0**, the current download.

[← Back to the README](README.md)

---

## Contents

1. [What DeskBar is](#1-what-deskbar-is)
2. [Installing and the first launch](#2-installing-and-the-first-launch)
3. [A tour of the taskbar](#3-a-tour-of-the-taskbar)
4. [Window buttons](#4-window-buttons)
5. [The Start button](#5-the-start-button)
6. [The launcher: pinned apps, Downloads and Quick Folders](#6-the-launcher-pinned-apps-downloads-and-quick-folders)
7. [Quick Folders in depth](#7-quick-folders-in-depth)
8. [The system tray](#8-the-system-tray)
9. [The clock](#9-the-clock)
10. [The desktop button](#10-the-desktop-button)
11. [The app tray, System resources, Screen capture, Quick commands and Now playing](#11-the-app-tray-system-resources-screen-capture-quick-commands-and-now-playing)
12. [Themes and layouts](#12-themes-and-layouts)
13. [Mouse shortcuts](#13-mouse-shortcuts)
14. [Keyboard shortcuts](#14-keyboard-shortcuts)
15. [Settings, tab by tab](#15-settings-tab-by-tab)
16. [Moving your setup to another Mac](#16-moving-your-setup-to-another-mac)
17. [Tips and recipes](#17-tips-and-recipes)
18. [Troubleshooting](#18-troubleshooting)
19. [Quick reference](#19-quick-reference)

---

## 1. What DeskBar is

DeskBar is a Windows-style taskbar for macOS 10.15 Catalina. It sits along the bottom of the screen and shows:

- **one button per open window**, rather than one icon per app as the Dock does;
- a **Start button**;
- your **pinned apps**, **Quick Folders** and the **Downloads stack**;
- a **system tray** with volume, network, Bluetooth and more;
- a **clock** and a **desktop button**.

You can keep using the Dock alongside it. You can also tell DeskBar to auto-hide or hide the Dock (see [General](#general)).

The Catalina Edition is a port of [DeskBar](https://github.com/rajeshgoli/deskbar) by Rajesh Goli. The original needs macOS 14; this edition runs on Catalina, including Macs patched with Catalina Patcher.

---

## 2. Installing and the first launch

### Installing

1. Download the latest zip from the [README](README.md#download) and unzip it.
2. Move **DeskBar.app** to your **Applications** folder.
3. **The first time, right-click DeskBar.app and choose Open**, then click **Open** in the dialog. A normal double-click is blocked the first time because the app is signed with a local certificate, not by Apple.

If macOS still refuses to open it, run this once in Terminal:

```bash
xattr -dr com.apple.quarantine /Applications/DeskBar.app
```

### Permissions

DeskBar needs one permission and can use one more:

| Permission | Needed for | Where |
|------------|-----------|-------|
| **Accessibility** (required) | Seeing, raising, minimizing and closing windows | System Preferences → Security & Privacy → Privacy → Accessibility |
| **Screen Recording** (optional) | Live previews and Peek when you hover a window button, and the Screen capture widget | System Preferences → Security & Privacy → Privacy → Screen Recording |

The first time it runs, DeskBar shows an amber banner in the taskbar. Click it to open the right page in System Preferences, then tick **DeskBar**. If DeskBar does not react right away, quit it and start it again.

### Starting it automatically

Turn on **Settings → General → Start at login**.

### Opening Settings

Click the **DeskBar hexagon** in the menu bar and choose **Settings…**. The same menu has **Quit** and, at the bottom, **About DeskBar…**, which shows the version, the build date and links to this edition and to the original DeskBar. You can also right-click the empty taskbar area, or set a mouse shortcut to **Open DeskBar Settings**.

---

## 3. A tour of the taskbar

This is the default **Full Width** layout, from left to right:

```
[Start] | [pinned apps] [Quick Folders] [Downloads] | [window buttons …]      [app tray] | [system tray] [clock] [desktop]
```

| Part | What it is |
|------|-----------|
| **Start button** | Opens the Applications menu by default. It can open other things instead (see [The Start button](#5-the-start-button)). |
| **Launcher** | Pinned apps, Quick Folders and the Downloads stack. |
| **Window buttons** | One button for each open window. |
| **App tray** | Small icons for running apps that have no open windows. |
| **System tray** | Volume, network, Bluetooth, battery, keyboard language and eject. |
| **Clock** | The time, and optionally the date. |
| **Slider widgets** | System resources, Screen capture, Quick commands, Now playing and Desktops. Each folds in to one small button. See [chapter 11](#11-the-app-tray-system-resources-screen-capture-quick-commands-and-now-playing). |
| **Desktop button** | A thin button at the far right. By default it minimizes all windows; its clicks are set in Shortcuts. |

The thin vertical lines are **separator lines**. You can turn them off in **Settings → Appearance → Show separator lines**, and nothing moves when you do.

---

## 4. Window buttons

Every open window gets its own button, with the app icon and the window title.

### Clicking

- **Click** a button to bring that window to the front.
- **Click the active window's button** to minimize it. Click it again to bring it back, just as on Windows. If you choose **Hide (instant)** in **Settings → Behavior → Click active window**, the click hides the app like Cmd-H instead, with no animation.
- **Middle-click** closes the window.
- **Right-click** opens the window menu, which has:
  - the app's windows;
  - **Show All Windows**, **Hide** and **Quit**;
  - **Pin to Launcher**;
  - **Blacklist**, which stops the app from ever appearing in the taskbar.

You can change all of these in [Mouse shortcuts](#13-mouse-shortcuts).

### Minimized windows

A minimized window keeps its button, which is dimmed. Click it to restore the window.

### Hover: previews, info cards and Peek

Rest the pointer on a window button and a small window appears above it. You set it up in **Settings → Appearance**, in the groups at the bottom ("Hover over window buttons", "Peek and media" and "Names on the taskbar"):

| Setting | What it does |
|---------|-------------|
| **Show a window when the pointer rests on a window button** | The main switch. Turn it off and nothing appears. |
| **Delay** | Instant, 0.25, 0.5, 0.75, 1, 1.5 or 2 seconds |
| **Show** | **Live preview**, a picture of the window. **Live preview with close and minimize buttons**, the same with **–** and **✕** in the corner, as on Windows. **Info card**: the app icon, the full title, the app's name, and its CPU and memory use, updated every second. **Full title only**. |
| **Animation** | **Fade in**, or **Appear at once** |
| **Preview size** | The size of the live preview |
| **Show all windows of the app side by side** | Shows every window of that app, not just the one you point at |
| **Peek** (experimental) | Rest on a preview, card or title for a moment: the screen dims and that window is shown at its real place and size, like Aero Peek on Windows. |
| **Media controls** | **⏮ ⏯ ⏭** under Music and Spotify |
| **Light up window buttons under the pointer** | The highlight on the button itself |
| **Show names on the launcher, tray icons, clock and Start button** | The small name labels. They follow the same delay. |

**Using it**

- **Click** a preview, card or title to switch to that window.
- **Move the pointer up** into the hover window: it stays open while the pointer is inside it, so you can reach the buttons.
- **Slide along the taskbar**: once a hover window is open, it follows to the next button at once, without the delay.
- Any click elsewhere or a key press closes it.

**Good to know**

- The live preview and Peek need the **Screen Recording** permission. The info card and the title don't.
- Minimized windows have no picture; their preview shows the app icon and "Minimized".
- The media buttons work like the keyboard's media keys, so they control the app that is playing.

### Reordering

Drag buttons left or right to change their order. You can turn this off with **Behavior → Drag reorder**.

### Grouping

**Behavior → Window grouping** decides whether windows from the same app share one button:

- **Never**: every window gets its own button.
- **Automatic**: windows are grouped only when the taskbar runs out of room.
- **Always**: one button per app.

### Button style

**Settings → Appearance → Window buttons** sets how the buttons look:

| Style | Look |
|-------|------|
| **Rounded** (default) | A tile with rounded corners and a thin outline |
| **Rounded Flat** | Rounded corners and no outline. Only the active window has a shade; the others sit straight on the taskbar and light up when you point at them. |
| **Straight Flat** | Like Rounded Flat, but with square corners, and the shade fills the taskbar from top to bottom, as on Windows 10. |

The colours come from the theme, so every style works with every theme.

### Titles and size

**Appearance** has these settings for the buttons:

- **Show titles**: turn it off for icon-only buttons.
- **Icon size**: 16–40 pt.
- **Title font size**.
- **Max task width**: the widest a button can get.
- **Dynamic Resize**: every button is the max width while there is room, and they all shrink equally as you open more windows, down to just the icon. The slider is locked while it is on; to change the width, turn it off, move the slider and turn it on again. For shrinking instead of grouping, set **Behavior → Window grouping** to **Never**.

### Attention and progress

Turn these on in **Behavior**:

- **Flash apps that want attention**: a button flashes when its app wants attention, for example when a download finishes.
- **Show app progress indicators**: shows the progress some apps report.

### Maximized windows

When you maximize a window, by double-clicking its title bar or Option-clicking the green button, it fills the screen **down to the top of the taskbar**, not behind it. This works wherever your Dock is.

---

## 5. The Start button

The Start button sits at the far left.

### What it opens

Choose this in **Settings → Widgets → Start button → Opens**:

- **Applications menu**: a menu of your apps, the default.
- **Launchpad**.
- **Applications folder**, in Finder.
- **Spotlight search**.
- **Mission Control**.
- **Show desktop**.
- **Home folder**.
- **System Preferences**.

**Control-click** the Start button for a quick menu where you can change this without opening Settings.

### Its icon

Choose this in **Settings → Widgets → Start button → Icon**:

- **Launchpad icon**
- **Four squares**
- **Dot grid**
- **Apple logo**, the default
- **Custom image…**, where you pick any picture

### Other clicks

By default, a **middle-click** opens **Mission Control** and a **right-click** opens **Launchpad**. You can change both in **Settings → Shortcuts → Start button**.

To hide the Start button, untick **Show Start button**.

---

## 6. The launcher: pinned apps, Downloads and Quick Folders

The launcher is the group of icons right after the Start button.

### Pinned apps

- **To pin an app:** right-click its window button or tray icon and choose **Pin to Launcher**.
- **To unpin, reorder or add apps:** use the table in **Settings → Launcher**.
- **Click** a pinned app to bring it to the front, or to start it if it isn't running.

### The Downloads stack

This is DeskBar's version of the Dock's Downloads stack. It lists your **20 newest downloads**, newest first:

- **Click** a file to open it.
- Hold **Option** and click to show the file in Finder instead.
- **Open in Finder** opens the whole Downloads folder.

There are two ways to get it:

- **As an icon:** turn on **Settings → Launcher → Show Downloads**. An icon appears after your pinned apps and Quick Folders.
- **From a mouse shortcut:** set any click in **Settings → Shortcuts** to **Show Downloads**. The stack then opens where the pointer is, even if the icon is hidden.

### Quick Folders

Quick Folders are folders pinned to the launcher. The quickest way to add one is to **drag a folder from Finder onto the launcher**. The whole next chapter covers them.

---

## 7. Quick Folders in depth

A Quick Folder works like a Dock stack for any folder you choose.

### Adding a Quick Folder

You can add one in two ways:

- **Drag and drop:** drag a folder from Finder onto an empty part of the launcher, or onto a pinned app. The launcher lights up while you drag. When you drop the folder, it becomes a blue Quick Folder that opens as a list. A folder that is already there is not added twice.
- **From Settings:** go to **Settings → Launcher → Quick Folders → Add Quick Folder…** and fill in the window described next.

Every Quick Folder is listed in the table in **Settings → Launcher**, after the pinned apps, marked **Quick Folder** with its path. Press **Edit…** or **Remove** at the right end of its row to change or delete it, or right-click its icon in the taskbar and choose **Edit in Settings…**. **Remove** deletes it from the launcher. The folder on disk is not touched.

### The Quick Folder window

| Setting | What it does |
|---------|-------------|
| **Type** | **Folder** shows the contents of a real folder. **Smart Folder** shows Spotlight search results (see [Smart Folders](#smart-folders)). |
| **Name** | The name shown in its menu and tooltip. It defaults to the folder's name. |
| **Folder / Search in** | The folder to show. For a smart folder, this is where it searches. Click **Choose…**. |
| **Find, Changed, Name contains** | The search rules. These appear only for smart folders. |
| **Icon** | **Folder's own icon**, a coloured folder (blue, green, red, orange, yellow, purple, pink or graphite), or **Custom image…**. A preview is shown next to the menu. |
| **Show as** | **List**: a menu, where subfolders open as submenus. **Stack**: a grid of large icons. **Folder**: opens the folder in Finder. |
| **Sort by** | **Name**, **Date Modified**, **Date Added**, **Date Created** or **Kind**. With **Folders first** ticked, folders are listed before files. |
| **Show a badge with the number of new items** | Off by default. See [The new-items badge](#the-new-items-badge). |

### Opening a Quick Folder

- **Click** it to open it the way you chose in **Show as**.
- **Middle-click** it to open the folder in Finder, whatever **Show as** says. For a smart folder, this opens its search location.
- **Right-click** it for a menu with:
  - **Show as** and **Sort by**, with **Folders First**;
  - **Show Badge for New Items**;
  - **Open in Finder**;
  - **Edit in Settings…**;
  - **Remove from Launcher**.

In **List** view, click a file to open it. In **Stack** view, the first 25 items in your sort order are shown; click one to open it.

### Drag and drop into a Quick Folder

Drop files **on a Quick Folder icon** to put them in that folder:

- On the **same disk**, the files are **moved**.
- On **another disk**, the files are **copied**.
- Hold **Option** while you drop to always **copy**.
- If a file with that name already exists, the new one gets a number, for example "Report 2.pdf".
- The icon lights up while you drag over it.

You can't drop files on a smart folder, because a smart folder is a search, not a real folder.

### The new-items badge

When **Show a badge with the number of new items** is ticked, a small red number on the icon shows how many items have arrived since you last opened the folder.

- It updates as soon as files arrive.
- It resets when you click the folder.
- You can turn it on or off from the right-click menu too.

The badge is useful for a Downloads, Screenshots or Inbox folder.

### Smart Folders

A smart folder is a **live Spotlight search** that updates by itself. Set **Type** to **Smart Folder**, then choose:

| Rule | Choices |
|------|---------|
| **Search in** | Any folder. It defaults to your home folder. |
| **Find** | Any file, Documents, PDF files, Images, Movies, Music, Archives (zip, dmg…), Applications |
| **Changed** | Today, The last 7 days, The last 30 days, The last year, Any time |
| **Name contains** | Optional text, for example `invoice` |

Smart folders get a magnifying glass on their icon. They show up to 200 results, sorted the way you chose.

**Examples**

| Smart folder | Settings |
|--------------|----------|
| Recent documents | Find: Documents, Changed: The last 7 days, Search in: Home |
| This week's screenshots | Find: Images, Changed: The last 7 days, Name contains: `Screen Shot` |
| All invoices | Find: PDF files, Changed: Any time, Name contains: `invoice` |
| New downloads | Find: Any file, Changed: Today, Search in: Downloads |

Smart folders rely on Spotlight. If a folder is excluded from Spotlight in **System Preferences → Spotlight → Privacy**, its files won't show up.

---

## 8. The system tray

The system tray sits left of the clock. You turn each icon on or off in **Settings → Widgets → System tray**. **Turn All Off** and **Turn All On** switch them all at once.

### Volume

The speaker icon shows the current level, or a crossed-out speaker when the sound is muted.

| Action | What happens |
|--------|-------------|
| **Click** | The **sound panel**, see below |
| **Right-click** | The classic menu: volume slider, **Mute** and output devices |
| **Scroll** | Volume up or down. A mouse wheel moves one step per notch. On a trackpad or Magic Mouse, you need a short swipe for each step. |
| **Middle-click** | Mute on or off |
| **⌥-click** | Only the output list: speakers, headphones, AirPlay… |

#### The sound panel

From the top:

- **Now playing:** one row each for Spotify, Music and whatever else macOS says is playing (such as YouTube in a browser), with previous, play/pause and next. The section is hidden when nothing is playing or paused.
- **Output:** the output devices. Click one to switch. **Sound Preferences…** is at the right of the heading.
- **Volume:** the speaker button mutes; drag, click or scroll to set the level.

Click outside the panel, press Esc or click the icon again to close it.

The first time Spotify or Music is running, macOS asks whether DeskBar may control it. If you said no, allow it under System Preferences → Security & Privacy → Privacy → Automation. A browser row only appears while the browser is what macOS counts as playing now, and not every web player supports previous and next. Spotify covers are fetched from Spotify's servers.

AirPlay speakers appear in the list only after macOS has used them once, through the AirPlay menu in macOS's own menu bar.

### Network

The network icon shows Wi-Fi signal bars or Ethernet, and it is dimmed when you are offline. Click it to see the network name, turn Wi-Fi on or off, or open Network Preferences.

### Bluetooth

The Bluetooth icon is dimmed when Bluetooth is off. Click it to turn Bluetooth on or off, or click a paired device to connect or disconnect it.

### Battery

The battery icon shows the level and whether the Mac is charging. It only appears on Macs with a battery.

### Keyboard language

The keyboard icon shows the current input source as text, such as SV or EN. Click it to switch to another one. It is off by default.

### Eject

The eject icon appears only while a USB drive, external disk or disk image is mounted. Click it to eject the disk; if more than one is mounted, you choose which.

---

## 9. The clock

The clock sits at the right end of the taskbar.

| Action | What happens |
|--------|-------------|
| **Hover** | The full date, for example *Saturday, 19 December 2026*, and the **week number** (ISO 8601) |
| **Click** | Opens Calendar |
| **⌥-click** | Copies today's date as `2026-12-19` to the clipboard. The clock blinks briefly to confirm. |

### Clock settings

These are in **Settings → Widgets → Clock**:

- **Time format**: 24-hour, the default, or 12-hour.
- **Font**: System, System with monospaced digits, Helvetica Neue, Avenir Next, Futura, Menlo, Georgia or Courier.
- **Font size**.
- **Show date under the time**.
- **Date format**:
  - `2026-12-18`
  - `18/12/2026`
  - `12/18/2026`
  - short month name
  - short weekday
  - long weekday
- **Show clock**: untick it to hide the clock.

---

## 10. The desktop button

The desktop button is a thin button at the far right, like the one on Windows.

By default a click **minimizes all windows**, and a second click brings them back. What the **left, middle and right click** do is set in **Settings → Shortcuts → Desktop button**, where each click has a list with every action (Minimize all windows, Hide all apps, Hide other apps, Show desktop, Mission Control, Hide / show desktop icons, Lock screen and more).

**Minimize** and **hide** work as toggles, so a second click brings everything back.

**Icon** sets how it looks: **Desktop** (a small monitor), **Windows going down**, **Corner strip** (a thin strip, as on Windows 10) or **Apple logo**.

In **Settings → Widgets → Desktop button** you only choose whether the button is shown and its icon, and a note there points to Shortcuts. By default a right-click opens a small menu with **Desktop Button Shortcuts…** and **Hide Desktop Button**. Untick **Show desktop button** to hide it.

---

## 11. The app tray, System resources, Screen capture, Quick commands and Now playing

### App tray

The app tray shows small icons for running apps that have **no open windows**, for example an app whose last window you closed but which keeps running. Only normal apps appear here, not system processes. It sits left of the system tray. It is **not** the system tray (volume, Wi-Fi, clock and so on), which is set in Widgets → System tray.

By default:

- **Click** an icon to bring the app to the front, or to reopen a window if it has none.
- **Right-click** an icon for **Quit**, **Hide**, **Hide from Tray** and **Pin to Launcher**.
- **Middle-click** does nothing.

You can change all three clicks to any other action in **Settings → Shortcuts → App tray icon**. Besides the usual list there are three actions made for this: **Hide app**, **Quit app** and **Hide this icon from the app tray**. For example, set **Middle** to **Quit app**.

**Settings → App Tray** has:

- **Show the app tray in the taskbar**: turn it off to remove all app icons from the taskbar. Minimized windows still show up.
- **A list of apps** (the normal apps running now, plus any you hid, marked *not running*). Untick an app to hide its icon from the tray, tick it to show it again; clicking the icon or the name works too. Use the search box to find an app, and **All / Shown / Hidden** to narrow the list. The count at the right shows how many apps there are and how many are hidden. The box **Hide the apps that are unticked in the list** is the main switch: turn it off and all icons come back, while your choices are remembered.
- **Show All Hidden Apps** ticks every app again.

An app with open windows has window buttons, so it only appears in the app tray when it has no windows.

### System resources

Turn on **Settings → Widgets → Show system resource widget** to add small bars for:

- **Memory pressure**
- **CPU usage**
- **GPU usage**
- **Network speed and Ethernet health**

Tick the ones you want. **Location** places the widget in the **DeskBar taskbar** or in the **Menu Bar**. **Show on** chooses the screen.

The widget can **fold in to one small button** (the arrow at its right end) and out again. When it is folded in, the button sits together with the other slider widgets below, and its label shows the current figures.

### Slider widgets: grouped, with a label above each button

System resources, Screen capture, Quick commands, Now playing and Desktops are **slider widgets**: each folds in to a button and expands to a row. Those that are switched on **sit together as one group**: one separator line before the group, none between the widgets, and one after. Turning a widget on or off never leaves a double line.

**Folded in at first start.** All four begin folded in the first time you run DeskBar. A widget that is unfolded gets its **own separator line on its left**, and the widget after it gets one too, so there is a line on both sides of an unfolded row.

**Fold in after use.** Each widget has a setting for this in **Settings → Widgets**: *Fold in after pressing a button* (Screen capture), *Fold in after running a command* (Quick commands) and *Fold in after opening Activity Monitor* (System resources). With it on, the row folds in again as soon as you press one of its buttons, for example after you press *Record*. It is off by default.

**Hover over any button** of these widgets and a small label appears **above** it that says what the button does, such as *Record* or *Capture an area*. It follows the same rule for every slider widget, including ones added later.

**Own colour:** to tell the widgets apart, give any of them a light colour of its own. In **Settings → Widgets**, find the widget's box, tick **Own colour** and pick a colour from the list (Blue, Teal, Green, Yellow, Orange, Red, Pink, Purple, Indigo, Brown or Gray). The change shows at once. Without it, the widget follows the accent colour.

### Screen capture

The Screen capture widget sits next to the system resources. Like them, it **folds in to a single camera button** and out again. Click the arrow at its right end to collapse it, and click the camera to expand it.

The buttons, from the left:

| Button | What it does |
|--------|--------------|
| **Selected area** | Drag a rectangle on the screen. Press Esc to cancel. |
| **Window** | Click a window to capture just that window, with or without its shadow. |
| **Whole screen** | Captures the screen the taskbar is on, optionally after a timer. |
| **Record screen** | Starts a screen recording. The button turns red and shows the elapsed time. Click it again to stop. |
| **Text** (OCR) | Drag over any text on the screen. It is read and copied as plain text, which is handy for text in pictures, videos and apps that don't let you select it. |
| **Colour** | A magnifier appears. Click any pixel to copy its colour as HEX (`#1A2B3C`) or RGB (`rgb(26, 43, 60)`). The last eight colours are in the right-click menu. |
| **Recent captures** | Opens a box above the button with your latest pictures. |

For **Selected area**, **Window** and **Whole screen**:

- **Click** saves the picture as a file (on the desktop, unless you chose another folder) and shows **Saved to desktop** above the button.
- **Middle-click** copies it to the clipboard only and shows **Copied to clipboard**.

The **After recording** setting applies to screen recordings.

**The recent captures box**

- **Click** a picture to copy it to the clipboard, ready to paste into a chat, an email or a document.
- **Option-click** copies the file's path instead.
- **Drag** a picture out of the box and drop it into any app, a browser upload field or a Finder window.
- **Right-click** a picture for *Copy Image*, *Copy File*, *Copy File Path*, *Open*, *Show in Finder* and *Move to Trash*.
- Recordings show a small play mark. The box also lists screenshots you took with the macOS shortcuts (Shift-Command-3 and -4), as long as they are saved in the capture folder.

**Right-click the widget** for the same actions as a menu, plus *Show Capture Folder*, *Open macOS Screenshot Toolbar* and *Screen Capture Settings…*.

**Settings → Widgets** has four Screen capture boxes:

- **Widget**: show the widget, and which of the seven buttons it has.
- **Capturing**: what happens after a recording (save a file and copy, copy only, or save only), the folder, the picture format (PNG or JPEG), a timer of 3, 5 or 10 seconds, the mouse pointer, the window shadow, the shutter sound, a small note after each capture, opening the picture afterwards, and sound from the microphone in recordings.
- **Recent captures**: how many pictures the box shows (6, 9, 12 or 20), whether recordings are included, and whether the box closes after a copy.
- **Text and colours**: the colour format, plus notes about text recognition.

Good to know:

- Captures use the macOS tool `screencapture`, so they need the **Screen Recording** permission, the same one the hover previews use.
- Pictures taken with a middle-click leave no file in your folder. DeskBar keeps the latest 60 in a private history folder so they still show in the box.
- Text recognition on macOS Catalina knows English, French, German, Italian, Spanish and Portuguese. Swedish letters (å, ä, ö) may come out wrong.
- The microphone option makes macOS ask for microphone access the first time.

### Quick commands

Quick commands are buttons **you make yourself**. They sit next to the screen capture buttons and fold in to one lightning-bolt button, just like the other widgets. Click the bolt to expand the row, and the arrow at its right end to fold it in again.

**Making a command.** Click the **+** at the end of the row, or use **Settings → Widgets → Quick commands → New command…**. You choose:

1. **A name**, shown as a tooltip (or next to the icon, if you turn on *Show the name next to each icon*).
2. **An icon** from a set of 44 small line drawings in the same style as the tray icons: lightning bolt, terminal, globe, folder, document, star, heart, trash, refresh, power, lock, moon, sun, cloud, music, settings, bell, bookmark, home, mail, search, code, rocket, flag, key, Wi-Fi, download, upload, clipboard, play, bug, coffee, idea, send, eye, tag, smile, hexagon, plus, chat, calendar, shield, drive and pin. They take the colour of the taskbar.
3. **What it does:**

| Kind | What happens when you click |
|------|------------------------------|
| **Open an app, file or folder** | Opens it. Use a path such as `/Applications/Calculator.app` or `~/Downloads`, or a bundle ID such as `com.apple.Terminal`. *Choose…* picks one for you. |
| **Open a web address** | Opens it in your browser. `https://` is added if you leave it out. |
| **Run a shell command** | Runs it in zsh, like a Terminal window with your usual PATH. The result shows as a small note, or in a window if you tick *Show the result in a window afterwards*. |
| **Run an AppleScript** | Runs the script. The first time, macOS may ask whether DeskBar may control the app. |
| **Paste a piece of text** | Pastes the text into the app you are in. `{date}`, `{time}` and `{datetime}` are replaced by now. Your clipboard is put back afterwards. |

4. **Ask before running.** Shell commands and AppleScripts ask first by default, and show you what is about to run. You can turn that off for each command.

**Examples to start from.** *Add an example…* in Settings adds a ready-made command that you can change: Restart Finder, Restart Dock, Restart DeskBar, Empty Trash, Toggle Dark Mode, Eject All Disks, Screen Saver, Stay Awake 1 h, Copy Public IP, Show Hidden Files, Paste Today's Date and Downloads.

**Right-click a command button** to run it, edit it, move it left or right, or remove it. Right-click anywhere else on the widget for *New Command…*, collapse, settings and hide. The bar shows the first 12 commands; any others are under *More Commands* in the right-click menu. In Settings the list has ↑ ↓ to reorder, **Run** to try a command, **Edit…** and **Remove**.

Good to know:

- A command that starts something in the background with `&` should end with `>/dev/null 2>&1 &`, or DeskBar will wait for it. The *Stay Awake* example shows how.
- *Paste a piece of text* uses the Accessibility permission DeskBar already has.
- Commands run with your own account's rights, exactly like a Terminal window. They are saved with the rest of your settings, so **Export Settings** carries them to another Mac. Only import settings files you made yourself.

### Now playing

A small music player remote. Folded in it is one **music-note button** that lights up while something is playing; hover it to see the track. Click it to unfold:

| Part | What it does |
|------|--------------|
| **Previous** | Back to the previous song. |
| **Play / Pause** | The icon shows what a click will do. |
| **Next** | Skip to the next song. |
| **Artist – Title** | What is playing now. It says *Nothing playing* when nothing is. |

It follows whatever macOS counts as the current player, so it works with **Music**, **Spotify** and a song or video in a **browser**, such as YouTube. Right-click the widget for the same actions, *Copy Artist and Title*, and settings.

In **Settings → Widgets → Now playing** you can fold it in after every press, hide the previous and next buttons or the text, choose how wide the text is, and hide the whole widget when nothing is playing.

Good to know: the artist and title come from a macOS service that is not officially documented, so a future macOS version could stop providing them. If that ever happens the three buttons still work, because they fall back to the keyboard's media keys, and only the text is lost. The media key fallback uses the Accessibility permission DeskBar already has.

### Desktops

Folded in it is one button with four small squares. Unfolded it has **one button for each desktop** (Space), in the same order as in Mission Control. The number is how many windows are on that desktop, and the desktop you are on is highlighted.

- **Hover** a button to see which windows are there. Window titles need the Screen Recording permission; without it you see the app names.
- **Click** a button to go to that desktop. DeskBar presses Ctrl + left or right arrow for you, so keep those shortcuts turned on in **System Preferences → Keyboard → Shortcuts → Mission Control**.
- A desktop you add or remove in Mission Control appears or disappears within about a second.
- Minimized windows and hidden apps are not counted. Full screen apps have their own space and get no button.
- With several displays, each taskbar shows the desktops of its own display.

macOS has no official way to read desktops, so the widget uses hidden macOS functions that a future version could change. Turn it off in **Settings → Widgets → Desktops**.

### Activity mode

With **Behavior → Activity mode** turned on, **holding Control** shows each window's CPU and memory use on its button.

---

## 12. Themes and layouts

Choose these in **Settings → Appearance**. Any theme works with any layout, except that Porcelain Full A and Full B always run edge to edge, and Porcelain Free floats (it also works with Compact).

### Themes

| Theme | Inspired by | Look |
|-------|-------------|------|
| **Light Glass** | The Catalina Dock | Light, translucent and Dock-like. It follows Light/Dark mode. |
| **macOS Grey** (default) | Catalina title bars | A grey title-bar gradient with light toolbar-style buttons |
| **Dark Glass** | The Windows 10/11 dark taskbar | Always dark: smoky glass, light text and icons, and a soft pill behind the active window |
| **Brushed Metal** | Mac OS X Tiger | Brushed aluminium with an Aqua-blue active window |
| **Yellow Tab** | BeOS / Haiku | Light grey square tabs, with a yellow tab for the active window |
| **Aero Glass** | Windows 7 | Blue-tinted glass with a glossy top half and white text |
| **Bondi Blue** | iMac G3 (1998) | Translucent teal plastic with fine ribs, light text and icons, and a deep-blue candy gel for the active window |
| **Bondi Crystal** | iMac G3 without colour | Frosted, clear ribbed plastic with an ice-gel active window |
| **Porcelain Full A** | Matte porcelain | Edge to edge, off-white with a teal accent; widgets and trays sit in recessed trays, the clock on a light chip |
| **Porcelain Full B** | Raised keys | Edge to edge, buttons raised like small keys |
| **Porcelain Free** | Floating porcelain | Like Full A, as a bar floating a little above the bottom edge, with corners rounded like a macOS window |

**The macOS accent colour.** Under **Theme** there is a box, **Use the macOS accent colour**. It follows the colour you chose in *System Preferences → General → Accent colour* (blue, purple, pink, red, orange, yellow, green or graphite) and changes when you change it there. It is set for each theme on its own, and it is greyed out for themes that have their own fixed colours.

| Theme | What the accent colour does |
|-------|-----------------------------|
| **Yellow Tab** | The active window's tab gets the accent colour instead of yellow. Yellow accent gives the original look. |
| **Brushed Metal** | The Aqua-blue active window takes the accent colour. |
| **Bondi Blue** | The whole plastic takes the colour, like the iMac G3 flavours: blue is blueberry, red strawberry, green lime, purple grape, orange tangerine and graphite is a grey iMac. |
| **Aero Glass** | The glass takes the tint: the bar's blue gloss and the glowing active tile follow the accent colour (graphite gives grey glass). |

The text on a light accent colour (such as yellow) turns dark so it stays readable.

### Layouts

| Layout | What it does |
|--------|-------------|
| **Full Width** | Edge to edge, with buttons from the left, like Windows 10 |
| **Full Width Rounded** | Almost full width with rounded top corners, like the Dock |
| **Centered Tasks** | Edge to edge. Only the window buttons are centered, like Windows 11. |
| **Compact** | A narrow bar, just as wide as its content, centered like the Dock |

### Size presets: Small, Medium and Large

**Settings → Appearance → Size** resizes everything in one click:

| Preset | Icons | Taskbar height | Title and clock text | Widest button | Best for |
|--------|-------|----------------|----------------------|---------------|----------|
| **Small** | 16 pt | 32 pt | 11 pt | 170 pt | Small screens, such as a 13" MacBook. It gives the most room for windows. |
| **Medium** | 24 pt | 40 pt | 12 pt | 200 pt | The standard size, the same as the first-launch defaults |
| **Large** | 32 pt | 46 pt | 13 pt | 220 pt | Large screens, TVs, or when you sit far away |

A preset sets the sliders under it, and the hover preview size follows too. You can fine-tune the sliders afterwards. The preset then shows as unselected, because your sizes no longer match any of them.

Window buttons grow with the icon: a 32 pt icon gets a 40 pt tall button. The taskbar never gets lower than its buttons.

### Size and details

- **Taskbar height**, **Title font size**, **Icon size** and **Max task width** are sliders (the preview size is in the Hover group further down). **Reset Sliders to Defaults** puts them back.
- **Show separator lines** turns the thin lines around the pinned apps and the tray on or off.

---

## 13. Mouse shortcuts

**Settings → Shortcuts** lets you choose what each mouse button does in five places. Next to each title there is a small grey note that says which button it is and where it sits on the taskbar, for example *the button at the far left* for the Start button:

| Place | Clicks you can set |
|-------|-------------------|
| **Window buttons** | Left, middle, right |
| **Empty taskbar area** | Left, middle, right, double-click |
| **Start button** | Left, middle, right |
| **App tray icon** | Left, middle, right |
| **Desktop button** | Left, middle, right |

### Actions for window buttons only

- Activate / minimize window
- Activate / hide window (instant)
- Maximize / restore
- Close window
- Minimize window
- Hide app
- Quit app
- New window (Cmd-N)
- Show all windows of the app (App Exposé)
- Window menu

### Actions for all places

- Start button action
- Applications menu
- Launchpad
- Spotlight search
- Show Downloads
- Mission Control
- Minimize all windows
- Hide all apps
- Hide other apps
- Show desktop
- **Hide / show desktop icons**: a toggle. The first click hides all icons on the desktop, the next brings them back. Finder restarts for a moment each time, and the files stay in the Desktop folder. The state is kept by macOS, so it stays until you toggle it again, also after DeskBar or the Mac restarts. For example: set **Start button → Middle click** to this.
- **Lock screen**
- **Log out**, **Sleep**, **Restart** and **Shut down**. Log out, Restart and Shut down ask for confirmation first, because unsaved work can be lost. Sleep happens at once.
- **System Preferences**
- **Terminal**
- Open DeskBar Settings
- Nothing, or Default, which is DeskBar's built-in behaviour

### The defaults

| Where | Click | Action |
|-------|-------|--------|
| Window button | Left | Activate / minimize |
| Window button | Middle | Close window |
| Window button | Right | Window menu |
| Empty area | Middle | Hide all apps |
| Empty area | Double-click | Hide other apps |
| Empty area | Right | Taskbar menu |
| Start button | Middle | Mission Control |
| Start button | Right | Launchpad |
| App tray icon | Left | Open the app |
| App tray icon | Right | Menu: Quit, Hide, Hide from Tray, Pin |
| Desktop button | Left | Minimize all windows |
| Desktop button | Right | Small menu (shortcuts, hide button) |

**Behavior → Click active window** (Minimize or Hide) changes the left click on window buttons.

### The taskbar menu

The taskbar menu is the menu you get when you **right-click a free spot on the taskbar** (not on a button). You build it yourself at the bottom of **Settings → Shortcuts**, in the box **Taskbar menu**.

- **Settings…** is always in the menu. It cannot be removed or renamed, but you can move it.
- **Add an entry:** type a **name**, choose an **action** from the list (the same list as in the shortcuts above) and press **Add to menu**. For example, the name *Log off* with the action *Log out*. If you leave the name empty, the action's own name is used.
- **Change the order:** drag a row up or down.
- **Rename:** double-click a name.
- **Remove:** press **Remove** on the row. **Reset menu** goes back to just Settings….

The menu is shown when **Empty area → Right** is set to **Default**. If you choose another action for that click, it runs instead.

---

## 14. Keyboard shortcuts

| Keys | What happens |
|------|-------------|
| **Option-Tab** | The window switcher. Keep holding Option and press Tab to move on, and add Shift to go back. Turn it on in **Behavior → Enable Alt-Tab / Option-Tab window switcher**. It is drawn in the colours of the taskbar theme, with all windows in a grid. |
| **Apps launcher shortcut** | Opens Launchpad. Choose Control-Option-Return, Option-Space, Control-Option-Space or Tap Command in **Behavior**. |
| **Control** (held) | Activity mode: CPU and memory per window, if turned on |
| **Option** + click | On the clock it copies the date. On the volume icon it shows the outputs. In the Downloads stack it shows the file in Finder. On a Quick Folder drop it always copies. |

---

## 15. Settings, tab by tab

### General

| Setting | What it does |
|---------|-------------|
| **Start at login** | Starts DeskBar when you log in |
| **Dock mode** | **Independent** leaves the Dock alone. **Auto-Hide Dock** makes the Dock hide until you point at it. **Hide Dock** keeps it out of the way. |
| **Menu bar mode** | **Independent** leaves the menu bar alone. **Auto-Hide Menu Bar** makes the macOS menu bar at the top of the screen slide away, and come back when you move the mouse to the top edge. It is the same as the macOS setting of that name. The first time, macOS asks whether DeskBar may control *System Events* (and, on Catalina, *System Preferences*): click **OK**. On Catalina DeskBar briefly opens System Preferences and clicks the box for you, because that is the only way macOS applies the change right away; this works in English and Swedish. DeskBar puts the setting back as it was when it quits. |
| **Desktop icons** | A button that hides or shows all icons on the macOS desktop. It always shows what the next click does (**Hide desktop icons** or **Show desktop icons**). The files stay in the Desktop folder. Finder restarts for a moment each time. The same toggle is available as a mouse shortcut: see **Hide / show desktop icons** under Shortcuts. |
| **Export Settings… / Import Settings…** | Moves your whole setup to a file and back (see [Moving your setup](#16-moving-your-setup-to-another-mac)) |

### Appearance

| Setting | What it does |
|---------|-------------|
| **Theme** | One of the 11 themes |
| **Use the macOS accent colour** | Paints the theme with the colour from System Preferences → General. Only for Yellow Tab, Brushed Metal, Bondi Blue and Aero Glass; greyed out for the other themes. It is set for each theme on its own. See [Themes](#themes). |
| **Window buttons** | Rounded, Rounded Flat or Straight Flat |
| **DeskBar layout** | Full Width, Full Width Rounded, Centered Tasks or Compact |
| **Taskbar height** | The height of the bar |
| **Title font size** | The size of the window titles |
| **Size** | Small, Medium or Large: sets all the sizes below at once |
| **Icon size** | 16–40 pt |
| **Max task width** | The widest a window button can get |
| **Dynamic Resize** | All window buttons stay equally wide and shrink together as you open more windows |
| **Show titles** | Off gives icon-only buttons |
| **Show separator lines** | The thin divider lines |

### Behavior

| Setting | What it does |
|---------|-------------|
| **Window grouping** | Never, Automatic or Always |
| **Drag reorder** | Lets you drag window buttons into a new order |
| **Click active window** | **Minimize** or **Hide (instant)** |
| **Flash apps that want attention** | A button flashes when its app needs you |
| **Show app progress indicators** | Shows the progress some apps report |
| **Activity mode** | Hold Control for CPU and memory per window |
| **Show over full-screen apps** | Keeps the taskbar visible over full-screen apps |
| **Show on all monitors** | Shows a taskbar on every screen |
| **Enable Alt-Tab / Option-Tab window switcher** | The keyboard window switcher |
| **Enable Apps launcher shortcut** | A key combination that opens Launchpad |

### Hover (bottom of Appearance)

Everything that happens when the pointer rests on a window button: on or off, delay, what to show (live preview, preview with buttons, info card, title), animation, preview size, all windows of the app, Peek, media controls, the button highlight and names on the other taskbar items. See [Hover](#hover-previews-info-cards-and-peek).

### Widgets

Each widget has its own box:

- **Start button**: show, icon and what it opens
- **Clock**: show, time format, font, size, date and date format
- **Desktop button**: show and icon (the clicks are in Shortcuts)
- **System tray**: Volume, Network, Bluetooth, Battery, Keyboard language and Eject, plus **Turn All Off**
- **System resources**: show, metrics, location and screen
- **Screen capture** (one box, four parts divided by thin lines): widget and buttons, capturing, recent captures, text and colours
- **Quick commands** (one box, two parts): the widget, and the list of your commands
- **Now playing** (one box): the widget, its buttons and text
- **Desktops**: show the widget and fold in after switching desktop

### Shortcuts

Left, middle and right click (plus double-click on the empty area) for window buttons, the empty taskbar area, the Start button, the app tray icons and the desktop button. See [Mouse shortcuts](#13-mouse-shortcuts).

### Launcher

| Setting | What it does |
|---------|-------------|
| **Show Downloads** | The Downloads stack icon |
| **Quick Folders** | **Add Quick Folder…**. The folders you make are listed in the table below, with **Edit…** and **Remove** on each row |
| **Launcher icons** (table) | The pinned apps, then the Quick Folders, as in the launcher. Remove an app with **Remove App** and drag apps to reorder them |

### Tray

The tab is called **App Tray**. **Show the app tray in the taskbar** turns the whole app tray on or off. Below it is a list of apps with a tick box each (ticked = shown, unticked = hidden) and a search box, and **Hide the apps that are unticked in the list** as the main switch. **Show All Hidden Apps** brings them all back. The clicks on the icons are set in Shortcuts → App tray icon. See [App tray](#app-tray).

### Blacklist

Apps on this list never appear in the taskbar.

---

## 16. Moving your setup to another Mac

1. On the first Mac, open **Settings → General → Export Settings…**. A file such as `DeskBar Settings 2026-12-19.deskbarsettings` is saved to your desktop.
2. Copy the file to the other Mac, for example with a USB stick, AirDrop or e-mail.
3. On the other Mac, open **Settings → General → Import Settings…**, choose the file and click **Import and Restart**.

**What moves:**

- theme and layout
- all sizes
- shortcuts
- pinned apps
- Quick Folders
- tray and widget settings
- clock settings
- blacklist and hidden tray apps

**What stays on each Mac:**

- **Start at login**, which must be turned on on each Mac
- which screen a widget is pinned to

Custom images and Quick Folder locations are saved as paths. If they are somewhere else on the new Mac, edit them in Settings.

You can also use an exported file as a **backup**. Import it to undo experiments with the settings.

---

## 17. Tips and recipes

**Make it feel like Windows 10**
- Layout **Full Width**, theme **Dark Glass**, window buttons **Straight Flat**.
- **Dock mode: Hide Dock**.
- Start button icon **Four squares**, opening the **Applications menu**.
- Desktop button icon **Corner strip**, click **Minimize all windows** (the default).

**Make it feel like Windows 11**
- Layout **Centered Tasks**, theme **Light Glass** or **Dark Glass**.
- **Show titles** off, for icon-only buttons.

**A Dock replacement for a Mac used as a TV**
- Layout **Compact**, **Size: Large**, and **Dock mode: Hide Dock**.
- Pin only the browser and your streaming apps.

**The most room on a small MacBook screen**
- **Size: Small**, layout **Full Width**, and **Dock mode: Hide Dock**.

**A tidy Downloads folder**
- Add **Downloads** as a Quick Folder with **Show as: Stack**, **Sort by: Date Added** and the **badge** on.
- The badge shows new files, and you can drop files on it to move them back.

**Quick lock**
- In **Shortcuts**, set **Empty area → Double-click** to **Lock screen**.

**One click to the Terminal**
- In **Shortcuts**, set **Start button → Middle** to **Terminal**.

**Hide the desktop icons with one click**
- In **Shortcuts**, set **Start button → Middle** to **Hide / show desktop icons**, or use the **Desktop icons** button in **General**.

**Match the look to your Mac**
- Choose a theme that supports it (for example **Yellow Tab**) and tick **Use the macOS accent colour**. When you change the accent colour in System Preferences, the taskbar follows.

**A taskbar that stays out of the way**
- Set **Dock mode: Hide Dock** and **Menu bar mode: Auto-Hide Menu Bar** in **General**. Fold in the slider widgets, and use **Size: Small**.

**Check the week number**
- Hover over the clock.

---

## 18. Troubleshooting

| Problem | Fix |
|---------|-----|
| **No window buttons appear** | Give DeskBar the Accessibility permission. If it's already ticked, untick it and tick it again, then restart DeskBar. |
| **No thumbnails** | Give DeskBar the Screen Recording permission, then restart DeskBar. |
| **"DeskBar can't be opened"** | Right-click the app and choose **Open**, or run the `xattr` command from [Installing](#installing). |
| **Permissions are asked for after every rebuild** | Run `bash scripts/setup-signing.sh` once (see the README's [Code signing](README.md#code-signing)). |
| **Building fails with `errSecInternalComponent`** | The keychain is locked. Run `security unlock-keychain ~/Library/Keychains/login.keychain-db` and build again. |
| **`Could not resolve host: github.com`** | The Mac is offline or has a DNS problem. Check the network and try again. |
| **A smart folder is empty** | Check that Spotlight indexes the folder and that the rules aren't too strict. Try **Changed: Any time**. |
| **An AirPlay speaker isn't in the output list** | Choose it once from macOS's own AirPlay menu. After that it is listed. |
| **The taskbar covers part of a window** | Maximize the window again. Maximized windows stop above the taskbar. |
| **The menu bar does not hide on Catalina** | Allow DeskBar to control *System Events* and *System Preferences* when macOS asks (System Preferences → Security & Privacy → Privacy → Automation). If it still does not hide, untick and tick **Automatically hide and show the menu bar** once in System Preferences → General. |
| **The desktop icons come back or do not go** | The **Desktop icons** button and the shortcut restart Finder. Wait a second and look again. The button in General shows the real state. |
| **Now playing shows nothing** | It reads what macOS knows is playing. Start a song in Music or Spotify, or a video in the browser (a normal window, not a private one). The widget can be set to hide itself when nothing plays. |
| **Everything looks wrong after experimenting** | Import a saved settings file, or start over with the commands below. |

To reset the permissions:

```bash
tccutil reset Accessibility com.deskbar.app
tccutil reset ScreenCapture com.deskbar.app
```

To reset all settings to the first-launch defaults (quit DeskBar first):

```bash
defaults delete com.deskbar.app
```

---

## 19. Quick reference

| Where | Click | Middle-click | Right-click | ⌥-click | Other |
|-------|-------|--------------|-------------|---------|-------|
| **Window button** | Activate / minimize | Close | Window menu | — | Hover for a thumbnail, drag to reorder |
| **Start button** | Applications menu | Mission Control | Launchpad | — | Control-click for the quick menu |
| **Pinned app** | Activate / launch | — | App menu | — | — |
| **Quick Folder** | Open (list, stack or folder) | Open in Finder | Folder menu | Always copy, when dropping | Drop files to move them in |
| **Downloads** | The stack | — | — | Show in Finder, in the stack | — |
| **Volume** | Sound panel | Mute | Slider and outputs menu | Outputs only | Scroll to change the volume |
| **Other tray icons** | Their menu | — | Same as click | — | — |
| **Clock** | Calendar | — | — | Copy the date | Hover for the date and week |
| **Desktop button** | Minimize all windows | — | Small menu | — | All three clicks can be changed in Shortcuts |
| **Empty area** | — | Hide all apps | Taskbar menu | — | Double-click hides other apps |
| **Launcher (empty part)** | — | — | — | — | Drop a folder to add a Quick Folder |

[← Back to the README](README.md)
