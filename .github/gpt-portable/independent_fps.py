"""Separate frame rate preferences and UI in the pinned GPTRefrash build."""
import json
from pathlib import Path
import re
import shutil
import textwrap
from xml.etree import ElementTree as ET
from xml.sax.saxutils import escape

from fps_settings import HERE, edit


def change_preferences(app):
    game = app / 'Service/Game'
    options = game / 'LaunchOptions.cs'
    handler = game / 'Launching/Handler'
    shutil.copyfile(HERE / 'LaunchOptions.FrameRate.cs', game / 'LaunchOptions.FrameRate.cs')
    shutil.copyfile(HERE / 'FrameRatePreference.cs', handler / 'FrameRatePreference.cs')
    edit(app / 'Core/Setting/SettingKeys.cs', [
        ('    public const string LaunchIsSetTargetFrameRateEnabled ',
         '    public const string LaunchIndependentFrameRateEnabled = "Snap::Hutao::Game::FrameRate::Enabled";\n'
         '    public const string LaunchIsSetTargetFrameRateEnabled '),
    ])
    edit(options, [
        (re.compile(r'    \[field: MaybeNull\]\n    public IObservableProperty<bool> ' + key + r' \{[^\n]+\n\n'), '')
        for key in ('IsIslandEnabled', 'IsSetTargetFrameRateEnabled')
    ] + [
        ('    public bool UsesExternalFpsUnlocker\n    {\n'
         '        get => IsIslandEnabled.Value && IsSetTargetFrameRateEnabled.Value;\n    }\n\n', ''),
    ])
    # Keep the legacy gate intact. Only the frame rate handler owns its status.
    assert 'get => EnabledLegacyIslandFeatures.Length > 0;' in options.read_text(encoding='utf-8')
    assert 'isIslandEnabled: IsIslandEnabled.Value,' in options.read_text(encoding='utf-8')
    life = game / 'GameLifeCycle.cs'
    edit(life, [
        ('    public static IObservableProperty<bool> IsIslandConnected',
         '    public static IObservableProperty<bool> IsFrameRateConnected { get; } = Property.CreateObservable(false);\n\n'
         '    public static IObservableProperty<bool> IsIslandConnected'),
        ('            IsIslandConnected.Value = false;', '            IsIslandConnected.Value = false;\n            IsFrameRateConnected.Value = false;'),
    ])
    edit(app / 'ViewModel/Game/LaunchGameViewModel.cs', [
        ('    public IReadOnlyObservableProperty<bool> IsIslandConnected',
         '    public IReadOnlyObservableProperty<bool> IsFrameRateConnected { get => GameLifeCycle.IsFrameRateConnected.AsReadOnly(); }\n\n'
         '    public IReadOnlyObservableProperty<bool> IsIslandConnected'),
    ])
    fps = handler / 'LaunchExecutionFpsUnlockerHandler.cs'
    edit(fps, [
        ('        bool managesConnectionState = !context.LaunchOptions.RequiresLegacyIslandInjection;\n', ''),
        ('enabled: context.LaunchOptions.IsSetTargetFrameRateEnabled.Value,', 'enabled: context.LaunchOptions.UsesExternalFpsUnlocker,'),
        ('enabled: context.LaunchOptions.IsIslandEnabled.Value && context.LaunchOptions.IsSetTargetFrameRateEnabled.Value,',
         'enabled: context.LaunchOptions.UsesExternalFpsUnlocker,'),
        ('''                        if (managesConnectionState)
                        {
                            await context.TaskContext.SwitchToMainThreadAsync();
                            GameLifeCycle.IsIslandConnected.Value = true;
                        }''',
         '''                        await context.TaskContext.SwitchToMainThreadAsync();
                        GameLifeCycle.IsFrameRateConnected.Value = true;'''),
        ('''            if (managesConnectionState)
            {
                await context.TaskContext.SwitchToMainThreadAsync();
                GameLifeCycle.IsIslandConnected.Value = false;
            }''',
         '''            await context.TaskContext.SwitchToMainThreadAsync();
            GameLifeCycle.IsFrameRateConnected.Value = false;'''),
        *[(re.compile(r'3\. 若暂不需要解锁帧率，请在「启动游戏」注入面板关闭「帧率限制解除」。(?="\);' + tail + ')'),
           '3. 若暂不需要解锁帧率，请在「启动游戏 → 帧率解锁」关闭独立帧率解锁。')
          for tail in (r'\n        }\n\n        if', r'\n        }\n\n        return')],
    ])
    text = fps.read_text(encoding='utf-8')
    assert not any(x in text for x in ('IsIslandEnabled', 'IsIslandConnected', 'RequiresLegacyIslandInjection', 'managesConnectionState'))
    assert text.count('enabled: context.LaunchOptions.UsesExternalFpsUnlocker,') == 2


    # Only replace the guidance strings. Legacy feature handling is unchanged.
    for path in (handler / 'LaunchExecutionGameProcessStartHandler.cs', game / 'Island/GameIslandInterop.cs'):
        text = path.read_text(encoding='utf-8')
        updated, count = re.subn(
            r'1\. [^"\n]*保留总开关与「帧率限制解除」[^"\n]*?。(?=\\n")',
            '1. 若仅需帧率解锁，请关闭「注入」总开关，在「启动游戏 → 帧率解锁」单独启用。使用启动预设时请一并检查。',
            text)
        updated = updated.replace('请关闭除「帧率限制解除」外的旧版注入开关（{enabledFeatures}）。',
                                  '请关闭「注入」总开关，并在「启动游戏 → 帧率解锁」单独设置帧率。当前旧版选项有{enabledFeatures}。')
        assert count == (2 if path.name == 'GameIslandInterop.cs' else 4)
        assert '保留总开关' not in updated and '关闭除「帧率限制解除」' not in updated
        edit(path, [(text, updated)])


