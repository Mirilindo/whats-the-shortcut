// SPDX-FileCopyrightText: 2026 Mirilindo
// SPDX-License-Identifier: GPL-3.0-or-later

// Offline test of package/contents/ui/safety.js (no D-Bus): node tests/test_safety.js
const s = require("../package/contents/ui/safety.js");
const g = require("../package/contents/ui/kwingroups.js");

let failed = 0;
const check = (label, got, want) => {
    if (got !== want) { failed++; console.log(`FAILED  ${label}: ${got} (expected ${want})`); }
};

// Blocked rows.
for (const [c, a] of [["kwin", "Kill Window"], ["ksmserver", "Halt Without Confirmation"],
                      ["ksmserver", "Reboot Without Confirmation"], ["ksmserver", "Log Out Without Confirmation"],
                      ["org_kde_powerdevil", "PowerDown"], ["org_kde_powerdevil", "PowerOff"],
                      ["plasmashell", "clear-history"], ["plasmashell", "clear history"],
                      ["org.kde.touchpadshortcuts.desktop", "DisableTouchpad"]])
    check(`blocked ${c}|${a}`, s.isBlocked(c, a), true);
// Not blocked: ordinary, reversible, or asking for confirmation.
for (const [c, a] of [["kwin", "Window Close"], ["ksmserver", "Shut Down"], ["ksmserver", "Reboot"],
                      ["ksmserver", "LogOut"], ["ksmserver", "Lock Session"], ["org_kde_powerdevil", "Sleep"],
                      ["org_kde_powerdevil", "Hibernate"], ["kmix", "increase_volume"],
                      ["plasmashell", "Kill Window"],           // right action, wrong component
                      ["org.kde.touchpadshortcuts.desktop", "EnableTouchpad"],
                      ["org.kde.touchpadshortcuts.desktop", "ToggleTouchpad"]])
    check(`free ${c}|${a}`, s.isBlocked(c, a), false);

// Each BLOCKED entry has the form "component|action" (a typo would block nothing, silently).
for (const k of s.BLOCKED)
    check(`form component|action: ${k}`, /^[^|\s][^|]*\|[^|]*[^|\s]$/.test(k), true);

// Application actions, by object name.
for (const n of ["deletefile", "movetotrash", "delete_entry"])
    check(`app blocked ${n}`, s.isAppBlocked(n), true);
for (const n of ["file_quit", "file_close", "edit_copy", "edit_paste", "options_configure_keybinding", ""])
    check(`app free ${n}`, s.isAppBlocked(n), false);

// Pinned popup: behaviour per action (group from kwingroups.js, as in GlobalShortcuts.qml).
const pb = (c, a) => s.pinnedBehaviour(c, a, c === "kwin" ? g.groupOf(a) : "");
check("Maximize", pb("kwin", "Window Maximize"), "reopen");
check("Close", pb("kwin", "Window Close"), "reopen");
check("Quick Tile Left", pb("kwin", "Window Quick Tile Left"), "reopen");
check("Window to Desktop 2", pb("kwin", "Window to Desktop 2"), "reopen");
check("Window Menu", pb("kwin", "Window Operations Menu"), "hide");
check("Move", pb("kwin", "Window Move"), "hide");
check("Resize", pb("kwin", "Window Resize"), "hide");
check("Edit Tiles", pb("kwin", "Edit Tiles"), "hide");
check("Overview", pb("kwin", "Overview"), "none");
check("Switch to Desktop 2", pb("kwin", "Switch to Desktop 2"), "none");
check("Walk Through Windows", pb("kwin", "Walk Through Windows"), "none");
check("volume", pb("kmix", "increase_volume"), "none");
// Every interactive action really is in a window group (else the rule never applies).
for (const a of s.INTERACTIVE)
    check(`interactive action in a window group: ${a}`, s.WINDOW_GROUPS.includes(g.groupOf(a)), true);

// needsWindow: a window action is dropped when no window is remembered, except those that act
// on the screen (Edit Tiles still opened then in 0.1; review 8, 2026-12-17).
const nw = (c, a) => s.needsWindow(c, a, g.groupOf(a));
check("needsWindow Maximize", nw("kwin", "Window Maximize"), true);
check("needsWindow Close", nw("kwin", "Window Close"), true);
check("needsWindow Quick Tile", nw("kwin", "Window Quick Tile Left"), true);
check("needsWindow to Desktop 2", nw("kwin", "Window to Desktop 2"), true);
check("needsWindow Window Menu", nw("kwin", "Window Operations Menu"), true);
check("needsWindow Edit Tiles", nw("kwin", "Edit Tiles"), false);
check("needsWindow Overview", nw("kwin", "Overview"), false);
check("needsWindow volume", nw("kmix", "increase_volume"), false);
// Every NO_WINDOW_NEEDED action is in a window group (else listing it changes nothing).
for (const a of s.NO_WINDOW_NEEDED)
    check(`no-window action in a window group: ${a}`, s.WINDOW_GROUPS.includes(g.groupOf(a)), true);

console.log(failed ? `${failed} failure(s)` : "OK: all cases");
process.exit(failed ? 1 : 0);
