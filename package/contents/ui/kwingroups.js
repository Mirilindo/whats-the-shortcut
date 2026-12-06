// SPDX-FileCopyrightText: 2026 Mirilindo
// SPDX-License-Identifier: GPL-3.0-or-later

// Sorts KWin's shortcuts (one flat list of ~170 actions in KGlobalAccel) into themes.
//
// Matching is done on the action's UNIQUE name ("Switch to Desktop 2"), which does not
// depend on the user's language, unlike its friendly name. First matching rule wins, so
// the order of RULES matters. An action no rule knows (a new KWin action, say) falls into
// "other": nothing breaks, it is only less well placed.
//
// Plain JS (no .pragma library, no i18n here) so that it can also be loaded by node for
// tests (tests/test_kwingroups.js). Theme titles are translated in GlobalShortcuts.qml.

var RULES = [
    // Alt+Tab and friends, plus moving the focus to a neighbouring window.
    { group: "switching",  re: /^Walk Through Windows|^Switch Window |^Activate Window Demanding Attention$/ },
    // Sending the active window to another virtual desktop or screen.
    { group: "sendWindow", re: /^Window (to|One) .*(Desktop|Screen)/ },
    // Moving oneself between virtual desktops or screens.
    { group: "desktops",   re: /^Switch (to|One) .*(Desktop|Screen)/ },
    { group: "tiling",     re: /Quick Tile|^Edit Tiles$/ },
    { group: "windows",    re: /^Window |^Kill Window$|^Setup Window Shortcut$|^Toggle Window Raise\/Lower$|Opacity$/ },
    { group: "overview",   re: /^Expose|Overview|^Grid View$|^Show Desktop$|^Toggle Show Compositing$/ },
    // view_zoom_in, view_zoom_out, view_actual_size ("Zoom to Actual Size": no "zoom" in its id).
    { group: "zoom",       re: /zoom|^view_|^MoveMouseTo/i },
];

// Display order of the themes (KWin's sections come first in the list, in this order).
var ORDER = ["switching", "desktops", "windows", "tiling", "sendWindow", "overview", "zoom", "other"];

function groupOf(actionUnique) {
    for (var i = 0; i < RULES.length; ++i)
        if (RULES[i].re.test(actionUnique)) return RULES[i].group;
    return "other";
}

if (typeof module !== "undefined") module.exports = { RULES: RULES, ORDER: ORDER, groupOf: groupOf };
