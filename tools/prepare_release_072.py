from pathlib import Path
import sys, zipfile, io, hashlib, json, shutil, stat
H=lambda b:hashlib.sha256(b).hexdigest()
ROOT=Path.cwd()
P=Path(sys.argv[1]); OUT=Path(sys.argv[2]); OUT.mkdir(parents=True,exist_ok=True)
EXPECTED='7bff1b6f58522c6742ac32022f5fa12baf6ad75f7ca21f2a539164944cadc921'
APP='r36sportsbrstore'; LAUNCH='R36S PORTS BR STORE.sh'; MAN='update_manifest.json'
FULL='R36S-PORTS-STORE-0.7.2.zip'; UPDATE='R36S-PORTS-STORE-0.7.2-UPDATE.zip'; SH='INSTALAR_R36S_PORTS_BR_STORE.sh'
REPO='https://github.com/JammesPark/R36S-PORTS-BR-STORE'; URL=REPO+'/releases/download/v0.7.2/'
assert H(P.read_bytes())==EXPECTED
def safe(n,mode):
    assert not n.startswith('/') and '\\' not in n and all(x not in ('','.','..') for x in n.split('/'))
    assert stat.S_IFMT(mode) in (0,stat.S_IFREG)
def write(path,b,mode=0o100644):
    path.parent.mkdir(parents=True,exist_ok=True);path.write_bytes(b);path.chmod(mode&0o777 or 0o644)
def zipout(path,entries,order=None,stored=()):
    with zipfile.ZipFile(path,'w') as z:
        for n in order or sorted(entries):
            b,mode=entries[n];i=zipfile.ZipInfo(n,(2026,12,20,0,0,0));i.create_system=3;i.external_attr=mode<<16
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
game=entries[APP+'/game.love'][0]
readme='''R36S PORTS STORE — 0.7.2 Oficial
Desenvolvedor: James Park - Lukaz Alves.
Baseado no R36S PORT HUB, por Lag do Lira.

Feche a loja e faça backup do cartão antes de atualizar.
Extraia os três itens do ZIP completo na pasta ports. Não apague conf, tmp,
backups, jogos ou saves. Abra R36S PORTS BR STORE.sh (nome técnico legado).
Requer LÖVE 11.5. Para migrar da 0.7.2-beta ou anteriores, use o ZIP completo.
A recuperação de registros antigos em Meus Ports exige confirmação dos cartões
originais; casos ambíguos continuam pendentes. Não altera jogos ou saves.
OTA pública sem chave, usando o mesmo ZIP completo.
'''
entries[APP+'/LEIA-ME-FASE1.txt']=(readme.encode(),0o100644)
entries[APP+'/PHASE1.txt']=(b'R36S PORTS STORE\n0.7.2 Oficial.\nBaseado no R36S PORT HUB, por Lag do Lira (0.5.6).\nInstalacao tradicional e OTA com o mesmo ZIP completo.\n',0o100644)
hf=APP+'/runtime-files.sha256'
entries[hf]=(''.join(H(b)+'  '+n[len(APP)+1:]+'\n' for n,(b,_) in sorted(entries.items()) if n.startswith(APP+'/') and n!=hf).encode(),0o100644)
m.update(distribution='official',description='R36S PORTS STORE 0.7.2 Oficial. ZIP completo único para instalação e OTA.',min_version='0.7.2')
m['files']=[dict(path=n,size=len(b),sha256=H(b)) for n,(b,_) in sorted(entries.items())]
entries[MAN]=(json.dumps(m,ensure_ascii=False,indent=2).encode()+b'\n',0o100644)
zipout(OUT/FULL,entries,[MAN]+sorted(set(entries)-{MAN}),[MAN])
zipout(OUT/UPDATE,{n:x for n,x in entries.items() if n.startswith(APP+'/')})
assert entries[APP+'/game.love'][0]==game
for tree in ('src','port'):
    path=ROOT/tree
    if path.exists():shutil.rmtree(path)
