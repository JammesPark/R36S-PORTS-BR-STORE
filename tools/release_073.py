from pathlib import Path
import sys, zipfile, io, hashlib, json, shutil, stat
H=lambda b:hashlib.sha256(b).hexdigest()
ROOT=Path.cwd()
P=Path(sys.argv[1]); OUT=Path(sys.argv[2]); OUT.mkdir(parents=True,exist_ok=True)
EXPECTED='c00efd5f4955a976809400a1b7167937e35f1a981b3d0b001fcf3e04dc9dab9f'
APP='r36sportsbrstore'; LAUNCH='R36S PORTS BR STORE.sh'; MAN='update_manifest.json'
FULL='R36S-PORTS-STORE-0.7.3.zip'; UPDATE='R36S-PORTS-STORE-0.7.3-UPDATE.zip'; SH='INSTALAR_R36S_PORTS_BR_STORE.sh'
REPO='https://github.com/JammesPark/R36S-PORTS-BR-STORE'; URL=REPO+'/releases/download/v0.7.3/'
assert H(P.read_bytes())==EXPECTED
def safe(n,mode):
    assert not n.startswith('/') and '\\' not in n and all(x not in ('','.','..') for x in n.split('/'))
    assert stat.S_IFMT(mode) in (0,stat.S_IFREG)
def write(path,b,mode=0o100644):
    path.parent.mkdir(parents=True,exist_ok=True);path.write_bytes(b);path.chmod(mode&0o777 or 0o644)
def zipout(path,entries,order=None,stored=()):
    with zipfile.ZipFile(path,'w') as z:
        for n in order or sorted(entries):
            b,mode=entries[n];i=zipfile.ZipInfo(n,(2026,12,21,0,0,0));i.create_system=3;i.external_attr=mode<<16
            z.writestr(i,b,compress_type=zipfile.ZIP_STORED if n in stored else zipfile.ZIP_DEFLATED,compresslevel=6)
with zipfile.ZipFile(P) as z:
    assert z.testzip() is None and len(z.namelist())==len(set(z.namelist()))
    assert {n.split('/')[0] for n in z.namelist()}=={APP,LAUNCH,MAN}
    m=json.loads(z.read(MAN))
    assert m['version']=='0.7.2' and m['app_id']==APP and m['channel']=='official'
    entries={}
    for f in m['files']:
        n=f['path'];i=z.getinfo(n);mode=i.external_attr>>16;safe(n,mode)
        b=z.read(n);assert H(b)==f['sha256'] and len(b)==f['size']
        entries[n]=(b,mode)
    assert set(entries)|{MAN}==set(z.namelist())
source='e435dd3a2476b824c0039da246e97d23b4149253'
changed="src/main.lua src/core/downloads.lua src/core/runtimes.lua src/ui/overlay.lua src/ui/screens/downloads.lua src/threads/runtimes_thread.lua src/core/runtime_zip.lua src/core/runtime_transfer.lua src/config.lua".split()
game=io.BytesIO(entries[APP+'/game.love'][0])
with zipfile.ZipFile(game) as z:
    assert z.testzip() is None
    files={i.filename:(z.read(i),i.external_attr>>16) for i in z.infolist() if not i.is_dir()}
    for name in changed:
        rel=name[4:]
        files[rel]=(Path(name).read_bytes(),0o100644)
    assert b'C.VERSION_NUM = "0.7.3"' in files['config.lua'][0]
    assert b'R36S-PORTS-BR-STORE-UPDATES/main/update.json' in files['config.lua'][0]
    assert b'workers.dev/v1/feed.json' not in files['config.lua'][0]
new=io.BytesIO()
zipout(new,files)
entries[APP+'/game.love']=(new.getvalue(),0o100644)
for filename in ('LEIA-ME-FASE1.txt','PHASE1.txt'):
    n=APP+'/'+filename
    entries[n]=((ROOT/'port'/n).read_bytes(),entries[n][1])
m.update(version='0.7.3',version_label='0.7.3',date='2026-12-21',source_commit=source,
         changes=['Runtimes do PortMaster na Central de Downloads com pausa e retomada.'],
         fixes=['Leitura alternativa dos pacotes ZIP de runtimes no ROCKNIX.'])
hf=APP+'/runtime-files.sha256'
entries[hf]=(''.join(H(b)+'  '+n[len(APP)+1:]+'\n' for n,(b,_) in sorted(entries.items()) if n.startswith(APP+'/') and n!=hf).encode(),0o100644)
m.update(distribution='official',description='R36S PORTS STORE 0.7.3 Oficial. ZIP completo único para instalação e OTA.',min_version='0.7.2')
m['files']=[dict(path=n,size=len(b),sha256=H(b)) for n,(b,_) in sorted(entries.items())]
entries[MAN]=(json.dumps(m,ensure_ascii=False,indent=2).encode()+b'\n',0o100644)
zipout(OUT/FULL,entries,[MAN]+sorted(set(entries)-{MAN}),[MAN])
zipout(OUT/UPDATE,{n:x for n,x in entries.items() if n.startswith(APP+'/')})

sh=Path(SH).read_bytes()
assert b"R36S-PORTS-STORE-{v}.zip" in sh and b"R36S-PORTS-BR-STORE-UPDATES/main/update.json" in sh
write(OUT/SH,sh,0o100755)
with zipfile.ZipFile(OUT/FULL) as z, zipfile.ZipFile(OUT/UPDATE) as u:
    assert z.testzip() is None and u.testzip() is None
    assert set(u.namelist())==set(z.namelist())-{MAN,LAUNCH}
    for f in m['files']:
        n=f['path']
        assert len(z.read(n))==f['size'] and H(z.read(n))==f['sha256']
        if n!=LAUNCH: assert u.read(n)==z.read(n)
    assert len(z.read(MAN))<262144 and z.namelist()[0]==MAN
print('Verified full ZIP',len(entries),'entries',len(files),'game files')
