import base64, hashlib, json, os, pathlib, shutil, subprocess, sys, time, urllib.request, zipfile
from pathlib import Path
from portable_tools import current_script, prepare_launcher
repo = 'QGhappycc/Snap.Hutao.Remastered-GPTRefrash'
tag = 'v0.2.9.261226'
api = 'repos/' + repo + '/releases/498417483'
cmd = 'Update-Portable.cmd'
exe = 'Snap.Hutao.Portable.exe'
def sha(p):
    with open(p,'rb') as f:
        return hashlib.file_digest(f,'sha256').hexdigest()

def draft():
    obj=json.loads(subprocess.check_output(['gh','api',api]))
    assert obj['draft'] and obj['tag_name']==tag and obj['target_commitish']=='97fd2c36790a90d47118f4243db5e3db0af83b6d'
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

version = '0.2.9.261226'
prev = '0.1.3.261225'
base = 'Snap.Hutao.Remastered-{}-Portable-{}-win-x64.zip'
source = Path(os.environ.get('RUNNER_TEMP', '.')) / 'gpt-src'
bundle = Path('package').resolve()
output = Path('release').resolve()

def replace(path, a, b):
    data = path.read_bytes()
    if data.count(a) != 1:
        raise ValueError(path.name)
    path.write_bytes(data.replace(a, b))

def apply_startup(app):
    # Overlay only the public startup code on the pinned application. Keep
    # the snapshot's extra settings page features and existing game controls.
    from fps_settings import edit
    public = Path(__file__).resolve().parents[2] / 'src/Snap.Hutao.Remastered/Snap.Hutao.Remastered'
    tests = app.with_name(app.name + '.Test')
    public_tests = public.with_name(public.name + '.Test')
    files = ['Core/PortableProfile.cs', 'Core/AppDataPaths.cs', 'Service/AppOptions.cs',
             'Core/LifeCycle/Startup/AdministratorRestart.cs', 'Core/LifeCycle/Startup/AdministratorRestart.Preference.cs']
    for item in files:
        shutil.copyfile(public / item, app / item)
    vm = 'ViewModel/Setting/SettingViewModel.cs'
    edit(app / vm, [
        ('using Snap.Hutao.Remastered.Core.Logging;', 'using Snap.Hutao.Remastered.Core.LifeCycle.Startup;\nusing Snap.Hutao.Remastered.Core.Logging;'),
        ('AppOptions?.AutoRestartAsAdmin?.Value ?? false', 'AppOptions?.AutoRestartAsAdmin?.Value ?? AdministratorRestart.IsEnabled'),
        ('        if (AutoRestartAsAdminEnabled && !IsStartupAsAdminEnabled)',
         '        // Loading the manual launch preference must not modify an existing Windows startup task.\n'
         '        if (!IsStartupEnabled && AutoRestartAsAdminEnabled && !IsStartupAsAdminEnabled)'),
    ])
    assert (app / vm).read_text(encoding='utf-8').replace('        Storage.RefreshStaticResourceStatus();\n', '') == (public / vm).read_text(encoding='utf-8')
    picker = 'Command="{x:Bind DataContext.PickGamePathCommand, Mode=OneWay}"'
    edit(app / 'UI/Xaml/View/Page/LaunchGamePage.xaml', [
        (picker, 'AutomationProperties.AutomationId="GamePathPicker"\n                        ' + picker),
    ])
    test = 'RuntimeBehavior/AdministratorStartupTest.cs'
    shutil.copyfile(public_tests / test, tests / test)
    project = 'Snap.Hutao.Remastered.Test.csproj'
    links = (public_tests / project).read_text(encoding='utf-8').splitlines()
    anchor = next(line for line in links if 'Production/StartupPipeName.cs' in line)
    add = [line for line in links if any('Production/' + item in line for item in
           ('AdministratorRestart.Preference.cs', 'SettingKeys.cs', 'PortableProfile.cs'))]
    assert len(add) == 3
    edit(tests / project, [(anchor, '\n'.join([anchor] + add))])
    print('::notice::Prepared shared elevation preference and portable profile recovery with the standard Windows consent flow')

