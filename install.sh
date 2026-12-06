#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 Mirilindo
# SPDX-License-Identifier: GPL-3.0-or-later
# Installs or upgrades the "What's the Shortcut?" widget (in ~/.local/share/plasma/plasmoids).
# Usage: ./install.sh          install, without touching plasmashell
#        ./install.sh --test   install, then open the widget alone in a window (plasmawindowed)
#        ./install.sh --reload install, then restart plasmashell (for the panel version)
set -euo pipefail

DIR="$(cd "$(dirname "$0")" && pwd)"
PKG="$DIR/package"
ID="io.github.mirilindo.whatstheshortcut"

echo ">> Installing/upgrading $ID"
# --upgrade fails ("not installed") on the first install: fall back to --install then.
if ! kpackagetool6 --type Plasma/Applet --upgrade "$PKG" >/dev/null 2>&1; then
    kpackagetool6 --type Plasma/Applet --install "$PKG"
fi

case "${1:-}" in
    --test)
        echo ">> Opening in a test window"
        setsid -f plasmawindowed "$ID" >/dev/null 2>&1
        ;;
    --reload)
        echo ">> Restarting plasmashell"
        kquitapp6 plasmashell 2>/dev/null || true
        sleep 1
        setsid -f kstart plasmashell >/dev/null 2>&1 || true
        ;;
esac
echo ">> Done."
