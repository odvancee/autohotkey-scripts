; Ctrl+Win+Delete opens the Windows recycle bin.

#Requires AutoHotkey v2.0.35
#SingleInstance Force
#NoTrayIcon

^#Delete:: {
    try {
        Run("shell:RecycleBinFolder")
    } catch Error as caughtError {
        MsgBox("Could not open the recycle bin.`n`n" caughtError.Message, "Recycle Bin", "Iconx")
    }
}
