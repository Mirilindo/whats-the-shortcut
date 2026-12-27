#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 Mirilindo
# SPDX-License-Identifier: GPL-3.0-or-later
# Translations of the widget: ./translate/build.sh
#   1. extracts the texts from package/contents/ui into translate/template.pot
#   2. adds the new texts to each translate/<lang>.po (msgmerge: existing ones are kept)
#   3. compiles each .po into package/contents/locale/<lang>/LC_MESSAGES/<domain>.mo
# Plasma loads the catalogue named "plasma_applet_<Id of metadata.json>" by itself.
set -euo pipefail
shopt -s nullglob
cd "$(dirname "$0")/.."

ID=io.github.mirilindo.whatstheshortcut
DOMAIN="plasma_applet_$ID"

xgettext --from-code=UTF-8 -L JavaScript --sort-by-file \
    -ki18n:1 -ki18nc:1c,2 -ki18np:1,2 -ki18ncp:1c,2,3 \
    --package-name="What's the Shortcut?" --package-version="$(sed -n 's/.*"Version": "\(.*\)".*/\1/p' package/metadata.json)" \
    -o translate/template.pot $(grep -rlE --exclude-dir=.claude 'i18nc?p?\(' package/contents/config package/contents/ui | sort)
# Only the files that call i18n: xgettext's parser trips on some regex literals
# (AppShortcuts.qml once warned "unterminated string literal" on /<node name="…"/).
echo "Template: $(( $(grep -c '^msgid "' translate/template.pot) - 1 )) texts"

for po in translate/*.po; do
    lang=$(basename "$po" .po)
    msgmerge --quiet --update --backup=none "$po" translate/template.pot
    out="package/contents/locale/$lang/LC_MESSAGES"
    mkdir -p "$out"
    echo -n "$lang: "
    msgfmt --check --statistics -o "$out/$DOMAIN.mo" "$po"
done