with zipfile.ZipFile(io.BytesIO(game)) as z:
    assert z.testzip() is None and len(z.namelist())==len(set(z.namelist()))
    for i in z.infolist():
        if i.is_dir():continue
        mode=i.external_attr>>16;safe(i.filename,mode)
        write(ROOT/'src'/i.filename,z.read(i),mode)
for n,(b,mode) in entries.items():
    if n not in (MAN,APP+'/game.love'):write(ROOT/'port'/n,b,mode)
write(ROOT/'docs'/'manifest-0.7.2.json',entries[MAN][0])
p=ROOT/SH;s=p.read_text()
s=s.replace("r'\\d+\\.\\d+\\.\\d+-beta'","r'\\d+\\.\\d+\\.\\d+'")
s=s.replace("if j.get('status')!='published':","if j.get('status')!='published' or j.get('enabled') is not True or j.get('channel')!='official' or j.get('app_id')!='r36sportsbrstore':")
s=s.replace("name=f'R36SPORTSBR_STORE_{v}.zip'","name=f'R36S-PORTS-STORE-{v}.zip'")
s=s.replace("https://github.com/JammesPark/R36S-PORTS-BR-STORE-UPDATES/releases/download/v{v}/{name}","https://github.com/JammesPark/R36S-PORTS-BR-STORE/releases/download/v{v}/{name}")
s=s.replace("m.get('name') not in {store_name,'R36SPORTSBR STORE'}","m.get('name') not in {'R36S PORTS STORE',store_name,'R36SPORTSBR STORE'} or m.get('channel')!='official' or m.get('app_id')!=app_name")
s=s.replace("r'^C\\.EXPERIMENTAL\\s*=\\s*false\\b'","r'^C\\.OTA_ENABLED\\s*=\\s*true\\b'")
assert "name=f'R36S-PORTS-STORE-{v}.zip'" in s and 'C\\.OTA_ENABLED' in s
p.write_text(s);p.chmod(0o755);write(OUT/SH,p.read_bytes(),0o100755)
p=ROOT/'tools/version.py';s=p.read_text().replace('R36SPORTSBR_STORE_{version}.zip','R36S-PORTS-STORE-{version}.zip').replace('R36SPORTSBR_STORE_{version}_UPDATE.zip','R36S-PORTS-STORE-{version}-UPDATE.zip');p.write_text(s)
sys.path.insert(0,str(ROOT/'tools'));import version
r=ROOT/'README.md';s=r.read_text()
s=s.replace('R36S PORTS BR STORE — identidade da loja','R36S PORTS STORE — identidade da loja').replace('**R36S PORTS BR STORE**','**R36S PORTS STORE**').replace('<strong>R36S PORTS BR STORE</strong>','<strong>R36S PORTS STORE</strong>')
s=s.replace('alt="Distribuição suspensa" src="https://img.shields.io/badge/Distribui%C3%A7%C3%A3o-SUSPENSA-b91c1c?style=for-the-badge"','alt="Versão oficial" src="https://img.shields.io/badge/Vers%C3%A3o-0.7.2-16a34a?style=for-the-badge"')
a=s.index('**Status: distribuição suspensa');b=s.index('\n---',a)
s=s[:a]+'''**Status:** versão 0.7.2 Oficial

> [!IMPORTANT]
> As versões 0.7.1-beta e 0.7.2-beta permanecem suspensas. Para migrar, faça backup e use o ZIP completo 0.7.2. A recuperação de registros antigos exige confirmação dos cartões originais. A migração física e a OTA ponta a ponta ainda requerem validação adicional.
'''+s[b:]
s=s.replace('O canal OTA está suspenso. Não execute o instalador SH nem aplique pacotes dessas versões durante a investigação.','A OTA pública usa o mesmo ZIP completo da instalação, sem chave de testador. O primeiro salto das versões beta deve ser manual.').replace('A execução física do instalador SH não foi confirmada nesta revisão.','A execução física do instalador SH não foi confirmada nesta revisão; prefira o ZIP completo se houver dúvida.')
s=s.replace('**Procedimento temporariamente suspenso.** As instruções abaixo são mantidas apenas como referência; não execute enquanto a distribuição estiver bloqueada.','**Faça backup antes da instalação.** Preserve os dados do console.')
s=s.replace('Tema padrão integrado: grafite e verde elétrico, menu em blocos','Surge Edition integrado; Rebel Edition é o padrão').replace('Avaliação de ports, com registro local na versão documentada.','Avaliação por 0–5 estrelas, sincronizada com o ranking e contagens online.')
s=s.replace('  └── r36sportsbrstore/','  ├── update_manifest.json\n   └── r36sportsbrstore/')
r.write_text(version.sync_downloads(s,'0.7.2'))
write(ROOT/'port'/APP/'README.md',('# R36S PORTS STORE\n\n**Status:** versão 0.7.2\n\nBaseado no R36S PORT HUB, por Lag do Lira.\nDesenvolvedor: James Park - Lukaz Alves.\n\nInstale o ZIP completo preservando conf, jogos e saves. Consulte o README principal e as licenças incluídas.\n').encode())
p=ROOT/'CHANGELOG.md';s=p.read_text();p.write_text(s.replace('# Histórico de versões','# Histórico de versões\n\n## [0.7.2] - 2026-12-20\n\n- Reconstrução aprovada: temas, carrossel 3D, PortMaster e runtimes, ranking e avaliações, migração com confirmação, quatro idiomas, licenças e proteção de logs.\n- ZIP completo único para instalação e OTA sem chave; recuperação e backup.\n- Primeira migração de versões beta manual. Validação física da recuperação antiga e OTA ainda pendente.',1))
p=ROOT/'NOTICE.md';s=p.read_text();p.write_text(s+'\n## Base 0.5.6 e identidade da 0.7.2\nBaseado no R36S PORT HUB, por Lag do Lira. Desenvolvedor: James Park - Lukaz Alves. A licença específica do PORT HUB, incluindo autorização a JammesPark para usar o código no projeto, encontra-se em port/r36sportsbrstore/licenses/LICENSE.R36S-PORT-HUB.txt. Não se presume GPL para os componentes posteriores à mudança de licença.\n')
for lang,msg in {'en':'**Official 0.7.2. Back up the card; migrate from beta with the complete ZIP. Physical migration and end-to-end OTA tests remain pending.**','es':'**Oficial 0.7.2. Haz una copia de seguridad; migra desde beta con el ZIP completo. Falta validar la migración física y OTA de extremo a extremo.**','ru':'**Официальная 0.7.2. Сделайте резервную копию; переходите с бета-версии полным ZIP. Проверка миграции и OTA на консоли ещё не завершена.**'}.items():
    p=ROOT/f'docs/README.{lang}.md';s=p.read_text().splitlines();s[0]=msg;p.write_text('\n'.join(s)+'\n')
