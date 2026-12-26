// Licensed under the MIT license.
using System.Diagnostics;
using System.Reflection;
using System.Runtime.InteropServices;

internal static class Program
{
    private static readonly Version Current = new(Assembly.GetExecutingAssembly()
        .GetCustomAttribute<AssemblyInformationalVersionAttribute>()!.InformationalVersion.Split('+')[0]);

    [DllImport("user32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
    private static extern int MessageBoxW(nint window, string message, string caption, uint flags);

    private static int Main(string[] args)
    {
        try
        {
            string root = AppContext.BaseDirectory;
            string app = Path.Combine(root, "App");
            string executable = Path.Combine(app, "Snap.Hutao.Remastered.exe");
            if (!File.Exists(executable) || !File.Exists(Path.Combine(app, "resources.pri")))
            {
                throw new FileNotFoundException("未找到 App 目录下的程序或资源文件，请完整解压便携包后运行。", executable);
            }

            var start = new ProcessStartInfo(executable) { WorkingDirectory = app, UseShellExecute = false };
            bool skip = Environment.GetEnvironmentVariable("SNAP_HUTAO_SKIP_UPDATE_CHECK") == "1";
            foreach (string arg in args)
            {
                if (arg.Equals("--skip-update-check", StringComparison.OrdinalIgnoreCase)) skip = true;
                else start.ArgumentList.Add(arg);
            }
            if (!skip && OfferUpdate(root)) return 0;

#if LOCAL_SYNC
            PortableLocalSync.RunOnce(root, app);
#endif
            string profile = Path.Combine(root, "Snap.Hutao.Data");
            Directory.CreateDirectory(profile);
            start.Environment["SNAP_HUTAO_PROFILE_ROOT"] = profile;
            using var process = Process.Start(start) ?? throw new InvalidOperationException("无法启动 Snap Hutao Remastered。");
            return 0;
        }
        catch (Exception error)
        {
            MessageBoxW(0, error.Message, $"Snap Hutao Remastered 便携版 ({Current})", 0x10);
            return 1;
        }
    }

    private static bool OfferUpdate(string root)
    {
        string script = Path.Combine(root, "Update-Portable.cmd");
        if (!File.Exists(script)) return false;
        try
        {
            if (ReleaseFeed.LatestVersion() is not Version latest || latest <= Current) return false;
            string prompt = $"检测到新版本 v{latest}（当前版本 {Current}）。\n\n是否立即启动更新脚本更新到最新版本？\n（个人数据 Snap.Hutao.Data 会完整保留）";
            if (MessageBoxW(0, prompt, "Snap Hutao Remastered 便携版更新", 0x10044) != 6) return false;
            using var process = Process.Start(new ProcessStartInfo(script) { WorkingDirectory = root, UseShellExecute = true });
            return process is not null;
        }
        catch
        {
            // Update checks are optional. Continue startup if the network is unavailable.
            return false;
        }
    }
}
