set -eu
d=$(mktemp -d)
trap 'rm -rf "$d"' EXIT
python3 - "$d" <<'PY'
import sys,zipfile
d=sys.argv[1]
with zipfile.ZipFile(d+'/test.zip','w',zipfile.ZIP_DEFLATED) as z:
 z.writestr('libs/demo.squashfs',b'hsqs')
open(d+'/broken.zip','wb').write(b'PKbad')
PY
lua=$(command -v lua5.4 || command -v texlua)
"$lua" tests/test_exp114.lua "$d"
printf '#!/bin/sh\nexit 1\n' > "$d/python3"
printf '#!/bin/sh\n[ "$1" != "-Z1" ] || exit 1\nexec /usr/bin/unzip "$@"\n' > "$d/unzip"
chmod +x "$d/python3" "$d/unzip"
PATH="$d:$PATH" "$lua" tests/test_exp114.lua "$d"
