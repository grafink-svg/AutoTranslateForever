Option Explicit
Dim shell, fso, base, host
Set shell = CreateObject("WScript.Shell")
Set fso = CreateObject("Scripting.FileSystemObject")
base = fso.GetParentFolderName(WScript.ScriptFullName)
host = fso.BuildPath(shell.ExpandEnvironmentStrings("%SystemRoot%"), "System32\wscript.exe")
shell.Run Chr(34) & host & Chr(34) & " " & Chr(34) & fso.BuildPath(base, "Inicio_automatico.vbs") & Chr(34) & " /remove", 1, False
