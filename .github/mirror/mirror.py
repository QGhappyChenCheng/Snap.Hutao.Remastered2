import base64, hashlib, json, os, pathlib, shutil, subprocess, sys, time, urllib.request, zipfile
from pathlib import Path
repo = 'QGhappyChenCheng/Snap.Hutao.Remastered-GPTRefrash'
tag = 'v0.1.3.261225'
api = 'repos/' + repo + '/releases/498007892'
old = b'Snap.Hutao.Remastered-Archive'
new = b'Snap.Hutao.Remastered-GPTRefrash'
cmd = 'Update-Portable.cmd'
exe = 'Snap.Hutao.Portable.exe'
hashes = {'SHA256SUMS.txt': '9a9aa38b1329e7e678bf6a022b281a4ba65c728aa538e44bd95161c021bfd1dd', 'Snap.Hutao.Remastered-0.1.3.261225-Portable-Full-win-x64.zip': '3cf7b97fa602520eac88ccd4ae78421da8947f307a01550370e0c753b8258a06', 'Snap.Hutao.Remastered-0.1.3.261225-Portable-Update-win-x64.zip': '6c2776816b34462656c3aeada866534d3be1e9479e9a225a1d49e5e200bcfd04', 'Update-Portable.cmd': 'b33a67feed48c2c7475da7b17840a3afe681d204c23e8ff07f56b199bb2429e7'}
code = {'Program.cs': '2482e4f98d3f7c9fe29babe6a0a094fbbbcf785acdcdb27aae0a3ade87522401', 'Portable.csproj': '95e0f3157651fde4bbc35bf59d7ced232135da2cc4dbba5509399d07d118890c'}
def sha(p):
    with open(p,'rb') as f:
        return hashlib.file_digest(f,'sha256').hexdigest()

def draft():
    obj=json.loads(subprocess.check_output(['gh','api',api]))
    assert obj['draft'] and obj['tag_name']==tag and obj['target_commitish']=='02d304f3a09f8999fb165c517a1f3075901e393e'
    return obj

def announce(body):
    subprocess.run(['gh','api',api,'--silent','-X','PATCH','--input','-'],input=json.dumps({'body':body,'tag_name':tag,'draft':True}).encode(),check=True)

def receive():
    assert not draft()['assets']
    subprocess.run(['openssl','req','-new','-newkey','rsa:3072','-nodes','-x509','-days','1','-subj','/CN=Release-'+os.environ['GITHUB_RUN_ID'],'-keyout','key.pem','-out','cert.pem'],check=True,stderr=subprocess.DEVNULL)
    announce(Path('cert.pem').read_text())
    for _ in range(80):
        time.sleep(6)
        body=draft()['body']
        if body.startswith('CMS:'):
            plain=subprocess.check_output(['openssl','cms','-decrypt','-binary','-inform','DER','-recip','cert.pem','-inkey','key.pem'],input=base64.b64decode(body[4:]))
            Path('key.pem').unlink()
            Path('input.json').write_bytes(plain)
            announce('正在核验发布文件。')
            return
    raise TimeoutError('Waiting for release files')

def fetch():
    info=json.loads(Path('input.json').read_bytes())
    Path('input.json').unlink()
    Path('original').mkdir()
    Path('launcher').mkdir()
    for file,digest in code.items():
        dest=Path('launcher')/file
        dest.write_bytes(base64.b64decode(info['code'][file]))
        assert sha(dest)==digest
    for name,digest in hashes.items():
        url=info['assets'][name]
        assert url.startswith('https://release-assets.githubusercontent.com/')
        dest=Path('original')/name
        for attempt in range(3):
            try:
                with urllib.request.urlopen(url,timeout=150) as source,dest.open('wb') as target:
                    shutil.copyfileobj(source,target,1024*1024)
                if sha(dest)==digest: break
            except Exception: pass
        else: raise RuntimeError('Download or checksum failure: '+name)
        print('Verified', name,flush=True)
    with zipfile.ZipFile(next(Path('original').glob('*Update-*.zip'))) as z:
        Path('launcher/Logo.ico').write_bytes(z.read('App/Assets/Logo.ico'))
    src=Path('launcher/Program.cs')
    assert src.read_bytes().count(old)==1
    src.write_bytes(src.read_bytes().replace(old,new))

def pack():
    out=Path('release')
    out.mkdir()
    script=Path('original',cmd).read_bytes()
    assert script.count(old)==1
    updated=script.replace(old,new)
    (out/cmd).write_bytes(updated)
    launcher=Path('built',exe).read_bytes()
    assert ('https://github.com/'+repo+'/releases/latest').encode('utf-16le') in launcher
    assert old.decode().encode('utf-16le') not in launcher
    for p in sorted(Path('original').glob('*.zip')):
        with zipfile.ZipFile(p) as z:
            assert z.read(cmd)==script
            assert z.read('portable-version.txt').strip()==tag[1:].encode()
            assert len(z.namelist())==len(set(z.namelist()))
            changes={cmd:updated,exe:launcher}
            expected={}
            with zipfile.ZipFile(out/p.name,'w',compression=zipfile.ZIP_DEFLATED) as dest:
                for member in z.infolist():
                    name=member.filename
                    if name.startswith('App/.sentry-native/'): continue
                    data=changes[name] if name in changes else z.read(member)
                    if name=='README-PORTABLE.txt':
                        data=data.replace(b'QGhappyChenCheng/'+old,b'QGhappyChenCheng/Snap.Hutao.AGY-Archive')
                        data=('更新源 https://github.com/'+repo+'/releases/latest\r\n\r\n').encode()+data
                    expected[name]=hashlib.sha256(data).digest()
                    dest.writestr(member,data,compresslevel=5)
        with zipfile.ZipFile(out/p.name) as check:
            assert set(check.namelist())==set(expected)
            for name, digest in expected.items():
                assert hashlib.sha256(check.read(name)).digest()==digest,name
            assert check.read(cmd)==updated and check.read(exe)==launcher
        print(f'::notice::Verified {len(expected)} entries in {p.name}',flush=True)
    sums=''.join(sha(out/n)+'  '+n+'\r\n' for n in hashes if n!='SHA256SUMS.txt')
    (out/'SHA256SUMS.txt').write_bytes(sums.encode())
    with zipfile.ZipFile(next(out.glob('*Update-*.zip'))) as z:
        z.extractall('smoke')

def upload():
    assert not draft()['assets']
    subprocess.run(['gh','release','upload',tag,'-R',repo,*[str(Path('release',n)) for n in hashes]],check=True)
    assets={x['name']:x['digest'] for x in draft()['assets']}
    assert assets=={n:'sha256:'+sha(Path('release',n)) for n in hashes}

if __name__=='__main__':
    try:
        {'receive':receive,'fetch':fetch,'pack':pack,'upload':upload}[sys.argv[1]]()
    except Exception as e:
        import traceback
        print('::error::',sys.argv[1],type(e).__name__,[x.lineno for x in traceback.extract_tb(e.__traceback__) if x.filename.endswith('mirror.py')])
        sys.exit(1)

