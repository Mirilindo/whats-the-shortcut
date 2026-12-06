// SPDX-FileCopyrightText: 2026 Mirilindo
// SPDX-License-Identifier: GPL-3.0-or-later

// The "Essentials" section, shown first when nothing is searched: the few desktop
// shortcuts that change the most for someone new to Plasma (the "home screen of the most
// important shortcuts" asked for in KDE bug 390067).
//
// This list says WHICH actions, never which key: each key is read live from KGlobalAccel,
// so it stays right for someone who changed it. A missing action, or one without a key, is
// simply skipped. Entries are "<component unique name>|<action unique name>" (checked on
// Plasma 6.8.3, 2026-12-06), in display order.
//
// Plain JS (no .pragma library) so that node can load it: tests/test_essentials.js.

var ESSENTIALS = [
    "plasmashell|activate application launcher",        // Meta (alone) / Alt+F1
    "org.kde.krunner.desktop|_launch",                  // KRunner: Alt+Space
    "kwin|Walk Through Windows",                        // Alt+Tab
    "kwin|Overview",                                    // Meta+W
    "kwin|Show Desktop",                                // Peek at Desktop
    "kwin|Window Maximize",
    "kwin|Window Quick Tile Left",
    "kwin|Window Quick Tile Right",
    "kwin|Window Close",                                // Alt+F4
    "plasmashell|show-on-mouse-pos",                    // clipboard history: Meta+V
    "org.kde.spectacle.desktop|RectangularRegionScreenShot",
    "ksmserver|Lock Session",                           // Meta+L
];

// Position in the section, or -1 when the action is not an essential one.
function essentialIndex(component, action) {
    return ESSENTIALS.indexOf(component + "|" + action);
}

if (typeof module !== "undefined")
    module.exports = { ESSENTIALS: ESSENTIALS, essentialIndex: essentialIndex };
