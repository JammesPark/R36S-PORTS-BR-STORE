import hashlib, json, os, pathlib, subprocess, sys, tempfile, zipfile
assert os.environ.get("GITHUB_ACTIONS")=="true"
full=pathlib.Path(sys.argv[1]).resolve()
digest=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
with tempfile.TemporaryDirectory() as tmp:
    root=pathlib.Path(tmp)
    ports=root/"ports";ports.mkdir()
    # Replace only the fixed test runner destination in a disposable copy, not the shipped installer.
    script=full.parent/"INSTALAR_R36S_PORTS_BR_STORE.sh"
    s=script.read_text()
    s=s.replace("/roms2/ports",str(root/"ports2")).replace("/roms/ports",str(ports))
    copy=root/"test-installer.sh";copy.write_text(s)
    subprocess.run(["sh","-n",str(copy)],check=True)
    with zipfile.ZipFile(full) as z:
        manifest=json.loads(z.read("update_manifest.json"))
    version=manifest["version"]
    expected_version=subprocess.check_output([sys.executable,str(pathlib.Path(__file__).resolve().parents[1]/"tools/version.py"),"get"],text=True).strip()
    assert version==expected_version and full.name==f"R36SPORTSBR_STORE_{version}.zip"
    url=f"https://github.com/JammesPark/R36S-PORTS-BR-STORE-UPDATES/releases/download/v{version}/{full.name}"
    feed={"version":version,"status":"published","url":url,"sha256":digest(full),"size":full.stat().st_size,"full_url":url,"full_sha256":digest(full),"full_size":full.stat().st_size}
    (root/"feed.json").write_text(json.dumps(feed))
    fake=root/"curl"
    fake.write_text("""#!/usr/bin/env python3
import os,pathlib,shutil,sys
a=sys.argv[1:];root=pathlib.Path(os.environ['MOCK_ROOT']);dest=pathlib.Path(a[a.index('-o')+1]);url=next(x for x in a if x.startswith('https://'))
if url.endswith('/main/update.json'):
    if os.environ.get('MOCK_FAIL')=='1': sys.exit(22)
    shutil.copyfile(root/'feed.json',dest)
elif url.endswith('/'+pathlib.Path(os.environ['MOCK_FULL']).name): shutil.copyfile(os.environ['MOCK_FULL'],dest)
else: sys.exit('Unexpected URL '+url)
""")
    fake.chmod(0o755)
    env=dict(os.environ,PATH=str(root)+":"+os.environ["PATH"],MOCK_ROOT=str(root),MOCK_FULL=str(full),R36SBR_INSTALLER_TEST="1")
    def run(fail=False):
        r=subprocess.run(["sh",str(copy),"sd1","--lang=pt"],env=dict(env,MOCK_FAIL="1" if fail else "0"),timeout=90)
        if not fail and r.returncode:
            print((ports/"portsbr_instalador_ultimo.log").read_text(errors="replace"))
        assert (r.returncode!=0)==fail
    run()
    app=ports/"r36sportsbrstore"; game=app/"game.love"
    assert (ports/"R36S PORTS BR STORE.sh").is_file()
    with zipfile.ZipFile(full) as z: assert game.read_bytes()==z.read("r36sportsbrstore/game.love")
    (app/"conf").mkdir(exist_ok=True)
    marker=app/"conf"/"keep";marker.write_text("preserve")
    before=digest(game)
    run();run(True)
    # Older feeds used package_* aliases; continue accepting them.
    legacy={"version":version,"status":"published","package_url":url,"package_sha256":digest(full),"package_size":full.stat().st_size}
    (root/"feed.json").write_text(json.dumps(legacy))
    run()
    assert marker.read_text()=="preserve" and digest(game)==before
    feed["sha256"]="0"*64
    (root/"feed.json").write_text(json.dumps(feed))
    bad=subprocess.run(["sh",str(copy),"sd1","--lang=pt"],env=env,timeout=90)
    assert bad.returncode!=0 and digest(game)==before and marker.read_text()=="preserve"
    with zipfile.ZipFile(full.parent/f"R36SPORTSBR_STORE_{version}_UPDATE.zip") as z:
        assert "r36sportsbrstore/game.love" in z.namelist()
        assert all(n.startswith("r36sportsbrstore/") for n in z.namelist())
print("PASS automatic installer, manual update, preservation, network and hash rejection")
