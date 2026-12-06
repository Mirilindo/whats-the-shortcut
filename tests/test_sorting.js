// SPDX-FileCopyrightText: 2026 Mirilindo
// SPDX-License-Identifier: GPL-3.0-or-later

// Offline test of package/contents/ui/sorting.js (no D-Bus): node tests/test_sorting.js
// node alone is not enough: its localeCompare differs from QML's. The fix was also checked
// inside QML's engine (qml6, 2026-12-06): 1, 2, 9, 10 (the old call gave 1, 10, 2, 9).
const { naturalCompare } = require("../package/contents/ui/sorting.js");

let failed = 0;
const check = (label, got, want) => {
    if (JSON.stringify(got) !== JSON.stringify(want)) {
        failed++; console.log(`FAILED  ${label}:\n  got      ${JSON.stringify(got)}\n  expected ${JSON.stringify(want)}`);
    }
};
const sorted = list => [...list].sort(naturalCompare);

check("desktops", sorted(["Switch to Desktop 10", "Switch to Desktop 2", "Switch to Desktop 1", "Switch to Desktop 9"]),
      ["Switch to Desktop 1", "Switch to Desktop 2", "Switch to Desktop 9", "Switch to Desktop 10"]);
check("tabs", sorted(["Activate Tab 10", "Activate Tab 9", "Activate Tab 1"]),
      ["Activate Tab 1", "Activate Tab 9", "Activate Tab 10"]);
check("shorter prefix first", sorted(["Window Close", "Window"]), ["Window", "Window Close"]);
check("text without numbers", sorted(["Zoom In", "Copy", "Paste"]), ["Copy", "Paste", "Zoom In"]);
check("number at the start", sorted(["10 items", "2 items"]), ["2 items", "10 items"]);
check("equal", naturalCompare("Same 3", "Same 3"), 0);
check("empty", sorted(["b", "", "a"]), ["", "a", "b"]);

console.log(failed ? `${failed} failure(s)` : "OK: all cases");
process.exit(failed ? 1 : 0);
