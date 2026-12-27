; Ctrl+Alt+Shift+U opens a Unity project in its recorded editor version.
; Configure project/editor paths, case-insensitive project aliases, and input font below.

#Requires AutoHotkey v2.0.35
#SingleInstance Force
#NoTrayIcon

unitySettings := {
    projectsPath: "D:\Studio\Unity\Unity-Projects",
    editorsPath: "D:\Programs\Technical\Unity\Editor"
}
projects := Map()
projects.CaseSense := "Off"
projects["sandbox"] := "Sandbox"

inputFontSize := 14
inputFontFamily := "Consolas"
promptWidth := 420

unityDialog := UnityPrompt(projects, unitySettings, inputFontSize, inputFontFamily, promptWidth)

^!+u::unityDialog.Show()

#HotIf WinActive("ahk_id " unityDialog.window.Hwnd)
^Backspace::Send("^+{Left}{Backspace}")
#HotIf

class UnityPrompt {
    __New(projects, settings, inputFontSize, inputFontFamily, promptWidth) {
        promptWidth := Max(280, promptWidth)
        this.projects := projects
        this.settings := settings
        this.window := Gui("-MinimizeBox", "Unity Project Launcher")
        this.window.SetFont("s" inputFontSize, inputFontFamily)
        this.input := this.window.AddEdit("w" promptWidth)
        this.window.SetFont()
        this.input.OnEvent("Change", ObjBindMethod(this, "UpdateStatus"))
        this.window.AddButton("xm Default w80", "Launch").OnEvent("Click", ObjBindMethod(this, "Submit"))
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
            command := BuildUnityCommand(this.projects[Trim(this.input.Value)], this.settings)
            if command = "" {
                this.status.Text := "Not found"
                return
            }
            Run(command)
            this.Close()
        } catch Error as caughtError {
            MsgBox("Could not launch the project.`n`n" caughtError.Message "`n" caughtError.Extra,
                this.window.Title, "Iconx")
        }
    }

    UpdateStatus(*) {
        alias := Trim(this.input.Value)
        found := this.projects.Has(alias)
            && DirExist(RTrim(this.settings.projectsPath, "\/") "\" this.projects[alias])
        this.status.Text := alias = "" ? "Enter an alias"
            : found ? this.projects[alias] : "Not found"
        return alias != "" && found
    }

    Close(*) {
        this.window.Hide()
        this.input.Value := ""
        this.status.Text := "Enter an alias"
        return true
    }
}

ReadUnityVersion(versionFile) {
    content := FileRead(versionFile, "UTF-8")
    if !RegExMatch(content, "m)^\h*m_EditorVersion:\h*(\d+\.\d+\.\d+[a-z]\d+(?:[a-z]\d+)?)\h*$",
        &versionMatch) {
        throw ValueError("Cannot read m_EditorVersion from: " versionFile)
    }
    return versionMatch[1]
}

BuildUnityCommand(projectName, settings) {
    projectPath := RTrim(settings.projectsPath, "\/") "\" projectName
    versionFile := projectPath "\ProjectSettings\ProjectVersion.txt"
    if !FileExist(versionFile) {
        return ""
    }
    version := ReadUnityVersion(versionFile)
    editorPath := RTrim(settings.editorsPath, "\/") "\" version "\Editor\Unity.exe"
    if !FileExist(editorPath) {
        return ""
    }
    return Format("`"{1}`" -projectPath `"{2}`"", editorPath, projectPath)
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
