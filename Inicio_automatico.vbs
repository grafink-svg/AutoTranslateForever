' AutoTranslate Forever 1.3.3 - optional per-user Windows launcher.
' No network, screenshots, keyboard hooks, services or elevation.
Option Explicit
Dim shell, fso, net, base, exe, startupLink, host, mode, ok
Set shell = CreateObject("WScript.Shell")
Set fso = CreateObject("Scripting.FileSystemObject")
Set net = CreateObject("WScript.Network")
base = fso.GetParentFolderName(WScript.ScriptFullName)
exe = fso.BuildPath(base, "AutoTranslateForever.exe")
startupLink = fso.BuildPath(shell.SpecialFolders("Startup"), "AutoTranslate Forever - Inicio automatico.lnk")
host = fso.BuildPath(shell.ExpandEnvironmentStrings("%SystemRoot%"), "System32\wscript.exe")
mode = "install"
If WScript.Arguments.Named.Exists("watch") Then mode = "watch"
If WScript.Arguments.Named.Exists("remove") Then mode = "remove"
If mode = "remove" Then
    On Error Resume Next
    If fso.FileExists(startupLink) Then fso.DeleteFile startupLink, True
    ok = (Err.Number = 0)
    On Error GoTo 0
    If ok Then
        MsgBox "Inicio automatico desactivado. El traductor abierto sigue funcionando hasta que lo cierres.", vbInformation, "AutoTranslate Forever"
    Else
        MsgBox "No se pudo retirar el acceso de inicio. Comprueba los permisos de tu carpeta Inicio.", vbExclamation, "AutoTranslate Forever"
    End If
    WScript.Quit
End If
If Not fso.FileExists(exe) Then
    If mode <> "watch" Then MsgBox "Extrae el ZIP completo y conserva este archivo junto a AutoTranslateForever.exe.", vbExclamation, "AutoTranslate Forever"
    WScript.Quit 1
End If

Dim wmi
On Error Resume Next
Set wmi = GetObject("winmgmts:\\.\root\cimv2")
ok = (Err.Number = 0)
On Error GoTo 0
If Not ok Then
    If mode <> "watch" Then MsgBox "No se pudo consultar la lista de procesos de Windows.", vbExclamation, "AutoTranslate Forever"
    WScript.Quit 1
End If

If mode = "install" Then
    If MsgBox("Activar el inicio automatico para este usuario?" & vbCrLf & _
        "Se iniciara un pequeno monitor al entrar en Windows. Abrira el traductor cuando detecte WoW y lo reabrira si se cierra mientras juegas." & vbCrLf & _
        "Para detenerlo, ejecuta Desactivar_inicio_automatico.vbs.", vbYesNo + vbQuestion, "AutoTranslate Forever") <> vbYes Then WScript.Quit
    Dim link
    On Error Resume Next
    Set link = shell.CreateShortcut(startupLink)
    link.TargetPath = host
    link.Arguments = Quote(WScript.ScriptFullName) & " /watch"
    link.WorkingDirectory = base
    link.Description = "AutoTranslate Forever: abrir traductor al iniciar WoW"
    link.IconLocation = exe & ",0"
    link.Save
    ok = (Err.Number = 0)
    On Error GoTo 0
    If Not ok Then
        MsgBox "No se pudo crear el acceso de inicio. No se ha activado el monitor.", vbExclamation, "AutoTranslate Forever"
        WScript.Quit 1
    End If
    If Not WatcherRunning() Then
        On Error Resume Next
        Err.Clear
        shell.Run Quote(host) & " " & Quote(WScript.ScriptFullName) & " /watch", 0, False
        ok = (Err.Number = 0)
        On Error GoTo 0
        If Not ok Then
            On Error Resume Next
            fso.DeleteFile startupLink, True
            On Error GoTo 0
            MsgBox "No se pudo iniciar el monitor. Usa el programa manualmente o su opcion de inicio con Windows.", vbExclamation, "AutoTranslate Forever"
            WScript.Quit 1
        End If
    End If
    MsgBox "Inicio automatico activado. El traductor se abrira al detectar WoW. No es necesario abrirlo manualmente.", vbInformation, "AutoTranslate Forever"
    WScript.Quit
