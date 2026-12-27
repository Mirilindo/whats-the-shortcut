// SPDX-FileCopyrightText: 2026 Mirilindo
// SPDX-License-Identifier: GPL-3.0-or-later

import org.kde.plasma.configuration

ConfigModel {
    ConfigCategory {
        name: i18nc("@title settings page: applications with a built-in list of shortcuts", "Applications")
        icon: "applications-all"
        source: "ConfigApplications.qml"
    }
}
