#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-only
set -euo pipefail
cd "$(dirname "$0")/.."
version=$1
tag="v$version"
commit=$(git rev-parse HEAD)
[[ -z "$(git status --porcelain)" && "$(git ls-remote origin refs/heads/main | cut -f1)" == "$commit" ]] ||
  { echo 'Start from a clean checkout of the published main branch.'; exit 1; }
[[ -n "${SIGN_ID:-}" ]] || { echo 'Set SIGN_ID to your Developer ID Application identity.'; exit 1; }
: "${NOTARY_PROFILE:?Set NOTARY_PROFILE to a notarytool Keychain profile}"
./scripts/build.sh "$version"
./scripts/test.sh "$version"
repo=$(gh repo view --json url --jq .url)
zip=Alloy-Performance-Toolkit.zip
cat > build/notes.md <<NOTES
**[Download the Mac installer]($repo/releases/download/$tag/$zip)** · Apple silicon · macOS 15+

The installer finds the newest complete Alloy 3.x DXMT engine for CrossOver 26.3. If you saw a missing **winemetal.so** error after Alloy setup, try this installer with your existing download.

1. [Set up NotProton, CrossOver 26.3 Rosetta and Alloy 3.x]($repo/blob/$tag/README.md#install).
2. Finish any games, wait for Steam Cloud to sync, and quit Steam.
3. Unzip the download, open **Alloy Performance Toolkit** and click **Install** or **Update**.
4. In Steam, open **Properties → Compatibility** for a game and select **NotProton 26.3 → Alloy DXMT**.

Reopen the installer to uninstall. No Terminal, compiler or Python required. The ZIP includes the plugin and helpers. Third-party apps and graphics libraries are installed separately.

NOTES
echo 'Signed with Developer ID and notarized by Apple. The installer includes the notarization ticket.' >> build/notes.md
gh release create "$tag" "build/$zip" "build/$zip.sha256" --draft --target "$commit" \
  --title "Alloy Performance Toolkit $version" --notes-file build/notes.md
git push origin "$commit:refs/tags/$tag"
