"""Apply the GPTRefrash settings changes to the hash-pinned portable source."""
from pathlib import Path
import re
import shutil
import xml.etree.ElementTree as ET

HERE = Path(__file__).resolve().parent
PRESET_PART = "LaunchGamePresetSettings.FrameRate.cs"
FPS_BINDING = re.compile(r"DataContext\.LaunchOptions\.(?:Background)?TargetFps\.Value, Mode=TwoWay")


def edit(path, changes):
    """Fail on layout drift. Preserve the original line endings."""
    data = path.read_bytes()
    eol = "\r\n" if b"\r\n" in data else "\n"
    text = data.decode("utf-8").replace("\r\n", "\n")
    for before, after in changes:
        if isinstance(before, str):
            if text.count(before) != 1:
                raise ValueError(f"Expected one match in {path.name}")
            text = text.replace(before, after)
        else:
            text, count = before.subn(after, text)
            if count != 1:
                raise ValueError(f"Expected one block in {path.name}")
    path.write_bytes(text.replace("\n", eol).encode("utf-8"))


def set_limits(path, expected):
    def control(match):
        tag = match.group()
        if not FPS_BINDING.search(tag):
            return tag
        if tag.startswith("<NumberBox"):
            tag = tag.replace('Maximum="2000"', 'Maximum="240"')
            tag = tag.replace('SpinButtonPlacementMode=', 'ValidationMode="InvalidInputOverwritten"\n                                    SpinButtonPlacementMode=')
        else:
            tag = tag.replace('Maximum="160"', 'Maximum="240"')
        return tag.replace('Minimum="1"', 'Minimum="10"')

    raw = path.read_bytes().decode("utf-8")
    text = re.sub(r"<(?:NumberBox|Slider|wl:LiquidGlassSlider)\s[^<>]*/>", control, raw)
    if "\r\n" in raw:
        text = text.replace("\r\n", "\n").replace("\n", "\r\n")
    found = []
    for tag in ET.fromstring(text).iter():
        value = tag.get("Value", "")
        if not FPS_BINDING.search(value):
            continue
        kind = tag.tag.split("}")[-1]
        found.append((kind, "BackgroundTargetFps" in value))
        assert tag.get("Maximum") == "240" and tag.get("Minimum") == "10"
        if kind == "NumberBox":
            assert tag.get("ValidationMode") == "InvalidInputOverwritten"
    assert sorted(found) == sorted(expected), path.name
    path.write_bytes(text.encode("utf-8"))


