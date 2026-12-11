using System;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Reflection;
using System.Windows.Forms;

[assembly: AssemblyTitle("XQ55 ADB Manager")]
[assembly: AssemblyProduct("XQ55 ADB Manager")]
[assembly: AssemblyCompany("XQ55.com")]
[assembly: AssemblyDescription("XQ55 ADB Manager launcher")]
[assembly: AssemblyVersion("@VER@.0.0")]
[assembly: AssemblyFileVersion("@VER@.0.0")]

static class Program
{
    [STAThread]
    static void Main()
    {
        string root = AppDomain.CurrentDomain.BaseDirectory;
        string dir = Path.Combine(root, "files");
        string script = null;
        if (Directory.Exists(dir))
            script = Directory.GetFiles(dir, "XQ55_ADB_Manager_*.ps1").OrderBy(f => f).LastOrDefault();
        if (script == null)
        {
            MessageBox.Show("لم يُعثر على ملفات البرنامج في المجلد files بجانب هذا الملف.", "XQ55 ADB Manager",
                MessageBoxButtons.OK, MessageBoxIcon.Error, MessageBoxDefaultButton.Button1,
                MessageBoxOptions.RtlReading | MessageBoxOptions.RightAlign);
            return;
        }
        string ps = Path.Combine(Environment.SystemDirectory, @"WindowsPowerShell\v1.0\powershell.exe");
        ProcessStartInfo psi = new ProcessStartInfo(ps, "-NoProfile -ExecutionPolicy Bypass -STA -File \"" + script + "\"");
        psi.UseShellExecute = false;
        psi.CreateNoWindow = true;
        psi.WorkingDirectory = dir;
        Process.Start(psi);
    }
}
