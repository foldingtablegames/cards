# Folding Table brand assets (approved December 2026)

Project name: **Folding Table Games**. App name: **Folding Table**.
See `png/brand-sheet.png` for the full sheet.

## Mark
A folding card table seen side-on: a Table Red tabletop over crossed Ink legs, on a 72 × 54 unit box.
Strokes are 10 units. Keep 18 units of clear space. Below 48 px use `favicon` (15-unit strokes).

## Palette
| Name | Hex | Use |
|---|---|---|
| Ink | `#1F1E1C` | Text, mark, primary UI |
| Paper | `#F1EEE7` | Main background |
| Chalk | `#FAF8F4` | Cards, raised surfaces |
| Stone | `#D9D4CA` | Rules, borders, dividers |
| Graphite | `#6E6B65` | Secondary text |
| Table Red | `#A9554A` | Accent (the tabletop) |
| Felt | `#5A6B5F` | Play surface, quiet fills |

```dart
// Folding Table palette
const ink = Color(0xFF1F1E1C);
const paper = Color(0xFFF1EEE7);
const chalk = Color(0xFFFAF8F4);
const stone = Color(0xFFD9D4CA);
const graphite = Color(0xFF6E6B65);
const tableRed = Color(0xFFA9554A);
const felt = Color(0xFF5A6B5F);
```

## Type
- Display and logo: Inter Tight Semibold, −2% tracking, sentence case, flush left.
- UI and body: Inter Regular / Medium.
- Both are SIL Open Font License (add to CREDITS.md if bundled).

## Files
- `svg/` and `png/`: `mark-*`, `logo-app-horizontal-*` (Folding / Table), `logo-project-horizontal-*` and `logo-project-stacked-*` (with "Games"), `wordmark-*`. Each in `light`, `dark` (for Ink grounds), `mono` and `mono-paper`. Logo text is outlined, so no font is needed.
- App icons: `icon-light-{180,192,512,1024}` (default), `icon-dark-*`, `icon-maskable-{192,512}`, `favicon-{16,32,48}.png`, `favicon.ico`.
- `social-card-1200x630.png`: Open Graph / link preview.
- `source/`: the Python scripts that generate everything (fonttools, uharfbuzz, resvg-py, Inter from @fontsource).

## Flutter web mapping
`app/web/favicon.png` ← `favicon-32.png`; `app/web/icons/Icon-192.png` / `Icon-512.png` ← `icon-light-192/512`;
`Icon-maskable-192.png` / `Icon-maskable-512.png` ← `icon-maskable-192/512`. Manifest `background_color` and `theme_color`: `#F1EEE7`.

## Regenerating
```sh
cd assets/brand/source
pip install -r requirements.txt brotli
./fetch_fonts.sh          # Inter + Inter Tight into ./fonts (git-ignored)
python3 build.py ..       # logos, marks, icons, colors.json
python3 sheet.py ..       # social card and brand sheet
```
The app's copies (web icons, favicon, Android mipmaps, iOS AppIcon) are made from these files; re-copy them after a rebuild.
