; Ctrl+Alt+Shift+N creates a dated note and opens it with the default app.
; Configure the directory, extension, and contents below.

#Requires AutoHotkey v2.0.35
#SingleInstance Force
#NoTrayIcon

directory := A_Desktop
extension := ".md"
fileNameDateFormat := "yyyy-MM-dd-HH-mm-ss"
contentDateFormat := "yyyy-MM-dd HH:mm"
contentTemplate := "# {1}`n`n"

^!+n::CreateAndOpenFile(directory, extension, fileNameDateFormat, contentDateFormat, contentTemplate)

CreateAndOpenFile(directory, extension, fileNameDateFormat, contentDateFormat, contentTemplate) {
    try {
        timestamp := A_Now
        content := StrReplace(contentTemplate, "{1}", FormatTime(timestamp, contentDateFormat))
        path := CreateNewFile(directory, FormatTime(timestamp, fileNameDateFormat),
            extension, content)
    } catch Error as caughtError {
        MsgBox("Could not create the file.`n`n" caughtError.Message "`n" caughtError.Extra,
            "Create File", "Iconx")
        return
    }

    try {
        Run(Format("`"{1}`"", path))
    } catch Error as caughtError {
        MsgBox("The file was created, but the default app could not open it.`n`n"
            path "`n`n" caughtError.Message, "Create File", "Iconx")
        return
    }
    MoveCursorToFileEnd(path)
}

MoveCursorToFileEnd(path) {
    SplitPath(path, , , , &baseName)
    SetTitleMatchMode(2)
    if window := WinWaitActive(baseName, , 5) {
        KeyWait("Ctrl")
        KeyWait("Alt")
        KeyWait("Shift")
        if WinActive("ahk_id " window) {
            Send("^{End}")
        }
    }
}

CreateNewFile(directory, baseName, extension, content) {
    if !DirExist(directory) {
        throw ValueError("Destination folder does not exist: " directory)
    }
    if !RegExMatch(extension, "^\.[^<>:`"/\\|?*\s]+$") {
        throw ValueError("Use a file extension such as .md or .txt.")
    }

    bytes := Buffer(StrPut(content, "UTF-8"))
    StrPut(content, bytes, "UTF-8")
    Loop {
        suffix := A_Index = 1 ? "" : "-" (A_Index - 1)
        path := RTrim(directory, "\/") "\" baseName suffix extension
        handle := DllCall("Kernel32\CreateFileW", "Str", path, "UInt", 0x40000000,
            "UInt", 0, "Ptr", 0, "UInt", 1, "UInt", 0x80, "Ptr", 0, "Ptr")
        if handle != -1 {
            break
        }
        errorCode := A_LastError
        if errorCode != 80 && errorCode != 183 {
            throw OSError(errorCode, , path)
        }
    }

    try {
        byteCount := bytes.Size - 1
        if !DllCall("Kernel32\WriteFile", "Ptr", handle, "Ptr", bytes,
            "UInt", byteCount, "UInt*", &written := 0, "Ptr", 0) {
            throw OSError(A_LastError, , path)
        }
        if written != byteCount {
            throw Error("Incomplete write; inspect the created file: " path)
        }
    } finally {
        DllCall("Kernel32\CloseHandle", "Ptr", handle)
    }
    return path
}
