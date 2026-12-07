using System;
using System.Diagnostics;
using System.IO;
using System.Windows.Forms;

internal static class LegacyLauncher
{
    [STAThread]
    private static void Main()
    {
        string launcher = Path.GetFullPath(Path.Combine(
            AppDomain.CurrentDomain.BaseDirectory, "..", "..", "launcher", "play.bat"));

        try
        {
            Process.Start(new ProcessStartInfo
            {
                FileName = launcher,
                WorkingDirectory = Path.GetDirectoryName(launcher),
                UseShellExecute = true,
            });
        }
        catch (Exception)
        {
            MessageBox.Show("Run the latest play.bat to repair the NewProject launcher.", "NewProject");
        }
    }
}
