Set WshShell = CreateObject("WScript.Shell")
Set fso = CreateObject("Scripting.FileSystemObject")
scriptDir = fso.GetParentFolderName(WScript.ScriptFullName)
batPath = fso.BuildPath(scriptDir, "Hermes.bat")
If Not fso.FileExists(batPath) Then
  MsgBox "找不到 Hermes.bat：" & batPath, vbCritical, "Hermes"
  WScript.Quit 1
End If
' cmd /k keeps the window open so you always see progress and errors.
WshShell.Run "cmd /c ""cd /d """ & scriptDir & """ && Hermes.bat""", 1, True
