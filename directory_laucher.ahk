; Ctrl+Alt+Shift+F opens a folder by alias.
; Configure case-insensitive folder aliases and input font below.

#Requires AutoHotkey v2.0.35
#SingleInstance Force
#NoTrayIcon

aliases := Map()
aliases.CaseSense := "Off"
aliases["proj"] := "D:\Projects"
aliases["docs"] := A_MyDocuments
aliases["desk"] := A_Desktop
aliases["cfg"] := A_ScriptDir
aliases["dl"] := EnvGet("USERPROFILE") "\Downloads"

inputFontSize := 14
inputFontFamily := "Consolas"
promptWidth := 420

directoryDialog := DirectoryPrompt(aliases, inputFontSize, inputFontFamily, promptWidth)

^!+f::directoryDialog.Show()

#HotIf WinActive("ahk_id " directoryDialog.window.Hwnd)
^Backspace::Send("^+{Left}{Backspace}")
#HotIf

class DirectoryPrompt {
    __New(aliases, inputFontSize, inputFontFamily, promptWidth) {
        promptWidth := Max(280, promptWidth)
        this.aliases := aliases
        this.window := Gui("-MinimizeBox", "Directory Launcher")
        this.window.SetFont("s" inputFontSize, inputFontFamily)
        this.input := this.window.AddEdit("w" promptWidth)
        this.window.SetFont()
        this.input.OnEvent("Change", ObjBindMethod(this, "UpdateStatus"))
        this.window.AddButton("xm Default w80", "Open").OnEvent("Click", ObjBindMethod(this, "Submit"))
        this.window.AddButton("x+8 w80", "Cancel").OnEvent("Click", ObjBindMethod(this, "Close"))
        this.status := this.window.AddText("x+8 yp hp w" (promptWidth - 176) " +0x200 +0x4000", "Enter an alias")
        this.window.OnEvent("Close", ObjBindMethod(this, "Close"))
        this.window.OnEvent("Escape", ObjBindMethod(this, "Close"))
        this.theme := WindowsAppTheme(this.window, this.input)
    }

    Show() {
        this.theme.Apply()
        this.window.Show("AutoSize")
        this.input.Focus()
        this.theme.Redraw()
    }

    Submit(*) {
        if !this.UpdateStatus() {
            return
        }

        try {
            if !OpenFolder(this.aliases[Trim(this.input.Value)]) {
                this.status.Text := "Not found"
                return
            }
            this.Close()
        } catch Error as caughtError {
            MsgBox("Could not open the folder.`n`n" caughtError.Message, this.window.Title, "Iconx")
        }
    }

    UpdateStatus(*) {
        alias := Trim(this.input.Value)
        found := this.aliases.Has(alias) && DirExist(this.aliases[alias])
        this.status.Text := alias = "" ? "Enter an alias"
            : found ? this.aliases[alias] : "Not found"
        return alias != "" && found
    }

    Close(*) {
        this.window.Hide()
        this.input.Value := ""
        this.status.Text := "Enter an alias"
        return true
    }
}

