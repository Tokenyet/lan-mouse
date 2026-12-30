#Requires AutoHotkey v2.0
#SingleInstance Force

; 按 Ctrl + D + C，把滑鼠鍵盤切到 Mac，再按一次切回 PC。只有快捷鍵能切換，兩邊都不看螢幕邊緣。
; 按住 Ctrl + D 再按 ↑ 或 ↓，可以調快或調慢 Mac 的滑鼠。
; 背景的 lan-mouse-hotkey.exe 是改過的 Lan Mouse 0.12.0，可以直接叫它切換；Mac 用官方版就好。
; 改了什麼、怎麼編譯，寫在同一個資料夾的 README.md。

; 快捷鍵是 Ctrl 加這兩個鍵，想換就改這裡。
; Lan Mouse 的 config.toml 裡有同一組（release_bind），腳本沒在執行時靠它從 Mac 切回來，要一起改。
FirstKey := "d"
SecondKey := "c"

LanMouseDir := A_ScriptDir "\LanMouse-0.12.0"
LanMouse := LanMouseDir "\lan-mouse-hotkey.exe"
Config := LanMouseDir "\config.toml"
LogFile := LanMouseDir "\lan-mouse.log"
Settings := A_ScriptDir "\mac-switch.ini"
StartupLink := A_Startup "\mac-switch.lnk"

OnMac := false      ; 滑鼠鍵盤該不該在 Mac
Inside := false     ; 實際上在不在 Mac，從 Lan Mouse 的紀錄得知
ByKeys := false     ; 離開 Mac 是不是因為按了 Lan Mouse 自己的組合鍵
CtrlHeld := false   ; Ctrl 有沒有按著
SecondHit := false  ; 按住第一個鍵時，有沒有按過第二個鍵
SpeedHit := false   ; 按住第一個鍵時，有沒有調過滑鼠速度
MouseSpeed := 100   ; Mac 的滑鼠速度，100 是手感跟這台 PC 一樣
Daemon := 0         ; 這個腳本在背景啟動的 Lan Mouse（process handle）
LogReader := ""     ; 它的紀錄

if !FileExist(LanMouse) {
    MsgBox "找不到 Lan Mouse：`n" LanMouse, "Mac 切換"
    ExitApp
}

try MouseSpeed := Max(10, Min(300, Integer(IniRead(Settings, "Mac", "MouseSpeed", 100))))

A_MaxHotkeysPerInterval := 200
Thread "Interrupt", 0       ; 按鍵一放開就記下來，不等前一個動作做完
OnExit Cleanup

; 控制 Mac 時按鍵不會進到 Windows，AutoHotkey 會以為 Ctrl 沒按著，^d 就沒反應。
; 所以 Ctrl 自己記，人在 Mac 時改用 *d，而且只在按住 Ctrl 時打開，平常打字不受影響。
Hotkey "$^" FirstKey, HoldFirstKey
Hotkey "*" FirstKey, HoldFirstKey, "Off"
Hotkey "*" SecondKey, HitSecondKey, "Off"
Hotkey "*Up", (*) => ChangeSpeed(10), "Off"
Hotkey "*Down", (*) => ChangeSpeed(-10), "Off"
for key in ["LCtrl", "RCtrl"] {
    Hotkey "~*" key, TrackCtrl
    Hotkey "~*" key " Up", TrackCtrl
}

ShowSpeed()
TraySetIcon LanMouse
A_TrayMenu.Delete()
A_TrayMenu.Add "切換 PC / Mac", SwitchSide
A_TrayMenu.Add "登入後自動啟動", ToggleStartup
A_TrayMenu.Add "開啟 Lan Mouse 視窗", (*) => Run('"' LanMouseDir '\lan-mouse.exe" --config "' Config '"', LanMouseDir)
A_TrayMenu.Add "結束", (*) => ExitApp()
if FileExist(StartupLink)
    A_TrayMenu.Check "登入後自動啟動"

StartLanMouse()
SetTimer Follow, 100

TrackCtrl(name) {
    global CtrlHeld := !InStr(name, "Up")
    if OnMac
        Hotkey "*" FirstKey, CtrlHeld ? "On" : "Off"
}

; Ctrl + D 先扣住：接著按 C 就切換，沒按 C 就在放開 D 時照常送出。
; 不扣住的話，切換時會順便觸發加入書籤、刪除檔案、刪掉一個字之類的動作。
HoldFirstKey(*) {
    global SecondHit, SpeedHit
    static holding := false
    if holding                  ; 按住不放時鍵盤會一直重複送出，只處理第一次
        return
    holding := true
    SecondHit := SpeedHit := false
    KeysAfterFirst "On"
    while !(switching := SecondHit || GetKeyState(SecondKey, "P")) && GetKeyState(FirstKey, "P")
        Sleep 10
    if switching {
        ; 等按鍵都放開再切換，兩邊才不會有鍵卡在按下的狀態
        KeyWait FirstKey
        KeyWait SecondKey
        while CtrlHeld
            Sleep 10
    } else if SpeedHit {
        KeyWait "Up"            ; 先放開 D 的話，還按著的方向鍵會變成 Ctrl + ↑ 送出去
        KeyWait "Down"
    }
    KeysAfterFirst "Off"
    holding := false
    if switching
        SwitchSide()
    else if !SpeedHit
        PassOnFirstKey()
}

