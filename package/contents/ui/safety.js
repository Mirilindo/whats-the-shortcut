// SPDX-FileCopyrightText: 2026 Mirilindo
// SPDX-License-Identifier: GPL-3.0-or-later

// Which desktop actions get special care when run from the list.
//
// BLOCKED: clicking the row does nothing (the key still works, the row still shows it, and
// right-click "Change Shortcut…" still works). Chosen because the effect is immediate and
// cannot be undone (lost work, killed window, erased history), while running it from a
// cheat sheet has no use: one comes here to learn the key.
// Keys are "<component unique name>|<action unique name>", as KGlobalAccel gives them
// (checked on Plasma 6.8.3, 2026-12-06).
//
// Plain JS (no .pragma library) so that node can load it: tests/test_safety.js.

var BLOCKED = [
    "kwin|Kill Window",                            // next click force-kills a window
    "ksmserver|Halt Without Confirmation",         // shuts down at once
    "ksmserver|Reboot Without Confirmation",
    "ksmserver|Log Out Without Confirmation",
    "org_kde_powerdevil|PowerDown",                // the power button's action: depends on
    "org_kde_powerdevil|PowerOff",                 //   settings, may shut down
    "plasmashell|clear-history",                   // Clear Clipboard History
    "plasmashell|clear history",                   // Clear Notification History
    // Not irreversible, but on a laptop without a mouse the pointer is gone, and the
    // matching "Enable" key may not exist on the keyboard (review 4, 2026-12-06).
    "org.kde.touchpadshortcuts.desktop|DisableTouchpad",
];

// Application actions (KXmlGui, by the action's object name: the same in every language,
// KStandardAction names checked in libKF6ConfigWidgets). Clicking runs them on whatever
// is selected in the app, which the user does not see from here, so: key only.
var APP_BLOCKED = [
    "deletefile",          // delete for good (Dolphin: Shift+Del)
    "movetotrash",         // move the selection to the trash (Dolphin: Del, no confirmation)
    "delete_entry",        // KWalletManager: delete a stored password
];

// KWin themes (kwingroups.js) whose actions act on THE ACTIVE WINDOW. When the popup is
// pinned, it is the active window: such actions must hide it first, or they hit the popup
// (seen 2026-12-06: Maximize/Minimize did nothing, Close Window closed the popup).
var WINDOW_GROUPS = ["windows", "tiling", "sendWindow"];

// Window actions that start something interactive (a menu, moving or resizing with the
// mouse, the tile editor, a dialog). The popup must NOT come back after them: taking the
// focus back would close the menu or cancel the move.
var INTERACTIVE = [
    "Window Operations Menu",
    "Window Move",
    "Window Resize",
    "Edit Tiles",
    "Setup Window Shortcut",
];

// Actions of those themes that act on the screen, not on a window. When no window is
// remembered, main.qml drops a window action (it would hit whatever window KWin activates);
// these still run. Checked on KWin's 168 actions (2026-12-17): the only one.
var NO_WINDOW_NEEDED = [
    "Edit Tiles",
];

function isBlocked(component, action) {
    return BLOCKED.indexOf(component + "|" + action) !== -1;
}

function isAppBlocked(objectName) {
    return APP_BLOCKED.indexOf(objectName) !== -1;
}

// "none": runs with the popup as it is; "reopen": hide the popup, run, show it again;
// "hide": hide the popup, run, leave it hidden. Only matters when the popup is pinned.
function pinnedBehaviour(component, action, group) {
    if (component !== "kwin" || WINDOW_GROUPS.indexOf(group) === -1) return "none";
    return INTERACTIVE.indexOf(action) !== -1 ? "hide" : "reopen";
}

// True for an action that acts on the user's window (see NO_WINDOW_NEEDED).
function needsWindow(component, action, group) {
    return pinnedBehaviour(component, action, group) !== "none"
        && NO_WINDOW_NEEDED.indexOf(action) === -1;
}

if (typeof module !== "undefined")
    module.exports = { BLOCKED: BLOCKED, APP_BLOCKED: APP_BLOCKED, WINDOW_GROUPS: WINDOW_GROUPS,
                       INTERACTIVE: INTERACTIVE, NO_WINDOW_NEEDED: NO_WINDOW_NEEDED,
                       isBlocked: isBlocked, isAppBlocked: isAppBlocked,
                       pinnedBehaviour: pinnedBehaviour, needsWindow: needsWindow };
