// SPDX-FileCopyrightText: 2026 Mirilindo
// SPDX-License-Identifier: GPL-3.0-or-later

// Offline test of package/contents/ui/sheets.js (no D-Bus): node tests/test_sheets.js
const s = require("../package/contents/ui/sheets.js");

let failed = 0;
const check = (label, got, want) => {
    if (got !== want) { failed++; console.log(`FAILED  ${label}: ${got} (expected ${want})`); }
};

const sheets = s.allSheets(text => text);
check("Firefox", s.sheetFor(sheets, "firefox").name, "Firefox");
check("any case", s.sheetFor(sheets, "Firefox").name, "Firefox");
check("Flatpak", s.sheetFor(sheets, "org.mozilla.firefox").name, "Firefox");
check("no sheet", s.sheetFor(sheets, "org.kde.dolphin"), null);
check("Steam game", s.sheetFor(sheets, "steam_app_346900").name, "Steam");
check("not a Steam game", s.sheetFor(sheets, "steam_app_x"), null);
check("no partial match", s.sheetFor(sheets, "firefox-something"), null);
check("no application", s.sheetFor(sheets, ""), null);
check("undefined", s.sheetFor(sheets, undefined), null);

const ids = [].concat(...sheets.map(x => x.appIds));
check("an id in one sheet only", new Set(ids).size, ids.length);

// One key, modifiers in the order Qt writes them (Ctrl, Alt, Shift).
// "Ctrl+K, Ctrl+S": a sequence; "Alt+1…8": a range.
const STEP = /^(Ctrl\+)?(Alt\+)?(Shift\+)?(F\d{1,2}|PgUp|PgDown|Home|End|Left|Right|Up|Down|Del|Ins|Esc|Tab|Space|Return|Backspace|[A-Z]|\d(…\d)?|[^\w\s…])$/;
const KEY = { test: k => k.split(", ").every(step => STEP.test(step)) };
for (const sheet of sheets) {
    check(`${sheet.name}: ids in lower case`, sheet.appIds.every(i => i === i.toLowerCase()), true);
    const names = sheet.entries.map(e => e.name);
    check(`${sheet.name}: names, no duplicate`, new Set(names).size, names.length);
    // KiCad: one sheet for several editors ("PCB: Move", "Schematic: Move").
    const editor = e => sheet.name === "KiCad" && e.name.includes(": ") ? e.name.split(": ")[0] + ": " : "";
    const keys = [].concat(...sheet.entries.map(e => e.keys.map(k => editor(e) + k)));
    check(`${sheet.name}: a key does one thing`, new Set(keys).size, keys.length);
    for (const e of sheet.entries) {
        check(`${sheet.name}: "${e.name}" has a name and a key`, !!e.name && e.keys.length > 0, true);
        for (const k of e.keys) check(`${sheet.name}: form of ${k}`, KEY.test(k), true);
    }
}
// Linux keys, easily mistaken for the Windows ones.
const firefox = name => s.sheetFor(sheets, "firefox").entries.find(e => e.name === name).keys.join(" ");
check("Downloads on Linux", firefox("Downloads"), "Ctrl+Shift+Y");
check("Reader View on Linux", firefox("Reader View"), "Ctrl+Alt+R");
check("tabs on Linux", firefox("Go to Last Tab"), "Alt+9");

console.log(failed ? `${failed} failure(s)` : "OK: all cases");
process.exit(failed ? 1 : 0);
