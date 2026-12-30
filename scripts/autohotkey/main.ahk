#Requires AutoHotkey v2.0
#SingleInstance Force

; Sway の操作のうち、タイリング以外を Windows に持ってくる。
; 記号: ! = Alt / + = Shift / ^ = Ctrl / # = Win
; CapsLock -> Ctrl はここではなく Scancode Map (setup-windows-registry.ps1) が担当する。

SetWinDelay -1

; デスクトップとタスクバー。閉じたり動かしたりする対象から外す。
IsShellWindow(hwnd) {
    cls := WinGetClass(hwnd)
    return cls = "Progman" || cls = "WorkerW"
        || cls = "Shell_TrayWnd" || cls = "Shell_SecondaryTrayWnd"
}

; Alt+Enter: ターミナルを開く (Excel ではセル内改行に使うので除く)
#HotIf !WinActive("ahk_exe EXCEL.EXE")
!Enter::Run "wt.exe"
#HotIf

; Alt+Shift+Q: 窓を閉じる
!+q:: {
    hwnd := WinExist("A")
    if hwnd && !IsShellWindow(hwnd)
        WinClose hwnd
}

; Alt+左ドラッグ: 窓のどこをつかんでも動かす (最大化中は動かさない)
!LButton:: {
    CoordMode "Mouse", "Screen"
    MouseGetPos &startX, &startY, &hwnd
    ; 管理者権限の窓は操作できず例外になるので、その場合は何もしない
    try {
        if IsShellWindow(hwnd) || WinGetMinMax(hwnd) != 0
            return
        WinGetPos &winX, &winY, , , hwnd
        while GetKeyState("LButton", "P") {
            MouseGetPos &x, &y
            WinMove winX + x - startX, winY + y - startY, , , hwnd
            Sleep 10
        }
    }
}

; Ctrl+Alt+R: このスクリプトを読み込み直す
^!r::Reload
