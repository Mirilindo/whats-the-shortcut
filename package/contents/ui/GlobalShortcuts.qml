// SPDX-FileCopyrightText: 2026 Mirilindo
// SPDX-License-Identifier: GPL-3.0-or-later

// Desktop-wide shortcuts, read from KGlobalAccel over D-Bus (read-only, except invoke()).
//
// org.kde.kglobalaccel /kglobalaccel  org.kde.KGlobalAccel.allComponents() -> ao
// <component path>  org.kde.kglobalaccel.Component.allShortcutInfos() -> a(ssssssaiai):
//   (actionUnique, actionFriendly, componentUnique, componentFriendly,
//    contextUnique, contextFriendly, keys, defaultKeys)
// Each int in `keys` is one whole alternative shortcut (Qt key | modifiers).
import QtQuick
import org.kde.kquickcontrols as KQC
import org.kde.plasma.workspace.dbus as DBus
import "dbusqueue.js" as DBusQueue
import "kwingroups.js" as KWinGroups
import "safety.js" as Safety
import "sorting.js" as Sorting

Item {
    id: source
    visible: false

    // [{ path, component, componentName, section, rank, action, name, keys: ["Meta+Tab", …],
    // conflicts, blocked, pinnedBehaviour, needsWindow }], only actions with keys, sorted by rank, then
    // section, then name. `path` is the D-Bus object path from allComponents(): it is
    // NOT "/component/" + the component's unique name (dots become "_": org.kde.dolphin.desktop
    // -> org_kde_dolphin_desktop).
    property var entries: []

    // Titles of KWin's themes (keys: KWinGroups.ORDER), given translated by main.qml.
    // A missing title falls back to the theme key, so this item also works on its own.
    property var kwinTitles: ({})
    // Label of an app's "_launch" action, given translated by main.qml ("Launch %1").
    property var launchLabel: app => app
    property bool loading: false
    property string error: ""

    // Qt key int -> readable text. Shortcut.nativeText returns "" for an int; this item does not.
    KQC.KeySequenceItem { id: keyConv; visible: false }
    function keyText(code) {
        keyConv.keySequence = code
        return String(keyConv.keySequence)
    }

    // D-Bus values come back wrapped ({value: …}); arrays and structs as list-like objects
    // that are NOT real JS arrays (Array.isArray() is false), hence the `length` test.
    function unwrap(v) {
        if (v === null || typeof v !== "object") return v
        if (typeof v.length === "number") return Array.from(v, unwrap)
        if (v.value !== undefined) return unwrap(v.value)
        return v
    }

    function dbusMessage(path, iface, member, args) {
        const msg = { service: "org.kde.kglobalaccel", path: path, iface: iface, member: member }
        if (args) msg.arguments = args
        return msg
    }
    function send(msg, onReply, onError) {
        DBus.SessionBus.asyncCall(msg,
            reply => onReply(source.unwrap(reply.value)),
            reply => onError(reply.error ? reply.error.message : "D-Bus error"))
    }

    // Reading calls go through a queue (dbusqueue.js): at most 4 at a time, each given up
    // after 5 s (instead of Qt's default 25 s) when KGlobalAccel does not answer.
    readonly property var queue: DBusQueue.createQueue({
        limit: 4,
        timeout: 5000,
        send: source.send,
        warn: m => console.warn("whatstheshortcut:", m),
        onActive: () => { queueTimer.running = true }
    })
    Timer {
        id: queueTimer
        interval: 500
        repeat: true
        onTriggered: running = source.queue.tick()
    }

    // A failed call (or one without an answer) gives done(null) and a warning in the
    // journal. It does NOT set `error`: only the failure of the whole list does (reload),
    // else one broken component would show "Could not read the shortcuts" over a list that
    // is fine. An exception in `done` is caught here: asyncCall swallows it (plasma-workspace
    // dbusconnection.cpp), which would leave `loading` true forever.
    function call(path, iface, member, args, done) {
        queue.call(dbusMessage(path, iface, member, args), value => {
            try { done(value) } catch (e) { source.fail(String(e)) }
        })
    }

    // The list could not be read: show why, and stop loading (else the next reload() is
    // ignored, see its first line).
    function fail(message) {
        console.warn("whatstheshortcut:", message)
        error = message
        entries = []
        loading = false
        queue.cancel()              // the other answers of this reading must not refill the list
    }

    function reload() {
        if (loading) return
        loading = true
        error = ""
        queue.cancel()              // forgets a service that timed out last time
        try {
            readAll()
        } catch (e) {
            fail(String(e))         // e.g. an API missing from an older Plasma
        }
    }

    function readAll() {
        call("/kglobalaccel", "org.kde.KGlobalAccel", "allComponents", null, paths => {
            if (paths === null) { fail(i18n("The KGlobalAccel service did not answer.")); return }
            if (paths.length === 0) { entries = []; loading = false; return }
            const all = []
            let pending = paths.length
            for (const p of paths) {
                call(String(p), "org.kde.kglobalaccel.Component", "allShortcutInfos", null, infos => {
                    // One broken component must not leave the list loading forever.
                    try {
                        for (const i of (infos || [])) {
                            const keys = (i[6] || []).filter(k => k).map(keyText).filter(t => t)
                            if (keys.length === 0) continue
                            const action = String(i[0])
                            const componentName = String(i[3] || i[2])
                            // KWin's ~170 actions come as one flat list: split it into themes,
                            // shown first (rank = theme order). Other components: rank 100.
                            let section = componentName, rank = 100, group = ""
                            if (String(i[2]) === "kwin") {
                                group = KWinGroups.groupOf(action)
                                section = source.kwinTitles[group] || group
                                rank = KWinGroups.ORDER.indexOf(group)
                            }
                            // "_launch" (start the app, from X-KDE-Shortcuts in its .desktop
                            // file) is named after the app itself: "KCalc [Calculator]" reads
                            // as if "Calculator" were the action. Say what it does instead,
                            // only when the name IS the app's name (Spectacle already calls
                            // it "Launch Spectacle": no "Launch Launch Spectacle").
                            let name = String(i[1] || i[0])
                            if (action === "_launch" && name === componentName)
                                name = source.launchLabel(name)
                            all.push({
                                path: String(p),
                                component: String(i[2]),
                                componentName: componentName,
                                section: section,
                                rank: rank,
                                action: action,
                                name: name,
                                keys: keys,
                                conflicts: [],
                                // See safety.js: no click-to-run; what to do when pinned.
                                blocked: Safety.isBlocked(String(i[2]), action),
                                pinnedBehaviour: Safety.pinnedBehaviour(String(i[2]), action, group),
                                needsWindow: Safety.needsWindow(String(i[2]), action, group)
                            })
                        }
                    } catch (e) {
                        console.warn("whatstheshortcut:", p, e)
                    }
                    if (--pending === 0) {
                        // Natural order: "Switch to Desktop 10" after "… 9" (sorting.js).
                        all.sort((a, b) => a.rank - b.rank
                                           || a.section.localeCompare(b.section)
                                           || Sorting.naturalCompare(a.name, b.name))
                        source.markConflicts(all)
                        source.entries = all
                        source.loading = false
                    }
                })
            }
        })
    }

    // Fills each entry's `conflicts` with the other actions bound to one of its keys,
    // as "Action (Component)" strings. Sets conflictCount = number of keys used twice or more
    // (main.qml adds one per application action whose key a desktop shortcut takes).
    property int conflictCount: 0
    function markConflicts(list) {
        const byKey = {}
        for (const e of list)
            for (const k of e.keys) (byKey[k] = byKey[k] || []).push(e)
        let count = 0
        for (const k in byKey) {
            const users = byKey[k]
            if (users.length < 2) continue
            count++
            for (const e of users)
                for (const o of users)
                    if (o !== e) {
                        const label = o.name + " (" + o.componentName + ")"
                        if (!e.conflicts.includes(label)) e.conflicts.push(label)
                    }
        }
        conflictCount = count
    }

    // Runs the action, as if its shortcut had been pressed. Sent at once, not queued
    // behind a reading.
    function invoke(path, action) {
        send(dbusMessage(path, "org.kde.kglobalaccel.Component", "invokeShortcut",
                          [new DBus.string(action)]),
             () => {},
             m => console.warn("whatstheshortcut:", path, "invokeShortcut", m))
    }
}
