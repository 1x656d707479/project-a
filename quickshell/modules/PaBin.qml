pragma Singleton
import Quickshell
import QtQuick

QtObject {
    readonly property string override: Quickshell.env("PA_BIN") || ""
    readonly property string dataHome: Quickshell.env("XDG_DATA_HOME") || (Quickshell.env("HOME") + "/.local/share")
    readonly property string path: override.length > 0 ? override : dataHome + "/project-a/bin/pa"
}
