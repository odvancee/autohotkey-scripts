; Ctrl+Alt+Shift+O searches an Obsidian vault with the Omnisearch plugin.
; Configure case-insensitive vault prefixes, the default vault, and input font below.

#Requires AutoHotkey v2.0.35
#SingleInstance Force
#NoTrayIcon

vaults := Map()
vaults.CaseSense := "Off"
vaults["p"] := "c5c3e0af0b64013b"
vaults["s"] := "4bb46395da59e2cc"
defaultVault := vaults["p"]

inputFontSize := 14
inputFontFamily := "Consolas"
promptWidth := 420

searchDialog := SearchPrompt(vaults, defaultVault, inputFontSize, inputFontFamily, promptWidth)

^!+o::searchDialog.Show()

#HotIf WinActive("ahk_id " searchDialog.window.Hwnd)
^Backspace::Send("^+{Left}{Backspace}")
#HotIf

class SearchPrompt {
    __New(vaults, defaultVault, inputFontSize, inputFontFamily, promptWidth) {
        promptWidth := Max(280, promptWidth)
        this.vaults := vaults
        this.defaultVault := defaultVault
        this.window := Gui("-MinimizeBox", "Obsidian Omnisearch")
        this.window.SetFont("s" inputFontSize, inputFontFamily)
        this.input := this.window.AddEdit("w" promptWidth)
        this.window.SetFont()
        this.input.OnEvent("Change", ObjBindMethod(this, "UpdateStatus"))
        this.window.AddButton("xm Default w80", "Search").OnEvent("Click", ObjBindMethod(this, "Submit"))
        this.window.AddButton("x+8 w80", "Cancel").OnEvent("Click", ObjBindMethod(this, "Close"))
        this.status := this.window.AddText("x+8 yp hp w" (promptWidth - 176) " +0x200 +0x4000", "Enter a query")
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
        search := ParseSearchInput(this.input.Value, this.vaults, this.defaultVault)

        try {
            Run(BuildSearchUri(search.vault, search.query))
            this.Close()
        } catch Error as caughtError {
            MsgBox("Could not start the search.`n`n" caughtError.Message, this.window.Title, "Iconx")
        }
    }

    UpdateStatus(*) {
        search := ParseSearchInput(this.input.Value, this.vaults, this.defaultVault)
        hasQuery := Trim(search.query) != ""
        hasVault := Trim(search.vault) != ""
        this.status.Text := !hasQuery ? "Enter a query"
            : !hasVault ? "Vault not configured" : ""
        return hasQuery && hasVault
    }

    Close(*) {
        this.window.Hide()
        this.input.Value := ""
        this.status.Text := "Enter a query"
        return true
    }
}

ParseSearchInput(text, vaults, defaultVault) {
    prefix := SubStr(text, 1, 1)
    if vaults.Has(prefix) && SubStr(text, 2, 1) = " " {
        return {vault: vaults[prefix], query: LTrim(SubStr(text, 3))}
    }
    return {vault: defaultVault, query: LTrim(text)}
}

BuildSearchUri(vault, query) {
    return "obsidian://omnisearch?vault=" UriEncode(vault) "&query=" UriEncode(query)
}

UriEncode(text) {
    bytes := Buffer(StrPut(text, "UTF-8"))
    StrPut(text, bytes, "UTF-8")
    encoded := ""
    Loop bytes.Size - 1 {
        byte := NumGet(bytes, A_Index - 1, "UChar")
        if (byte >= 0x41 && byte <= 0x5A) || (byte >= 0x61 && byte <= 0x7A)
            || (byte >= 0x30 && byte <= 0x39) || InStr("-._~", Chr(byte), true) {
            encoded .= Chr(byte)
        } else {
            encoded .= Format("%{:02X}", byte)
        }
    }
    return encoded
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
