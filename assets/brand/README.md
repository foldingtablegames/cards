# Folding Table brand assets

Project: **Folding Table Games** · App: **Folding Table** · Approved by Steve on 2026-12-16.
`brand-sheet.png` is the one-page guide.

## Mark
A folding card table seen side-on: a Table Red tabletop over crossed legs in Ink, on a 72 × 54 unit box.
Strokes are 10 units. Keep 18 units of clear space. Below 48 px use the heavier favicon cut (15-unit strokes).
The legs are Ink, or Paper on dark grounds. Never make them red.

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

## Type
- Display and logo: Inter Tight Semibold, −2% tracking, sentence case, flush left.
- UI and body: Inter Regular and Medium.
- Both use the SIL Open Font License (`fonts/OFL-*.txt`). Add them to CREDITS.md if bundled.

## Folders
| Path | Contents |
|---|---|
| `logo/svg`, `logo/png` | `mark-*`, `logo-app-horizontal-*` (Folding / Table), `logo-project-horizontal-*` and `logo-project-stacked-*` (with "Games"), `wordmark-app-*`, `wordmark-project-*`. Each comes in `light`, `dark` (for Ink grounds), `mono` and `mono-paper`. The logo text is outlined, so no font is needed. |
| `icons/web` | `favicon.ico` (16/32/48), `favicon.svg`, `favicon-{16,32,48}.png`, `apple-touch-icon.png`, `Icon-{192,512}.png`, `Icon-maskable-{192,512}.png`, `safari-pinned-tab.svg`, `manifest.json` (name, colors, icons) |
| `icons/android` | `mipmap-*/ic_launcher.png` (legacy), plus `ic_launcher_foreground.png` and `ic_launcher_monochrome.png` for adaptive and themed icons. The background color is `#F1EEE7`. |
| `icons/ios/AppIcon.appiconset` | Drop-in replacement for `ios/Runner/Assets.xcassets/AppIcon.appiconset` (no alpha) |
| `icons/macos/AppIcon.appiconset` | Drop-in replacement for `macos/Runner/Assets.xcassets/AppIcon.appiconset` (rounded plate per the macOS grid) |
| `icons/windows/app_icon.ico` | Replaces `windows/runner/resources/app_icon.ico` (16 to 256 px, with hand-weighted small sizes) |
| `icons/linux` | `folding-table-{64,128,256,512}.png` |
| `banners` | `social-card-1200x630.png` (Open Graph), `github-social-preview-1280x640.png`, `readme-header-{light,dark}.png` |
| `fonts` | Inter 400/500/600 and Inter Tight 400/600, Latin subset, as TTF (Flutter) and WOFF2 (web), plus licenses |
| `tokens` | `colors.json`, `colors.css` (CSS custom properties), `brand_colors.dart` (a `BrandColors` class) |
| `source` | The Python scripts that generated everything: `build.py`, then `sheet.py`, then `extras.py`. They need fonttools, uharfbuzz, resvg-py, Pillow and @fontsource Inter. The font paths are hard-coded to `/tmp/brand/fonts`. |

## Flutter web mapping
Copy `icons/web/favicon.png` (use `favicon-32.png`), `Icon-*.png` and `Icon-maskable-*.png` into `app/web/` and `app/web/icons/`.
Merge `name`, `short_name`, `description`, `background_color` and `theme_color` from `icons/web/manifest.json` into `app/web/manifest.json`.
