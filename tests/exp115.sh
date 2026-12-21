set -eu
d=$(mktemp -d)
trap 'rm -rf "$d"' EXIT
export RT_TEST="$d"
python3 - <<'PY'
import hashlib,zipfile,json,os
os.chdir(os.environ['RT_TEST'])
data=b'hsqs'+b'A'*100
open('demo.squashfs','wb').write(data)
with zipfile.ZipFile('test.zip','w') as z:z.writestr('libs/demo.squashfs',data)
json.dump({'utils':{'demo.squashfs':{'size':len(data),'md5':hashlib.md5(data).hexdigest()}}},open('index','w'))
json.dump({'assets':[{'browser_download_url':'https://github.com/PortsMaster/PortMaster-New/releases/download/tag/'+p,'size':os.stat(p).st_size,'digest':'sha256:'+hashlib.sha256(open(p,'rb').read()).hexdigest()} for p in ['test.zip','demo.squashfs']]},open('release','w'))
PY
cat > "$d/fetch" <<'SH'
set -eu
src="$RT_TEST/$(basename "$2")"
case "$1" in
 idle) exit 0;;
 head) stat -c%s "$src"; exit 0;;
esac
case "$2" in
 index) cp "$RT_TEST/index" "$3";;
 *releases/tags/tag) cp "$RT_TEST/release" "$3";;
 *)
 test "$8" = persistent && test "$9" = guarded
 test "$FETCH_ARIA_SIZE" = "$(stat -c%s "$src")"
 test "$FETCH_ARIA_SHA256" = "$(sha256sum "$src" | cut -d ' ' -f1)"
 if [ ! -s "$3" ]; then
   head -c 10 "$src" > "$3"
   for i in $(seq 1 100); do
     if test -f "$4.stop"; then echo 143 > "$5"; exit 143; fi
     sleep .03
   done
   exit 1
 fi
 test "$(stat -c%s "$3")" = 10
 tail -c +11 "$src" >> "$3";;
esac
echo 0 > "$5"
SH
lua=$(command -v lua5.4 || command -v texlua)
"$lua" tests/test_exp115.lua "$d"
