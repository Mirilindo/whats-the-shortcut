// SPDX-FileCopyrightText: 2026 Mirilindo
// SPDX-License-Identifier: GPL-3.0-or-later

// Shortcuts of one running application, read over D-Bus (read-only, except trigger()).
//
// KXmlGui applications (Dolphin, Konsole, Kate…) publish each action of their main window
// as an object /<app>/<window>/actions/<name>, interface org.qtproject.Qt.QAction:
// properties text, shortcut, enabled, visible; method trigger().
// Limits: main window actions only (not KParts, e.g. Konsole's terminal), primary key only,
// nothing for GTK/Firefox/Electron apps.
import QtQuick
import org.kde.kquickcontrols as KQC
import org.kde.plasma.workspace.dbus as DBus
import "dbusqueue.js" as DBusQueue
import "safety.js" as Safety
import "sorting.js" as Sorting

Item {
    id: source
    visible: false

    // [{ service, path, name, keys: ["Ctrl+T", …], enabled, blocked }], only visible actions
    // with keys, sorted by name. enabled: false = greyed in the app right now (e.g. Delete
    // with nothing selected); blocked = safety.js APP_BLOCKED.
    property var entries: []
    // Several windows of the app share one process (two Kate or Dolphin windows), each with
    // its own actions, and the right one could not be told apart: running an action could
    // hit the other window, so main.qml shows the rows without running them.
    property bool ambiguous: false
    property bool loading: false
    // The application itself left a call without an answer during this load (frozen app):
    // main.qml then says so, instead of "does not share its own shortcuts".
    property bool notAnswering: false
    // Unique D-Bus name of the application's connection (":1.42", see pinOwner), "" when it
    // publishes nothing (GTK app, Firefox…).
    property string service: ""
    // Object path of the app's own "Configure Keyboard Shortcuts…" action, "" if none.
    property string configurePath: ""

    // Each load() bumps this; answers of an older load are dropped (popup reopened quickly).
    property int generation: 0

    KQC.KeySequenceItem { id: keyConv; visible: false }
    function keyText(code) {
        keyConv.keySequence = code
        return String(keyConv.keySequence)
    }

    // Same unwrapping as GlobalShortcuts.qml: list-like objects are not real JS arrays.
    // It does NOT go into dictionaries (GetAll's answer): unwrap the fields one by one.
    function unwrap(v) {
        if (v === null || typeof v !== "object") return v
        if (typeof v.length === "number") return Array.from(v, unwrap)
        if (v.value !== undefined) return unwrap(v.value)
        return v
    }

    function send(msg, onReply, onError) {
        DBus.SessionBus.asyncCall(msg,
            reply => onReply(source.unwrap(reply.value)),
            reply => onError(reply.error ? reply.error.message : "D-Bus error"))
    }

    // Reading calls go through a queue (dbusqueue.js): at most 8 at a time (there is one
    // call per action, Dolphin: 131), each given up after 5 s. A frozen app thus ends its
    // load with what was read after 5 s, instead of Qt's default 25 s.
    readonly property var queue: DBusQueue.createQueue({
        limit: 8,
        timeout: 5000,
        send: source.send,
        warn: m => console.warn("whatstheshortcut:", m),
        onActive: () => { queueTimer.running = true },
        // Not the bus itself (ListNames, pid questions): only the app's own calls.
        onTimeout: msg => { if (msg.service !== "org.freedesktop.DBus") source.notAnswering = true }
    })
    Timer {
        id: queueTimer
        interval: 500
        repeat: true
        onTriggered: running = source.queue.tick()
    }

    // done(null) on error or without an answer (warning in the journal). An exception in
    // `done` would be swallowed by asyncCall and leave `loading` true: give up this load
    // instead (the desktop shortcuts stay). wanted: see dbusqueue.js.
    function call(service, path, iface, member, args, done, wanted) {
        const msg = { service: service, path: path, iface: iface, member: member }
        if (args) msg.arguments = args
        queue.call(msg, value => {
            try { done(value) } catch (e) {
                console.warn("whatstheshortcut:", service, path, member, e)
                source.generation++
                source.loading = false
                source.queue.cancel()
            }
        }, wanted)
    }

    // "&Configure Dolphin…" -> "Configure Dolphin…" ("&&" is a literal "&").
    function stripMnemonic(text) {
        return text.replace(/&&/g, "\u0000").replace(/&/g, "").replace(/\u0000/g, "&")
    }

    // Finds the D-Bus name owned by `pid`, then reads the actions of its window titled
    // `windowTitle` (the task's title, e.g. "notes.txt — Kate").
    // appId: the task's, "org.kde.gwenview".
    property string windowTitle: ""
    function load(pid, windowTitle, appId) {
        generation++
        queue.cancel()             // the calls of the previous load: not sent any more
        source.windowTitle = windowTitle || ""
        anonymous = []
        ambiguous = false
        notAnswering = false
        // `loading` goes true BEFORE the entries are emptied: whoever reacts to the empty
        // list must already know that the real one is on its way (else main.qml scrolled
        // to the app's section before its shortcuts had arrived).
        loading = !!pid
        entries = []
        service = ""
        configurePath = ""
        if (!pid) return
        const gen = generation
        call("org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus", "ListNames", null, names => {
            if (gen !== source.generation) return
            // KDE apps register "org.kde.<app>-<pid>": try that first, no need to ask every name.
            const direct = (names || []).find(n => n.startsWith("org.kde.") && n.endsWith("-" + pid))
            if (direct) { source.pinOwner(String(direct), pid, gen); return }
            // Otherwise (e.g. "org.kde.kwalletmanager", no pid), ask each org.kde.* name its pid,
            // until one matches: the questions not sent yet are then dropped (`wanted`).
            const candidates = (names || []).filter(n => n.startsWith("org.kde."))
            const notFound = () => source.findAnonymous(names || [], pid, appId || "", gen)
            let pending = candidates.length, found = false
            if (pending === 0) { notFound(); return }
            for (const n of candidates)
                call("org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus",
                     "GetConnectionUnixProcessID", [new DBus.string(n)], owner => {
                    if (gen !== source.generation || found) return
                    if (Number(owner) === Number(pid)) { found = true; source.pinOwner(String(n), pid, gen) }
                    else if (--pending === 0) notFound()
                }, () => !found)
        })
    }

    // Some KDE apps (Gwenview) publish their actions without taking any name on the bus: look
    // for their connections among the unique names (":1.42"). Only for org.kde.* apps: it is
    // a question per connection of the session, useless for Firefox and the like.
    property var anonymous: []     // unique names of the process, not read yet
    function findAnonymous(names, pid, appId, gen) {
        const unique = appId.startsWith("org.kde.") ? names.filter(n => n.startsWith(":")) : []
        if (unique.length === 0) { loading = false; return }
        const own = []
        let pending = unique.length
        for (const n of unique)
            call("org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus",
                 "GetConnectionUnixProcessID", [new DBus.string(n)], owner => {
                if (gen !== source.generation) return
                if (Number(owner) === Number(pid)) own.push(String(n))
                if (--pending > 0) return
                source.anonymous = own
                source.readNextAnonymous(gen)
            })
    }
    // A process can have several connections: read them until one has actions.
    function readNextAnonymous(gen) {
        const next = anonymous[0]
        anonymous = anonymous.slice(1)
        if (next) readService(next, gen)
        else loading = false
    }

    // Reads and runs the actions through the UNIQUE name of the connection that owns `name`
    // (":1.42"), checked to belong to `pid`. A well-known name, above all one without a pid
    // ("org.kde.kwalletmanager"), can pass to another process once the app has quit;
    // a unique name is never given again on the bus: trigger() then fails instead of
    // reaching another process (checked: "The name is not activatable" after quitting).
    // Idea from the fork Me-Maped/whats-the-shortcut (readOwner), written again here.
    function pinOwner(name, pid, gen) {
        const bus = (member, arg, done) =>
            call("org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus",
                 member, [new DBus.string(arg)], done)
        bus("GetNameOwner", name, unique => {
            if (gen !== source.generation) return
            if (!unique) { source.loading = false; return }
            bus("GetConnectionUnixProcessID", String(unique), owner => {
                if (gen !== source.generation) return
                if (Number(owner) !== Number(pid)) {
                    console.warn("whatstheshortcut:", name, "belongs to pid", owner, "not", pid)
                    source.loading = false
                    return
                }
                source.readService(String(unique), gen)
            })
        })
    }

    function readService(service, gen) {
        // Walk the object tree; every ".../actions" node lists one window's actions.
        const windows = {}         // window path ("/kate/MainWindow_1") -> {action name: path}
        let walking = 0
        const walk = (path, depth) => {
            walking++
            call(service, path, "org.freedesktop.DBus.Introspectable", "Introspect", null, xml => {
                if (gen !== source.generation) return
                const kids = []
                const re = /<node name="([^"]+)"/g
                let m
                while ((m = re.exec(xml || "")) !== null) if (!kids.includes(m[1])) kids.push(m[1]) // duplicates seen
                if (path.endsWith("/actions")) {
                    const byName = windows[path.slice(0, -"/actions".length)] = {}
                    for (const k of kids) byName[k] = path + "/" + k
                } else if (depth < 4) {
                    for (const k of kids) walk((path === "/" ? "" : path) + "/" + k, depth + 1)
                }
                if (--walking === 0) source.pickWindow(service, windows, gen)
            })
        }
        walk("/", 0)
    }

    // One window: it. Several: the one whose title starts the task's title (KMainWindow
    // gives "notes.txt [*]", the task "notes.txt — Kate"; "[*]" = modified marker). No
    // single match (two windows on the same folder…): read the first one, but `ambiguous`.
    function pickWindow(service, windows, gen) {
        const paths = Object.keys(windows).sort()
        if (paths.length === 0) { readNextAnonymous(gen); return }
        if (paths.length === 1) { readActions(service, windows[paths[0]], gen); return }
        const titles = {}
        let pending = paths.length
        for (const w of paths)
            call(service, w, "org.freedesktop.DBus.Properties", "Get",
                 [new DBus.string("org.qtproject.Qt.QWidget"), new DBus.string("windowTitle")], t => {
                if (gen !== source.generation) return
                titles[w] = String(source.unwrap(t) || "").replace("[*]", "").trim()
                if (--pending > 0) return
                const matches = paths.filter(p => titles[p] !== "" && source.windowTitle.startsWith(titles[p]))
                source.ambiguous = matches.length !== 1
                source.readActions(service, windows[matches.length === 1 ? matches[0] : paths[0]], gen)
            })
    }

    function readActions(service, byName, gen) {
        const names = Object.keys(byName)
        if (names.length === 0) { loading = false; return }
        const all = []
        let pending = names.length
        let configure = ""
        for (const n of names) {
            const path = byName[n]
            if (n === "options_configure_keybinding") configure = path
            call(service, path, "org.freedesktop.DBus.Properties", "GetAll",
                 [new DBus.string("org.qtproject.Qt.QAction")], props => {
                if (gen !== source.generation) return
                try {
                    if (props) {
                        // shortcut: [[chord1, …, chord4]], zeros = unused chords. The chords
                        // are the steps of ONE sequence (Kate: "Ctrl+K, Ctrl+C"), not
                        // alternatives: QAction.shortcut is the primary shortcut only.
                        const chords = [].concat(...(source.unwrap(props.shortcut) || [])).filter(c => c)
                        const text = source.stripMnemonic(String(source.unwrap(props.text) || ""))
                        // Hidden actions cannot be used by their key either (Qt): leave out.
                        const visible = source.unwrap(props.visible) !== false
                        if (chords.length && text && visible)
                            all.push({ service: service, path: path, name: text,
                                       keys: [chords.map(source.keyText).join(", ")],
                                       enabled: source.unwrap(props.enabled) !== false,
                                       blocked: Safety.isAppBlocked(n) })
                    }
                } catch (e) {
                    console.warn("whatstheshortcut:", path, e)
                }
                if (--pending === 0) {
                    all.sort((a, b) => Sorting.naturalCompare(a.name, b.name))
                    source.service = service
                    source.configurePath = configure
                    source.entries = all
                    source.loading = false
                }
            })
        }
    }

    // Runs the action in the application, as if chosen from its menu. Sent at once, not
    // queued behind a reading.
    function trigger(service, path) {
        send({ service: service, path: path, iface: "org.qtproject.Qt.QAction", member: "trigger" },
             () => {},
             m => console.warn("whatstheshortcut:", service, path, "trigger", m))
    }
}
