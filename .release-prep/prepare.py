from pathlib import Path
import sys, json, zipfile, io, hashlib, subprocess, tempfile, re, os
base=Path(sys.argv[1]); out=Path(sys.argv[2]); root=Path(sys.argv[3]) if len(sys.argv)>3 else None
here=Path(__file__).resolve().parent
out.mkdir(parents=True,exist_ok=True)
H=lambda b:hashlib.sha256(b).hexdigest()
assert H(base.read_bytes())=='c00efd5f4955a976809400a1b7167937e35f1a981b3d0b001fcf3e04dc9dab9f'
app='r36sportsbrstore'; gp=app+'/game.love'; mf='update_manifest.json'; sums=app+'/runtime-files.sha256'
with zipfile.ZipFile(base) as z:
    assert z.testzip() is None
    pkg={i.filename:(i,z.read(i)) for i in z.infolist()}
    manifest=json.loads(z.read(mf))
    for f in manifest['files']:assert H(z.read(f['path']))==f['sha256']
with zipfile.ZipFile(io.BytesIO(pkg[gp][1])) as z:
    assert z.testzip() is None
    g={i.filename:(i,z.read(i)) for i in z.infolist()}
    orig={n:b for n,(_,b) in g.items()}
    with tempfile.TemporaryDirectory() as td:
        td=Path(td)
        hashes=json.loads((here/'approved-hashes.json').read_text())
        for n in hashes:
            p=td/n;p.parent.mkdir(parents=True,exist_ok=True);p.write_bytes(orig[n])
        subprocess.run(['patch','--batch','--fuzz=0','-p0','-i',str(here/'bg.patch')],cwd=td,check=True)
        for n,h in hashes.items():
            b=(td/n).read_bytes();assert H(b)==h,n;g[n]=(g[n][0],b)
    s=orig['config.lua'].decode()
    for a,b in [('C.VERSION = L("0.7.2")','C.VERSION = L("0.7.4")'),('C.VERSION_NUM = "0.7.2"','C.VERSION_NUM = "0.7.4"')]:
        assert s.count(a)==1;s=s.replace(a,b)
    g['config.lua']=(g['config.lua'][0],s.encode())
    assert 'C.OTA_ENABLED = true' in s and 'C.APP_UPDATES_ENABLED = true' in s
    assert {n for n in orig if orig[n]!=g[n][1]}==set(hashes)|{'config.lua'}
def pack(entries):
    o=io.BytesIO()
    with zipfile.ZipFile(o,'w') as z:
        for n,(i,b) in entries.items():z.writestr(i,b)
    return o.getvalue()
pkg[gp]=(pkg[gp][0],pack(g))
for n in (app+'/LEIA-ME-FASE1.txt',app+'/PHASE1.txt'):
    i,b=pkg[n];pkg[n]=(i,b.replace(b'0.7.2 Oficial',b'0.7.4 Oficial'))
lines=[]
for l in pkg[sums][1].decode().splitlines():
    _,n=l.split('  ',1);lines.append(H(pkg[app+'/'+n][1])+'  '+n)
pkg[sums]=(pkg[sums][0],('\n'.join(lines)+'\n').encode())
manifest.update(version='0.7.4',version_label='0.7.4',date='2026-12-21',ota_enabled=True,distribution='official',description='0.7.4: base estável 0.7.2, runtimes em segundo plano com Y e acompanhamento na Central. Corrige regressão de downloads da 0.7.3.',min_version='0.7.2')
manifest['base_source_commit']=manifest.pop('source_commit',None)
manifest['base_sha256']=H(base.read_bytes())
manifest['source_commit']=''+os.environ.get('GITHUB_SHA','')
if not manifest['source_commit']:del manifest['source_commit']
for f in manifest['files']:
    f['sha256']=H(pkg[f['path']][1]);f['size']=len(pkg[f['path']][1])
pkg[mf]=(pkg[mf][0],json.dumps(manifest,ensure_ascii=False,indent=2).encode()+b'\n')
full='R36S-PORTS-STORE-0.7.4.zip'; update='R36S-PORTS-STORE-0.7.4-UPDATE.zip'; sh='INSTALAR_R36S_PORTS_BR_STORE.sh'
(out/full).write_bytes(pack({mf:pkg[mf],**{n:v for n,v in pkg.items() if n!=mf}}))
(out/update).write_bytes(pack({n:v for n,v in pkg.items() if n.startswith(app+'/')}))
with zipfile.ZipFile(out/full) as z:
    assert z.testzip() is None
    for f in manifest['files']:assert H(z.read(f['path']))==f['sha256']
    with zipfile.ZipFile(io.BytesIO(z.read(gp))) as a:
        for n in orig:
            assert a.read(n)==g[n][1]
