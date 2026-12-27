// SPDX-FileCopyrightText: 2026 Mirilindo
// SPDX-License-Identifier: GPL-3.0-or-later

// Offline test of request.js: node tests/test_request.js
const { requestUrl } = require("../package/contents/ui/request.js");
let failed = 0;
function check(what, got, wanted) {
    if (got === wanted) return;
    failed++;
    console.log(`FAIL ${what}: ${JSON.stringify(got)}, expected ${JSON.stringify(wanted)}`);
}
const url = new URL(requestUrl("R&D #1 + more?", "org.example.App"));
check("page", url.origin + url.pathname, "https://github.com/Mirilindo/whats-the-shortcut/issues/new");
check("special characters kept", url.searchParams.get("title"), "Shortcut list for R&D #1 + more?");
check("application id", url.searchParams.get("body").split("\n")[1], "Application ID: org.example.App");
check("no other field", [...url.searchParams.keys()].join(), "title,body");
check("no application known", new URL(requestUrl("", "")).searchParams.get("title"), "Shortcut list for …");
console.log(failed ? `${failed} failure(s)` : "OK: all cases");
process.exit(failed ? 1 : 0);
