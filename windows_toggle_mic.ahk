; ==============================================================================
; Toggle Microphone
; Global Hotkeys to Mute / Unmute / Toggle the Windows Default Microphone,
; With a Windows 11 Style On-Screen Flyout.
;
; Version : 1.0.0
; Author  : Aryan Mishal
; License : MIT  (see LICENSE)
; Source  : <your repository URL>
; ==============================================================================

#Requires AutoHotkey v2.0
#SingleInstance Force

; ------------------------------------------------------------------------------
; Ahk2Exe (compiler) directives - only used when building ToggleMicrophone.exe
; ------------------------------------------------------------------------------
;@Ahk2Exe-SetName Toggle Microphone
;@Ahk2Exe-SetDescription Mute or unmute your Windows microphone with a global hotkey
;@Ahk2Exe-SetCopyright Copyright (c) 2026 Aryan Mishal
;@Ahk2Exe-SetCompanyName Aryan Mishal
;@Ahk2Exe-SetOrigFilename ToggleMicrophone.exe
;@Ahk2Exe-ExeName ToggleMicrophone
; To use a custom icon: put an .ico file next to this script, remove the space
; after the first semicolon on the next line, and fix the file name.
; @Ahk2Exe-SetMainIcon ToggleMicrophone.ico
; Do not add an UpdateManifest line: the program asks for admin rights by itself
; when RunAsAdmin=true in config.ini.
ScriptVersion := "1.0.0"
;@Ahk2Exe-SetVersion %A_PriorLine~U)^(.+")(.*)".*$~$2%

; ==============================================================================
; SETTINGS FROM config.ini  (see config.ini for a description of every option)
; ==============================================================================

ConfigFile := A_ScriptDir "\config.ini"

MuteHotkey       := ReadStr("Hotkeys", "MuteHotkey", "^#+F8")     ; Ctrl+Win+Shift+F8
UnmuteHotkey     := ReadStr("Hotkeys", "UnmuteHotkey", "^#+F10")  ; Ctrl+Win+Shift+F10
ToggleHotkey     := ReadStr("Hotkeys", "ToggleHotkey", "^#+F9")   ; Ctrl+Win+Shift+F9

StartWithWindows := ReadBool("General", "StartWithWindows", false)
MuteOnStartup    := ReadBool("General", "MuteOnStartup", true)
RunAsAdmin       := ReadBool("General", "RunAsAdmin", false)

; ==============================================================================
; APPEARANCE AND TIMING (advanced - edit here and recompile if you want to change)
; ==============================================================================

FlyoutSize     := 64        ; width and height of the box (unscaled px; scaled for DPI)
IconFontSize   := 26        ; icon size in points
FlyoutMargin   := 24        ; gap between the flyout and the taskbar
FlyoutDuration := 2000      ; ms the flyout stays fully visible
FlyoutColor    := "2E2E2E"  ; Windows 11 OSD background (hex RGB, no #)
SlideInMs      := 250       ; slide-in duration
SlideOutMs     := 200       ; slide-out duration

StartupRetries := 20        ; audio device may not be ready right after boot...
StartupDelay   := 500       ; ...so retry every 500 ms (up to ~10 s)

; ==============================================================================
; ADMIN ELEVATION (only if RunAsAdmin=true in config.ini)
; ==============================================================================

if (RunAsAdmin && !A_IsAdmin) {
    try {
        if A_IsCompiled
            Run('*RunAs "' A_ScriptFullPath '"')
        else
            Run('*RunAs "' A_AhkPath '" "' A_ScriptFullPath '"')
        ExitApp
    } catch {
        ; UAC prompt was declined: keep running without admin rights
    }
}

; ==============================================================================
; STARTUP
; ==============================================================================

; Flyout state. Pos: 0 = hidden behind the taskbar edge, 1 = fully shown.
global Flyout := {Win: "", Icon: "", Size: 0, X: 0, Y: 0
                , Edge: "bottom", Anchor: 0, Inset: 0
                , Pos: 0, From: 0, To: 0, Start: 0, Dur: 1}

; Windows 11 ships "Segoe Fluent Icons"; Windows 10 only has "Segoe MDL2 Assets"
; (same glyph codes).
global IconFont := GetIconFont()

SetupTrayMenu()

Problems := ""
Problems .= RegisterHotkey("MuteHotkey", MuteHotkey, (*) => SetMicrophone(true))
Problems .= RegisterHotkey("UnmuteHotkey", UnmuteHotkey, (*) => SetMicrophone(false))
Problems .= RegisterHotkey("ToggleHotkey", ToggleHotkey, (*) => ToggleMicrophone())
if (Problems != "")
    MsgBox("These hotkeys in config.ini are not valid and were skipped:`n`n" Problems
        . "`nFix them in config.ini and choose 'Reload' from the tray icon.", "Toggle Microphone", "Icon!")

try BuildFlyout()               ; pre-build so the first press is instant

SyncStartupTask()

if MuteOnStartup
    SetMicrophone(true, true)   ; silent: no flyout, no tooltip

; ==============================================================================
; CONFIG HELPERS
; ==============================================================================

; Reads a text value. A missing key gives Default; an empty value gives "".
ReadStr(Section, Key, Default) {
    Value := IniRead(ConfigFile, Section, Key, Chr(1))
    return (Value = Chr(1)) ? Default : Trim(Value)
}

; Reads true/false (also accepts 1/0, yes/no, on/off). Anything else gives Default.
ReadBool(Section, Key, Default) {
    Value := StrLower(ReadStr(Section, Key, ""))
    if (Value = "true" || Value = "1" || Value = "yes" || Value = "on")
        return true
    if (Value = "false" || Value = "0" || Value = "no" || Value = "off")
        return false
    return Default
}

; Registers a hotkey. Returns "" on success, or a line describing the problem.
; An empty hotkey means "disabled" and is not an error.
RegisterHotkey(Name, Combo, Callback) {
    if (Combo = "")
        return ""
    try {
        Hotkey(Combo, Callback)
        return ""
    } catch {
        return "  " Name " = " Combo "`n"
    }
}

; ==============================================================================
; TRAY MENU
; ==============================================================================

SetupTrayMenu() {
    Title := "Toggle Microphone v" ScriptVersion
    A_IconTip := "Toggle Microphone"
    A_TrayMenu.Delete()
    A_TrayMenu.Add(Title, (*) => 0)
    A_TrayMenu.Disable(Title)
    A_TrayMenu.Add()
    A_TrayMenu.Add("Open config.ini", OpenConfig)
    A_TrayMenu.Add("Reload (apply config changes)", (*) => Reload())
    A_TrayMenu.Add()
    A_TrayMenu.Add("Exit", (*) => ExitApp())
}

OpenConfig(*) {
    if FileExist(ConfigFile)
        Run('notepad.exe "' ConfigFile '"')
    else
        MsgBox("config.ini was not found next to the program:`n" ConfigFile, "Toggle Microphone", "Icon!")
}

; ==============================================================================
; START WITH WINDOWS (Task Scheduler)
; A scheduled task is used because it can start the program at logon with admin
; rights WITHOUT showing a UAC prompt every time.
; ==============================================================================

SyncStartupTask() {
    static TaskName := "ToggleMicrophone"

    if StartWithWindows {
        if !CreateStartupTask(TaskName)
            TrayTip("Could not enable 'Start with Windows'. Try running the program once as administrator.", "Toggle Microphone", 0x2)
    } else if (RunWait('schtasks.exe /query /tn "' TaskName '"', , "Hide") = 0) {
        ; A task exists but the setting is off: remove it
        RunWait('schtasks.exe /delete /tn "' TaskName '" /f', , "Hide")
    }
}

CreateStartupTask(TaskName) {
    if A_IsCompiled {
        Cmd := A_ScriptFullPath
        Args := ""
    } else {
        Cmd := A_AhkPath
        Args := '"' A_ScriptFullPath '"'
    }
    User  := EnvGet("USERDOMAIN") "\" A_UserName
    Level := RunAsAdmin ? "HighestAvailable" : "LeastPrivilege"

    Lines := [
        '<?xml version="1.0" encoding="UTF-16"?>',
        '<Task version="1.2" xmlns="http://schemas.microsoft.com/windows/2004/02/mit/task">',
        '  <RegistrationInfo><Description>Starts Toggle Microphone when you sign in.</Description></RegistrationInfo>',
        '  <Triggers><LogonTrigger><Enabled>true</Enabled><UserId>' XmlEsc(User) '</UserId><Delay>PT10S</Delay></LogonTrigger></Triggers>',
        '  <Principals><Principal id="Author"><UserId>' XmlEsc(User) '</UserId><LogonType>InteractiveToken</LogonType><RunLevel>' Level '</RunLevel></Principal></Principals>',
        '  <Settings>',
        '    <MultipleInstancesPolicy>IgnoreNew</MultipleInstancesPolicy>',
        '    <DisallowStartIfOnBatteries>false</DisallowStartIfOnBatteries>',
        '    <StopIfGoingOnBatteries>false</StopIfGoingOnBatteries>',
        '    <StartWhenAvailable>true</StartWhenAvailable>',
        '    <ExecutionTimeLimit>PT0S</ExecutionTimeLimit>',
        '    <Enabled>true</Enabled>',
        '  </Settings>',
        '  <Actions Context="Author"><Exec><Command>' XmlEsc(Cmd) '</Command>'
            . (Args != "" ? '<Arguments>' XmlEsc(Args) '</Arguments>' : "")
            . '<WorkingDirectory>' XmlEsc(A_ScriptDir) '</WorkingDirectory></Exec></Actions>',
        '</Task>'
    ]
    Xml := ""
    for Line in Lines
        Xml .= Line "`n"

    XmlFile := A_Temp "\ToggleMicrophone_task.xml"
    try {
        File := FileOpen(XmlFile, "w", "UTF-16")
        File.Write(Xml)
        File.Close()
    } catch {
        return false
    }

    ExitCode := RunWait('schtasks.exe /create /tn "' TaskName '" /xml "' XmlFile '" /f', , "Hide")
    try FileDelete(XmlFile)
    return (ExitCode = 0)
}

XmlEsc(Text) {
    Text := StrReplace(Text, "&", "&amp;")
    Text := StrReplace(Text, "<", "&lt;")
    Text := StrReplace(Text, ">", "&gt;")
    return StrReplace(Text, '"', "&quot;")
}

; ==============================================================================
; MICROPHONE MUTE / UNMUTE
; ==============================================================================

SetMicrophone(Mute, Silent := false) {
    CurrentMute := Mute
    Attempts := Silent ? StartupRetries : 2

    Loop Attempts {
        try {
            ; Primary: the default recording device (whatever Windows uses as your mic)
            CurrentMute := SetDefaultMicMute(Mute)
            break
        } catch as Err1 {
            try {
                ; Fallback: the device named "Microphone"
                SoundSetMute(Mute ? 1 : 0, , "Microphone")
                CurrentMute := SoundGetMute(, "Microphone")
                break
            } catch as Err2 {
                if (A_Index = Attempts) {
                    if !Silent {
                        ToolTip("Microphone not available.`n" Err1.Message "`n" Err2.Message)
                        SetTimer () => ToolTip(), -4000
                    }
                    return
                }
                Sleep(Silent ? StartupDelay : 100)  ; hardware busy: wait, then retry
            }
        }
    }

    if !Silent
        ShowFlyout(CurrentMute)
}

; Reads the current mute state of the default mic and flips it.
ToggleMicrophone() {
    Muted := false
    try {
        Muted := GetDefaultMicMute()
    } catch {
        try Muted := SoundGetMute(, "Microphone")
    }
    SetMicrophone(!Muted)
}

; Returns 1 if the default capture device (console role) is muted, otherwise 0.
GetDefaultMicMute() {
    Volume := GetCaptureVolume(0)
    try {
        IsMuted := 0
        ComCall(15, Volume, "Int*", &IsMuted)                       ; GetMute
        return IsMuted
    } finally {
        ObjRelease(Volume)
    }
}

; Mutes/unmutes the default capture device for both the "console" role (most apps)
; and the "communications" role (Teams, Discord, etc.). Returns the resulting state.
SetDefaultMicMute(Mute) {
    Result := Mute ? 1 : 0

    for Role in [0, 2] {                        ; eConsole, eCommunications
        Volume := 0
        try {
            Volume := GetCaptureVolume(Role)
            ComCall(14, Volume, "Int", Mute ? 1 : 0, "Ptr", 0)      ; SetMute
            if (Role = 0) {
                IsMuted := 0
                ComCall(15, Volume, "Int*", &IsMuted)               ; GetMute
                Result := IsMuted
            }
        } catch as Err {
            if (Role = 0)
                throw Err                       ; no default mic at all -> let caller fall back
        } finally {
            if Volume
                ObjRelease(Volume)
        }
    }
    return Result
}

; Returns an IAudioEndpointVolume pointer for the default capture device. Caller must ObjRelease it.
GetCaptureVolume(Role) {
    static IID_IAudioEndpointVolume := 0
    if !IID_IAudioEndpointVolume {
        IID_IAudioEndpointVolume := Buffer(16)
        DllCall("ole32\CLSIDFromString", "WStr", "{5CDF2C82-841E-4546-9722-0CF74078229A}"
            , "Ptr", IID_IAudioEndpointVolume)
    }

    Enumerator := ComObject("{BCDE0395-E52F-467C-8E3D-C4579291692E}"     ; MMDeviceEnumerator
                          , "{A95664D2-9614-4F35-A746-DE8DB63617E6}")    ; IMMDeviceEnumerator
    Device := 0, Volume := 0
    try {
        ; IMMDeviceEnumerator::GetDefaultAudioEndpoint(eCapture = 1, Role)
        ComCall(4, Enumerator, "Int", 1, "Int", Role, "Ptr*", &Device)
        ; IMMDevice::Activate(IID_IAudioEndpointVolume, CLSCTX_ALL)
        ComCall(3, Device, "Ptr", IID_IAudioEndpointVolume, "UInt", 23, "Ptr", 0, "Ptr*", &Volume)
    } finally {
        if Device
            ObjRelease(Device)
    }
    return Volume
}

; ==============================================================================
; ON-SCREEN FLYOUT
; ==============================================================================

GetIconFont() {
    try {
        RegRead("HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Fonts", "Segoe Fluent Icons (TrueType)")
        return "Segoe Fluent Icons"
    }
    return FileExist(A_WinDir "\Fonts\SegoeIcons.ttf") ? "Segoe Fluent Icons" : "Segoe MDL2 Assets"
}

BuildFlyout() {
    Flyout.Size := Round(FlyoutSize * A_ScreenDPI / 96)

    ; No-activate + click-through, borderless, always on top
    Win := Gui("-Caption +AlwaysOnTop +ToolWindow +E0x08000020")
    Win.BackColor := FlyoutColor
    Win.MarginX := 0
    Win.MarginY := 0

    ; E720 = Microphone,  F781 = Microphone with a slash
    ; q5 = ClearType (smooth edges). Note: q3 would mean NON-antialiased in AutoHotkey.
    Win.SetFont("s" IconFontSize " cFFFFFF q5", IconFont)
    Flyout.Icon := Win.Add("Text", "x0 y0 w" Flyout.Size " h" Flyout.Size " +0x200 Center", Chr(0xE720))

    ; Keep the icon filling the real client area so it always stays centred
    Win.OnEvent("Size", (GuiObj, MinMax, W, H) => Flyout.Icon.Move(0, 0, W, H))

    ; Windows 11 only (silently ignored on Windows 10): rounded corners, no border
    DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", Win.Hwnd, "UInt", 33, "Int*", 2, "UInt", 4)
    DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", Win.Hwnd, "UInt", 34, "UInt*", 0xFFFFFFFE, "UInt", 4)

    Flyout.Win := Win
}

ShowFlyout(IsMuted) {
    if !Flyout.Win
        BuildFlyout()

    Flyout.Icon.Text := IsMuted ? Chr(0xF781) : Chr(0xE720)
    CalcFlyoutGeometry()

    SetTimer(SlideOut, 0)                   ; cancel any pending hide

    if (Flyout.To = 1) {                    ; already visible or sliding in
        PlaceFlyout(Flyout.Pos)
        if (Flyout.Pos = 1)
            SetTimer(SlideOut, -FlyoutDuration)
    } else {
        StartSlide(1, SlideInMs)            ; hidden or sliding out: (re)start from where it is
    }
}

; Works out where the flyout rests and which screen edge it slides out of.
;  - Taskbar showing (always-visible, or auto-hide taskbar currently revealed):
;      slides out from behind the taskbar and rests FlyoutMargin above its inner edge.
;  - Taskbar not showing (auto-hidden): slides in from the screen edge and rests
;      FlyoutMargin from that edge.
; Works for a taskbar on any edge, on the monitor of the active window.
CalcFlyoutGeometry() {
    Idx := GetTargetMonitor()
    MonitorGet(Idx, &ML, &MT, &MR, &MB)
    MonitorGetWorkArea(Idx, &WL, &WT, &WR, &WB)
    GetSlideAnchor(ML, MT, MR, MB, WL, WT, WR, WB, &Edge, &A)

    S     := Flyout.Size
    Inset := Round(FlyoutMargin * A_ScreenDPI / 96)

    switch Edge {
        case "bottom":
            X := WL + (WR - WL - S) // 2
            Y := A - Inset - S
        case "top":
            X := WL + (WR - WL - S) // 2
            Y := A + Inset
        case "left":
            X := A + Inset
            Y := WT + (WB - WT - S) // 2
        case "right":
            X := A - Inset - S
            Y := WT + (WB - WT - S) // 2
    }

    Flyout.Edge   := Edge
    Flyout.Anchor := A          ; the line the flyout slides out from
    Flyout.Inset  := Inset
    Flyout.X      := X
    Flyout.Y      := Y
}

SlideOut() => StartSlide(0, SlideOutMs)

StartSlide(Target, Duration) {
    Flyout.From  := Flyout.Pos
    Flyout.To    := Target
    Flyout.Start := A_TickCount
    Flyout.Dur   := Max(1, Duration * Abs(Target - Flyout.Pos))   ; shorter if already part-way
    SetTimer(AnimateStep, 10)
}

AnimateStep() {
    T := Min((A_TickCount - Flyout.Start) / Flyout.Dur, 1)
    E := (Flyout.To = 1) ? 1 - (1 - T) ** 3 : T ** 3     ; ease-out going in, ease-in going out
    Flyout.Pos := Flyout.From + (Flyout.To - Flyout.From) * E
    PlaceFlyout(Flyout.Pos)

    if (T >= 1) {
        SetTimer(AnimateStep, 0)
        if (Flyout.To = 1)
            SetTimer(SlideOut, -FlyoutDuration)
        else
            Flyout.Win.Hide()
    }
}

; Moves the flyout to its slide position and clips away the part that is still beyond the
; anchor line, so it appears to emerge from (and sink back into) the taskbar / screen edge.
PlaceFlyout(Pos) {
    S   := Flyout.Size
    A   := Flyout.Anchor
    Off := (S + Flyout.Inset) * (1 - Pos)       ; distance still to travel
    X   := Flyout.X
    Y   := Flyout.Y

    switch Flyout.Edge {
        case "bottom": Y += Off
        case "top":    Y -= Off
        case "right":  X += Off
        case "left":   X -= Off
    }
    X := Round(X)
    Y := Round(Y)

    ; Cut = how many pixels of the window are still beyond the anchor line
    switch Flyout.Edge {
        case "bottom": Cut := Y + S - A
        case "top":    Cut := A - Y
        case "right":  Cut := X + S - A
        case "left":   Cut := A - X
    }
    Cut := Max(0, Min(S, Cut))

    Rgn := 0                                    ; 0 = no clipping
    if (Cut > 0) {
        switch Flyout.Edge {
            case "bottom": Rgn := DllCall("CreateRectRgn", "Int", 0,   "Int", 0,   "Int", S,       "Int", S - Cut, "Ptr")
            case "top":    Rgn := DllCall("CreateRectRgn", "Int", 0,   "Int", Cut, "Int", S,       "Int", S,       "Ptr")
            case "right":  Rgn := DllCall("CreateRectRgn", "Int", 0,   "Int", 0,   "Int", S - Cut, "Int", S,       "Ptr")
            case "left":   Rgn := DllCall("CreateRectRgn", "Int", Cut, "Int", 0,   "Int", S,       "Int", S,       "Ptr")
        }
    }
    DllCall("SetWindowRgn", "Ptr", Flyout.Win.Hwnd, "Ptr", Rgn, "Int", true)

    ; HWND_TOPMOST, SWP_NOACTIVATE | SWP_SHOWWINDOW
    DllCall("SetWindowPos", "Ptr", Flyout.Win.Hwnd, "Ptr", -1
        , "Int", X, "Int", Y, "Int", S, "Int", S, "UInt", 0x50)
}

; ==============================================================================
; MONITOR + TASKBAR DETECTION
; ==============================================================================

; Index of the monitor holding the active window (primary monitor if unknown)
GetTargetMonitor() {
    try {
        WinGetPos(&WX, &WY, &WW, &WH, "A")
        CX := WX + WW // 2
        CY := WY + WH // 2
        Loop MonitorGetCount() {
            MonitorGet(A_Index, &ML, &MT, &MR, &MB)
            if (CX >= ML && CX < MR && CY >= MT && CY < MB)
                return A_Index
        }
    }
    return MonitorGetPrimary()
}

; Finds the edge the flyout slides out of and the coordinate of that edge ("anchor").
; The anchor is the inner edge of the taskbar if the taskbar is on screen right now, otherwise
; the edge of the monitor itself. This looks at what is actually visible, not at the auto-hide
; setting, so a revealed auto-hide taskbar counts as present.
GetSlideAnchor(ML, MT, MR, MB, WL, WT, WR, WB, &Edge, &Anchor) {
    ; 1) Normal taskbar: it reserves space, so it is the gap between monitor and work area
    if (WB < MB) {
        Edge := "bottom", Anchor := WB
        return
    }
    if (WT > MT) {
        Edge := "top", Anchor := WT
        return
    }
    if (WL > ML) {
        Edge := "left", Anchor := WL
        return
    }
    if (WR < MR) {
        Edge := "right", Anchor := WR
        return
    }

    ; 2) No reserved space: the taskbar is auto-hide (or missing). Look at its window to see
    ;    which edge it lives on and whether it is currently slid into view.
    Edge   := "bottom"
    Anchor := MB
    Hwnd := FindTaskbarWindow(ML, MT, MR, MB)
    if !Hwnd
        return
    try {
        WinGetPos(&X, &Y, &W, &H, "ahk_id " Hwnd)
    } catch {
        return
    }

    Shown := Round(10 * A_ScreenDPI / 96)               ; a hidden taskbar leaves only a thin sliver
    if (W >= H) {                                       ; horizontal taskbar
        if (Y + H / 2 > (MT + MB) / 2) {
            Edge := "bottom", Anchor := (MB - Y > Shown) ? Y : MB
        } else {
            Edge := "top", Anchor := (Y + H - MT > Shown) ? Y + H : MT
        }
    } else {                                            ; vertical taskbar
        if (X + W / 2 > (ML + MR) / 2) {
            Edge := "right", Anchor := (MR - X > Shown) ? X : MR
        } else {
            Edge := "left", Anchor := (X + W - ML > Shown) ? X + W : ML
        }
    }
}

; The taskbar window (main or secondary) that overlaps the given monitor the most
FindTaskbarWindow(ML, MT, MR, MB) {
    Best := 0, BestArea := 0
    for Cls in ["Shell_TrayWnd", "Shell_SecondaryTrayWnd"] {
        for Hwnd in WinGetList("ahk_class " Cls) {
            try {
                WinGetPos(&X, &Y, &W, &H, "ahk_id " Hwnd)
            } catch {
                continue
            }
            IW := Min(X + W, MR) - Max(X, ML)
            IH := Min(Y + H, MB) - Max(Y, MT)
            if (IW > 0 && IH > 0 && IW * IH > BestArea) {
                Best := Hwnd
                BestArea := IW * IH
            }
        }
    }
    return Best ? Best : WinExist("ahk_class Shell_TrayWnd")
}