def prepare():
    # The snapshot is consumed only on the ephemeral runner, outside the public checkout.
    ticket = Path('input.json')
    url = json.loads(ticket.read_bytes())['url']
    ticket.unlink()
    assert url.startswith('https://codeload.github.com/')
    with urllib.request.urlopen(url, timeout=120) as src, open('source.zip','wb') as f:
        shutil.copyfileobj(src, f, 1024*1024)
    assert sha('source.zip') == 'd12aabe55a8bb9cee8c21f162ecb0a644e4e28e47e6051d67c830df9d5129e9c'
    with zipfile.ZipFile('source.zip') as z:
        assert z.comment == b'89b2d3ce6f22aa0e49a3cf3824c8ec9941267091'
        temp = source.parent / 'snapshot'
        z.extractall(temp)
        (temp / z.namelist()[0]).rename(source)
    Path('source.zip').unlink()
    app = source / 'src/Snap.Hutao.Remastered/Snap.Hutao.Remastered'
    launcher = source / '.github/portable'
    numeric = lambda v: ', '.join(v.split('.')).encode()
    replace(app/'Core/HutaoRuntime.cs', numeric(prev), numeric(version))
    # Overlay only the public changelog provider, not the global service domains.
    provider = Path('UI/Xaml/View/Window/WebView2/UpdateLogContentProvider.cs')
    public = Path(__file__).resolve().parents[2] / 'src/Snap.Hutao.Remastered/Snap.Hutao.Remastered'
    shutil.copyfile(public / provider, app / provider)
    text = (app / provider).read_text(encoding='utf-8')
    assert f'https://github.com/{repo}/releases/latest' in text
    assert 'CoreWebView2.Navigate(ReleaseNotesUrl)' in text and 'statements/latest.html' not in text
    assert 'IServerDomainService' not in text and 'OnInitialNavigationCompleted' in text
    print('::notice::Startup WebView2 changelog points to the current GPTRefrash release')
    # Use the same updater inside the two ZIPs and as a standalone download.
    updater = current_script()
    assert b'https://api.github.com/repositories/$RepositoryId/releases/latest' in updater
    assert b"$RepositoryId = '1508607949'" in updater
    assert b'Merge-LocalContentDelivery' in updater and b'Get-PortableSha256' in updater
    (source/'scripts'/cmd).write_bytes(updater)
    prepare_launcher(launcher, version, updater)
    short = version.rsplit('.',1)[0]
    attrs = (f'<Version>{short}</Version><FileVersion>{short}.0</FileVersion>'
             f'<InformationalVersion>{version}</InformationalVersion>'
             '<IncludeSourceRevisionInInformationalVersion>false</IncludeSourceRevisionInInformationalVersion>')
    replace(app/'Snap.Hutao.Remastered.csproj', b'<OutputType>WinExe</OutputType>', b'<OutputType>WinExe</OutputType>'+attrs.encode())
    replace(app/'Package.appxmanifest', b'Version="2.1.0.0"', f'Version="{short}.0"'.encode())
    apply_startup(app)
    import fps_settings
    fps_settings.apply(app)
    import independent_fps
    independent_fps.apply(app)

def run(*args, log='build.log'):
    # Keep private compiler diagnostics off public workflow logs.
    with open(source.parent/log,'wb') as f:
        result = subprocess.run(args, cwd=source, env=dict(os.environ,GITHUB_WORKSPACE=str(source)),
                                stdin=subprocess.DEVNULL,stdout=f,stderr=subprocess.STDOUT)
    if result.returncode:
        import re
        errors = (source.parent/log).read_text(errors='replace')
        codes = sorted(set(re.findall(r'\b(?:NETSDK|NU|CS|MSB|WMC|APPX|IL|LNK|PRI)\d{3,6}\b', errors)))
        print('::error::Build step failed: '+str(args[0:2])+' '+str(codes))
        # Only report locations of diagnostics in the release UI, never private logs.
        errors_seen = set()
        for location in re.finditer(r'(UpdateLogContentProvider\.cs|LaunchGamePage\.xaml|OverlayView\.xaml|LaunchOptions\.FrameRate\.cs|FrameRatePreference\.cs|LaunchGamePresetSettings\.FrameRate\.cs)\((\d+),\s*(\d+)\)[^\r\n]*?\b((?:WMC|CS)\d{3,6})\b', errors):
            if location.groups() not in errors_seen and len(errors_seen) < 8:
                errors_seen.add(location.groups())
                print(f'::error::{location[4]} in {location[1]} at {location[2]},{location[3]}')
        raise RuntimeError(log)

