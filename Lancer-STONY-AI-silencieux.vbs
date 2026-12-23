' STONY AI - lancement sans fenetre PowerShell visible.
' Lance le service en arriere-plan sans ouvrir le navigateur.
' Les mesures de demarrage sont en lecture seule; les reparations demandent une approbation.
Set objShell = CreateObject("WScript.Shell")
objShell.CurrentDirectory = CreateObject("Scripting.FileSystemObject").GetParentFolderName(WScript.ScriptFullName)
objShell.Run "powershell.exe -NoProfile -ExecutionPolicy Bypass -File ""StonyAI.ps1"" -NoBrowser", 0, False
