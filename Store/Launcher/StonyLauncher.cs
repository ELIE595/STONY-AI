// STONY AI — lanceur de l'édition Microsoft Store.
// Démarre StonyAI.ps1 (inclus dans le paquet) avec Windows PowerShell, sans fenêtre de console.
// StonyLauncher.exe ouvre l'interface (-Gui : si STONY AI tourne déjà, sa fenêtre est simplement rouverte).
// StonyStartup.exe (compilé avec /define:SILENT) sert au démarrage avec Windows : service en arrière-plan, sans fenêtre (-NoBrowser).
// 1.0.1 : StonyLauncher.exe affiche un message clair si STONY AI ne peut pas démarrer (au lieu de ne rien montrer).
using System;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Windows.Forms;

static class StonyLauncher
{
    static string LogPath()
    {
        return Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "STONY AI", "startup-error.log");
    }

    static void ShowStartupProblem(int code)
    {
        string detail = "";
        try
        {
            string log = LogPath();
            if (File.Exists(log)) detail = string.Join(Environment.NewLine, File.ReadAllLines(log).Reverse().Take(3).Reverse());
        }
        catch { }
        string text = "STONY AI n'a pas pu démarrer (code " + code + ").";
        if (detail.Contains("MODE-RESTREINT"))
            text += Environment.NewLine + Environment.NewLine + "Windows a bridé PowerShell, souvent à cause de Smart App Control. "
                  + "Ouvrez Sécurité Windows > Contrôle des applications et du navigateur > Smart App Control pour voir son état.";
        if (detail.Length > 0) text += Environment.NewLine + Environment.NewLine + "Détail : " + Environment.NewLine + detail;
        text += Environment.NewLine + Environment.NewLine + "Journal : " + LogPath();
        MessageBox.Show(text, "STONY AI", MessageBoxButtons.OK, MessageBoxIcon.Warning);
    }

    [STAThread]
    static int Main()
    {
        string dir = AppDomain.CurrentDomain.BaseDirectory;
        string script = Path.Combine(dir, "StonyAI.ps1");
        string ps = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.System), @"WindowsPowerShell\v1.0\powershell.exe");
#if SILENT
        string mode = " -NoBrowser";
#else
        string mode = " -Gui";
#endif
        try
        {
            if (!File.Exists(script)) throw new FileNotFoundException("StonyAI.ps1 introuvable dans le paquet.", script);
            var psi = new ProcessStartInfo(ps, "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File \"" + script + "\"" + mode)
            {
                UseShellExecute = false,
                CreateNoWindow = true,
                WorkingDirectory = dir
            };
            Process p = Process.Start(psi);
#if !SILENT
            // 1.0.1 : si PowerShell s'arrête tout de suite avec une erreur (par exemple bloqué par Smart App Control),
            // on l'explique au lieu de ne rien afficher. STONY AI qui démarre normalement continue de tourner : pas de message.
            if (p != null && p.WaitForExit(20000) && p.ExitCode != 0) ShowStartupProblem(p.ExitCode);
#endif
            return 0;
        }
        catch (Exception e)
        {
            try
            {
                string logDir = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "STONY AI");
                Directory.CreateDirectory(logDir);
                File.AppendAllText(Path.Combine(logDir, "startup-error.log"), DateTime.Now.ToString("o") + " Lanceur Store : " + e.Message + Environment.NewLine);
            }
            catch { }
#if !SILENT
            // 1.23.0 : plus d'échec silencieux. Avant, si Windows refusait de lancer PowerShell (Windows en mode S,
            // contrôle des applications de l'entreprise…), l'erreur était seulement écrite dans un journal : l'utilisateur
            // cliquait sur STONY AI et rien ne se passait. Le message explique sans demander de désactiver une protection.
            string why = (e is System.ComponentModel.Win32Exception)
                ? "Windows n'autorise pas STONY AI à démarrer sur ce PC. Cela arrive avec Windows en « mode S » ou quand l'entreprise contrôle les applications. STONY AI ne peut pas fonctionner dans ce mode pour l'instant. Rien n'a été modifié sur votre PC."
                : "STONY AI n'a pas pu démarrer : " + e.Message;
            try { MessageBox.Show(why + Environment.NewLine + Environment.NewLine + "Journal : " + LogPath(), "STONY AI", MessageBoxButtons.OK, MessageBoxIcon.Warning); } catch { }
#endif
            return 1;
        }
    }
}
