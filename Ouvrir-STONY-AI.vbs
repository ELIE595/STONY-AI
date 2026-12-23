' STONY AI - ouverture comme une application : interface dans sa fenetre, sans fenetre PowerShell.
' Fichier en ASCII pur, sans marque BOM : avec une marque UTF-8, Windows refuse le fichier (Invalid character).
' Si STONY AI tourne deja, sa fenetre est simplement rouverte.
Set objShell = CreateObject("WScript.Shell")
objShell.CurrentDirectory = CreateObject("Scripting.FileSystemObject").GetParentFolderName(WScript.ScriptFullName)
objShell.Run "powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File ""StonyAI.ps1"" -Gui", 0, False
