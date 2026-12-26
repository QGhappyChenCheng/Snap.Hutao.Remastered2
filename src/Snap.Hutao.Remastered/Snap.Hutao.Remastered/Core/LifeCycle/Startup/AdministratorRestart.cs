// Copyright (c) DGP Studio. All rights reserved.
// Licensed under the MIT license.

using Microsoft.Windows.AppLifecycle;
using Snap.Hutao.Remastered.Factory.Process;
using System.Diagnostics;

namespace Snap.Hutao.Remastered.Core.LifeCycle.Startup;

/// <summary>Requests elevation with normal Windows consent before the first XAML window.</summary>
internal static partial class AdministratorRestart
{
    public static bool ShouldRestart()
    {
        return ShouldRestart(Environment.IsPrivilegedProcess);
    }

    /// <summary>Starts the elevated instance; false means the user declined or it failed.</summary>
    public static bool TryStart(string[] args)
    {
        try
        {
            string? currentProcessPath = Environment.ProcessPath ?? Process.GetCurrentProcess().MainModule?.FileName;
            ArgumentNullException.ThrowIfNull(currentProcessPath);

            string forwardedArguments = RuntimeEnvironment.IsUnpackaged
                ? GetForwardedArguments(args)
                : GetAppModelForwardedArguments();

            ProcessFactory.StartUsingShellExecuteRunAs(currentProcessPath, forwardedArguments);
            return true;
        }
        catch (System.ComponentModel.Win32Exception ex) when (ex.NativeErrorCode == 1223) // ERROR_CANCELLED
        {
            // Bootstrap reclaims the single-instance key and opens normally.
            return false;
        }
        catch (Exception ex)
        {
            SentrySdk.CaptureException(ex);
            return false;
        }
    }

    private static string GetForwardedArguments(string[] args)
    {
        return string.Join(' ', args.Select(static arg => arg.Contains(' ') ? $"\"{arg}\"" : arg));
    }

    private static string GetAppModelForwardedArguments()
    {
        try
        {
            HutaoActivationArguments activation = HutaoActivationArguments.FromAppActivationArguments(AppInstance.GetCurrent().GetActivatedEventArgs());
            return activation switch
            {
                { Kind: HutaoActivationKind.Protocol, ProtocolActivatedUri: { } uri } => $"\"{uri.OriginalString}\"",
                _ => string.Empty,
            };
        }
        catch (Exception ex)
        {
            SentrySdk.CaptureException(ex);
            return string.Empty;
        }
    }
}
