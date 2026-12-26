// Licensed under the MIT license.
using System.Diagnostics;
using System.Security.Cryptography;

internal static class PortableLocalSync
{
    // Replaced during packaging after the .cmd has its final CRLF encoding.
    private const string BundledScriptSha256 = "BUNDLED_SCRIPT_SHA256";

    // 0.2.5 replaces App but cannot invoke the new post-update step itself.
    // A freshly unpacked portable copy also has no marker yet.
    internal static void RunOnce(string folder, string app)
    {
        if (!OperatingSystem.IsWindows() || File.Exists(Path.Combine(app, ".local-components-checked")))
        {
            return;
        }

        try
        {
            // Only run the exact release script. Keep the read handle open until
            // the child has finished and never pass user input to the shell.
            string path = Path.Combine(folder, "Update-Portable.cmd");
            if ((File.GetAttributes(path) & FileAttributes.ReparsePoint) != 0)
            {
                return;
            }
            using FileStream file = File.OpenRead(path);
            if (!Convert.ToHexString(SHA256.HashData(file)).Equals(BundledScriptSha256, StringComparison.OrdinalIgnoreCase))
            {
                return;
            }

            using Process? operation = Process.Start(new ProcessStartInfo
            {
                FileName = Path.Combine(Environment.SystemDirectory, "cmd.exe"),
                Arguments = @"/d /c .\Update-Portable.cmd -SyncLocalOnly -NonInteractive -NoLaunch",
                WorkingDirectory = folder,
                UseShellExecute = false,
                CreateNoWindow = true,
            });
            operation?.WaitForExit(15000);
        }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException or System.ComponentModel.Win32Exception or InvalidOperationException or CryptographicException)
        {
            // An unavailable local snapshot must not stop the portable app.
        }
    }
}
