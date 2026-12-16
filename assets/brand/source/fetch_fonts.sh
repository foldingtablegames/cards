#!/bin/sh
# Downloads Inter and Inter Tight (SIL Open Font License) from @fontsource on
# npm into ./fonts as .ttf, which build.py and sheet.py read.
set -e
cd "$(dirname "$0")"
mkdir -p fonts
tmp=$(mktemp -d)
for pkg in inter inter-tight; do
  (cd "$tmp" && npm pack "@fontsource/$pkg@5" --silent >/dev/null && tar xzf fontsource-$pkg-*.tgz && mv package "$pkg")
done
python3 - "$tmp" <<'PY'
import sys, glob, os
from fontTools.ttLib import TTFont
tmp = sys.argv[1]
for name in ['inter-latin-400-normal', 'inter-latin-500-normal', 'inter-latin-600-normal',
             'inter-tight-latin-400-normal', 'inter-tight-latin-600-normal']:
    pkg = 'inter-tight' if name.startswith('inter-tight') else 'inter'
    f = TTFont(f'{tmp}/{pkg}/files/{name}.woff2')
    f.flavor = None
    f.save(f'fonts/{name}.ttf')
    print('fonts/' + name + '.ttf')
PY
rm -rf "$tmp"
