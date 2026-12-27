// SPDX-FileCopyrightText: 2026 Mirilindo
// SPDX-License-Identifier: GPL-3.0-or-later

// Settings page: which applications have a built-in list, and how to ask for another one.
// Nothing is stored here.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kcmutils as KCM
import org.kde.kirigami as Kirigami
import "request.js" as Request
import "sheets.js" as Sheets
import "sorting.js" as Sorting

KCM.SimpleKCM {
    ColumnLayout {
        spacing: Kirigami.Units.largeSpacing

        QQC2.Label {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: i18n("Most KDE applications share their shortcuts with the widget. The applications below do not, so the widget has a built-in list for them:")
        }
        QQC2.Label {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            textFormat: Text.PlainText
            text: Sheets.allSheets(name => name).map(s => s.name).sort(Sorting.naturalCompare).join(", ")
        }
        QQC2.Label {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: i18n("Is an application you use missing? You can ask for it on GitHub (an account is needed).")
        }
        QQC2.Button {
            icon.name: "internet-services"
            text: i18nc("@action:button opens a web page", "Request an Application…")
            onClicked: Qt.openUrlExternally(Request.requestUrl("", ""))
        }
    }
}
