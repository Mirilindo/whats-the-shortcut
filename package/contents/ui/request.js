// SPDX-FileCopyrightText: 2026 Mirilindo
// SPDX-License-Identifier: GPL-3.0-or-later

// Address of a new, pre-filled GitHub issue asking for the shortcut list of an application.
// Only opened in the browser: no issue is created until the user submits it there. In
// English, like the project. Plain JS: tests/test_request.js.
function requestUrl(appName, appId) {
    const title = "Shortcut list for " + (appName || "…")
    const body = [
        "Application: " + (appName || ""),
        "Application ID: " + (appId || ""),
        "Page listing its default shortcuts on Linux, if you know one: ",
    ].join("\n")
    return "https://github.com/Mirilindo/whats-the-shortcut/issues/new?title="
        + encodeURIComponent(title) + "&body=" + encodeURIComponent(body)
}

if (typeof module !== "undefined")
    module.exports = { requestUrl: requestUrl };
