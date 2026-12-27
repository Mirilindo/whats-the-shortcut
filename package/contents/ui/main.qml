// SPDX-FileCopyrightText: 2026 Mirilindo
// SPDX-License-Identifier: GPL-3.0-or-later

// What's the Shortcut? — one list of shortcuts: the desktop's (KGlobalAccel), plus those of
// the active application (KXmlGui apps, read over D-Bus) merged into that app's section,
// shown first, then the Essentials (essentials.js). An app that publishes none may have a
// built-in sheet of its default shortcuts instead (sheets.js), also found by the search.
// Open it with the widget's own global shortcut (widget settings -> Keyboard Shortcuts).
// Click a row (or Enter) to run the action; right-click (or Menu key) to change its
// shortcut. A key bound twice, or an app key taken by a desktop shortcut, is flagged.
import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCMUtils
import org.kde.kquickcontrols as KQC
import org.kde.taskmanager as TaskManager
import "sorting.js" as Sorting
import "essentials.js" as Essentials
import "request.js" as Request
import "sheets.js" as Sheets

PlasmoidItem {
    id: root

    // Pin button: keep the popup open when another window gets the focus (then the list
    // follows the active application live, see onLastWindowChanged) and after running an action.
    // For one opening only: unpinned at every opening (user's choice, 06/12: a pin remembered
    // from the last time was forgotten, and the popup then did not close on a click elsewhere).
    property bool pinned: false
    hideOnWindowDeactivate: !pinned

    GlobalShortcuts {
        id: shortcuts
        // Section titles for KWin's themes (see kwingroups.js).
        kwinTitles: ({
            switching:  i18n("Switch Between Windows"),
            desktops:   i18n("Virtual Desktops and Screens"),
            windows:    i18n("Windows"),
            tiling:     i18n("Tiling"),
            sendWindow: i18n("Move Window to Desktop or Screen"),
            overview:   i18n("Overview and Effects"),
            zoom:       i18n("Zoom and Pointer"),
            other:      i18n("Window Manager: Other")
        })
        launchLabel: app => i18nc("@item global shortcut that starts an app", "Launch %1", app)
    }

    AppShortcuts { id: appShortcuts }

    // ===== Built-in sheets (sheets.js) =====
    KQC.KeySequenceItem { id: keyConv; visible: false }
    // [{ appIds, name, entries: [{ name, keys }] }], keys written like those of the other
    // rows ("Ctrl+Maj+Suppr" in French), so that they look the same and are searched the same.
    property var sheets: []
    // (A member function: an arrow function with a block here makes qmllint stop silently.)
    function localKey(key) {
        const range = key.split("…")          // "Alt+1…8": only "Alt+1" is a key
        keyConv.keySequence = range[0]
        return [String(keyConv.keySequence)].concat(range.slice(1)).join("…")
    }
    function loadSheets() {
        const all = Sheets.allSheets(text => i18n(text))
        for (const sheet of all)
            for (const e of sheet.entries)
                e.keys = e.keys.map(localKey)
        sheets = all
    }
    // The active application's sheet, null if it has none or publishes its own shortcuts.
    // refilter() calls the function: it runs on the very change that updates the property.
    function findActiveSheet() {
        return appShortcuts.entries.length === 0 ? Sheets.sheetFor(sheets, lastAppId) : null
    }
    readonly property var activeSheet: findActiveSheet()

    // ===== Which application was the user in? =====
    // Once our popup is open, the active window is no longer the user's application. So
    // the last active window that is not ours is remembered on every change, all along.
    // (TasksModel's LastActivated role is not enough: it is only set for windows activated
    // since the model was created.)
    property int lastPid: 0
    property string lastAppId: ""        // e.g. "org.kde.dolphin"
    property string lastAppName: ""      // e.g. "Dolphin"
    // Which window exactly (two Kate windows share one process, hence one pid).
    property string lastWindow: ""
    // Our own windows: plasmashell's popup is not a task; the test window never showed up
    // as the active task either, but is excluded anyway.
    readonly property var ownAppIds: ["org.kde.plasmashell", "org.kde.plasmawindowed", "plasmawindowed"]

    TaskManager.VirtualDesktopInfo { id: desktops }
    TaskManager.TasksModel {
        id: tasks
        groupMode: TaskManager.TasksModel.GroupDisabled
        onActiveTaskChanged: { root.rememberActive(); root.runIfTargetActive() }
        // Filled about one second after creation: take the active window once it is there.
        // Afterwards, a window was opened or closed: forget the remembered one if it is gone.
        onCountChanged: root.lastPid === 0 ? root.rememberActive() : root.forgetClosedWindow()
    }
    // The remembered window was closed (e.g. "Close Window" on the last Kate window): KWin may
    // then activate no window at all, so nothing else would replace it, and its section would
    // stay at the top of the list with actions sent to a window that no longer exists.
    function forgetClosedWindow() {
        if (lastWindow === "" || taskOfWindow(lastWindow, lastPid)) return
        lastPid = 0
        lastAppId = ""
        lastAppName = ""
        lastWindow = ""                  // onLastWindowChanged reloads an open list
    }
    function rememberActive() {
        const idx = tasks.activeTask
        if (!idx || idx.row < 0) return       // invalid index: no active task
        const appId = String(tasks.data(idx, TaskManager.AbstractTasksModel.AppId) || "")
        if (ownAppIds.includes(appId)) return
        const pid = Number(tasks.data(idx, TaskManager.AbstractTasksModel.AppPid) || 0)
        if (!pid) return
        lastAppId = appId
        lastAppName = String(tasks.data(idx, TaskManager.AbstractTasksModel.AppName) || appId)
        lastPid = pid
        lastWindow = String(tasks.data(idx, TaskManager.AbstractTasksModel.WinIdList) || "")
    }
    // The remembered window's title now (it changes: other document, "modified" marker).
    function lastWindowTitle() {
        const idx = taskOfWindow(lastWindow, lastPid)
        return idx ? String(tasks.data(idx, Qt.DisplayRole) || "") : ""
    }
    function loadApp() {
        appShortcuts.load(root.lastPid, root.lastWindowTitle(), root.lastAppId)
    }

    // On opening: reload everything (shortcuts may have changed, the app too), then go back
    // to the top once both sources have answered (see scrollToTop).
    property bool scrollPending: false
    function reloadAll() {
        scrollPending = true
        shortcuts.reload()
        loadApp()
    }
    // Not when the popup comes back by itself after a window action (see runLater).
    onExpandedChanged: {
        if (root.reopening) return
        toggles++
        if (root.expanded) { pinned = false; reloadAll() }
    }
    Component.onCompleted: { loadSheets(); shortcuts.reload() }
    // A widget on the desktop (or the plasmawindowed test window) stays expanded: follow
    // the active application live. (A pinned popup hidden for a window action reloads when it
    // comes back: see reopenTimer.)
    onLastWindowChanged: if (root.expanded) { scrollPending = true; loadApp() }

    // ===== Actions =====
    // An action runs once the popup is closed, so it acts on the window as the user left
    // it, not while our popup still has focus. Pinned: the popup stays open (user's choice),
    // except for actions on the active window (safety.js, pinnedBehaviour): the pinned popup
    // IS the active window, so it hides first, then comes back ("reopen") — or not ("hide":
    // a menu or a mouse move would be cancelled by the popup taking the focus back).
    property var pending: null
    property bool reopenAfter: false
    property bool reopening: false
    // Opened/closed by anything but the reopen below; compared before reopening, so that a
    // popup closed (or opened) by the user meanwhile is left as the user put it.
    property int toggles: 0
    property int togglesAtRun: 0
    // Window actions (maximize, close, tile…) act on KWin's active window. When the popup
    // closes, KWin gives the focus back to a window of the screen under the mouse, which is
    // not always the user's window (seen 06/12: Kate selected on screen 2, popup on screen 1,
    // "Minimize Window" minimized the Kate of screen 1). So the remembered window is made
    // active first, and the action waits until KWin says it is.
    property bool pendingWindowAction: false
    property string waitingFor: ""       // WinIdList of the window being activated, "" = none
    // The user's window, taken at the click: lastWindow follows the active window, and KWin
    // activates another one as soon as the popup closes (that is the very bug).
    property string targetWindow: ""
    property int targetPid: 0
    // False for a window-theme action that acts on the screen (Edit Tiles, safety.js): it
    // still runs when no window is remembered.
    property bool pendingNeedsWindow: true
    function runLater(fn, behaviour, needsWindow) {
        pending = fn
        const windowAction = behaviour === "reopen" || behaviour === "hide"
        pendingWindowAction = windowAction
        pendingNeedsWindow = needsWindow !== false
        targetWindow = lastWindow
        targetPid = lastPid
        waitingFor = ""                  // a new click replaces an action still waiting
        activationTimeout.stop()
        reopenAfter = root.pinned && behaviour === "reopen"
        if (!root.pinned || windowAction) root.expanded = false
        togglesAtRun = toggles
        runTimer.restart()
    }
    // A window is recognised by its id AND its process. On Wayland the id is a UUID
    // ("{5558fe1d-…}"); on X11 it is a number the X server can give again, once a program
    // has quit, to a window of another program (not tested on X11).
    // Idea from the fork Me-Maped/whats-the-shortcut (taskOfWindow(win, pid)), written again.
    function isWindow(idx, winIds, pid) {
        return !!idx && idx.row >= 0
            && String(tasks.data(idx, TaskManager.AbstractTasksModel.WinIdList) || "") === winIds
            && Number(tasks.data(idx, TaskManager.AbstractTasksModel.AppPid) || 0) === pid
    }
    function taskOfWindow(winIds, pid) {
        if (winIds === "") return null   // no window (a task still starting has no id either)
        for (let row = 0; row < tasks.count; ++row) {
            const idx = tasks.index(row, 0)
            if (isWindow(idx, winIds, pid)) return idx
        }
        return null
    }
    function isTargetActive() {
        return targetWindow !== "" && isWindow(tasks.activeTask, targetWindow, targetPid)
    }
    function runPending() {
        waitingFor = ""
        activationTimeout.stop()
        if (pending) { const fn = pending; pending = null; fn() }
        if (reopenAfter) { reopenAfter = false; reopenTimer.restart() }
    }
    // Nothing is run, but a pinned popup still comes back: it must not seem to vanish.
    function dropPending(why) {
        console.warn("What's the Shortcut?: window action not run:", why)
        waitingFor = ""
        activationTimeout.stop()
        pending = null
        if (reopenAfter) { reopenAfter = false; reopenTimer.restart() }
    }
    // A window the user can see: not minimized, on the current virtual desktop. Activating
    // any other one would switch desktop or unminimize it, to act on a window out of sight
    // (e.g. "Close Window" opened from an empty desktop).
    function isVisibleWindow(idx) {
        if (tasks.data(idx, TaskManager.AbstractTasksModel.IsMinimized)) return false
        if (tasks.data(idx, TaskManager.AbstractTasksModel.IsOnAllVirtualDesktops)) return true
        const onDesktops = tasks.data(idx, TaskManager.AbstractTasksModel.VirtualDesktops) || []
        for (let i = 0; i < onDesktops.length; ++i)
            if (String(onDesktops[i]) === String(desktops.currentDesktop)) return true
        return false
    }
    // Called on every change of the active window: runs the waiting action once its
    // window is active.
    function runIfTargetActive() {
        if (waitingFor !== "" && isTargetActive()) runPending()
    }
    Timer {
        id: runTimer
        interval: 250
        onTriggered: {
            if (!root.pendingWindowAction) { root.runPending(); return }
            // No remembered window (its last one was closed, test window just opened): the
            // action would hit whatever window KWin activates when the popup closes. An
            // action on the screen (Edit Tiles) runs anyway, as before.
            if (root.targetWindow === "") {
                if (root.pendingNeedsWindow) root.dropPending("no window remembered")
                else root.runPending()
                return
            }
            if (root.isTargetActive()) { root.runPending(); return }
            const idx = root.taskOfWindow(root.targetWindow, root.targetPid)
            // The window is gone: better do nothing than act on another one.
            if (!idx) { root.dropPending("the window is closed"); return }
            if (!root.isVisibleWindow(idx)) { root.dropPending("the window is minimized or on another desktop"); return }
            root.waitingFor = root.targetWindow
            activationTimeout.restart()
            tasks.requestActivate(idx)
        }
    }
    Timer {
        id: activationTimeout
        interval: 500
        onTriggered: if (root.waitingFor !== "") root.dropPending("the window could not be activated")
    }
    Timer {
        id: reopenTimer
        interval: 300              // let KWin finish the action on the user's window
        onTriggered: {
            if (!root.pinned || root.toggles !== root.togglesAtRun) return
            root.forgetClosedWindow()
            root.reopening = true  // keep the search text and the scroll position
            root.expanded = true
            root.reopening = false
            // "Close Window", "Window to Desktop 2"…: the active window changed while the
            // popup was hidden; show the new one's section, not the old one's.
            if (root.lastWindow !== root.targetWindow) { root.scrollPending = true; root.loadApp() }
        }
    }

    // Opens System Settings > Shortcuts on the component (kcm_keys selects the component
    // whose unique name is given as argument; checked in plasma-desktop kcms/keys/kcm_keys.cpp).
    function changeDesktopShortcut(component) {
        if (!root.pinned) root.expanded = false
        KCMUtils.KCMLauncher.openSystemSettings("kcm_keys", [component])
    }

    fullRepresentation: PlasmaExtras.Representation {
        id: full
        collapseMarginsHint: true
        Layout.preferredWidth: Kirigami.Units.gridUnit * 34
        // At most 80 % of the screen: 36 grid units do not fit a 768 px screen at 125 %.
        Layout.preferredHeight: Math.min(Kirigami.Units.gridUnit * 36, Screen.desktopAvailableHeight * 0.8)
        Layout.minimumWidth: Kirigami.Units.gridUnit * 22
        Layout.minimumHeight: Kirigami.Units.gridUnit * 18

        property int conflictCount: 0
        // Title of the active application's section, "" when it has no shortcut at all.
        property string appSection: ""

        // A row's identity, to find the selected action again after a rebuild (the section
        // is part of it: an Essentials row repeats a row found further down).
        function rowKey(i) {
            if (i < 0 || i >= shown.count) return ""
            const e = shown.get(i)
            return e.kind + "|" + e.section + "|" + e.path + "|" + e.actionId
        }

        // Rebuilt on every search change: up to about 1300 rows with the sheets, 90 ms at worst (measured).
        // fromSearch: the user typed, so select the first match. Otherwise (data reloaded)
        // the selected action stays selected (found again by rowKey), so that Enter does not
        // run another action that took its place.
        // Order: the active application's section first (its desktop shortcuts, then its
        // window's), then Essentials (only when nothing is searched), then KWin's themes,
        // then the other components alphabetically, then (search only) the other apps' sheets.
        function refilter(fromSearch) {
            const selectedKey = rowKey(list.currentIndex)
            const words = search.text.toLowerCase().split(/\s+/).filter(w => w)
            // Typing this word lists only the conflicting shortcuts.
            const conflictWord = i18nc("@info search keyword", "conflict").toLowerCase()

            // The active app's section: the one of its desktop shortcuts if it has some
            // (KGlobalAccel component "<appId>.desktop", e.g. "Launch Dolphin"), else a
            // section named after the app.
            const appComponent = root.lastAppId ? root.lastAppId + ".desktop" : ""
            const own = shortcuts.entries.find(e => e.component === appComponent)
            const activeSheet = root.findActiveSheet()
            const sheetTitle = sheet => i18nc("@title section, %1 is an application", "%1 (default shortcuts)", sheet.name)
            const appTitle = activeSheet ? sheetTitle(activeSheet)
                           : own ? own.section
                           : appShortcuts.entries.length > 0 ? root.lastAppName : ""
            const essentialsTitle = i18nc("@title section of the most useful desktop shortcuts", "Essentials")

            // Desktop keys, to spot app keys that never reach the app: the desktop
            // shortcut is caught first.
            const globalByKey = {}
            for (const e of shortcuts.entries)
                for (const k of e.keys) (globalByKey[k] = globalByKey[k] || []).push(e.name)

            // Why a row cannot be run from the list ("" = it can). The key always works.
            const irreversible = i18n("Press its key to use it. It cannot be run from here: its effect cannot be undone.")
            const onSelection = i18n("Press its key in the window to use it. It cannot be run from here: it acts on what is selected there, which cannot be seen from here.")
            const severalWindows = i18n("Several %1 windows are open: press the key in the window you want.", root.lastAppName)
            const unavailable = i18n("Not available right now in %1.", root.lastAppName)

            const rows = []
            let count = shortcuts.conflictCount
            for (const e of shortcuts.entries) {
                const inApp = !!own && e.component === appComponent
                const row = { kind: "desktop", rank: inApp ? -2 : e.rank, order: 0,
                              section: inApp ? appTitle : e.section, name: e.name,
                              keys: e.keys, conflicts: e.conflicts.length,
                              tip: e.conflicts.length ? i18n("Same key as: %1", e.conflicts.join(", ")) : "",
                              hay: e.componentName, path: e.path, actionId: e.action, sheetTip: "",
                              component: e.component, service: "",
                              blockedTip: e.blocked ? irreversible : "",
                              pinnedBehaviour: e.pinnedBehaviour, needsWindow: e.needsWindow }
                rows.push(row)
                // Essentials: the same row again, at the top (a summary, hence a copy).
                const order = Essentials.essentialIndex(e.component, e.action)
                if (order >= 0 && words.length === 0)
                    rows.push(Object.assign({}, row, { rank: -1, order: order, section: essentialsTitle }))
            }
            for (const e of appShortcuts.entries) {
                const takenBy = [].concat(...e.keys.map(k => globalByKey[k] || []))
                if (takenBy.length) count++
                rows.push({ kind: "app", rank: -2, order: 0, section: appTitle, name: e.name,
                            keys: e.keys, conflicts: takenBy.length,
                            tip: takenBy.length ? i18n("Taken by the desktop shortcut: %1", takenBy.join(", ")) : "",
                            hay: root.lastAppName, path: e.path, actionId: "", sheetTip: "",
                            component: "", service: e.service,
                            blockedTip: e.blocked ? onSelection
                                      : appShortcuts.ambiguous ? severalWindows
                                      : !e.enabled ? unavailable : "",
                            // Triggered over D-Bus in the app: the focus does not matter.
                            pinnedBehaviour: "none", needsWindow: false })
            }
            // Sheets: the active app's at the top, the others' only for a search, at the end.
            // No conflict is looked for: these keys only act in their own application.
            // Nor are they listed by the "N conflicts" button (Meld has a "Next Conflict").
            const onlyConflicts = words.join(" ") === conflictWord
            for (const sheet of root.sheets) {
                if (onlyConflicts) break
                if (sheet !== activeSheet && words.length === 0) continue
                const tip = i18n("Default shortcut of %1, from a list built into this widget: a change made in %1 is not seen here. Press the key in %1 to use it.", sheet.name)
                for (const e of sheet.entries)
                    rows.push({ kind: "sheet", rank: sheet === activeSheet ? -2 : 1000, order: 0,
                                section: sheetTitle(sheet), name: e.name, keys: e.keys,
                                conflicts: 0, tip: "", hay: "", path: "", actionId: e.name,
                                component: "", service: "", blockedTip: "", sheetTip: tip,
                                pinnedBehaviour: "none", needsWindow: false })
            }
            // In the app's section, its desktop shortcuts ("Launch Dolphin") come first, then
            // the window's; Essentials keep their own order; the rest by name.
            rows.sort((a, b) => a.rank - b.rank
                                || a.section.localeCompare(b.section)
                                || (a.kind === b.kind ? 0 : a.kind === "desktop" ? -1 : 1)
                                || a.order - b.order
                                || Sorting.naturalCompare(a.name, b.name))

            shown.clear()
            for (const r of rows) {
                const hay = (r.name + " " + r.section + " " + r.hay + " " + r.keys.join(" ")
                             + (r.conflicts ? " " + conflictWord : "")).toLowerCase()
                if (!words.every(w => hay.includes(w))) continue
                // Role "actionId", not "action": that name is a final property of the
                // delegate's base type (QQuickAbstractButton) and cannot be shadowed.
                shown.append({ kind: r.kind, section: r.section, name: r.name,
                               keysText: r.keys.join("\n"), conflictTip: r.tip,
                               blockedTip: r.blockedTip, sheetTip: r.sheetTip,
                               path: r.path, actionId: r.actionId, component: r.component,
                               service: r.service, pinnedBehaviour: r.pinnedBehaviour,
                               needsWindow: r.needsWindow })
            }
            conflictCount = count
            appSection = appTitle
            let selected = -1
            if (!fromSearch && selectedKey !== "")
                for (let i = 0; i < shown.count && selected < 0; ++i)
                    if (rowKey(i) === selectedKey) selected = i
            list.currentIndex = selected >= 0 ? selected : shown.count > 0 ? 0 : -1
        }

        // Once both sources have answered after opening: back to the top (the active app's
        // section is there), whatever moved while the rows arrived.
        function scrollToTop() {
            if (!root.scrollPending || shortcuts.loading || appShortcuts.loading) return
            root.scrollPending = false
            if (search.text === "" && shown.count > 0)
                Qt.callLater(list.showIndex, 0)   // after the view has laid out the new rows
        }

        Connections {
            target: shortcuts
            function onEntriesChanged() { full.refilter(); full.scrollToTop() }
            function onLoadingChanged() { full.scrollToTop() }
        }
        Connections {
            target: appShortcuts
            function onEntriesChanged() { full.refilter(); full.scrollToTop() }
            function onLoadingChanged() { full.scrollToTop() }
        }
        Connections {
            target: root
            function onExpandedChanged() {
                if (!root.expanded) return
                if (!root.reopening) search.text = ""
                search.forceActiveFocus()
            }
        }

        function run(i) {
            if (i < 0 || i >= shown.count) return
            const e = shown.get(i)
            if (e.blockedTip !== "" || e.kind === "sheet") { list.explain(i); return }
            const kind = e.kind, path = e.path, actionId = e.actionId, service = e.service
            root.runLater(() => kind === "app" ? appShortcuts.trigger(service, path)
                                               : shortcuts.invoke(path, actionId),
                          e.pinnedBehaviour, e.needsWindow)
        }

        header: PlasmaExtras.PlasmoidHeading {
            contentItem: RowLayout {
                spacing: Kirigami.Units.smallSpacing
                PlasmaExtras.SearchField {
                    id: search
                    Layout.fillWidth: true
                    placeholderText: i18n("Search actions and keys…")
                    onTextChanged: full.refilter(true)
                    // Enter runs the first result, the highlighted one (defaultIndex). Not
                    // currentIndex: hovering the list moves it, without a highlight while the
                    // focus is here. An empty search runs nothing.
                    Keys.onDownPressed: list.focusList()
                    Keys.onReturnPressed: if (text !== "") full.run(0)
                    Keys.onEnterPressed: if (text !== "") full.run(0)
                }
                // Click: show only the conflicting shortcuts (fills the search with the keyword).
                PlasmaComponents.ToolButton {
                    visible: full.conflictCount > 0
                    icon.name: "dialog-warning"
                    text: i18np("%1 conflict", "%1 conflicts", full.conflictCount)
                    onClicked: search.text = i18nc("@info search keyword", "conflict")
                    PlasmaComponents.ToolTip.text: i18n("Keys bound to more than one action. Click to list them.")
                    PlasmaComponents.ToolTip.visible: hovered
                }
                // How many rows match, only while searching.
                PlasmaComponents.Label {
                    visible: search.text !== ""
                    text: i18np("%1 result", "%1 results", shown.count)
                    opacity: 0.7
                }
                PlasmaComponents.ToolButton {
                    checkable: true
                    checked: root.pinned
                    icon.name: "window-pin"
                    display: PlasmaComponents.AbstractButton.IconOnly
                    // Plasma's own button (calendar, clipboard…): same words, same translation.
                    text: i18ndc("plasmashellprivateplugin", "@info:tooltip", "Keep Open")
                    onToggled: root.pinned = checked
                    Keys.onReturnPressed: animateClick()
                    Keys.onEnterPressed: animateClick()
                    PlasmaComponents.ToolTip.text: text
                    PlasmaComponents.ToolTip.visible: hovered
                }
            }
        }

        contentItem: ColumnLayout {
            spacing: 0

            ListModel { id: shown }

            // A native menu (its own window, like the desktop's right-click menu), not
            // PlasmaComponents.Menu: that one is drawn inside the popup, so it stayed open
            // when the popup closed (and showed up again with it), and left an empty strip
            // under its single item (both seen 06/12).
            PlasmaExtras.Menu {
                id: rowMenu
                onStatusChanged: if (status === PlasmaExtras.Menu.Closed) list.menuIndex = -1
                property bool forApp: false
                property string component
                // Copied when the menu opens: if the active app changes before the click
                // (pinned popup), the dialog must still be the one of the row's app.
                property string service
                property string configurePath
                PlasmaExtras.MenuItem {
                    icon: "configure-shortcuts"
                    text: i18n("Change Shortcut…")
                    // App row: the app's own "Configure Keyboard Shortcuts…" dialog (if any).
                    enabled: !rowMenu.forApp || rowMenu.configurePath !== ""
                    onClicked: {
                        if (rowMenu.forApp) {
                            const service = rowMenu.service, path = rowMenu.configurePath
                            root.runLater(() => appShortcuts.trigger(service, path))
                        } else {
                            root.changeDesktopShortcut(rowMenu.component)
                        }
                    }
                }
            }

            // The remembered application publishes no shortcut of its own (Firefox, GTK,
            // Electron, or a KDE app that publishes none): say so, else the widget looks broken.
            // If it did not answer in time (frozen app, given up after 5 s: dbusqueue.js), say
            // that instead, also when part of its shortcuts were read before it froze.
            Kirigami.InlineMessage {
                Layout.fillWidth: true
                Layout.margins: Kirigami.Units.smallSpacing
                type: appShortcuts.notAnswering ? Kirigami.MessageType.Warning
                                                : Kirigami.MessageType.Information
                visible: root.lastPid > 0 && root.lastAppName !== "" && !appShortcuts.loading
                         && (appShortcuts.notAnswering
                             || (appShortcuts.entries.length === 0 && !root.activeSheet))
                         && search.text === ""
                text: appShortcuts.notAnswering
                      ? i18n("%1 did not answer in time: its own shortcuts may be missing.", root.lastAppName)
                      : i18n("%1 does not share its own shortcuts: only the desktop shortcuts are listed.", root.lastAppName)
                actions: Kirigami.Action {
                    visible: !appShortcuts.notAnswering
                    icon.name: "internet-services"
                    text: i18nc("@action:button opens a web page", "Request a List…")
                    tooltip: i18n("Ask on GitHub for the shortcuts of %1 to be added to the widget", root.lastAppName)
                    onTriggered: Qt.openUrlExternally(Request.requestUrl(root.lastAppName, root.lastAppId))
                }
            }

            ShortcutList {
                id: list
                Layout.fillWidth: true
                Layout.fillHeight: true
                model: shown
                loading: shortcuts.loading
                activeSection: full.appSection
                defaultIndex: search.activeFocus && search.text !== "" && shown.count > 0 ? 0 : -1
                emptyIcon: shortcuts.error ? "dialog-error" : "search"
                emptyText: shortcuts.error ? i18n("Could not read the shortcuts")
                                           : i18n("No matching shortcut")
                emptyExplanation: shortcuts.error
                onActivated: i => full.run(i)
                onMenuRequested: (i, from, at) => {
                    const e = shown.get(i)
                    if (e.kind === "sheet") return    // nothing here can change its shortcut
                    rowMenu.forApp = e.kind === "app"
                    rowMenu.component = e.component
                    rowMenu.service = appShortcuts.service
                    rowMenu.configurePath = appShortcuts.configurePath
                    rowMenu.visualParent = from
                    list.menuIndex = i
                    rowMenu.open(at.x, at.y)
                }
                onLeaveUp: search.forceActiveFocus()
                onTyped: t => { search.forceActiveFocus(); search.insert(search.cursorPosition, t) }
            }
        }
    }
}
