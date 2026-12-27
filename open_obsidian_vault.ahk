; Ctrl+Alt+Shift+Numpad{N} opens or focuses the corresponding Obsidian vault.
; Configure each mapping to a vault ID or name.

#Requires AutoHotkey v2.0.35
#SingleInstance Force
#NoTrayIcon

vaults := Map()
vaults[1] := "ef91a4hdk99b94e5"
vaults[2] := "22f8k1djh5ed5610"

^!+Numpad1::OpenVault(vaults[1])
^!+Numpad2::OpenVault(vaults[2])

OpenVault(vault) {
    try {
        if Trim(vault) = "" {
            throw ValueError("Set the selected vault ID or name near the top of this script.")
        }
        Run("obsidian://open?vault=" UriEncode(vault))
    } catch Error as caughtError {
        MsgBox("Could not open the Obsidian vault.`n`n" caughtError.Message, "Obsidian Vault", "Iconx")
    }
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