p=ROOT/'.github/workflows/build.yml';s=p.read_text().replace('branches: [main, release/0.7.2-beta]','branches: [release/0.7.2-beta]').replace("github.ref == 'refs/heads/main' || github.ref == 'refs/heads/release/0.7.2-beta'","github.ref == 'refs/heads/release/0.7.2-beta'");p.write_text(s)
b=(OUT/FULL).read_bytes()
feed={'channel':'official','status':'published','enabled':True,'app_id':APP,'version':'0.7.2','url':URL+FULL,'size':len(b),'sha256':H(b),'full_url':URL+FULL,'full_size':len(b),'full_sha256':H(b),'package_url':URL+FULL,'package_size':len(b),'package_sha256':H(b),'min_version':'0.7.2','notes':'R36S PORTS STORE 0.7.2 Oficial. Migração das versões beta pelo ZIP completo. Backup recomendado.'}
write(OUT/'update.json',json.dumps(feed,ensure_ascii=False,indent=2).encode()+b'\n')
write(ROOT/'docs'/'update-0.7.2.json', (OUT/'update.json').read_bytes())
write(OUT/'SHA256SUMS.txt',''.join(H((OUT/n).read_bytes())+'  '+n+'\n' for n in (FULL,UPDATE,SH)).encode())
print(json.dumps(feed,ensure_ascii=False))
