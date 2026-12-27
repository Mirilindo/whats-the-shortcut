# What's the Shortcut?

A **KDE Plasma 6** widget that shows a cheat sheet of your keyboard shortcuts: the desktop's
shortcuts and those of the application you are using, in one searchable list. Press its key,
look up the shortcut, close it.

![The widget opened from Konsole: Konsole's shortcuts first, then the Essentials](screenshots/main-view.png)

It answers the KDE wish [Bug 390067](https://bugs.kde.org/show_bug.cgi?id=390067) "Applet that
shows keyboard shortcuts". Plasma can already search for a global shortcut in KRunner, but it
has no overview, and nothing for the shortcuts of the active application.

## Features

- **One list for everything**: the desktop shortcuts (KWin, Plasma, Spectacle, media keys…)
  and the shortcuts of the active window's application. The section of the application you
  were using comes first, marked "Active Window". If its shortcuts are not known, or if it
  does not answer (a frozen application, given up after 5 seconds), the widget says so.
- **Applications that share nothing**: the widget has built-in lists of default shortcuts for 34
  of them: Firefox, Chromium/Chrome/Brave, LibreOffice (Writer, Calc, Impress), GIMP, Steam, VLC,
  mpv, OBS Studio, Thunderbird, Telegram, Discord, Signal, Spotify, VS Code, Obsidian, Inkscape,
  Blender, Audacity, qBittorrent, KeePassXC, ONLYOFFICE, GNOME Files, Thunar, Evince, GNOME Image
  Viewer, GNOME Text Editor, GNOME Terminal, GNOME Calculator, File Roller, GParted, KiCad, kitty,
  Meld and Spectacle. A list comes first when its application is the active window; from any other
  application, the search finds its shortcuts too. These rows are only a reminder: they cannot be
  run from the widget.
- **Essentials**: a short section with the shortcuts that matter most when you start with
  Plasma (launcher, KRunner, switching windows, overview, tiling, clipboard, screenshot, lock).
  The widget picks the actions; their keys are read from your settings, so they stay right if
  you changed them.
- **Window manager shortcuts sorted by theme**: switching windows, virtual desktops, windows,
  tiling, moving a window to another desktop or screen, overview and effects, zoom. KWin gives
  them as one flat list of about 170 actions.
- **Search** by action name, application or key (`meta`, `ctrl+f3`…).
- **Click a row, or press Enter, to run the action**, as if you had pressed its key. Window
  actions (maximize, close, tile…) act on the window you were in; if it was closed, minimized
  or is on another desktop, nothing is run rather than acting on another window.
- **Conflicts**: a key bound to more than one action gets a ⚠ with the details in its tooltip,
  also when an application's key is already taken by a desktop shortcut. The "N conflicts"
  button lists them all.
- **Right-click → Change Shortcut…**: opens the Shortcuts page of System Settings on the right
  component, or the application's own "Configure Keyboard Shortcuts" dialog. The widget does
  not edit shortcuts itself.
- **Keep Open** (pin button): the popup stays open when you click elsewhere, and follows the
  active application, until you close it (Escape, its key or its icon); it always opens
  unpinned. Window actions (maximize, close, tile…) then apply to your window, not to the
  popup, and the popup comes back afterwards (except after the window menu, moving or
  resizing with the mouse, the tile editor and the window shortcut dialog, which need the
  focus).
- **Some actions cannot be run from the list**: those whose effect is immediate and cannot be
  undone (Kill Window, shutting down or logging out *without confirmation*, the power button
  actions, clearing the clipboard or notification history), Disable Touchpad, and application
  actions that work on the current selection, which you cannot see from the list (Delete, Move
  to Trash). They are shown with a lock: their key still works, and right-click still lets you
  change it. So are application actions that are unavailable right now, and all of an
  application's actions when several of its windows are open and the widget cannot tell which
  one you were in.
- Usable with the keyboard alone (Tab, arrows, Page Up/Down, Enter, Menu key) and with a
  screen reader.
- English and French.

## Limits

- **Only KDE applications** (those using KXmlGui, like Dolphin or Konsole) publish their
  shortcuts. For the others (GTK, Electron…), the list shows the desktop shortcuts, plus a
  built-in list if there is one.
- The **built-in lists** come from each application's own files, source code or documentation, not
  from trying every key. They hold the most useful shortcuts, not all of them, and only the default
  ones: the widget cannot see the ones you changed. Another version of the application may differ.
  Spotify documents no Linux keys: its list is the Windows one.
- An application is missing? The settings page **Applications** and the message shown for an
  application without a list open a pre-filled request on GitHub (an account is needed).
- Only the **main shortcut** of each application action is shown, not its alternate one:
  applications do not publish it.
- Some applications publish only part of their shortcuts. Konsole, for example, shows 6 of
  them (full screen, menu, settings…), but not copy, paste or tabs, which belong to its
  embedded terminal component.
- Key names follow the system language: in German, Ctrl is shown and searched as "Strg".
- Requires **Plasma 6.4 or later**. Tested on Plasma 6.8 (Wayland) only.

## Install

From the [KDE Store](https://store.kde.org/p/2383676): right-click the desktop or a panel →
*Add or Manage Widgets…* → *Get New Widgets…* → *Download New Plasma Widgets*, and search for
"What's the Shortcut".

From the sources:

```bash
./install.sh
```

Then right-click the desktop or a panel → *Add or Manage Widgets…* → **What's the Shortcut?**

### Choose a key to open it

The widget has no key by default, so that it never takes one you already use. To set one:
right-click the widget → *Configure What's the Shortcut?* → *Keyboard Shortcuts*. **Meta+?**
works well, but check that no other action uses your key: open the widget once (from its icon)
and type the key in the search field, for example `meta+?`.

## Translations

The texts are in `translate/fr.po` (French). To add a language:

```bash
msginit --no-translator -l de -i translate/template.pot -o translate/de.po
```

Then translate `translate/de.po` and run `./translate/build.sh` and `./install.sh`. Corrections
and new languages are welcome as issues or pull requests.

## License

[GNU GPL v3](LICENSE) or later.

## Author

Mirilindo — <https://github.com/Mirilindo>

> Written with Claude (AI), which wrote most of the code; I tested every feature on my own
> desktop and decided what the widget does.
