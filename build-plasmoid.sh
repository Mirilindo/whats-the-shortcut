#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 Mirilindo
# SPDX-License-Identifier: GPL-3.0-or-later
# Builds whats-the-shortcut-<version>.plasmoid (the file uploaded to the KDE Store) from
# package/, with the LICENSE (the .plasmoid is the source code: GPL v3 § 4) and without the
# working folders a plain zip would take along (.claude/).
set -euo pipefail
cd "$(dirname "$0")"
VERSION=$(sed -n 's/.*"Version": "\(.*\)".*/\1/p' package/metadata.json)
OUT="$PWD/whats-the-shortcut-$VERSION.plasmoid"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT        # only the temporary folder created just above
cp -r package/. "$TMP/"
cp LICENSE "$TMP/"
find "$TMP" -name .claude -prune -exec rm -rf {} +
rm -f "$OUT"                     # the previous build of the same version
# --format zip: without it bsdtar writes a tar archive, whatever the file extension.
(cd "$TMP" && bsdtar --format zip -cf "$OUT" metadata.json LICENSE contents)
echo "Built $OUT"
bsdtar -tf "$OUT"
