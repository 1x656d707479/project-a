import Quickshell
import QtQuick
import "../"

Scope {
    Variants {
        model: UiState.filesExtra

        FileManager {
            required property var modelData

            extra: true
            windowId: modelData.id
            startPath: modelData.path
        }
    }
}