def change_page(page):
    text = page.read_text(encoding='utf-8')
    pivot = '            <PivotItem Header="{shuxm:ResourceString Name=ViewPageLaunchGameIslandOptionsHeader}">'
    before = text.index(pivot)
    after = text.index('            </PivotItem>', before)
    old = text[before:after]
    header = old[:old.index('                        <ScrollView\n')]
    controls = old[len(header):]
    # The FPS rows used to share their grid with other options. Remove only
    # these five controls and close the gaps in the three-column legacy grid.
    def compact(match):
        row, col = int(match['row']), int(match['col'])
        if (row, col) in ((1, 0), (1, 1), (2, 0), (2, 1)):
            assert 'Fps' in match[0] or 'FrameRateEnabled' in match[0]
            return ''
        if row == 0:
            return match[0]
        r, c = (1, 0) if row == 1 else divmod(3 * row + col - 5, 3)
        return match[0].replace(f'Grid.Row="{row}"', f'Grid.Row="{r}"', 1).replace(
            f'Grid.Column="{col}"', f'Grid.Column="{c}"', 1)
    pattern = re.compile(
        r'^ {32}<(?:wl:LiquidGlassToggleSwitch|NumberBox|TeachingTip|StackPanel)\n'
        r'(?: {36}(?:x:Name|Title)="[^"]+"\n)* {36}Grid.Row="(?P<row>\d+)"\n {36}Grid.Column="(?P<col>\d+)".*?'
        r'(?=^ {32}<(?!/)|^ {28}</Grid>)', re.M | re.S)
    controls, n = pattern.subn(compact, controls)
    assert n == 35, n
    assert 'Fps' not in controls and 'FrameRateEnabled' not in controls
    controls = controls.replace('                                    <RowDefinition Height="auto"/>\n' * 13,
                                '                                    <RowDefinition Height="auto"/>\n' * 9)
    header = header.replace('IsOn="{x:Bind DataContext.LaunchOptions.IsIslandEnabled.Value,',
                            'AutomationProperties.AutomationId="LegacyMasterSwitch"\n'
                            '                                IsOn="{x:Bind DataContext.LaunchOptions.IsIslandEnabled.Value,')
    controls = controls.replace('Header="{shuxm:ResourceString Name=ViewPageLaunchGameTargetFovHotSwitchHeader}"',
                                'AutomationProperties.AutomationId="LegacyFovSwitch"\n'
                                '                                    Header="{shuxm:ResourceString Name=ViewPageLaunchGameTargetFovHotSwitchHeader}"')
    separate = (HERE / 'FrameRatePage.xaml').read_text(encoding='utf-8')
    edit(page, [(old, separate + '\n' + header + controls)])


