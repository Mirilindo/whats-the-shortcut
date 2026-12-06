// SPDX-FileCopyrightText: 2026 Mirilindo
// SPDX-License-Identifier: GPL-3.0-or-later

// Offline test of package/contents/ui/essentials.js (no D-Bus): node tests/test_essentials.js
const e = require("../package/contents/ui/essentials.js");

let failed = 0;
const check = (label, got, want) => {
    if (got !== want) { failed++; console.log(`FAILED  ${label}: ${got} (expected ${want})`); }
};

check("first: the launcher", e.essentialIndex("plasmashell", "activate application launcher"), 0);
check("Alt+Tab", e.essentialIndex("kwin", "Walk Through Windows"), 2);
check("lock last", e.essentialIndex("ksmserver", "Lock Session"), e.ESSENTIALS.length - 1);
check("not essential", e.essentialIndex("kwin", "Kill Window"), -1);
check("right action, wrong component", e.essentialIndex("plasmashell", "Overview"), -1);
check("no duplicate", new Set(e.ESSENTIALS).size, e.ESSENTIALS.length);
for (const k of e.ESSENTIALS)
    check(`form component|action: ${k}`, /^[^|\s][^|]*\|[^|]*[^|\s]$/.test(k), true);

console.log(failed ? `${failed} failure(s)` : "OK: all cases");
process.exit(failed ? 1 : 0);
