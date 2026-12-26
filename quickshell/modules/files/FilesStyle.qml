pragma Singleton
import QtQuick
import "../"
import "FilesState.qml"

QtObject {
    id: root

    function token(name) {
        switch (name) {
        case "surfaceRow": return Theme.surfaceRow
        case "surface": return Theme.surface
        case "surfaceInput": return Theme.surfaceInput
        case "panelBg": return Theme.panelBg
        case "bg": return Theme.bg
        case "surfaceSelected": return Theme.surfaceSelected
        case "launcherSelection": return Theme.launcherSelection
        case "accentTint": return Qt.alpha(Theme.accent, 0.28)
        case "fg": return Theme.fg
        case "accent": return Theme.accent
        case "subtle": return Theme.subtle
        case "dim": return Theme.dim
        case "popupBorder": return Theme.popupBorder
        case "borderStrong": return Theme.borderStrong
        case "surfaceStrong": return Theme.surfaceStrong
        default: return Theme.fg
        }
    }

    function radius(base) {
        return Theme.radius(Math.round(base * FilesState.styleRadius / 8))
    }

    readonly property color area: Theme.surfaceRow
    readonly property color sidebar: Theme.surfaceRow
    readonly property color selection: Theme.surfaceSelected
    readonly property color text: Theme.fg
    readonly property color textDim: Theme.dim
    readonly property color border: Theme.popupBorder
    readonly property color hover: Theme.surfaceHover
    readonly property color accent: Theme.accent
    readonly property int rowHeight: FilesState.styleDensity === "compact" ? 28 : (FilesState.styleDensity === "comfortable" ? 42 : 34)
    readonly property int denseHeight: FilesState.styleDensity === "compact" ? 22 : (FilesState.styleDensity === "comfortable" ? 32 : 26)
    readonly property int gap: FilesState.styleDensity === "compact" ? 4 : (FilesState.styleDensity === "comfortable" ? 10 : 6)
}