def change_overlay(overlay):
    text = overlay.read_text(encoding='utf-8')
    anchor = text.index('            <cwc:Case Value="Island">')
    end = text.index('            </cwc:Case>', anchor)
    old = text[anchor:end]
    gate = 'IsEnabled="{x:Bind DataContext.LaunchOptions.IsIslandEnabled.Value, Mode=OneWay}"'
    assert old.count(gate) == 1
    group = old.replace('\n                    ' + gate, '')
    pos = group.index('                        <ToggleSplitButton', group.index('</ToggleSplitButton>'))
    rest = group.rindex('                    </StackPanel>')
    replacement = (group[:pos] + '                        <ContentControl VerticalContentAlignment="Stretch"\n'
                   '                            ' + gate + '>\n'
                   '                            <StackPanel Orientation="Horizontal" Spacing="4">\n'
                   + textwrap.indent(group[pos:rest], '        ')
                   + '                            </StackPanel>\n                        </ContentControl>\n' + group[rest:])
    edit(overlay, [(old, replacement)])


def change_labels(app):
    labels = json.loads((HERE / 'fps_labels.json').read_text(encoding='utf-8'))
    assert len(labels) == 15
    key = 'ViewPageLaunchGameTargetFpsHotSwitchHeader'
    for filename, (tab, toggle, hint) in labels.items():
        resource = app / 'Resource/Localization' / filename
        keys = {'ViewPageLaunchGameFpsOptionsHeader': tab, 'ViewPageLaunchGameIndependentFpsDescription': hint}
        extra = ''.join(f'  <data name="{name}" xml:space="preserve">\n    <value>{escape(value)}</value>\n  </data>\n'
                        for name, value in keys.items())
        edit(resource, [
            (re.compile(r'(<data name="' + key + r'"[^>]*>\s*<value>)[^<]*(</value>)'), lambda m: m[1] + escape(toggle) + m[2]),
            ('</root>', extra + '</root>'),
        ])
        tree = ET.parse(resource)
        for name, value in {**keys, key: toggle}.items():
            assert tree.findtext(f"data[@name='{name}']/value") == value


def check_gates(view):
    tree = ET.parse(view)
    parents = {c: p for p in tree.iter() for c in p}
    # WinUI panels derive from FrameworkElement. Only Control exposes IsEnabled.
    for node in tree.iter():
        if node.tag.split('}')[-1] in ('Grid', 'StackPanel', 'Border'):
            assert 'IsEnabled' not in node.attrib, (view.name, node.tag)
    def ancestry(node):
        while node is not None:
            yield node
            node = parents.get(node)
    if view.name == 'LaunchGamePage.xaml':
        container = next(k for k in tree.iter() if 'IslandOptionsGrid' in k.attrib.values())
        grid = next(k for k in container.iter() if k.tag.endswith('}ScrollView'))[0]
        cells = [(int(k.get('Grid.Row')), int(k.get('Grid.Column'))) for k in grid
                 if 'Grid.Row' in k.attrib and not k.tag.endswith('}TeachingTip')]
        assert sorted(cells) == [divmod(i, 3) for i in range(27)], cells
    counts = {'fps': 0, 'legacy': 0}
    for node in tree.iter():
        binding = node.get('IsOn') or node.get('IsChecked') or node.get('Value') or ''
        if 'DataContext.LaunchOptions.' not in binding or 'IsIslandEnabled' in binding:
            continue
        path = list(ancestry(node))
        if not any('IslandOptionsGrid' in k.attrib.values() or 'FrameRateTab' in k.attrib.values()
                   or k.get('Value') == 'Island' for k in path):
            continue
        fps = any(name in binding for name in ('TargetFps.Value', 'FrameRateEnabled.Value'))
        gated = any('IsIslandEnabled.Value' in k.get('IsEnabled', '') for k in path)
        assert gated != fps, (view.name, binding)
        counts['fps' if fps else 'legacy'] += 1
        if fps and 'TargetFps.Value' in binding:
            assert (node.get('Minimum'), node.get('Maximum')) == ('10', '240')
    assert counts['fps'] == (4 if view.name == 'LaunchGamePage.xaml' else 3), counts
    assert counts['legacy'] >= (20 if view.name == 'LaunchGamePage.xaml' else 6), counts
    print(f"::notice::{view.name} independent FPS controls {counts['fps']}, master-gated legacy controls {counts['legacy']}")


def apply(app):
    views = app / 'UI/Xaml/View'
    page = views / 'Page/LaunchGamePage.xaml'
    overlay = views / 'OverlayView.xaml'
    change_preferences(app)
    change_page(page)
    change_overlay(overlay)
    change_labels(app)
    check_gates(page)
    check_gates(overlay)