End If

Dim names, name, query, p, processes, wowRunning, atfRunning, lastLaunch, nowTime, canScan
Set names = CreateObject("Scripting.Dictionary")
names.CompareMode = vbTextCompare
For Each name In Array("Wow.exe", "Wow-64.exe", "WowClassic.exe", "WowClassicT.exe", "WowForever.exe", "ForeverWoW.exe", "WowForever64.exe", "WowForever-64.exe")
    names(name) = True
Next
' Optional exact executable names, one per line; ignored unless syntactically valid.
Dim listFile, line, re
Set re = New RegExp
re.Pattern = "^[A-Za-z0-9 _.-]+\.exe$"
re.IgnoreCase = True
If fso.FileExists(fso.BuildPath(base, "Clientes_WoW.txt")) Then
    Set listFile = fso.OpenTextFile(fso.BuildPath(base, "Clientes_WoW.txt"), 1)
    Do Until listFile.AtEndOfStream
        line = Trim(listFile.ReadLine)
        If re.Test(line) Then names(line) = True
    Loop
    listFile.Close
End If
query = "SELECT * FROM Win32_Process WHERE Name='AutoTranslateForever.exe' OR Name='TranslateForever.exe'"
For Each name In names.Keys
    query = query & " OR Name='" & name & "'"
Next
lastLaunch = -30
shell.CurrentDirectory = base
WScript.Sleep 3000
Do While OwnStartupLink()
    wowRunning = False
    atfRunning = False
    canScan = True
    On Error Resume Next
    Err.Clear
    Set processes = wmi.ExecQuery(query)
    If Err.Number <> 0 Then canScan = False
    If canScan Then
        For Each p In processes
            name = p.Name
            If OwnProcess(p) Then
                If LCase(name) = "autotranslateforever.exe" Or LCase(name) = "translateforever.exe" Then
                    atfRunning = True
                ElseIf names.Exists(name) Then
                    wowRunning = True
                End If
            End If
        Next
        If Err.Number <> 0 Then canScan = False
    End If
    On Error GoTo 0
    nowTime = Timer
    If nowTime < lastLaunch Then lastLaunch = -30 ' midnight
    If canScan And wowRunning And Not atfRunning And nowTime - lastLaunch >= 12 Then
        lastLaunch = nowTime
        On Error Resume Next
        shell.Run Quote(exe), 1, False
        On Error GoTo 0
    End If
    WScript.Sleep 2500
Loop

Function Quote(value)
    Quote = Chr(34) & value & Chr(34)
End Function

Function OwnStartupLink()
    Dim l
    OwnStartupLink = False
    On Error Resume Next
    If fso.FileExists(startupLink) Then
        Set l = shell.CreateShortcut(startupLink)
        OwnStartupLink = LCase(l.Arguments) = LCase(Quote(WScript.ScriptFullName) & " /watch")
    End If
    On Error GoTo 0
End Function

Function OwnProcess(process)
    Dim user, domain, status
    OwnProcess = False
    On Error Resume Next
    status = process.GetOwner(user, domain)
    If Err.Number = 0 And status = 0 Then
        OwnProcess = (LCase(user) = LCase(net.UserName) And LCase(domain) = LCase(net.UserDomain))
    End If
    On Error GoTo 0
End Function

Function WatcherRunning()
    Dim ps, proc, command
    WatcherRunning = False
    On Error Resume Next
    Set ps = wmi.ExecQuery("SELECT * FROM Win32_Process WHERE Name='wscript.exe' OR Name='cscript.exe'")
    For Each proc In ps
        command = proc.CommandLine
        If Not IsNull(command) Then
            If InStr(1, command, WScript.ScriptFullName, vbTextCompare) > 0 And InStr(1, command, "/watch", vbTextCompare) > 0 Then
                If OwnProcess(proc) Then WatcherRunning = True
            End If
        End If
    Next
    On Error GoTo 0
End Function