def tests():
    import xml.etree.ElementTree as ET
    results = source.parent/'results'
    run('dotnet','test','src/Snap.Hutao.Remastered/Snap.Hutao.Remastered.Test','-c','Release',
        '--logger','trx;LogFileName=release.trx','--results-directory', str(results),
        '--','RunConfiguration.TreatNoTestsAsError=true')
    tests = ET.parse(results/'release.trx').findall('.//{*}UnitTestResult')
    passed = sum(t.get('outcome')=='Passed' for t in tests)
    skipped = sum(t.get('outcome')=='NotExecuted' for t in tests)
    assert passed and passed+skipped==len(tests)
    fps_cases = [t for t in tests if any(key in t.get('testName', '') for key in
        ('MissingPresetMembersMatchFreshProfile', 'ExistingPresetKeepsValidChoices',
         'LegacyPresetIsBoundedBeforeApplicationAndResave', 'FpsOnlyConfigurationDoesNotRequireLegacyIslandInjection',
         'FinalStateAlsoBoundsBothTargets', 'InvalidSettingsUseTheirOwnDefault',
         'IndependentSwitchesRoundTrip', 'PreviousSettingsPreserveEffectiveState', 'PreviousPresetWithOmittedChildDefaultsToOldMaster'))]
    assert len(fps_cases) >= 15 and all(t.get('outcome')=='Passed' for t in fps_cases)
    startup = [t for t in tests if t.get('testName', '') in {
        'FreshStartupRequestsConsentOnlyWhenNotAlreadyElevated', 'SavedAdminChoiceSurvivesRestartAndCanBeChanged',
        'UnreadableSettingDoesNotTriggerElevation', 'ElevatedRestartRecoversOnlyItsOwnPortableProfile',
        'RelativeProfileOverrideIsRejected'}]
    assert len(startup) == 5 and all(t.get('outcome') == 'Passed' for t in startup)
    print('::notice::All five administrator startup and portable data path tests passed')
    print(f'::notice::Release tests: total {len(tests)}, passed {passed}, not executed {skipped}')
    run('pwsh','-NoProfile','-File','scripts/Test-ViewModelBindingDeclarations.ps1')

def tools():
    run('dotnet','tool','restore')

def native():
    run('dotnet','cake','publish_signpath.cake','--publishAot=true','--target=BuildAndZip')

def validate():
    run('pwsh','-NoProfile','-File','scripts/Test-XamlCollectionBoundaries.ps1','-GeneratedDirectory','src/Snap.Hutao.Remastered/Snap.Hutao.Remastered/obj')
    (archive,) = (source/'src/output').glob('*-unsigned.zip')
    app = bundle/'App'
    with zipfile.ZipFile(archive) as z:
        for item in z.infolist():
            if not item.filename.lower().endswith('.pdb'):
                z.extract(item,app)
    binary = (app/'Snap.Hutao.Remastered.exe').read_bytes()
    assert f'https://github.com/{repo}/releases/latest'.encode('utf-16le') in binary
    assert '/statements/latest.html'.encode('utf-16le') not in binary
    print('::notice::Verified GitHub release URL in Native AOT executable and absence of legacy changelog path')
    run('pwsh','-NoProfile','-File','scripts/Test-NativePublish.ps1','-PublishDirectory',str(app))

def launcher_files():
    run('dotnet','publish','.github/portable/Portable.csproj','-c','Release','-r','win-x64','-o',str(bundle))
    launcher = (bundle/exe).read_bytes()
    assert sha(source/'scripts'/cmd).encode('utf-16le') in launcher
    assert repo.encode('utf-16le') in launcher and '1508607949'.encode('utf-16le') in launcher
    print('::notice::Verified launcher repository ID and exact bundled updater pin')
    shutil.copyfile(source/'LICENSE',bundle/'LICENSE.txt')
    for name in ['Prepare-OfflineContentDelivery.py',cmd]:
        shutil.copyfile(source/'scripts'/name,bundle/name)
    (bundle/'portable-version.txt').write_text(version,encoding='ascii')

