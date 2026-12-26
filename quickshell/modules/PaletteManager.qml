pragma Singleton
import Quickshell
import QtQuick
import "Theme.qml"

QtObject {
    id: root

    property bool enabled: false
    property string scheme: "auto"
    property var palette: null
    property var analysis: null
    property var report: []
    property string error: ""
    property int updateThreshold: 6
    property int revision: 0

    readonly property bool hasPalette: palette !== null
    readonly property bool active: enabled && palette !== null

    signal paletteUpdated(var palette)

    function syncTheme() {
        if (enabled && palette !== null) {
            Theme.applyAdaptiveColors(PaletteEngine.toThemeColors(palette))
            Theme.setAdaptiveEnabled(true)
        } else {
            Theme.setAdaptiveEnabled(false)
        }
    }

    function setEnabled(value) {
        if (enabled === !!value)
            return
        enabled = !!value
        syncTheme()
    }

    function setScheme(value) {
        scheme = value === "dark" || value === "light" ? value : "auto"
    }

    function baseColors(scheme, backgroundHex, accentHex) {
        if (scheme !== "dark" && scheme !== "light")
            return null
        try {
            const lines = []
            const background = PaletteEngine.fromHex(backgroundHex)
            const accent = PaletteEngine.fromHex(accentHex)
            for (let i = 0; i < 64; ++i)
                lines.push(background.r + " " + background.g + " " + background.b)
            for (let i = 0; i < 16; ++i)
                lines.push(accent.r + " " + accent.g + " " + accent.b)
            const measured = PaletteEngine.analyze(PaletteEngine.parsePixelLines(lines))
            return PaletteEngine.toThemeColors(PaletteEngine.buildPalette(measured, scheme, null))
        } catch (e) {
            error = String(e && e.message ? e.message : e)
            return null
        }
    }

    function restore(stored) {
        if (!PaletteEngine.isValidPalette(stored))
            return false
        palette = stored
        report = PaletteEngine.contrastReport(stored)
        revision++
        syncTheme()
        return true
    }

    function rebuild() {
        if (analysis === null)
            return false
        try {
            const next = PaletteEngine.buildPalette(analysis, scheme, palette ? palette.scheme : null)
            error = ""
            palette = next
            report = PaletteEngine.contrastReport(next)
            revision++
            syncTheme()
            paletteUpdated(next)
            return true
        } catch (e) {
            error = String(e && e.message ? e.message : e)
            return false
        }
    }

    function process(lines) {
        try {
            const pixels = PaletteEngine.parsePixelLines(lines)
            const measured = PaletteEngine.analyze(pixels)
            const next = PaletteEngine.buildPalette(measured, scheme, palette ? palette.scheme : null)
            analysis = measured

            error = ""
            if (palette !== null && PaletteEngine.paletteDistance(palette, next) < updateThreshold)
                return "unchanged"

            palette = next
            report = PaletteEngine.contrastReport(next)
            revision++
            syncTheme()
            paletteUpdated(next)
            return "updated"
        } catch (e) {
            error = String(e && e.message ? e.message : e)
            return "failed"
        }
    }
}
