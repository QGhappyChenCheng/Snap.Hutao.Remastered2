// Licensed under the MIT license.

using Snap.Hutao.Remastered.Service.Game.Launching.Handler;
using Snap.Hutao.Remastered.Service.Game.Preset;
using System.Text.Json;

namespace Snap.Hutao.Remastered.Test.RuntimeBehavior;

[TestClass]
public sealed class FrameRateSettingsTest
{
    [TestMethod]
    public void MissingPresetMembersMatchFreshProfile()
    {
        LaunchGamePresetSettings preset = JsonSerializer.Deserialize<LaunchGamePresetSettings>("{}")!;
        Assert.AreEqual(120, FpsUnlockerStateFormatter.ReadFps(null, FpsUnlockerStateFormatter.DefaultFps));
        Assert.AreEqual(120, preset.TargetFps);
        Assert.IsFalse(preset.IsSetTargetFrameRateEnabled);
        Assert.IsFalse(preset.IsIslandEnabled);
        Assert.IsTrue(preset.HasIndependentFrameRateSwitch);
        Assert.AreEqual(10, preset.BackgroundTargetFps);
        Assert.IsFalse(preset.IsBackgroundFrameRateEnabled);
        Assert.IsFalse(preset.IsSetFieldOfViewEnabled);
        Assert.IsFalse(preset.DisablePlayerPerspective);
    }

    [TestMethod]
    public void ExistingPresetKeepsValidChoices()
    {
        const string json = """{"TargetFps":144,"BackgroundTargetFps":30,"IsSetTargetFrameRateEnabled":false,"IsBackgroundFrameRateEnabled":true,"IsSetFieldOfViewEnabled":true,"DisablePlayerPerspective":true}""";
        LaunchGamePresetSettings preset = JsonSerializer.Deserialize<LaunchGamePresetSettings>(json)!;
        Assert.AreEqual(144, preset.TargetFps);
        Assert.AreEqual(30, preset.BackgroundTargetFps);
        Assert.IsFalse(preset.IsSetTargetFrameRateEnabled);
        Assert.IsTrue(preset.IsBackgroundFrameRateEnabled);
        Assert.IsTrue(preset.IsSetFieldOfViewEnabled);
        Assert.IsTrue(preset.DisablePlayerPerspective);
    }

    [TestMethod]
    public void LegacyPresetIsBoundedBeforeApplicationAndResave()
    {
        LaunchGamePresetSettings preset = JsonSerializer.Deserialize<LaunchGamePresetSettings>(
            """{"TargetFps":2000,"BackgroundTargetFps":3}""")!;
        Assert.AreEqual(240, preset.TargetFps);
        Assert.AreEqual(10, preset.BackgroundTargetFps);
        preset.TargetFps = int.MinValue;
        preset.BackgroundTargetFps = int.MaxValue;
        using JsonDocument saved = JsonDocument.Parse(JsonSerializer.Serialize(preset));
        Assert.AreEqual(10, saved.RootElement.GetProperty("TargetFps").GetInt32());
        Assert.AreEqual(240, saved.RootElement.GetProperty("BackgroundTargetFps").GetInt32());
    }

    [TestMethod]
    [DataRow("3", 10)]
    [DataRow("10", 10)]
    [DataRow("60", 60)]
    [DataRow("120", 120)]
    [DataRow("144", 144)]
    [DataRow("239", 239)]
    [DataRow("240", 240)]
    [DataRow("241", 240)]
    [DataRow("2000", 240)]
    [DataRow("-2147483648", 10)]
    [DataRow("2147483647", 240)]
    public void SavedValuesRespectBothBoundaries(string saved, int expected)
    {
        Assert.AreEqual(expected, FpsUnlockerStateFormatter.ReadFps(saved, 120));
    }

    [TestMethod]
    public void InvalidSettingsUseTheirOwnDefault()
    {
        foreach (string? value in new string?[] { null, "", "   ", "invalid", "120.5", "2147483648" })
        {
            Assert.AreEqual(120, FpsUnlockerStateFormatter.ReadFps(value, FpsUnlockerStateFormatter.DefaultFps));
            Assert.AreEqual(10, FpsUnlockerStateFormatter.ReadFps(value, FpsUnlockerStateFormatter.MinFps));
        }
    }

    [TestMethod]
    public void FinalStateAlsoBoundsBothTargets()
    {
        Assert.AreEqual("enabled=1\ntargetFps=240\nbgEnabled=1\nbgFps=240\nstop=0\n",
            FpsUnlockerStateFormatter.FormatState(true, 241, true, 2000));
        Assert.AreEqual("enabled=0\ntargetFps=10\nbgEnabled=0\nbgFps=10\nstop=1\n",
            FpsUnlockerStateFormatter.FormatState(false, -1, false, 3, true));
    }

    [TestMethod]
    [DataRow(false, false, false)]
    [DataRow(false, true, false)]
    [DataRow(true, false, false)]
    [DataRow(true, true, true)]
    public void PreviousSettingsPreserveEffectiveState(bool master, bool fps, bool expected)
    {
        Assert.AreEqual(expected, FrameRatePreference.FromPrevious(master, fps));
        string json = JsonSerializer.Serialize(new { IsSetTargetFrameRateEnabled = fps, IsIslandEnabled = master });
        LaunchGamePresetSettings migrated = JsonSerializer.Deserialize<LaunchGamePresetSettings>(json)!;
        Assert.AreEqual(master, migrated.IsIslandEnabled);
        Assert.AreEqual(expected, migrated.IsSetTargetFrameRateEnabled);
        Assert.IsTrue(migrated.HasIndependentFrameRateSwitch);
        migrated.IsIslandEnabled = !master;
        LaunchGamePresetSettings reloaded = JsonSerializer.Deserialize<LaunchGamePresetSettings>(JsonSerializer.Serialize(migrated))!;
        Assert.AreEqual(expected, reloaded.IsSetTargetFrameRateEnabled);
        Assert.AreEqual(!master, reloaded.IsIslandEnabled);
    }

    [TestMethod]
    public void PreviousPresetWithOmittedChildDefaultsToOldMaster()
    {
        LaunchGamePresetSettings preset = JsonSerializer.Deserialize<LaunchGamePresetSettings>("""{"IsIslandEnabled":true}""")!;
        Assert.IsTrue(preset.IsSetTargetFrameRateEnabled);
        Assert.IsTrue(preset.HasIndependentFrameRateSwitch);
    }

    [TestMethod]
    [DataRow(false, false)]
    [DataRow(false, true)]
    [DataRow(true, false)]
    [DataRow(true, true)]
    public void IndependentSwitchesRoundTrip(bool master, bool fps)
    {
        LaunchGamePresetSettings original = new()
        {
            IsIslandEnabled = master,
            IsSetTargetFrameRateEnabled = fps,
            TargetFps = 165,
            IsBackgroundFrameRateEnabled = true,
            BackgroundTargetFps = 42,
        };
        string json = JsonSerializer.Serialize(original);
        LaunchGamePresetSettings copy = JsonSerializer.Deserialize<LaunchGamePresetSettings>(json)!;
        Assert.AreEqual(master, copy.IsIslandEnabled);
        Assert.AreEqual(fps, copy.IsSetTargetFrameRateEnabled);
        Assert.AreEqual(165, copy.TargetFps);
        Assert.AreEqual(42, copy.BackgroundTargetFps);
        Assert.IsTrue(copy.IsBackgroundFrameRateEnabled);
        Assert.IsTrue(copy.HasIndependentFrameRateSwitch);
    }
}