OpenFolder(path) {
    if !DirExist(path) {
        return false
    }
    Run(Format("explorer.exe `"{1}`"", path))
    return true
}

; Applies Windows app mode to the prompt, input, labels, and buttons.
; Configure dark colors in Apply and DrawButton below.
class WindowsAppTheme {
    __New(window, input) {
        this.window := window
        this.input := input
        this.mode := ""
        this.dark := false
        for control in window {
            if control.Type = "Button" {
                control.OnNotify(-12, ObjBindMethod(this, "DrawButton"))
            }
        }
        this.refreshCallback := ObjBindMethod(this, "Apply", true)
        this.settingsCallback := ObjBindMethod(this, "SettingsChanged")
        OnMessage(0x001A, this.settingsCallback)
        this.Apply()
    }

    ReadMode() {
        highContrast := Buffer(A_PtrSize = 8 ? 16 : 12, 0)
        NumPut("UInt", highContrast.Size, highContrast)
        if DllCall("SystemParametersInfoW", "UInt", 0x0042, "UInt", highContrast.Size,
            "Ptr", highContrast, "UInt", 0) && (NumGet(highContrast, 4, "UInt") & 1) {
            return "system"
        }

        return RegRead("HKCU\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize",
            "AppsUseLightTheme", 1) = 0 ? "dark" : "system"
    }

    SettingsChanged(*) {
        SetTimer(this.refreshCallback, -1)
    }

    Apply(force := false) {
        mode := this.ReadMode()
        if !force && mode = this.mode {
            return
        }
        this.mode := mode
        this.dark := mode = "dark"
        this.window.BackColor := this.dark ? "202020" : "Default"
        this.input.Opt(this.dark ? "Background2B2B2B cF0F0F0" : "BackgroundDefault cDefault")
        for control in this.window {
            if control.Type = "Text" {
                control.Opt(this.dark ? "BackgroundTrans cF0F0F0" : "BackgroundTrans cDefault")
            }
        }

        dark := this.dark
        if DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", this.window.Hwnd, "UInt", 20,
            "Int*", &dark, "UInt", 4, "Int") < 0 {
            DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", this.window.Hwnd, "UInt", 19,
                "Int*", &dark, "UInt", 4, "Int")
        }
        this.Redraw()
    }

    Redraw() {
        DllCall("RedrawWindow", "Ptr", this.window.Hwnd, "Ptr", 0, "Ptr", 0, "UInt", 0x0585)
    }

    DrawButton(button, notification) {
        if !this.dark || NumGet(notification, 3 * A_PtrSize, "UInt") != 1 {
            return
        }

        dc := NumGet(notification, 4 * A_PtrSize, "Ptr")
        rect := notification + 5 * A_PtrSize
        state := NumGet(notification, A_PtrSize = 8 ? 64 : 40, "UInt")
        pressed := state & 0x0001
        hot := state & 0x0040
        focused := state & 0x0010
        disabled := state & 0x0004
        isDefault := ControlGetStyle(button) & 0x0001

        savedDc := DllCall("SaveDC", "Ptr", dc, "Int")
        try {
            background := pressed ? 0x252525 : hot ? 0x484848 : 0x333333
            border := focused || isDefault ? 0xD7B998 : 0x707070
            brush := DllCall("gdi32\CreateSolidBrush", "UInt", background, "Ptr")
            try {
                DllCall("FillRect", "Ptr", dc, "Ptr", rect, "Ptr", brush)
            } finally {
                DllCall("gdi32\DeleteObject", "Ptr", brush)
            }
            brush := DllCall("gdi32\CreateSolidBrush", "UInt", border, "Ptr")
            try {
                DllCall("FrameRect", "Ptr", dc, "Ptr", rect, "Ptr", brush)
            } finally {
                DllCall("gdi32\DeleteObject", "Ptr", brush)
            }

            font := SendMessage(0x0031, 0, 0, button)
            DllCall("gdi32\SelectObject", "Ptr", dc, "Ptr", font)
            DllCall("SetBkMode", "Ptr", dc, "Int", 1)
            DllCall("SetTextColor", "Ptr", dc, "UInt", disabled ? 0x999999 : 0xF0F0F0)
            textRect := Buffer(16)
            DllCall("CopyRect", "Ptr", textRect, "Ptr", rect)
            if pressed {
                DllCall("OffsetRect", "Ptr", textRect, "Int", 1, "Int", 1)
            }
            DllCall("DrawTextW", "Ptr", dc, "Str", button.Text, "Int", -1,
                "Ptr", textRect, "UInt", 0x0025)
            if focused && !(SendMessage(0x0129, 0, 0, button) & 1) {
                DllCall("InflateRect", "Ptr", textRect, "Int", -4, "Int", -4)
                DllCall("DrawFocusRect", "Ptr", dc, "Ptr", textRect)
            }
        } finally {
            DllCall("RestoreDC", "Ptr", dc, "Int", savedDc)
        }
        return 4
    }
}
