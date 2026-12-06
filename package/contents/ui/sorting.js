// SPDX-FileCopyrightText: 2026 Mirilindo
// SPDX-License-Identifier: GPL-3.0-or-later

// "Natural" order for names: "Switch to Desktop 2" before "Switch to Desktop 10".
//
// Not localeCompare(a, b, undefined, {numeric: true}): QML's JavaScript engine ignores the
// locales and options arguments (measured on Qt 6, 2026-12-06: "Desktop 10" came before
// "Desktop 9"), while node honours them, so a node test of that call would pass while the
// widget sorts wrongly. Digits are compared here as numbers, the rest with plain
// localeCompare, which both engines handle the same way.
//
// Plain JS (no .pragma library) so that node can load it: tests/test_sorting.js.

function naturalCompare(a, b) {
    var x = String(a).match(/\d+|\D+/g) || [];
    var y = String(b).match(/\d+|\D+/g) || [];
    for (var i = 0; i < Math.min(x.length, y.length); i++) {
        var p = x[i], q = y[i];
        var bothDigits = /^\d/.test(p) && /^\d/.test(q);
        var c = bothDigits ? Number(p) - Number(q) : p.localeCompare(q);
        if (c !== 0) return c < 0 ? -1 : 1;
    }
    return x.length - y.length;
}

if (typeof module !== "undefined")
    module.exports = { naturalCompare: naturalCompare };
