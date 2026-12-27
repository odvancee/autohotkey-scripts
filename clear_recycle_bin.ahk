; Win+Delete clears the recycle bin on all drives without confirmation.

#Requires AutoHotkey v2.0.35
#SingleInstance Force
#NoTrayIcon

#Delete:: {
    try {
        FileRecycleEmpty()
    } catch Error as caughtError {
        MsgBox("Could not empty the recycle bin.`n`n" caughtError.Message, "Recycle Bin", "Iconx")
    }
}
