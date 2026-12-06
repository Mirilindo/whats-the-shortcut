// SPDX-FileCopyrightText: 2026 Mirilindo
// SPDX-License-Identifier: GPL-3.0-or-later

// Offline test of package/contents/ui/kwingroups.js (no D-Bus): node tests/test_kwingroups.js
// Cases taken from KWin's real action list (Plasma 6.8.3, 2026-12-06), tricky ones included.
const g = require("../package/contents/ui/kwingroups.js");

const cases = {
    "Walk Through Windows": "switching",
    "Walk Through Windows of Current Application Alternative (Reverse)": "switching",
    "Switch Window Left": "switching",
    "Activate Window Demanding Attention": "switching",
    "Switch to Desktop 1": "desktops",
    "Switch to Desktop 25": "desktops",
    "Switch One Desktop to the Left": "desktops",
    "Switch to Next Desktop": "desktops",
    "Switch to Screen 0": "desktops",
    "Switch to Screen to the Right": "desktops",
    "Window to Desktop 3": "sendWindow",       // not "windows", despite starting with "Window "
    "Window One Desktop Up": "sendWindow",
    "Window to Next Screen": "sendWindow",
    "Window One Screen to the Left": "sendWindow",
    "Window On All Desktops": "windows",        // has "Desktops" but is not a move
    "Window Maximize": "windows",
    "Window Close": "windows",
    "Window Operations Menu": "windows",
    "Kill Window": "windows",
    "Increase Opacity": "windows",
    "Toggle Window Raise/Lower": "windows",
    "Window Quick Tile Left": "tiling",         // not "windows"
    "Window Custom Quick Tile Top": "tiling",
    "Edit Tiles": "tiling",
    "Overview": "overview",
    "Cycle Overview Opposite": "overview",
    "ExposeClassCurrentDesktop": "overview",    // has "Desktop" but is an effect
    "Show Desktop": "overview",
    "view_zoom_in": "zoom",
    "view_actual_size": "zoom",
    "MoveZoomLeft": "zoom",
    "MoveMouseToFocus": "zoom",
    "Toggle Night Color": "other",
    "Some Future KWin Action": "other",         // unknown -> fallback, never an error
};

let failed = 0;
for (const [action, want] of Object.entries(cases)) {
    const got = g.groupOf(action);
    if (got !== want) { failed++; console.log(`FAILED  ${action}: ${got} (expected ${want})`); }
}
for (const r of g.RULES)
    if (!g.ORDER.includes(r.group)) { failed++; console.log(`FAILED  group ${r.group} missing from ORDER`); }
if (!g.ORDER.includes("other")) { failed++; console.log("FAILED  \"other\" missing from ORDER"); }

const total = Object.keys(cases).length;
console.log(failed ? `${failed} failure(s) out of ${total} cases` : `OK: ${total} cases`);
process.exit(failed ? 1 : 0);
