// SPDX-FileCopyrightText: 2026 Mirilindo
// SPDX-License-Identifier: GPL-3.0-or-later

// The list of shortcuts, with its empty and loading states.
// Model roles used here: name, keysText (alternatives separated by "\n"), conflictTip
// ("" = no conflict), blockedTip ("" = can be run), sheetTip ("" = not a row of a built-in
// sheet, which is only a reminder and cannot be run), section. Other roles stay
// available via model.get(i).
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami

ColumnLayout {
    id: column

    property alias model: list.model
    property alias currentIndex: list.currentIndex
    property bool loading: false
    // Section of the active application: its header gets an "Active Window" label.
    property string activeSection: ""
    // Row that Enter in the search field would run: highlighted although the focus is in
    // the search field (-1 = none).
    property int defaultIndex: -1
    // Row whose right-click menu is open (-1 = none): the menu takes the focus and the
    // hover, so without this the row would lose its highlight while its menu is shown.
    property int menuIndex: -1
    // Shown when the list is empty.
    property string emptyIcon: "search"
    property string emptyText
    property string emptyExplanation

    signal activated(int index)          // click or Enter: run the action
    signal menuRequested(int index, Item from, point at)   // right-click or Menu key; `at` in `from`
    signal leaveUp()                     // Up on the first row: back to the search field
    signal typed(string text)            // a letter typed in the list: for the search field

    function focusList() {
        list.forceActiveFocus()
        if (list.currentIndex < 0 && list.count > 0) list.currentIndex = 0
    }
    // Scrolls so that row `i` (and its section header, if it starts a section) is at the
    // top, and selects it.
    function showIndex(i) {
        list.currentIndex = i
        list.positionViewAtIndex(i, ListView.Beginning)
    }

    // Enter on a row that cannot be run: shows why, as a click does.
    function explain(i) {
        list.positionViewAtIndex(i, ListView.Contain)
        const item = list.itemAtIndex(i)
        if (item) item.explain()
    }

    spacing: Kirigami.Units.smallSpacing

    PlasmaComponents.ScrollView {
        Layout.fillWidth: true
        Layout.fillHeight: true
        // Vertical only, as Plasma's own lists: a horizontal scroll bar showed up (seen 06/12).
        // A long action name is elided instead (full name in the row's tooltip).
        PlasmaComponents.ScrollBar.horizontal.policy: PlasmaComponents.ScrollBar.AlwaysOff

        ListView {
            id: list
            clip: true
            keyNavigationWraps: false
            flickableDirection: Flickable.VerticalFlick
            highlightMoveDuration: 0
            currentIndex: -1
            activeFocusOnTab: true
            leftMargin: Kirigami.Units.largeSpacing
            rightMargin: Kirigami.Units.largeSpacing
            section.property: "section"
            section.criteria: ViewSection.FullString
            // Headers scroll with the rows, as in Plasma's own lists. Not sticky: a sticky header
            // needs an opaque background, which clashes with the translucent popup (tried 06/12).
            section.labelPositioning: ViewSection.InlineLabels
            section.delegate: PlasmaExtras.ListSectionHeader {
                required property string section
                width: ListView.view.width - ListView.view.leftMargin - ListView.view.rightMargin
                label: section
                PlasmaComponents.Label {
                    visible: section === column.activeSection
                    text: i18nc("@info label next to the section of the active application", "Active Window")
                    font: Kirigami.Theme.smallFont
                    opacity: 0.7
                }
            }
            Keys.onReturnPressed: if (currentIndex >= 0) column.activated(currentIndex)
            Keys.onEnterPressed: if (currentIndex >= 0) column.activated(currentIndex)
            Keys.onMenuPressed: if (currentIndex >= 0 && currentItem)
                column.menuRequested(currentIndex, currentItem, Qt.point(Kirigami.Units.gridUnit, currentItem.height))
            Keys.onUpPressed: currentIndex > 0 ? decrementCurrentIndex() : column.leaveUp()
            Keys.onPressed: event => {
                const rowHeight = currentItem ? currentItem.height : Kirigami.Units.gridUnit * 2
                const page = Math.max(1, Math.floor(height / rowHeight))
                if (event.key === Qt.Key_PageDown) currentIndex = Math.min(count - 1, currentIndex + page)
                else if (event.key === Qt.Key_PageUp) currentIndex = Math.max(0, currentIndex - page)
                else if (event.key === Qt.Key_Home) currentIndex = 0
                else if (event.key === Qt.Key_End) currentIndex = count - 1
                // A letter: the user wants to search, send it to the search field.
                else if (event.text.trim() !== ""
                         && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)))
                    column.typed(event.text)
                else return
                event.accepted = true
            }

            delegate: PlasmaComponents.ItemDelegate {
                id: row
                required property int index
                required property string name
                required property string keysText
                required property string conflictTip
                required property string blockedTip     // "" = can be run from the list
                required property string sheetTip       // built-in sheet: a reminder, never run
                width: ListView.view.width - ListView.view.leftMargin - ListView.view.rightMargin
                readonly property bool keyboardCurrent: ListView.isCurrentItem && list.activeFocus
                highlighted: keyboardCurrent || index === column.defaultIndex || index === column.menuIndex
                hoverEnabled: true
                onHoveredChanged: if (hovered) list.currentIndex = index

                // Not displayed (contentItem is replaced) but read by screen readers.
                text: row.name
                Accessible.name: row.name
                Accessible.description: [
                    row.keysText.split("\n").join(" " + i18nc("@info:accessible between two alternative shortcuts", "or") + " "),
                    row.blockedTip, row.sheetTip, row.conflictTip].filter(s => s).join(". ")

                // Why the row is locked, what it conflicts with, the full name when cut:
                // on hover, on the keyboard-selected row, and right away on a click on a
                // locked row (a click that does nothing must say why).
                readonly property string tip: [nameLabel.truncated ? row.name : "", row.blockedTip, row.sheetTip, row.conflictTip]
                                              .filter(s => s).join("\n\n")
                property bool clickedLocked: false
                function explain() { clickedLocked = true; lockedTipTimer.restart() }
                PlasmaComponents.ToolTip.text: row.tip
                PlasmaComponents.ToolTip.delay: clickedLocked ? 0 : Kirigami.Units.toolTipDelay
                PlasmaComponents.ToolTip.visible: row.tip !== "" && (row.hovered || row.keyboardCurrent || row.clickedLocked)
                onClicked: {
                    if (row.blockedTip !== "" || row.sheetTip !== "") row.explain()
                    else column.activated(index)
                }
                Timer { id: lockedTipTimer; interval: 4000; onTriggered: row.clickedLocked = false }

                TapHandler {
                    acceptedButtons: Qt.RightButton
                    onTapped: (eventPoint, button) => column.menuRequested(row.index, row, eventPoint.position)
                }

                contentItem: RowLayout {
                    spacing: Kirigami.Units.largeSpacing
                    PlasmaComponents.Label {
                        id: nameLabel
                        text: row.name
                        // Names come from other programs: never read them as HTML.
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        opacity: row.blockedTip !== "" ? 0.7 : 1
                        Layout.fillWidth: true
                        Layout.minimumWidth: Kirigami.Units.gridUnit * 8
                    }
                    // Not runnable from here (safety.js): the reason is in the row's tooltip.
                    Kirigami.Icon {
                        visible: row.blockedTip !== ""
                        source: "object-locked"
                        implicitWidth: Kirigami.Units.iconSizes.small
                        implicitHeight: Kirigami.Units.iconSizes.small
                    }
                    // Key also used elsewhere: details in the row's tooltip.
                    Kirigami.Icon {
                        visible: row.conflictTip !== ""
                        source: "dialog-warning"
                        implicitWidth: Kirigami.Units.iconSizes.small
                        implicitHeight: Kirigami.Units.iconSizes.small
                    }
                    // One group per alternative shortcut, separated by a slash.
                    Repeater {
                        model: row.keysText.split("\n")
                        delegate: RowLayout {
                            id: alternative
                            required property string modelData
                            required property int index
                            spacing: Kirigami.Units.smallSpacing
                            PlasmaComponents.Label {
                                visible: alternative.index > 0
                                text: "/"
                                font: Kirigami.Theme.smallFont
                                opacity: 0.5
                            }
                            // A sequence "Ctrl+K, Ctrl+C" = steps separated by ", "
                            // ("Ctrl+Alt+," is one step: no space after its comma).
                            Repeater {
                                model: alternative.modelData.split(", ")
                                delegate: RowLayout {
                                    id: step
                                    required property string modelData
                                    required property int index
                                    spacing: Kirigami.Units.smallSpacing
                                    PlasmaComponents.Label {
                                        visible: step.index > 0
                                        text: ","
                                        font: Kirigami.Theme.smallFont
                                        opacity: 0.5
                                    }
                                    Repeater {
                                        // "Meta+Ctrl+Left" -> Meta, Ctrl, Left; "Ctrl++" -> Ctrl, +.
                                        model: step.modelData.split(/\+(?!$)/)
                                        delegate: KeyCap {
                                            required property string modelData
                                            text: modelData
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            PlasmaExtras.PlaceholderMessage {
                anchors.centerIn: parent
                width: parent.width - Kirigami.Units.gridUnit * 2
                visible: list.count === 0 && !column.loading
                iconName: column.emptyIcon
                text: column.emptyText
                explanation: column.emptyExplanation
            }
            PlasmaComponents.BusyIndicator {
                anchors.centerIn: parent
                visible: list.count === 0 && column.loading
                running: visible
            }
        }
    }
}