def pack():
    output.mkdir()
    # Copy only the unchanged offline data and MIT component from the public
    # GPTRefrash predecessor, never the updater or a legacy local component.
    seed_version = '0.2.8.261226'
    name = base.format(seed_version,'Full')
    subprocess.run(['gh','release','download','v'+seed_version,'-R',repo,'-p',name],check=True)
    assert sha(name) == 'b51b1c3e33ee200dc554ca329cca40c1fd53b6808311d7f4a99c2967e755b3e6'
    with zipfile.ZipFile(name) as seed:
        note = Path('README-PORTABLE.txt').read_text(encoding='utf-8')
        assert version in note and '120 FPS' in note and '10–240 FPS' in note
        (bundle/'README-PORTABLE.txt').write_bytes(note.replace('\n', '\r\n').encode('utf-8'))
        shutil.copyfile(bundle/cmd,output/cmd)
        for kind, prefixes in [('Update',('App/FpsUnlocker/',)),('Full',('App/BundledMetadata/','App/BundledImages/'))]:
            for member in seed.infolist():
                if member.filename.startswith(prefixes):
                    seed.extract(member,bundle)
            if kind=='Full':
                assert len(list((bundle/'App/BundledMetadata').rglob('*.hutaobin')))==15
                assert (bundle/'App/BundledImages/manifest.json').is_file()
            path = output/base.format(version,kind)
            subprocess.run(['7z','a','-tzip','-mx=5',str(path),'.'],cwd=bundle,stdout=subprocess.DEVNULL,check=True)
            assert path.stat().st_size < 2**31
            with zipfile.ZipFile(path) as check:
                assert check.testzip() is None and check.read(cmd)==(output/cmd).read_bytes()
                assert check.read('portable-version.txt')==version.encode()
                # Never ship the legacy runtime in either archive. The existing
                # standalone component and its license must match the pinned release.
                from pathlib import PurePosixPath
                for entry in check.namelist():
                    leaf = PurePosixPath(entry).name.lower()
                    assert not leaf.endswith('fulltrust.exe')
                    assert not ('unlockerisland_' in leaf and leaf.endswith('.dll'))
                    assert 'snap.contentdelivery' not in entry.lower().split('/')
                for part in ('Snap.Hutao.FpsUnlocker.exe','UnlockerStub.dll','LICENSE-genshin-fps-unlock.txt'):
                    name_in_zip = 'App/FpsUnlocker/' + part
                    assert check.read(name_in_zip) == seed.read(name_in_zip)
                assert check.read(exe)==(bundle/exe).read_bytes()
                assert ('App/BundledImages/manifest.json' in check.namelist())==(kind=='Full')
                assert not any('Snap.Hutao.Data/' in s or '.sentry-native/' in s for s in check.namelist())
                print(f'::notice::{kind}: {len(check.filelist)} entries validated')
    sums = ''.join(sha(p)+'  '+p.name+'\r\n' for p in sorted(output.iterdir()))
    (output/'SHA256SUMS.txt').write_bytes(sums.encode())

def upload():
    assert not draft()['assets']
    files = list(output.iterdir())
    assert len(files)==4
    subprocess.run(['gh','release','upload',tag,'-R',repo,*map(str,files)],check=True)
    assert {a['name']:a['digest'] for a in draft()['assets']}=={p.name:'sha256:'+sha(p) for p in files}

if __name__ == '__main__':
    try:
        {fn.__name__:fn for fn in (receive,prepare,tests,tools,native,validate,launcher_files,pack,upload)}[sys.argv[1]]()
    except Exception as error:
        import traceback
        print('::error::',sys.argv[1],type(error).__name__,[x.lineno for x in traceback.extract_tb(error.__traceback__) if x.filename.endswith('build.py')])
        sys.exit(1)

