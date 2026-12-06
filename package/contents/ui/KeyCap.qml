// SPDX-FileCopyrightText: 2026 Mirilindo
// SPDX-License-Identifier: GPL-3.0-or-later

// One key drawn as a keyboard key ("Ctrl", "Left", "F3"…).
import QtQuick
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami

Rectangle {
    property alias text: label.text

    implicitWidth: Math.max(label.implicitWidth + Kirigami.Units.smallSpacing * 3, implicitHeight)
    implicitHeight: label.implicitHeight + Kirigami.Units.smallSpacing
    radius: Kirigami.Units.cornerRadius
    color: Qt.alpha(Kirigami.Theme.textColor, 0.10)
    border.width: 1
    // 40 %: at 25 % the outline was barely visible in a light theme (1.66:1, review 3).
    border.color: Qt.alpha(Kirigami.Theme.textColor, 0.40)

    PlasmaComponents.Label {
        id: label
        anchors.centerIn: parent
        textFormat: Text.PlainText      // "<" is a key, not a tag
        font: Kirigami.Theme.smallFont
    }
}
