' STONY AI — ouverture comme une application : interface dans sa fenêtre, sans fenêtre PowerShell.
' Si STONY AI tourne déjà, sa fenêtre est simplement rouverte. En cas d'erreur, une fenêtre Windows l'explique.
Set objShell = CreateObject("WScript.Shell")
objShell.CurrentDirectory = CreateObject("Scripting.FileSystemObject").GetParentFolderName(WScript.ScriptFullName)
objShell.Run "powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File ""StonyAI.ps1"" -Gui", 0, False