; 把扣住的 Ctrl + D 補送出去。兩個鍵常常幾乎同時放開，所以先等一下，看 Ctrl 還在不在。
; 不用 Send，它遇到 Ctrl 剛好放開時，會只送出 D，或讓 Ctrl 卡在按下的狀態。
PassOnFirstKey() {
    if CtrlHeld
        Sleep 10
    Sleep -1                    ; 剛剛才放開的也要先記到，下面才不會判斷錯
    addCtrl := !CtrlHeld
    if addCtrl
        KeyEvent("LCtrl")
    KeyEvent(FirstKey)
    KeyEvent(FirstKey, true)
    if addCtrl
        KeyEvent("LCtrl", true)
}

; 直接叫 Windows 按下或放開一個鍵。0xFFC3D44D 是 AutoHotkey 替自己送出的按鍵加的標記，有它才不會又觸發上面的快捷鍵
KeyEvent(name, up := false) {
    DllCall("keybd_event", "UChar", GetKeyVK(name), "UChar", GetKeySC(name), "UInt", up ? 2 : 0, "UPtr", 0xFFC3D44D)
}

; 這幾個鍵只在按住 Ctrl + D 時有作用
KeysAfterFirst(state) {
    for later in [SecondKey, "Up", "Down"]
        Hotkey "*" later, state
}

HitSecondKey(*) {
    global SecondHit := true
}

; 調整 Mac 的滑鼠速度，人在 Mac 時馬上生效
ChangeSpeed(step) {
    global SpeedHit := true, MouseSpeed := Max(10, Min(300, MouseSpeed + step))
    IniWrite MouseSpeed, Settings, "Mac", "MouseSpeed"
    if Inside
        Tell('{"PointerSpeed":' MouseSpeed '}')
    ShowSpeed()
    Notice("Mac 滑鼠速度 " MouseSpeed "%")
}

ShowSpeed() {
    held := "Ctrl + " StrUpper(FirstKey) " + "
    A_IconTip := "Mac 切換：" held StrUpper(SecondKey) "`nMac 滑鼠快慢：" held "↑ / ↓（現在 " MouseSpeed "%）"
}

SwitchSide(*) {
    if OnMac
        ToPC()
    else
        SetTimer ToMac, -1      ; 分開執行，還在連線時再按一次快捷鍵就能取消
}

ToMac() {
    SetTimer Follow, 0          ; 先停下來，免得它把還沒連上當成斷線
    global OnMac := true
    StartLanMouse()
    loop 16 {                   ; 剛開機時 Lan Mouse 還沒連上 Mac，要多試幾次，最多約 3 秒
        before := Critical("On")
        if OnMac {
            ReleaseModifiers()
            Tell('{"PointerSpeed":' MouseSpeed '}`n{"Enter":0}')
        }
        Critical before
        loop 12 {
            ReadLog()
            if !OnMac
                return
            if Inside {
                ; 重新掛上鍵盤監聽，排到 Lan Mouse 前面，人在 Mac 時才收得到快捷鍵
                InstallKeybdHook true, true
                SetTimer Follow, 100
                return
            }
            Sleep 10
        }
    }
    LeaveMac()
    Notice("連不到 Mac，滑鼠鍵盤還在這台 PC")
}

ToPC() {
    if LeaveMac()
        return
    ; 關掉 Lan Mouse 就一定會回到 PC，再重新啟動它
    StopLanMouse()
    StartLanMouse()
    Notice("Lan Mouse 沒有回應，已重新啟動")
}

; 把滑鼠鍵盤拿回 PC，並傳回有沒有成功。Lan Mouse 會放開 Mac 上的按鍵，也會把游標放回原位
LeaveMac() {
    global OnMac := false
    Hotkey "*" FirstKey, "Off"
    SetTimer Follow, 100
    Tell('"Leave"')
    loop 30 {
        ReadLog()
        if !Inside
            return true
        Sleep 10
    }
    return false
}

; 隨時確認滑鼠鍵盤待在該在的那一邊。沒按快捷鍵卻回到 PC，就是跟 Mac 斷線了
Follow() {
    global Inside
    ReadLog()
    if !Running()
        Inside := false
    if Inside = OnMac
        return
    lost := OnMac && !ByKeys
    LeaveMac()
    if lost
        Notice("跟 Mac 斷線了，滑鼠鍵盤回到這台 PC")
}

; 切換的那一瞬間按著的 Ctrl、Shift 等鍵，放開時會被 Mac 收走，Windows 會以為還按著，所以先替它放開
ReleaseModifiers() {
    for modifier in ["LCtrl", "RCtrl", "LShift", "RShift", "LAlt", "RAlt", "LWin", "RWin"]
        if GetKeyState(modifier)
            SendEvent "{Blind}{vkE8}{" modifier " up}"
}

