# NAME

[![version](https://img.shields.io/github/v/tag/matejfendrich-svg/NAME?label=verze)](https://github.com/matejfendrich-svg/NAME/releases/tag/v1.0.0)

Pojmenováváč fotografií pro macOS — nativní SwiftUI aplikace, která hromadně přejmenovává
fotografie na disku podle jejich pořadí na timeline (např. `01 - Vylet_Praha.jpg`, `02 - Vylet_Praha.jpg`).
 Fotografie se nikdy neupravují — mění se výhradně názvy souborů.

## Funkce

- **Timeline** — vkládání fotek přetažením z Finderu, přes „Otevřít s…“ nebo tlačítkem „Přidat fotografie“;
  řazení přetahováním (drag-to-reorder se zobrazeným slotem), štítky s pořadovým číslem, odebrání přes „×“,
  tlačítko „Seřadit dle EXIF“.
- **Export** — celá timeline najednou (fluid grid), živý náhled názvů, konfigurace pojmenování
  (konstantní název, pozice čísla, formát čísla `1 / 01 / 001 / 0001 / I / A`, oddělovač, počáteční číslo),
  tabulka přejmenování s červeným zvýrazněním kolizí, přejmenování na místě nebo kopie do zvolené složky,
  undo po přejmenování.
- Černobílý design s vysokým kontrastem (jediná barva: červená `#D40000` pro chyby/kolize);
  v tmavém režimu macOS se paleta invertuje. Všechny ovládací prvky mají hover/pressed stavy (120–180 ms).
- Podporované formáty: JPEG, PNG, HEIC/HEIF, TIFF, WebP + RAW (CR2, CR3, ARW, NEF, DNG, ORF, RW2, RAF, PEF).
- App Sandbox, lokalizace čeština (`cs.lproj/Localizable.strings`), konfigurace pojmenování v UserDefaults.

## Technické požadavky

- Swift 5.9+, SwiftUI, macOS 13 Ventura+, architektura MVVM.
- Miniatury asynchronně přes ImageIO, přejmenování přes `FileManager.moveItem` (dvoufázově, aby šlo i v cyklu).

## Build

Otevři `NAME.xcodeproj` v Xcode 15+ a spusť target **NAME** (⌘R).

## Instalace na MacBook

### Jedním příkazem z Terminálu (doporučeno, vydáno jako Release v1.0.0)

```bash
curl -fsSL https://raw.githubusercontent.com/matejfendrich-svg/NAME/vibe/name-app-aaf646/scripts/install.sh | bash
```

Skript stáhne `NAME-1.0.0.zip` (z GitHub Releases, případně z `dist/` v repozitáři), odstraní
karanténu, ověří podpis a nainstaluje `NAME.app` do `/Applications`.
Aktuální vydání: tag [`v1.0.0`](https://github.com/matejfendrich-svg/NAME/releases/tag/v1.0.0).
Jiná verze: `NAME_VERSION=v1.0.0 curl -fsSL ... | bash` (viz `scripts/install.sh`).

### Varianta A — bez Xcode (hotový build z CI)

Na MacBooku stačí nainstalovaný GitHub CLI (`brew install gh`, pak `gh auth login`):

```bash
git clone https://github.com/matejfendrich-svg/NAME.git   # pokud už máš složku NAME, rovnou do ní
cd NAME && git checkout vibe/name-app-aaf646
make ci-app        # stáhne NAME.app z posledního zeleného CI běhu do build/ci/
sudo cp -R build/ci/NAME.app /Applications/
```

Nebo ručně: na stránce [PR #1](https://github.com/matejfendrich-svg/NAME/pull/1) → záložka **Checks** → běh `Build` → sekce **Artifacts** → stáhni `NAME-app`, rozbal a přetáhni `NAME.app` do `Applications`.

### Varianta B — build přímo na MacBooku (vyžaduje Xcode z App Storu)

```bash
git clone https://github.com/matejfendrich-svg/NAME.git
cd NAME && git checkout vibe/name-app-aaf646
sudo xcode-select --switch /Applications/Xcode.app/Contents/Developer   # po instalaci Xcode
make dmg        # sestaví Release, podepíše a vytvoří build/NAME.dmg
```

Pak otevři `build/NAME.dmg` a přetáhni **NAME.app** do `Applications`.
Případně jen aplikace bez DMG: `make app` → `build/NAME.zip` (přenes přes AirDrop/USB,
rozbal a přetáhni `NAME.app` do Applications). Skripty `scripts/build-app.sh` nejprve
zkusí běžný podpis přes Xcode; když není k dispozici vývojářský certifikát, použijí
ad-hoc podpis (`codesign -s -`), který stačí pro spuštění na vlastním Macu.

Poznámka ke Gatekeeperu: pokud by macOS při prvním spuštění hlásilo „pochází od
neidentifikovaného vývojáře“, klikni na aplikaci **pravým tlačítkem → Otevřít**,
případně v Terminálu: `xattr -dr com.apple.quarantine /Applications/NAME.app`.
Pro distribuci ostatním uživatelům je potřeba notarizace Apple Developer ID:
`make notarize` (viz `scripts/notarize.sh`).

CI: workflow `.github/workflows/build.yml` sestaví aplikaci na `macos-latest` runneru
a uloží `NAME.app` jako artifact ke stažení.

## Rozhodnutí nad rámec specifikace (sekce 11)

1. Tmavý režim: paleta se invertuje podle režimu systému.
2. RAW formáty: podporovány (CR2, CR3, ARW, NEF, DNG, ORF, RW2, RAF, PEF).
3. Přejmenování probíhá v původních složkách; navíc je režim „Kopie do vybrané složky“.
4. Jméno aplikace v menu baru: **NAME**.
5. Undo po přejmenování: ano („Vrátit přejmenování“).
6. Řazení podle EXIF data: ano, tlačítko „Seřadit dle EXIF“.
7. Ikona: jednoduchá černobílá (tři bílé sloupce rostoucí výšky na černém pozadí) v `Assets.xcassets`.

Další dokumentovaná rozhodnutí jsou přímo v komentářích v kódu (např. varianta oddělovače „spojovník“
vychází jako `" - "`, aby odpovídala příkladu `01 - Vylet_Praha.jpg` ze specifikace).

## Nové funkce (větev vibe/name-app-aaf646)

- **Obrazovka Import** (první segment dole, Cmd+1): import fotek přetažením/tlačítkem, výběr fotek klikem,
  přiřazení **barevné čáry (značky)** přes lištu nad výběrem, dvě zobrazení — klasická **mřížka** nebo
  **nekonečná plocha** (fotky volně přetahovatelné v prostoru, pozice se drží v relaci).
- **Timeline**: tlačítko **„Seskupit dle značky“** (fotky se seskupí podle barvy čáry vedle sebe),
  **zoom posuvníkem** (0,5–2,5×, také Cmd+= / Cmd+-).
- **Export jako timeline**: páska všech fotek s tlačítky **In/Out** — přejmenuje se jen úsek mezi nimi
  (řádky mimo rozsah jsou v tabulce ztlumené), náhled i tabulka se aktualizují v reálném čase.
- **Oprava bugu**: při prázdném názvu se v náhledu nezobrazuje „25 -.JPG“ (placeholder „Nazev"),
  miniatury jsou oříznuté (`.clipped()`) a názvy už nepřekrývají náhledy.

Pozn.: barevné značky jsou vědomá výjimka z černobílé palety specifikace (uživatel ji výslovně požaduje).
