// Licensed under the MIT license.

using System;
using System.IO;
using System.Security.Cryptography;

namespace Snap.Hutao.Remastered.Service.Game.ContentDelivery;

/// <summary>Resolves a deliberately packaged, local content-delivery snapshot. It never contacts a server.</summary>
public static class OfflineContentDelivery
{
    public const string DirectoryName = "OfflineContentDelivery";
    public const string FullTrustFileName = "Snap.Hutao.Remastered.FullTrust.exe";
    public const string ManifestFileName = "SHA256SUMS.txt";
    private const string IslandPrefix = "Snap.Hutao.Remastered.UnlockerIsland_";

    public static string DirectoryPath => Path.Combine(AppContext.BaseDirectory, DirectoryName);

    // An explicit offline launch must not fall back to a network fetch if its snapshot is missing.
    public static bool IsEnabled { get; } = IsRequested(AppContext.BaseDirectory, Environment.GetEnvironmentVariable("SNAP_HUTAO_OFFLINE_CONTENT_DELIVERY"));

    public static bool IsRequested(string applicationDirectory, string? optIn)
        => string.Equals(optIn, "1", StringComparison.Ordinal) || Directory.Exists(Path.Combine(applicationDirectory, DirectoryName));

    public static string IslandFileName(Version gameVersion) => $"{IslandPrefix}{gameVersion}.dll";

    public static string RequireFile(string fileName) => RequireFile(DirectoryPath, fileName);

    public static string RequireFile(string directory, string fileName)
    {
        if (!IsAllowedFileName(fileName))
        {
            throw new ArgumentException("Unsupported offline content file name.", nameof(fileName));
        }

        string manifestPath = Path.Combine(directory, ManifestFileName);
        if (!File.Exists(manifestPath))
        {
            throw new InvalidOperationException($"离线资源清单缺失：{manifestPath}。请使用经过核验的资源快照，不会自动联网下载。");
        }

        string? expected = null;
        foreach (string line in File.ReadLines(manifestPath))
        {
            if (string.IsNullOrWhiteSpace(line)) continue;
            if (line.Length < 67 || line[64] != ' ' || line[65] != ' ')
                throw new InvalidDataException("离线资源 SHA-256 清单格式错误。");
            try { _ = Convert.FromHexString(line.AsSpan(0, 64)); }
            catch (FormatException ex) { throw new InvalidDataException("离线资源 SHA-256 清单格式错误。", ex); }
            string name = line[66..];
            if (!IsAllowedFileName(name)) throw new InvalidDataException("离线资源清单含有不支持的文件名。");
            if (!string.Equals(name, fileName, StringComparison.OrdinalIgnoreCase)) continue;
            if (expected is not null) throw new InvalidDataException($"离线资源清单重复：{fileName}");
            expected = line[..64];
        }

        string path = Path.Combine(directory, fileName);
        if (expected is null || !File.Exists(path))
            throw new FileNotFoundException($"离线快照不包含当前版本所需资源：{fileName}。不会使用其他游戏版本的 DLL 或自动下载。", path);

        using FileStream stream = File.OpenRead(path);
        if (!string.Equals(Convert.ToHexString(SHA256.HashData(stream)), expected, StringComparison.OrdinalIgnoreCase))
            throw new InvalidDataException($"离线资源校验失败：{fileName}");

        return path;
    }

    private static bool IsAllowedFileName(string fileName)
    {
        if (string.Equals(fileName, FullTrustFileName, StringComparison.OrdinalIgnoreCase)) return true;
        if (!fileName.StartsWith(IslandPrefix, StringComparison.OrdinalIgnoreCase) || !fileName.EndsWith(".dll", StringComparison.OrdinalIgnoreCase)) return false;
        ReadOnlySpan<char> versionText = fileName.AsSpan(IslandPrefix.Length, fileName.Length - IslandPrefix.Length - 4);
        return Version.TryParse(versionText, out Version? version) && versionText.SequenceEqual(version.ToString().AsSpan());
    }
}