; Lan Mouse 不會主動說滑鼠鍵盤現在在哪一邊，但會寫在紀錄裡
ReadLog() {
    global Inside, ByKeys
    static rest := ""
    before := Critical("On")
    rest .= LogReader.Read()
    while end := InStr(rest, "`n") {
        line := SubStr(rest, 1, end)
        rest := SubStr(rest, end + 1)
        if InStr(line, "entering client")
            Inside := true, ByKeys := false
        else if InStr(line, "leaving client")
            Inside := false
        else if InStr(line, "release-bind pressed")
            ByKeys := true
    }
    Critical before
}

; 對背景的 Lan Mouse 下指令（它只在本機的 127.0.0.1:5252 聽）
Tell(request) {
    static ready := DllCall("LoadLibrary", "Str", "ws2_32", "Ptr") && !DllCall("ws2_32\WSAStartup", "UShort", 0x0202, "Ptr", Buffer(512, 0))
    if !ready || !Running()
        return false
    sock := DllCall("ws2_32\socket", "Int", 2, "Int", 1, "Int", 6, "Ptr")
    if (sock = -1)
        return false
    address := Buffer(16, 0)
    NumPut("UShort", 2, "UShort", 0x8414, "UInt", 0x0100007F, address)
    sent := false
    if !DllCall("ws2_32\connect", "Ptr", sock, "Ptr", address, "Int", 16) {
        size := StrPut(request "`n", "UTF-8") - 1
        data := Buffer(size + 1)
        StrPut(request "`n", data, "UTF-8")
        sent := DllCall("ws2_32\send", "Ptr", sock, "Ptr", data, "Int", size, "Int", 0) = size
        ; 等 Lan Mouse 讀完並關閉連線，太早關的話 Windows 會丟掉還沒讀的指令
        DllCall("ws2_32\shutdown", "Ptr", sock, "Int", 1)
        DllCall("ws2_32\setsockopt", "Ptr", sock, "Int", 0xFFFF, "Int", 0x1006, "UInt*", 1000, "Int", 4)
        answer := Buffer(4096)
        while DllCall("ws2_32\recv", "Ptr", sock, "Ptr", answer, "Int", 4096, "Int", 0) > 0
            continue
    }
    DllCall("ws2_32\closesocket", "Ptr", sock)
    return sent
}

; 在背景啟動 Lan Mouse，不開視窗，紀錄寫到 lan-mouse.log，並等到它準備好
StartLanMouse() {
    global Daemon, LogReader, Inside
    if Running()
        return
    StopLanMouse()
    Inside := false
    ; 另外開著的 Lan Mouse 會佔住控制用的連線，先關掉
    for name in ["lan-mouse.exe", "lan-mouse-hotkey.exe"]
        loop 10 {
            if !ProcessClose(name)
                break
            Sleep 100
        }
    EnvSet "LAN_MOUSE_LOG_LEVEL", "info"
    output := FileOpen(LogFile, "w")
    DllCall("SetHandleInformation", "Ptr", output.Handle, "UInt", 1, "UInt", 1)
    startup := Buffer(104, 0), started := Buffer(24, 0)
    NumPut "UInt", 104, startup
    NumPut "UInt", 0x100, startup, 60                               ; 使用下面指定的輸出
    NumPut "Ptr", output.Handle, "Ptr", output.Handle, startup, 88
    if DllCall("CreateProcess", "Ptr", 0, "Str", '"' LanMouse '" --config "' Config '" daemon', "Ptr", 0, "Ptr", 0
        , "Int", true, "UInt", 0x08000000, "Ptr", 0, "Str", LanMouseDir, "Ptr", startup, "Ptr", started) {
        Daemon := NumGet(started, 0, "Ptr")
        DllCall("CloseHandle", "Ptr", NumGet(started, 8, "Ptr"))
    }
    output.Close()
    LogReader := FileOpen(LogFile, "r", "UTF-8")
    loop 10 {
        Sleep 300
        if Tell('"Leave"')
            break
    }
}

Running() => Daemon && DllCall("WaitForSingleObject", "Ptr", Daemon, "UInt", 0)

StopLanMouse() {
    global Daemon
    if !Daemon
        return
    DllCall("TerminateProcess", "Ptr", Daemon, "UInt", 0)
    DllCall("WaitForSingleObject", "Ptr", Daemon, "UInt", 1000)
    DllCall("CloseHandle", "Ptr", Daemon)
    Daemon := 0
}

; 結束腳本時把滑鼠鍵盤留在 PC，並關掉背景的 Lan Mouse
Cleanup(*) {
    if OnMac {
        LeaveMac()
        Sleep 50
    }
    StopLanMouse()
}

ToggleStartup(item, *) {
    if FileExist(StartupLink)
        FileDelete StartupLink
    else
        FileCreateShortcut A_ScriptFullPath, StartupLink, A_ScriptDir
    A_TrayMenu.ToggleCheck item
}

Notice(text) {
    ToolTip text
    SetTimer HideNotice, -3000
}

HideNotice() => ToolTip()
