#!/bin/bash
# Instalace aplikace NAME jedním příkazem z Terminálu (macOS):
#
#   curl -fsSL https://raw.githubusercontent.com/matejfendrich-svg/NAME/v1.0.0/scripts/install.sh | bash
#
# Stáhne vydanou verzi z GitHub Releases, odstraní karanténu, ověří podpis
# a nainstaluje NAME.app do /Applications.
set -euo pipefail

REPO="matejfendrich-svg/NAME"
BRANCH="vibe/name-app-aaf646"
VERSION="${NAME_VERSION:-v1.0.0}"
ASSET="NAME-${VERSION#v}.zip"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

echo "==> Stahuji NAME ${VERSION} (${ASSET})…"
# 1) GitHub Releases (pokud release existuje), 2) fallback: dist/ v repozitáři na větvi
CANDIDATES=(
    "https://github.com/${REPO}/releases/download/${VERSION}/${ASSET}"
    "https://raw.githubusercontent.com/${REPO}/${BRANCH}/dist/${ASSET}"
)
ok=""
for url in "${CANDIDATES[@]}"; do
    if curl -fsSL "$url" -o "${TMP}/NAME.zip"; then
        ok="$url"
        break
    fi
done
if [ -z "$ok" ]; then
    echo "Chyba: ${ASSET} se nepodařilo stáhnout (vyzkoušené URL: ${CANDIDATES[*]})"
    exit 1
fi
echo "    staženo z: $ok"

echo "==> Rozbaluji…"
cd "$TMP"
unzip -q NAME.zip

# Odstranění karantény staženého souboru (ad-hoc podepsaný build stačí na vlastním Macu)
xattr -dr com.apple.quarantine NAME.app 2>/dev/null || true

echo "==> Kontroluji podpis…"
if codesign --verify --deep --strict NAME.app 2>/dev/null; then
    echo "    podpis OK"
else
    echo "    varování: podpis nebylo možné ověřit (spustíš přesto, viz Gatekeeper níže)"
fi

echo "==> Instaluji do /Applications…"
if ! cp -R NAME.app /Applications/ 2>/dev/null; then
    sudo cp -R NAME.app /Applications/
fi

echo
echo "Hotovo — NAME ${VERSION} je nainstalovaná."
echo "Spusť ji:  open /Applications/NAME.app   (nebo z Launchpadu)"
echo "Pokud Gatekeeper odmítne spuštění: pravý klik na NAME.app → Otevřít,"
echo "případně: xattr -dr com.apple.quarantine /Applications/NAME.app"
