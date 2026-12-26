// Licensed under the MIT license.

using System.IO;

namespace Snap.Hutao.Remastered.Core;

internal static class PortableProfile
{
    internal static string? Resolve(string? root, string? processPath)
    {
        if (!string.IsNullOrWhiteSpace(root))
        {
            if (!Path.IsPathFullyQualified(root))
            {
                throw new ArgumentException("SNAP_HUTAO_PROFILE_ROOT must be an absolute path.");
            }

            return Path.TrimEndingDirectorySeparator(Path.GetFullPath(root));
        }

        // ShellExecute("runas") can lose the launcher's process-local environment.
        // Only recover an existing profile from this executable's portable layout.
        // Never infer an elevated data path from arguments or the working directory.
        if (string.IsNullOrEmpty(processPath) || !Path.IsPathFullyQualified(processPath) ||
            !string.Equals(Path.GetFileName(processPath), "Snap.Hutao.Remastered.exe", StringComparison.OrdinalIgnoreCase))
        {
            return null;
        }

        string? app = Path.GetDirectoryName(processPath);
        if (!string.Equals(Path.GetFileName(app), "App", StringComparison.OrdinalIgnoreCase) ||
            Path.GetDirectoryName(app) is not string folder)
        {
            return null;
        }

        string profile = Path.Combine(folder, "Snap.Hutao.Data");
        return File.Exists(Path.Combine(folder, "Snap.Hutao.Portable.exe")) &&
               File.Exists(Path.Combine(folder, "portable-version.txt")) &&
               Directory.Exists(profile) ? profile : null;
    }
}