def apply(app):
    game = app / "Service/Game"
    tests = app.with_name(app.name + ".Test")
    edit(game / "Launching/Handler/FpsUnlockerStateFormatter.cs", [
        ("public const int MaxFps = 1000;", """public const int DefaultFps = 120;
    public const int MaxFps = 240;

    public static int ReadFps(string? saved, int fallback)
    {
        return int.TryParse(saved, NumberStyles.Integer, CultureInfo.InvariantCulture, out int fps)
            ? ClampFps(fps)
            : ClampFps(fallback);
    }"""),
    ])

    options = game / "LaunchOptions.cs"
    edit(options, [
        ("using Snap.Hutao.Remastered.Win32;\n", ""),
        ("CreateProperty(SettingKeys.LaunchTargetFps, InitializeTargetFpsWithScreenFps)",
         "CreateFpsProperty(SettingKeys.LaunchTargetFps, FpsUnlockerStateFormatter.DefaultFps)"),
        ("CreateProperty(SettingKeys.LaunchBackgroundTargetFps, 3)",
         "CreateFpsProperty(SettingKeys.LaunchBackgroundTargetFps, FpsUnlockerStateFormatter.MinFps)"),
        (re.compile(r"    private static int InitializeTargetFpsWithScreenFps\(\)\n    \{[^{}]*\n    \}"),
         """    private IObservableProperty<int> CreateFpsProperty(string key, int defaultValue)
    {
        return CreatePropertyForStructUsingCustom<int>(
            key,
            defaultValue,
            saved => FpsUnlockerStateFormatter.ReadFps(saved, defaultValue),
            static fps => FpsUnlockerStateFormatter.ClampFps(fps).ToString(System.Globalization.CultureInfo.InvariantCulture));
    }"""),
    ])
    defaults = options.read_text(encoding="utf-8")
    for key in ("LaunchIsIslandEnabled", "LaunchIsSetFieldOfViewEnabled",
                "LaunchDisablePlayerPerspective", "LaunchBackgroundFrameRateEnabled"):
        assert f"CreateProperty(SettingKeys.{key}, false)" in defaults
    assert "CreateProperty(SettingKeys.LaunchIsSetTargetFrameRateEnabled, true)" in defaults

    # Link the production preset fields into the portable test project so JSON
    # deserialization (including missing fields) is exercised without WinUI.
    preset = game / "Preset/LaunchGamePresetSettings.cs"
    members = ["IsSetFieldOfViewEnabled", "DisablePlayerPerspective",
               "IsSetTargetFrameRateEnabled", "IsBackgroundFrameRateEnabled",
               "TargetFps", "BackgroundTargetFps"]
    edit(preset, [
        ("public sealed class LaunchGamePresetSettings", "public sealed partial class LaunchGamePresetSettings"),
        *((re.compile(r"    public (?:int|bool) " + name + r" \{ get; set; \}[^\n]*\n\n"), "") for name in members),
    ])
    shutil.copyfile(HERE / PRESET_PART, preset.parent / PRESET_PART)
    edit(tests / (tests.name + ".csproj"), [
        ("</Project>", f"""  <ItemGroup>
    <Compile Include="../{app.name}/Service/Game/Preset/{PRESET_PART}" Link="Production/Game/{PRESET_PART}" />
  </ItemGroup>
</Project>"""),
    ])
    edit(tests / "RuntimeBehavior/FpsUnlockerRoutingTest.cs", [
        ("ClampFpsRespectsGenshinFpsUnlockBounds", "ClampFpsRespectsPortableBounds"),
        ("1000, FpsUnlockerStateFormatter.ClampFps(2000)", "240, FpsUnlockerStateFormatter.ClampFps(2000)"),
    ])
    shutil.copyfile(HERE / "FrameRateSettingsTest.cs", tests / "RuntimeBehavior/FrameRateSettingsTest.cs")

    views = app / "UI/Xaml/View"
    page = views / "Page/LaunchGamePage.xaml"
    edit(page, [
        (re.compile(r'(?<=Subtitle=")帧率解锁已独立替换为[^"]+'),
         "使用开源 34736384/genshin-fps-unlock（MIT）。前台默认 120 FPS，前后台均可设置 10–240 FPS。仅开启帧率功能时不加载 FullTrust.exe、Snap.ContentDelivery 或 UnlockerIsland_*.dll。使用第三方工具仍有风险。"),
    ])
    set_limits(page, [("NumberBox", False), ("NumberBox", True)])
    set_limits(views / "OverlayView.xaml", [("Slider", False), ("LiquidGlassSlider", False)])
    print("::notice::Verified 120 FPS default, 10-240 bounds on both NumberBoxes and overlay sliders, and default-off legacy options")

    # Replace stale "-1 means unlimited" guidance in every shipped language.
    import json
    from xml.sax.saxutils import escape
    labels = json.loads((HERE / "fps_tooltips.json").read_text(encoding="utf-8"))
    key = "ViewPageLaunchGameUnlockFpsDescription"
    pattern = re.compile(r'(<data name="' + key + r'"[^>]*>\s*<value>)[^<]*(</value>)')
    assert len(labels) == 15
    for filename, caption in labels.items():
        assert "120 FPS" in caption and "10–240 FPS" in caption and "-1" not in caption
        resource = app / "Resource/Localization" / filename
        edit(resource, [(pattern, lambda m: m[1] + escape(caption) + m[2])])
        assert ET.parse(resource).findtext(f"data[@name='{key}']/value") == caption
    print(f"::notice::Checked the target frame rate tooltip in {len(labels)} languages")