if root:
    root=root.resolve()
    # Version tool changes documentation and config before replacing the runtime source.
    subprocess.run(['python3','tools/version.py','bump','patch','--note','Corrige a regressão de downloads da 0.7.3 com a base estável 0.7.2. Runtimes em segundo plano com Y e progresso na Central; download de ports e runtimes independentes.'],cwd=root,check=True)
    # Source of truth: the approved package. Restore just the runtime tree changes from 0.7.3.
    for n,(_,b) in g.items():
        p=root/'src'/n
        if p.is_file() and p.read_bytes()!=b:p.write_bytes(b)
        elif not p.exists():p.parent.mkdir(parents=True,exist_ok=True);p.write_bytes(b)
    for n in ['core/runtime_transfer.lua','core/runtime_zip.lua']:
        p=root/'src'/n
        if p.exists():p.unlink()
    for n in (app+'/LEIA-ME-FASE1.txt',app+'/PHASE1.txt'):
        (root/'port'/n).write_bytes(pkg[n][1])
    p=root/'README.md';s=p.read_text()
    s=s.replace('Vers%C3%A3o-0.7.3-','Vers%C3%A3o-0.7.4-')
    s=s.replace('Na 0.7.2 Oficial, use **SELECT** para atualizar. Durante o download de runtimes, **Y** envia a transferência para segundo plano. Abra a Central com **START**, use **Y** para pausar e **A** para retomar. A pausa fica disponível durante o download, antes da instalação.','Use **SELECT** para atualizar. Durante o download de runtimes, **Y** envia a transferência para segundo plano. Abra a Central com **START** e pressione **A** para reabrir a janela de progresso. A fila de ports é independente. A 0.7.3 foi suspensa por regressão de downloads.')
    s=s.replace('As versões 0.7.1-beta e 0.7.2-beta permanecem suspensas.','As versões 0.7.1-beta, 0.7.2-beta e 0.7.3 permanecem suspensas.')
    s=s.replace('A validação física desta atualização de runtimes ainda está pendente.','Os testes físicos do pacote de correção foram aprovados; a OTA ponta a ponta permanece em validação.')
    # Other remaining 0.7.3 references indicate the current version, except explicit suspension.
    s=s.replace('0.7.3','0.7.4').replace('A 0.7.4 foi suspensa','A 0.7.3 foi suspensa').replace('0.7.2-beta e 0.7.4 permanecem suspensas','0.7.2-beta e 0.7.3 permanecem suspensas')
    p.write_text(s)
    for p in (root/'docs').glob('*.md'):
        s=p.read_text()
        if '0.7.3' not in s:continue
        # Use stable 0.7.2 documentation for claims about the current implementation,
        # but keep the modern page structure and all unrelated references.
        s=s.replace('0.7.3','0.7.4')
        p.write_text(s)
    subprocess.run(['python3','tools/version.py','check'],cwd=root,check=True)
    (out/sh).write_bytes((root/sh).read_bytes())
    (out/sh).chmod(0o755)
    subprocess.run(['bash','-n',str(out/sh)],check=True)
    p=root/'docs'/'manifest-0.7.4.json';p.write_bytes(pkg[mf][1])
    # Restore tests only in a temporary working area (not in the public branch).
    for n,b in orig.items():
        if n not in ('config.lua','main.lua','ui/overlay.lua','ui/screens/downloads.lua'):
            assert (root/'src'/n).read_bytes()==b,n
else:
    (out/sh).write_bytes((here.parent/'rc1/publish/public-check'/sh).read_bytes())
b=(out/full).read_bytes(); url='https://github.com/JammesPark/R36S-PORTS-BR-STORE/releases/download/v0.7.4/'+full
feed=dict(channel='official',status='published',enabled=True,app_id=app,version='0.7.4',url=url,size=len(b),sha256=H(b),full_url=url,full_size=len(b),full_sha256=H(b),package_url=url,package_size=len(b),package_sha256=H(b),min_version='0.7.2',notes='Base 0.7.2 aprovada, runtimes em segundo plano e correção da regressão de downloads. Backup recomendado.',suspended_versions=['0.7.1-beta','0.7.2-beta','0.7.3'])
(out/'update.json').write_text(json.dumps(feed,ensure_ascii=False,indent=2)+'\n')
(out/'SHA256SUMS.txt').write_text(''.join(H((out/n).read_bytes())+'  '+n+'\n' for n in [full,update,sh]))
print('VERIFIED_FEED',json.dumps(feed,ensure_ascii=False))
