import hashlib,io,json,os,subprocess,sys,tempfile,zipfile
from pathlib import Path
p=Path(sys.argv[1])
with tempfile.TemporaryDirectory() as d:
    root=Path(d)
    with zipfile.ZipFile(p) as z:
        assert z.testzip() is None
        assert {n.split('/')[0] for n in z.namelist()}=={'r36sportsbrstore','update_manifest.json','R36S PORTS BR STORE.sh'}
        m=json.loads(z.read('update_manifest.json'))
        assert set(z.namelist())=={'update_manifest.json'}|{f['path'] for f in m['files']}
        for f in m['files']:
            b=z.read(f['path']);assert hashlib.sha256(b).hexdigest()==f['sha256'] and len(b)==f['size']
        app=root/'r36sportsbrstore'
        markers=['conf/love/r36sportsbrstore/installed.json','conf/love/r36sportsbrstore/download_stats_pending.json','tmp/job_old/download.zip.part','update/old.zip','logs/log.txt','backups/old']
        for n in markers:
            path=app/n;path.parent.mkdir(parents=True,exist_ok=True);path.write_text('preserve')
        other=root/'r36sportsbrstore_experimental/conf/ota-experimental.auth';other.parent.mkdir(parents=True);other.write_text('test-only')
        z.extractall(root)
        for n in markers:assert (app/n).read_text()=='preserve'
        assert other.read_text()=='test-only'
        for l in (app/'runtime-files.sha256').read_text().splitlines():
            h,n=l.split('  ',1);assert hashlib.sha256((app/n).read_bytes()).hexdigest()==h
        for sh in root.rglob('*.sh'):subprocess.run(['bash','-n',str(sh)],check=True)
        with zipfile.ZipFile(app/'game.love') as l:
            assert l.testzip() is None
            l.extractall(root/'lua')
    lua=root/'lua'
    # texlua is Lua 5.3; use loadfile for syntax and actual Lua validation.
    test=root/'test.lua'
    test.write_text('''
local dir=arg[1]
package.path=dir.."/?.lua;"..dir.."/?/init.lua;"..package.path
local function stub(name,value) package.loaded[name]=value or {} end
stub("lib.i18n",{L=function(s)return s end})
stub("config",{OTA_ENABLED=true,UPDATE_URL="https://raw.githubusercontent.com/JammesPark/R36S-PORTS-BR-STORE-UPDATES/main/update.json"})
stub("lib.util");stub("core.fetcher");stub("core.updater.manager")
local R=require("core.updater.rules")
local file=assert(io.open(arg[2],"rb"));local raw=file:read("*a");file:close()
assert(R.parse_manifest(raw))
assert(R.compat(assert(R.parse_manifest(raw)),"0.7.2"))
assert(not R.compat(assert(R.parse_manifest(raw)),"0.7.3"))
assert(not R.check_path("r36sportsbrstore/conf/test"))
assert(not R.check_path("r36sportsbrstore_experimental/game.love"))
assert(not R.valid_version("0.7.2-exp.113"))
local U=require("core.update")
local j=require("lib.json")
local doc={enabled=true,channel="official",app_id="r36sportsbrstore",version="0.7.3",url="https://github.com/JammesPark/test/releases/download/v0.7.3/full.zip",size=1200,sha256=string.rep("a",64)}
assert(U.validate_feed(j.encode(doc)))
for _,key in ipairs({"sha256","size","enabled","app_id","channel","url","version"}) do
 local v=doc[key];doc[key]=nil;assert(not U.validate_feed(j.encode(doc)),key);doc[key]=v
end
doc.status="suspended";assert(not U.validate_feed(j.encode(doc)));doc.status=nil
doc.url="https://evil.com@github.com/full.zip";assert(not U.validate_feed(j.encode(doc)))
assert(U.source_url():match("main/update.json$"))
print("Official feed, package rules and compatibility OK")
''')
    syntax=root/'syntax.lua';syntax.write_text('for i=1,#arg do assert(loadfile(arg[i]),arg[i]) end')
    engine=os.environ.get('LUA','texlua')
    files=list(lua.rglob('*.lua'))
    # include compile error from loadfile
    for a in range(0,len(files),80):subprocess.run([engine,str(syntax),*map(str,files[a:a+80])],check=True)
    subprocess.run([engine,str(test),str(lua),str(root/'update_manifest.json')],check=True)
    save=root/'save';save.mkdir()
    subprocess.run([engine,str(Path(__file__).with_name('test_migration.lua')),str(lua),str(save)],check=True)
    lab=root/'lab';(lab/'ports/r36sportsbrstore/tmp').mkdir(parents=True)
    (lab/'ports/r36sportsbrstore/game.love').write_bytes(b'previous-version')
    (lab/'ports/r36sportsbrstore/conf').mkdir()
    (lab/'ports/r36sportsbrstore/conf/test').write_bytes(b'keep')
    subprocess.run([engine,str(Path(__file__).with_name('test_ota_worker.lua')),str(lua),str(lab),str(p.resolve()),hashlib.sha256(p.read_bytes()).hexdigest()],check=True)
    assert (lab/'ports/r36sportsbrstore/game.love').read_bytes()==b'previous-version'
    assert (lab/'ports/r36sportsbrstore/conf/test').read_bytes()==b'keep'
    print(f'{len(files)} Lua files, shell syntax, checksums, 3 roots and overlay markers OK')
