; Ctrl+Alt+Shift+M toggles playback audio for the focused app.

#Requires AutoHotkey v2.0.35
#SingleInstance Force
#NoTrayIcon

^!+m:: {
    try {
        ToggleFocusedAppMute()
    } catch Error as caughtError {
        ShowMuteError("Could not toggle audio: " caughtError.Message " " caughtError.Extra)
    } finally {
        KeyWait("m")
    }
}

ToggleFocusedAppMute() {
    window := WinExist("A")
    if !window {
        return
    }

    processId := WinGetPID("ahk_id " window)
    ToggleProcessMute(processId)
}

ToggleProcessMute(processId) {
    volumes := GetAppAudioVolumes(GetProcessFamily(processId))
    if !volumes.Length {
        return
    }

    shouldMute := false
    for volume in volumes {
        if !GetAudioUInt(volume, 6) {
            shouldMute := true
            break
        }
    }

    changed := 0
    try {
        for volume in volumes {
            ComCall(5, volume, "Int", shouldMute, "Ptr", 0)
            changed += 1
        }
    } catch Error as caughtError {
        throw Error(Format("Updated {1} of {2} sessions; retry after checking the app. {3}",
            changed, volumes.Length, caughtError.Message))
    }
}

GetAppAudioVolumes(processIds) {
    static deviceEnumeratorClass := "{BCDE0395-E52F-467C-8E3D-C4579291692E}"
    static deviceEnumeratorId := "{A95664D2-9614-4F35-A746-DE8DB63617E6}"
    static sessionManagerGuid := ParseGuid("{77AA99A0-1BD6-484F-8BC7-2C654C9A9B6F}")
    static sessionControlId := "{BFB7FF88-7239-4FC9-8FA2-07C950BE9C6D}"
    static simpleVolumeId := "{87CE5498-68D6-44E5-9215-6DA47EF883D8}"

    deviceEnumerator := ComObject(deviceEnumeratorClass, deviceEnumeratorId)
    devices := GetAudioInterface(deviceEnumerator, 3, "Int", 0, "UInt", 1)
    volumes := []
    Loop GetAudioUInt(devices, 3) {
        device := GetAudioInterface(devices, 4, "UInt", A_Index - 1)
        manager := GetAudioInterface(device, 3, "Ptr", sessionManagerGuid, "UInt", 23, "Ptr", 0)
        sessions := GetAudioInterface(manager, 5)
        Loop GetAudioUInt(sessions, 3) {
            session := GetAudioInterface(sessions, 4, "Int", A_Index - 1)
            if GetAudioUInt(session, 3) = 2 {
                continue
            }

            control := ComObjQuery(session, sessionControlId)
            sessionProcessId := GetAudioUInt(control, 14)
            if processIds.Has(sessionProcessId) {
                volumes.Push(ComObjQuery(session, simpleVolumeId))
            }
        }
    }
    return volumes
}

GetAudioInterface(interface, method, arguments*) {
    pointer := 0
    arguments.Push("Ptr*", &pointer)
    ComCall(method, interface, arguments*)
    if !pointer {
        throw Error("Windows did not return an audio interface.")
    }
    return ComValue(13, pointer)
}

GetAudioUInt(interface, method, arguments*) {
    value := 0
    arguments.Push("UInt*", &value)
    ComCall(method, interface, arguments*)
    return value
}

ParseGuid(text) {
    guid := Buffer(16, 0)
    DllCall("Ole32\CLSIDFromString", "WStr", text, "Ptr", guid, "HRESULT")
    return guid
}

GetProcessFamily(rootProcessId) {
    parents := Map()
    snapshot := DllCall("Kernel32\CreateToolhelp32Snapshot", "UInt", 2, "UInt", 0, "Ptr")
    if snapshot = -1 {
        throw OSError(A_LastError, , "Cannot enumerate app processes.")
    }

    try {
        entrySize := A_PtrSize = 8 ? 568 : 556
        parentOffset := A_PtrSize = 8 ? 32 : 24
        entry := Buffer(entrySize, 0)
        NumPut("UInt", entrySize, entry)
        hasEntry := DllCall("Kernel32\Process32FirstW", "Ptr", snapshot, "Ptr", entry)
        if !hasEntry {
            throw OSError(A_LastError, , "Cannot read app processes.")
        }

        while hasEntry {
            processId := NumGet(entry, 8, "UInt")
            parents[processId] := NumGet(entry, parentOffset, "UInt")
            hasEntry := DllCall("Kernel32\Process32NextW", "Ptr", snapshot, "Ptr", entry)
        }
        if A_LastError != 18 {
            throw OSError(A_LastError, , "Cannot finish reading app processes.")
        }
    } finally {
        DllCall("Kernel32\CloseHandle", "Ptr", snapshot)
    }
    return FindProcessFamily(rootProcessId, parents)
}

FindProcessFamily(rootProcessId, parents) {
    processIds := Map(rootProcessId, true)

    children := Map()
    for processId, parentId in parents {
        if !children.Has(parentId) {
            children[parentId] := []
        }
        children[parentId].Push(processId)
    }

    pending := [rootProcessId]
    index := 1
    while index <= pending.Length {
        parentId := pending[index]
        index += 1
        if !children.Has(parentId) {
            continue
        }
        for processId in children[parentId] {
            if !processIds.Has(processId) {
                processIds[processId] := true
                pending.Push(processId)
            }
        }
    }
    return processIds
}

ShowMuteError(message) {
    ToolTip(message)
    SetTimer(ClearMuteError, -1500)
}

ClearMuteError() {
    ToolTip()
}
