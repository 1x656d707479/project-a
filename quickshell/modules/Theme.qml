pragma Singleton
import Quickshell
import QtQuick
import "FontSettings.qml"
import "AppSettings.qml"
import "SurfaceStyle.qml"

Item {
    id: root

    PersistentProperties {
        id: persist
        reloadableId: "quickshellThemeSettings"

        property bool diskLoaded: false

        property string themeName: "midnight"
        property real cornerScale: 0.5
        property bool screenBorderEnabled: true
        property bool magneticCorners: true
        property string savedThemesJson: "[]"
        property string manualKeysJson: "[]"

        property string bgHex: "#25283a"
        property string panelBgHex: "#2d3149"
        property string barBgHex: "#2d3149"
        property string fgHex: "#cdd6f4"
        property string accentHex: "#89b4fa"
        property string dimHex: "#6c7086"
        property string subtleHex: "#9399b2"
        property string dangerHex: "#f38ba8"
        property string okHex: "#a6e3a1"
        property string warnHex: "#f9e2af"
        property string privacyHex: "#e5484d"
        property string surfaceHex: "#343951"
        property string surfaceInputHex: "#292e44"
        property string surfaceRowHex: "#2f344c"
        property string surfaceRaisedHex: "#40455f"
        property string surfaceHoverHex: "#3a4058"
        property string surfaceStrongHex: "#3b4059"
        property string borderStrongHex: "#424863"
        property string surfaceSelectedHex: "#3e4967"
        property string groupHoverHex: "#3e4967"
        property string surfaceDangerHex: "#4a3542"
        property string surfaceDangerHoverHex: "#4a5070"
        property string popupBgHex: "#2d3149"
        property string popupBorderHex: "#3a3d52"
        property string launcherSelectionHex: "#4d5573"
    }

    property alias themeName: persist.themeName
    property alias cornerScale: persist.cornerScale
    property alias screenBorderEnabled: persist.screenBorderEnabled
    property alias magneticCorners: persist.magneticCorners
    property alias savedThemesJson: persist.savedThemesJson

    readonly property string fontFamily: FontSettings.family
    readonly property string monoFamily: FontSettings.mono
    readonly property int fontSize: 13
    readonly property int boldWeight: Font.DemiBold
    readonly property int iconSize: 15

    property int themeRevision: 0
    readonly property var manualKeys: parseKeys(persist.manualKeysJson)
    property var savedThemesModel: []

    property var adaptiveColors: ({})
    property bool adaptiveEnabled: false
    property bool colorAnimating: false
    readonly property int paletteTransitionMs: 450

    function pick(key, manual) {
        const adaptive = adaptiveColors[key]
        return adaptiveEnabled && adaptive !== undefined ? adaptive : manual
    }

    function applyAdaptiveColors(map) {
        beginColorTransition()
        adaptiveColors = map
    }

    function setAdaptiveEnabled(enabled) {
        beginColorTransition()
        adaptiveEnabled = !!enabled
    }

    function beginColorTransition() {
        colorAnimating = true
        colorAnimationTimer.restart()
    }

    Timer {
        id: colorAnimationTimer
        interval: root.paletteTransitionMs + 80
        repeat: false
        onTriggered: root.colorAnimating = false
    }

    property color bg: root.pick("bg", persist.bgHex)
    property color panelBg: root.pick("panelBg", persist.panelBgHex)
    property color barBg: root.pick("barBg", persist.barBgHex)
    function toneColor(base, light) {
        return Qt.hsla(base.hslHue < 0 ? 0 : base.hslHue, Math.min(base.hslSaturation, 0.25), light ? 0.94 : 0.1, 1)
    }

    function textTone(base, backdrop, mode) {
        if (mode === "auto")
            return base
        return root.toneColor(base, mode === "light")
    }

    function textSoft(tone, backdrop, mode, plain) {
        if (mode === "auto")
            return plain
        return Qt.tint(root.toneColor(tone, mode !== "light"), Qt.alpha(tone, 0.72))
    }

    readonly property color fgTone: root.textTone(root.pick("fg", persist.fgHex), root.pick("bg", persist.bgHex), SurfaceStyle.effectiveTextMode)
    property color fg: root.fgTone
    property color accent: root.pick("accent", persist.accentHex)
    property color accentSecondary: root.pick("accentSecondary", persist.accentHex)
    property color dim: root.textSoft(root.fgTone, root.pick("bg", persist.bgHex), SurfaceStyle.effectiveTextMode, root.pick("dim", persist.dimHex))
    property color subtle: root.textSoft(root.fgTone, root.pick("bg", persist.bgHex), SurfaceStyle.effectiveTextMode, root.pick("subtle", persist.subtleHex))
    property color danger: root.pick("danger", persist.dangerHex)
    property color ok: root.pick("ok", persist.okHex)
    property color warn: root.pick("warn", persist.warnHex)
    property color privacy: root.pick("privacy", persist.privacyHex)
    readonly property var markupColors: ["#e5484d", "#f76b15", "#ffd60a", "#30a46c", "#0090ff", "#8e4ec6", "#ffffff", "#111111"]
    property color surface: root.pick("surface", persist.surfaceHex)
    property color surfaceInput: root.pick("surfaceInput", persist.surfaceInputHex)
    property color surfaceRow: root.pick("surfaceRow", persist.surfaceRowHex)
    property color surfaceRaised: root.pick("surfaceRaised", persist.surfaceRaisedHex)
    property color surfaceHover: root.pick("surfaceHover", persist.surfaceHoverHex)
    property color surfaceStrong: root.pick("surfaceStrong", persist.surfaceStrongHex)
    property color borderStrong: root.pick("borderStrong", persist.borderStrongHex)
    property color surfaceSelected: root.pick("surfaceSelected", persist.surfaceSelectedHex)
    property color groupHover: root.pick("groupHover", root.adaptiveEnabled && root.adaptiveColors.surfaceSelected !== undefined ? root.adaptiveColors.surfaceSelected : persist.groupHoverHex)
    property color surfaceDanger: root.pick("surfaceDanger", persist.surfaceDangerHex)
    property color surfaceDangerHover: root.pick("surfaceDangerHover", persist.surfaceDangerHoverHex)
    property color popupBg: root.pick("popupBg", persist.popupBgHex)
    property color popupBorder: root.pick("popupBorder", persist.popupBorderHex)
    property color screenBorder: root.pick("barBg", persist.barBgHex)
    property color launcherSelection: root.pick("launcherSelection", persist.launcherSelectionHex)

    Behavior on bg {
        enabled: root.colorAnimating
        ColorAnimation { duration: root.paletteTransitionMs }
    }
    Behavior on panelBg {
        enabled: root.colorAnimating
        ColorAnimation { duration: root.paletteTransitionMs }
    }
    Behavior on barBg {
        enabled: root.colorAnimating
        ColorAnimation { duration: root.paletteTransitionMs }
    }
    Behavior on fg {
        enabled: root.colorAnimating
        ColorAnimation { duration: root.paletteTransitionMs }
    }
    Behavior on accent {
        enabled: root.colorAnimating
        ColorAnimation { duration: root.paletteTransitionMs }
    }
    Behavior on accentSecondary {
        enabled: root.colorAnimating
        ColorAnimation { duration: root.paletteTransitionMs }
    }
    Behavior on dim {
        enabled: root.colorAnimating
        ColorAnimation { duration: root.paletteTransitionMs }
    }
    Behavior on subtle {
        enabled: root.colorAnimating
        ColorAnimation { duration: root.paletteTransitionMs }
    }
    Behavior on danger {
        enabled: root.colorAnimating
        ColorAnimation { duration: root.paletteTransitionMs }
    }
    Behavior on ok {
        enabled: root.colorAnimating
        ColorAnimation { duration: root.paletteTransitionMs }
    }
    Behavior on warn {
        enabled: root.colorAnimating
        ColorAnimation { duration: root.paletteTransitionMs }
    }
    Behavior on surface {
        enabled: root.colorAnimating
        ColorAnimation { duration: root.paletteTransitionMs }
    }
    Behavior on surfaceInput {
        enabled: root.colorAnimating
        ColorAnimation { duration: root.paletteTransitionMs }
    }
    Behavior on surfaceRow {
        enabled: root.colorAnimating
        ColorAnimation { duration: root.paletteTransitionMs }
    }
    Behavior on surfaceRaised {
        enabled: root.colorAnimating
        ColorAnimation { duration: root.paletteTransitionMs }
    }
    Behavior on surfaceHover {
        enabled: root.colorAnimating
        ColorAnimation { duration: root.paletteTransitionMs }
    }
    Behavior on surfaceStrong {
        enabled: root.colorAnimating
        ColorAnimation { duration: root.paletteTransitionMs }
    }
    Behavior on borderStrong {
        enabled: root.colorAnimating
        ColorAnimation { duration: root.paletteTransitionMs }
    }
    Behavior on surfaceSelected {
        enabled: root.colorAnimating
        ColorAnimation { duration: root.paletteTransitionMs }
    }
    Behavior on groupHover {
        enabled: root.colorAnimating
        ColorAnimation { duration: root.paletteTransitionMs }
    }
    Behavior on surfaceDanger {
        enabled: root.colorAnimating
        ColorAnimation { duration: root.paletteTransitionMs }
    }
    Behavior on surfaceDangerHover {
        enabled: root.colorAnimating
        ColorAnimation { duration: root.paletteTransitionMs }
    }
    Behavior on popupBg {
        enabled: root.colorAnimating
        ColorAnimation { duration: root.paletteTransitionMs }
    }
    Behavior on popupBorder {
        enabled: root.colorAnimating
        ColorAnimation { duration: root.paletteTransitionMs }
    }
    Behavior on screenBorder {
        enabled: root.colorAnimating
        ColorAnimation { duration: root.paletteTransitionMs }
    }
    Behavior on launcherSelection {
        enabled: root.colorAnimating
        ColorAnimation { duration: root.paletteTransitionMs }
    }

    readonly property color qrInk: "#000000"
    readonly property color qrPaper: "#ffffff"
    readonly property color pickerWhite: "#ffffff"
    readonly property color pickerBlack: "#000000"
    readonly property var accentChoices: [
        { id: "blue", ru: "Синий", en: "Blue", hex: "#4c9aff" },
        { id: "sky", ru: "Небесный", en: "Sky", hex: "#4cc2ff" },
        { id: "teal", ru: "Бирюзовый", en: "Teal", hex: "#2dd4bf" },
        { id: "green", ru: "Зелёный", en: "Green", hex: "#5fd068" },
        { id: "lime", ru: "Салатовый", en: "Lime", hex: "#a3d949" },
        { id: "yellow", ru: "Жёлтый", en: "Yellow", hex: "#f2c94c" },
        { id: "orange", ru: "Оранжевый", en: "Orange", hex: "#f59e42" },
        { id: "red", ru: "Красный", en: "Red", hex: "#f2615f" },
        { id: "rose", ru: "Розовый", en: "Rose", hex: "#f472b6" },
        { id: "magenta", ru: "Пурпурный", en: "Magenta", hex: "#d946ef" },
        { id: "violet", ru: "Фиолетовый", en: "Violet", hex: "#a78bfa" },
        { id: "indigo", ru: "Индиго", en: "Indigo", hex: "#7c83f5" },
        { id: "slate", ru: "Графит", en: "Slate", hex: "#94a3b8" },
        { id: "sand", ru: "Песочный", en: "Sand", hex: "#d6b98c" }
    ]
    readonly property color background: panelBg
    readonly property color surfaceVariant: surfaceRaised
    readonly property color text: fg
    readonly property color textMuted: subtle
    readonly property color border: popupBorder
    readonly property color success: ok
    readonly property color warning: warn
    readonly property color error: danger

    readonly property int fillet: radius(16)
    property int frameZone: 0
    readonly property int popupEdgeBleed: screenBorderEnabled ? frameZone - screenBorderWidth : 0

    readonly property int toastWidth: 380
    readonly property int toastCardHeight: 92
    readonly property int toastGap: 6
    readonly property int toastEdge: 10
    readonly property int toastInset: toastEdge + (screenBorderEnabled ? screenBorderWidth : 0)
    readonly property int popupWidth: 400
    readonly property int popupHeight: 380

    readonly property int screenBorderWidth: 3
    readonly property int screenBorderInset: 0
    readonly property int screenCornerRadius: Math.round(24 * cornerScale)

    readonly property var colorKeys: [
        "bg", "panelBg", "barBg", "fg", "accent", "dim", "subtle",
        "danger", "ok", "warn", "privacy", "surface", "surfaceInput", "surfaceRow",
        "surfaceRaised", "surfaceHover", "surfaceStrong", "borderStrong",
        "surfaceSelected", "groupHover", "surfaceDanger", "surfaceDangerHover", "popupBg",
        "popupBorder", "launcherSelection"
    ]

    function radius(base) {
        return Math.max(0, Math.round(base * cornerScale))
    }

    function setCornerPercent(percent) {
        const n = Number(percent)
        if (!isFinite(n))
            return
        cornerScale = Math.max(0, Math.min(1, n / 100))
        themeRevision++
    }

    function cleanKeys(list) {
        const next = []
        for (const key of Array.isArray(list) ? list : []) {
            if (colorKeys.indexOf(key) >= 0 && next.indexOf(key) < 0)
                next.push(key)
        }
        return next
    }

    function parseKeys(text) {
        try {
            return cleanKeys(JSON.parse(text))
        } catch (e) {
            return []
        }
    }

    function setManualKeys(list) {
        persist.manualKeysJson = JSON.stringify(cleanKeys(list))
        themeRevision++
    }

    function setScreenBorderEnabled(enabled) {
        screenBorderEnabled = !!enabled
        themeRevision++
    }

    function setMagneticCorners(enabled) {
        magneticCorners = !!enabled
        themeRevision++
    }

    function validColor(value) {
        return typeof value === "string" && /^#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$/.test(value.trim())
    }

    function persistColor(key, value) {
        if (!validColor(value))
            return false

        const v = value.trim()
        switch (key) {
        case "bg": persist.bgHex = v; break
        case "panelBg": persist.panelBgHex = v; break
        case "barBg": persist.barBgHex = v; break
        case "fg": persist.fgHex = v; break
        case "accent": persist.accentHex = v; break
        case "dim": persist.dimHex = v; break
        case "subtle": persist.subtleHex = v; break
        case "danger": persist.dangerHex = v; break
        case "ok": persist.okHex = v; break
        case "warn": persist.warnHex = v; break
        case "privacy": persist.privacyHex = v; break
        case "surface": persist.surfaceHex = v; break
        case "surfaceInput": persist.surfaceInputHex = v; break
        case "surfaceRow": persist.surfaceRowHex = v; break
        case "surfaceRaised": persist.surfaceRaisedHex = v; break
        case "surfaceHover": persist.surfaceHoverHex = v; break
        case "surfaceStrong": persist.surfaceStrongHex = v; break
        case "borderStrong": persist.borderStrongHex = v; break
        case "surfaceSelected": persist.surfaceSelectedHex = v; break
        case "groupHover": persist.groupHoverHex = v; break
        case "surfaceDanger": persist.surfaceDangerHex = v; break
        case "surfaceDangerHover": persist.surfaceDangerHoverHex = v; break
        case "popupBg": persist.popupBgHex = v; break
        case "popupBorder": persist.popupBorderHex = v; break
        case "launcherSelection": persist.launcherSelectionHex = v; break
        default: return false
        }
        themeRevision++
        return true
    }

    function colorValue(key) {
        switch (key) {
        case "bg": return persist.bgHex
        case "panelBg": return persist.panelBgHex
        case "barBg": return persist.barBgHex
        case "fg": return persist.fgHex
        case "accent": return persist.accentHex
        case "dim": return persist.dimHex
        case "subtle": return persist.subtleHex
        case "danger": return persist.dangerHex
        case "ok": return persist.okHex
        case "warn": return persist.warnHex
        case "privacy": return persist.privacyHex
        case "surface": return persist.surfaceHex
        case "surfaceInput": return persist.surfaceInputHex
        case "surfaceRow": return persist.surfaceRowHex
        case "surfaceRaised": return persist.surfaceRaisedHex
        case "surfaceHover": return persist.surfaceHoverHex
        case "surfaceStrong": return persist.surfaceStrongHex
        case "borderStrong": return persist.borderStrongHex
        case "surfaceSelected": return persist.surfaceSelectedHex
        case "groupHover": return persist.groupHoverHex
        case "surfaceDanger": return persist.surfaceDangerHex
        case "surfaceDangerHover": return persist.surfaceDangerHoverHex
        case "popupBg": return persist.popupBgHex
        case "popupBorder": return persist.popupBorderHex
        case "launcherSelection": return persist.launcherSelectionHex
        default: return "#000000"
        }
    }

    function currentThemeObject() {
        const colors = {}
        for (const key of colorKeys)
            colors[key] = colorValue(key)
        return {
            format: "quickshell-theme",
            version: 2,
            name: themeName,
            cornerScale: cornerScale,
            screenBorderEnabled: screenBorderEnabled,
            magneticCorners: magneticCorners,
            manualKeys: manualKeys,
            colors: colors
        }
    }

    function completeColors(map) {
        if (!map || typeof map !== "object" || validColor(map.groupHover) || !validColor(map.surfaceSelected))
            return map
        return Object.assign({}, map, { groupHover: map.surfaceSelected })
    }

    function applyThemeObject(obj, fallbackName) {
        if (!obj || typeof obj !== "object")
            return false

        const colors = completeColors(obj.colors && typeof obj.colors === "object" ? obj.colors : obj)
        let changed = false
        for (const key of colorKeys) {
            if (validColor(colors[key])) {
                persistColor(key, String(colors[key]))
                changed = true
            }
        }

        if (obj.cornerScale !== undefined) {
            const n = Number(obj.cornerScale)
            if (isFinite(n)) {
                cornerScale = Math.max(0, Math.min(1, n))
                changed = true
            }
        }

        if (obj.cornerPercent !== undefined) {
            const n = Number(obj.cornerPercent)
            if (isFinite(n)) {
                cornerScale = Math.max(0, Math.min(1, n / 100))
                changed = true
            }
        }

        if (obj.screenBorderEnabled !== undefined) {
            screenBorderEnabled = !!obj.screenBorderEnabled
            changed = true
        }

        if (obj.magneticCorners !== undefined) {
            magneticCorners = !!obj.magneticCorners
            changed = true
        }

        persist.manualKeysJson = JSON.stringify(cleanKeys(obj.manualKeys))

        if (obj.name !== undefined && String(obj.name).trim().length > 0)
            themeName = String(obj.name).trim()
        else if (fallbackName)
            themeName = fallbackName

        themeRevision++
        return changed
    }

    readonly property var builtInThemes: withPrimaryColors(builtInRaw)

    function withPrimaryColors(map) {
        const out = {}
        for (const id in map) {
            const item = Object.assign({}, map[id])
            item.colors = item.variants.dark ? item.variants.dark : item.variants.light
            out[id] = item
        }
        return out
    }

    readonly property var builtInRaw: ({
        "carbon": {
            format: "quickshell-theme", version: 3, name: "carbon", cornerScale: 0.35, screenBorderEnabled: true,
            variants: {
                dark: {
                    bg: "#17191c", panelBg: "#1f2226", barBg: "#1f2226", fg: "#e4e6e8",
                    accent: "#c6f04d", dim: "#6b7178", subtle: "#9aa1a8", danger: "#ff6b6b",
                    ok: "#7ddc8a", warn: "#f2c14e", privacy: "#e5484d", surface: "#262a2e",
                    surfaceInput: "#121416", surfaceRow: "#23272b", surfaceRaised: "#343a40", surfaceHover: "#2d3237",
                    surfaceStrong: "#30353a", borderStrong: "#3b4147", surfaceSelected: "#3a4a22", groupHover: "#3a4a22", surfaceDanger: "#4a2b2d",
                    surfaceDangerHover: "#5d3739", popupBg: "#1f2226", popupBorder: "#2c3136", launcherSelection: "#44582a"
                },
                light: {
                    bg: "#f2f3f4", panelBg: "#e9ebed", barBg: "#e9ebed", fg: "#1d2125",
                    accent: "#557d00", dim: "#7a8188", subtle: "#565d64", danger: "#c8363d",
                    ok: "#2f8f45", warn: "#a8730d", privacy: "#e5484d", surface: "#e4e6e8",
                    surfaceInput: "#fafbfb", surfaceRow: "#e6e8ea", surfaceRaised: "#d8dbde", surfaceHover: "#dcdfe2",
                    surfaceStrong: "#dadde0", borderStrong: "#c9cdd1", surfaceSelected: "#d3e6a8", groupHover: "#d3e6a8", surfaceDanger: "#ecc9ca",
                    surfaceDangerHover: "#e4b5b7", popupBg: "#e9ebed", popupBorder: "#d3d6d9", launcherSelection: "#c7de94"
                }
            }
        },
        "paper": {
            format: "quickshell-theme", version: 3, name: "paper", cornerScale: 0.5, screenBorderEnabled: true,
            variants: {
                dark: {
                    bg: "#1d1c1a", panelBg: "#262523", barBg: "#262523", fg: "#ebe8e1",
                    accent: "#8fa8ff", dim: "#77736a", subtle: "#a39e93", danger: "#f0767a",
                    ok: "#86d19b", warn: "#e8c06a", privacy: "#e5484d", surface: "#2d2c29",
                    surfaceInput: "#181715", surfaceRow: "#2a2927", surfaceRaised: "#3a3835", surfaceHover: "#33322f",
                    surfaceStrong: "#353432", borderStrong: "#413f3b", surfaceSelected: "#35405f", groupHover: "#35405f", surfaceDanger: "#4b2f30",
                    surfaceDangerHover: "#5e3b3c", popupBg: "#262523", popupBorder: "#33312e", launcherSelection: "#3d4a70"
                },
                light: {
                    bg: "#f7f4ee", panelBg: "#efebe3", barBg: "#efebe3", fg: "#1f1d1a",
                    accent: "#2b50d8", dim: "#8b857a", subtle: "#5f5a51", danger: "#c23a40",
                    ok: "#2e8a4a", warn: "#a46f0b", privacy: "#e5484d", surface: "#ebe7df",
                    surfaceInput: "#fdfbf7", surfaceRow: "#ece8e0", surfaceRaised: "#ded9cf", surfaceHover: "#e2ddd4",
                    surfaceStrong: "#dfdad1", borderStrong: "#cfc9be", surfaceSelected: "#cdd7f7", groupHover: "#cdd7f7", surfaceDanger: "#ebcaca",
                    surfaceDangerHover: "#e3b6b7", popupBg: "#efebe3", popupBorder: "#d9d4ca", launcherSelection: "#bfcbf3"
                }
            }
        },
        "ink": {
            format: "quickshell-theme", version: 3, name: "ink", cornerScale: 0.2, screenBorderEnabled: true,
            variants: {
                dark: {
                    bg: "#0b0b0c", panelBg: "#141416", barBg: "#141416", fg: "#f4f4f5",
                    accent: "#ff3d71", dim: "#70707a", subtle: "#a0a0aa", danger: "#ff5a5a",
                    ok: "#5fe39a", warn: "#ffd166", privacy: "#e5484d", surface: "#1b1b1e",
                    surfaceInput: "#070708", surfaceRow: "#19191c", surfaceRaised: "#2a2a2e", surfaceHover: "#222226",
                    surfaceStrong: "#26262a", borderStrong: "#34343a", surfaceSelected: "#4a1d2b", groupHover: "#4a1d2b", surfaceDanger: "#4a2226",
                    surfaceDangerHover: "#5d2b30", popupBg: "#141416", popupBorder: "#26262a", launcherSelection: "#5a2335"
                },
                light: {
                    bg: "#fafafa", panelBg: "#f0f0f1", barBg: "#f0f0f1", fg: "#0b0b0c",
                    accent: "#d6204d", dim: "#84848c", subtle: "#55555d", danger: "#c8212a",
                    ok: "#1f8f4e", warn: "#a86d00", privacy: "#e5484d", surface: "#ececee",
                    surfaceInput: "#ffffff", surfaceRow: "#eeeef0", surfaceRaised: "#dededf", surfaceHover: "#e3e3e5",
                    surfaceStrong: "#e0e0e2", borderStrong: "#cfcfd3", surfaceSelected: "#f6cfd8", groupHover: "#f6cfd8", surfaceDanger: "#f0cccf",
                    surfaceDangerHover: "#e8b8bd", popupBg: "#f0f0f1", popupBorder: "#dcdce0", launcherSelection: "#f2bccb"
                }
            }
        },
        "midnight": {
            format: "quickshell-theme", version: 3, name: "midnight", cornerScale: 0.5, screenBorderEnabled: true,
            variants: {
                dark: {
                    bg: "#25283a", panelBg: "#2d3149", barBg: "#2d3149", fg: "#cdd6f4",
                    accent: "#89b4fa", dim: "#6c7086", subtle: "#9399b2", danger: "#f38ba8",
                    ok: "#a6e3a1", warn: "#f9e2af", privacy: "#e5484d", surface: "#343951",
                    surfaceInput: "#292e44", surfaceRow: "#2f344c", surfaceRaised: "#40455f", surfaceHover: "#3a4058",
                    surfaceStrong: "#3b4059", borderStrong: "#424863", surfaceSelected: "#3e4967", groupHover: "#3e4967", surfaceDanger: "#4a3542",
                    surfaceDangerHover: "#4a5070", popupBg: "#2d3149", popupBorder: "#3a3d52", launcherSelection: "#4d5573"
                },
                light: {
                    bg: "#eef0f8", panelBg: "#e6e8f1", barBg: "#e6e8f1", fg: "#2b2f45",
                    accent: "#4a74d4", dim: "#8a8fa8", subtle: "#5f6580", danger: "#d6455d",
                    ok: "#3c9a4a", warn: "#b9831a", privacy: "#e5484d", surface: "#e2e4ed",
                    surfaceInput: "#f8f9fc", surfaceRow: "#e4e6ef", surfaceRaised: "#d9dbe4", surfaceHover: "#dcdfe8",
                    surfaceStrong: "#dadde6", borderStrong: "#cbcdd8", surfaceSelected: "#bfcbea", groupHover: "#bfcbea", surfaceDanger: "#e2c4d0",
                    surfaceDangerHover: "#deb1bf", popupBg: "#e6e8f1", popupBorder: "#d3d5df", launcherSelection: "#b4c3e8"
                }
            }
        },
        "dawn": {
            format: "quickshell-theme", version: 3, name: "Dawn", cornerScale: 0.5, screenBorderEnabled: true,
            variants: {
                dark: {
                    bg: "#1e2030", panelBg: "#2a2d3e", barBg: "#2a2d3e", fg: "#cad3f5",
                    accent: "#8aadf4", dim: "#6e738d", subtle: "#939ab7", danger: "#ed8796",
                    ok: "#a6da95", warn: "#eed49f", privacy: "#e5484d", surface: "#2f3244",
                    surfaceInput: "#1a1c2a", surfaceRow: "#2c2e40", surfaceRaised: "#3d4053", surfaceHover: "#36394c",
                    surfaceStrong: "#383b4e", borderStrong: "#44475b", surfaceSelected: "#424d6c", groupHover: "#424d6c", surfaceDanger: "#554151",
                    surfaceDangerHover: "#6c4d5e", popupBg: "#2a2d3e", popupBorder: "#333548", launcherSelection: "#495678"
                },
                light: {
                    bg: "#eff1f5", panelBg: "#e8ebef", barBg: "#e8ebef", fg: "#4c4f69",
                    accent: "#1e66f5", dim: "#8c8fa1", subtle: "#6c6f85", danger: "#d20f39",
                    ok: "#40a02b", warn: "#df8e1d", privacy: "#e5484d", surface: "#e5e7ed",
                    surfaceInput: "#f9f9fb", surfaceRow: "#e7e9ee", surfaceRaised: "#dddfe6", surfaceHover: "#e0e2e8",
                    surfaceStrong: "#dfe1e7", borderStrong: "#d2d4dc", surfaceSelected: "#b6caf0", groupHover: "#b6caf0", surfaceDanger: "#e3bbc7",
                    surfaceDangerHover: "#dfa2b3", popupBg: "#e8ebef", popupBorder: "#d8dae1", launcherSelection: "#a7c0f1"
                }
            }
        },
        "forest": {
            format: "quickshell-theme", version: 3, name: "Forest", cornerScale: 0.5, screenBorderEnabled: true,
            variants: {
                dark: {
                    bg: "#1f2a24", panelBg: "#2c3730", barBg: "#2c3730", fg: "#d3e0d6",
                    accent: "#7bc47f", dim: "#6b7f72", subtle: "#93a89a", danger: "#e57373",
                    ok: "#8bc34a", warn: "#e5c07b", privacy: "#e5484d", surface: "#313c36",
                    surfaceInput: "#1b2520", surfaceRow: "#2d3932", surfaceRaised: "#3f4b44", surfaceHover: "#38433d",
                    surfaceStrong: "#3a453f", borderStrong: "#47524b", surfaceSelected: "#405a44", groupHover: "#405a44", surfaceDanger: "#55443f",
                    surfaceDangerHover: "#6b4e4a", popupBg: "#2c3730", popupBorder: "#354039", launcherSelection: "#456449"
                },
                light: {
                    bg: "#eef4ee", panelBg: "#e6ece6", barBg: "#e6ece6", fg: "#25332a",
                    accent: "#3f8f4a", dim: "#7d9084", subtle: "#546659", danger: "#c0392b",
                    ok: "#3f8f4a", warn: "#b7791f", privacy: "#e5484d", surface: "#e2e8e2",
                    surfaceInput: "#f8fbf8", surfaceRow: "#e4eae4", surfaceRaised: "#d8dfd8", surfaceHover: "#dce3dc",
                    surfaceStrong: "#dae1da", borderStrong: "#cad1cb", surfaceSelected: "#bcd5bf", groupHover: "#bcd5bf", surfaceDanger: "#dec5bd",
                    surfaceDangerHover: "#d7b0a7", popupBg: "#e6ece6", popupBorder: "#d2d9d3", launcherSelection: "#b1ceb4"
                }
            }
        },
        "sunset": {
            format: "quickshell-theme", version: 3, name: "Sunset", cornerScale: 0.7, screenBorderEnabled: true,
            variants: {
                dark: {
                    bg: "#2a2024", panelBg: "#382d30", barBg: "#382d30", fg: "#f2dcd2",
                    accent: "#fb923c", dim: "#8a7078", subtle: "#b59ba0", danger: "#f87171",
                    ok: "#86efac", warn: "#fcd34d", privacy: "#e5484d", surface: "#3e3335",
                    surfaceInput: "#251c20", surfaceRow: "#3a2f32", surfaceRaised: "#4e4243", surfaceHover: "#463a3c",
                    surfaceStrong: "#483c3e", borderStrong: "#56494a", surfaceSelected: "#694633", groupHover: "#694633", surfaceDanger: "#623c3e",
                    surfaceDangerHover: "#7a4748", popupBg: "#382d30", popupBorder: "#423739", launcherSelection: "#764d34"
                },
                light: {
                    bg: "#fff4ec", panelBg: "#f7ece4", barBg: "#f7ece4", fg: "#3d2a22",
                    accent: "#e0701b", dim: "#a08577", subtle: "#7a5f52", danger: "#d64545",
                    ok: "#3d9a5b", warn: "#c7901a", privacy: "#e5484d", surface: "#f3e8e0",
                    surfaceInput: "#fffbf7", surfaceRow: "#f5eae2", surfaceRaised: "#eaded6", surfaceHover: "#eee2da",
                    surfaceStrong: "#ece0d8", borderStrong: "#dcd0c8", surfaceSelected: "#f1cdb2", groupHover: "#f1cdb2", surfaceDanger: "#f0c7c1",
                    surfaceDangerHover: "#eab4ae", popupBg: "#f7ece4", popupBorder: "#e4d8d0", launcherSelection: "#f0c4a4"
                }
            }
        },
        "ocean": {
            format: "quickshell-theme", version: 3, name: "Ocean", cornerScale: 0.5, screenBorderEnabled: true,
            variants: {
                dark: {
                    bg: "#14232e", panelBg: "#21313c", barBg: "#21313c", fg: "#d4e6f1",
                    accent: "#38bdf8", dim: "#5f7a8c", subtle: "#8fa8b8", danger: "#fb7185",
                    ok: "#4ade80", warn: "#fbbf24", privacy: "#e5484d", surface: "#273642",
                    surfaceInput: "#121f28", surfaceRow: "#23333e", surfaceRaised: "#374651", surfaceHover: "#2f3e49",
                    surfaceStrong: "#31404b", borderStrong: "#3e4e59", surfaceSelected: "#27546b", groupHover: "#27546b", surfaceDanger: "#513f4c",
                    surfaceDangerHover: "#6b4957", popupBg: "#21313c", popupBorder: "#2b3a45", launcherSelection: "#285e78"
                },
                light: {
                    bg: "#eef6fb", panelBg: "#e5eef3", barBg: "#e5eef3", fg: "#17303f",
                    accent: "#0f8fc9", dim: "#7d98a8", subtle: "#52707f", danger: "#d2475f",
                    ok: "#2f9e5e", warn: "#c58b10", privacy: "#e5484d", surface: "#e1eaf0",
                    surfaceInput: "#f8fbfd", surfaceRow: "#e3ecf2", surfaceRaised: "#d6e0e6", surfaceHover: "#dbe4ea",
                    surfaceStrong: "#d8e2e8", borderStrong: "#c7d2d9", surfaceSelected: "#b0d6e8", groupHover: "#b0d6e8", surfaceDanger: "#e1c9d2",
                    surfaceDangerHover: "#dcb6c2", popupBg: "#e5eef3", popupBorder: "#d0dae1", launcherSelection: "#a1d0e6"
                }
            }
        },
        "rose": {
            format: "quickshell-theme", version: 3, name: "Rose", cornerScale: 0.8, screenBorderEnabled: true,
            variants: {
                dark: {
                    bg: "#2b2230", panelBg: "#392f3d", barBg: "#392f3d", fg: "#f0dcee",
                    accent: "#f472b6", dim: "#85708a", subtle: "#b49bb8", danger: "#fb7185",
                    ok: "#86efac", warn: "#fcd34d", privacy: "#e5484d", surface: "#3f3543",
                    surfaceInput: "#261e2a", surfaceRow: "#3b313f", surfaceRaised: "#4e4352", surfaceHover: "#473c4b",
                    surfaceStrong: "#493e4c", borderStrong: "#564b5a", surfaceSelected: "#68405b", groupHover: "#68405b", surfaceDanger: "#643e4d",
                    surfaceDangerHover: "#7b4858", popupBg: "#392f3d", popupBorder: "#433847", launcherSelection: "#754464"
                },
                light: {
                    bg: "#fbf0f6", panelBg: "#f3e8ee", barBg: "#f3e8ee", fg: "#3a2437",
                    accent: "#d6409a", dim: "#a38299", subtle: "#7a5873", danger: "#d6455d",
                    ok: "#3c9a4a", warn: "#b9831a", privacy: "#e5484d", surface: "#efe4eb",
                    surfaceInput: "#fdf9fb", surfaceRow: "#f1e6ec", surfaceRaised: "#e6dae1", surfaceHover: "#eadee5",
                    surfaceStrong: "#e8dce3", borderStrong: "#d8cbd4", surfaceSelected: "#ecbed9", groupHover: "#ecbed9", surfaceDanger: "#edc4ce",
                    surfaceDangerHover: "#e7b1be", popupBg: "#f3e8ee", popupBorder: "#e0d3db", launcherSelection: "#eab2d3"
                }
            }
        },
        "contrast": {
            format: "quickshell-theme", version: 3, name: "Contrast", cornerScale: 0.3, screenBorderEnabled: true,
            variants: {
                dark: {
                    bg: "#0d0d0d", panelBg: "#1e1e1e", barBg: "#1e1e1e", fg: "#ffffff",
                    accent: "#ffd60a", dim: "#9a9a9a", subtle: "#cfcfcf", danger: "#ff6b6b",
                    ok: "#5eff8a", warn: "#ffd60a", privacy: "#e5484d", surface: "#252525",
                    surfaceInput: "#0b0b0b", surfaceRow: "#202020", surfaceRaised: "#393939", surfaceHover: "#2f2f2f",
                    surfaceStrong: "#313131", borderStrong: "#424242", surfaceSelected: "#564c19", groupHover: "#564c19", surfaceDanger: "#502f2f",
                    surfaceDangerHover: "#6b3b3b", popupBg: "#1e1e1e", popupBorder: "#2a2a2a", launcherSelection: "#665918"
                },
                light: {
                    bg: "#ffffff", panelBg: "#f5f5f5", barBg: "#f5f5f5", fg: "#000000",
                    accent: "#0050d0", dim: "#555555", subtle: "#222222", danger: "#c00000",
                    ok: "#007a20", warn: "#8a6a00", privacy: "#e5484d", surface: "#f0f0f0",
                    surfaceInput: "#ffffff", surfaceRow: "#f2f2f2", surfaceRaised: "#e3e3e3", surfaceHover: "#e8e8e8",
                    surfaceStrong: "#e6e6e6", borderStrong: "#d1d1d1", surfaceSelected: "#b8ccec", groupHover: "#b8ccec", surfaceDanger: "#e9bfbf",
                    surfaceDangerHover: "#e1a3a3", popupBg: "#f5f5f5", popupBorder: "#dbdbdb", launcherSelection: "#a7c0e9"
                }
            }
        }
    })

    function colorLuma(hex) {
        const text = String(hex)
        const r = parseInt(text.substr(1, 2), 16)
        const g = parseInt(text.substr(3, 2), 16)
        const b = parseInt(text.substr(5, 2), 16)
        return (0.2126 * r + 0.7152 * g + 0.0722 * b) / 255
    }

    function cleanColors(map) {
        const out = {}
        if (!map || typeof map !== "object")
            return out
        const full = completeColors(map)
        for (const key of colorKeys) {
            if (validColor(full[key]))
                out[key] = String(full[key]).trim().toLowerCase()
        }
        return out
    }

    function themeVariants(theme) {
        const out = {}
        if (!theme || typeof theme !== "object")
            return out
        if (theme.variants && typeof theme.variants === "object") {
            ;["dark", "light"].forEach(name => {
                const clean = cleanColors(theme.variants[name])
                if (Object.keys(clean).length > 0)
                    out[name] = clean
            })
        }
        if (Object.keys(out).length === 0) {
            const clean = cleanColors(theme.colors)
            if (Object.keys(clean).length > 0)
                out[clean.bg !== undefined && colorLuma(clean.bg) > 0.5 ? "light" : "dark"] = clean
        }
        return out
    }

    function variantLabel(theme) {
        const v = themeVariants(theme)
        if (v.dark && v.light)
            return "both"
        return v.light ? "light" : "dark"
    }

    function themeByName(name) {
        const text = String(name === undefined || name === null ? "" : name)
        const saved = savedByName(text)
        if (saved !== null)
            return saved
        const key = text.toLowerCase()
        return builtInThemes[key] !== undefined ? builtInThemes[key] : null
    }

    property bool previewActive: false
    property var previewSnapshot: null

    function beginPreview() {
        if (previewActive)
            return
        previewSnapshot = currentThemeObject()
        previewActive = true
    }

    function cancelPreview() {
        if (!previewActive)
            return
        const snapshot = previewSnapshot
        previewActive = false
        previewSnapshot = null
        if (snapshot)
            applyThemeObject(snapshot, String(snapshot.name || themeName))
        themeRevision++
    }

    function commitPreview() {
        if (!previewActive)
            return
        previewActive = false
        previewSnapshot = null
        themeRevision++
    }

    function refreshSavedThemesModel() {
        savedThemesModel = savedThemeList()
    }

    property bool restoring: false

    function storeToDisk() {
        if (AppSettings.loaded && !restoring && !previewActive)
            diskTimer.restart()
    }

    function restoreFromDisk() {
        if (!AppSettings.loaded || persist.diskLoaded)
            return
        persist.diskLoaded = true
        restoring = true
        const stored = AppSettings.get("theme", null)
        if (stored && typeof stored === "object")
            applyThemeObject(stored, String(stored.name || themeName))
        const list = AppSettings.get("savedThemes", null)
        if (Array.isArray(list))
            savedThemesJson = JSON.stringify(list)
        restoring = false
        diskTimer.restart()
    }

    Timer {
        id: diskTimer

        interval: 400
        onTriggered: {
            AppSettings.set("theme", root.currentThemeObject())
            AppSettings.set("savedThemes", root.savedThemeList())
        }
    }

    Connections {
        target: AppSettings

        function onLoadedChanged() {
            root.restoreFromDisk()
        }
    }

    onThemeRevisionChanged: storeToDisk()
    onThemeNameChanged: storeToDisk()
    onCornerScaleChanged: storeToDisk()
    onScreenBorderEnabledChanged: storeToDisk()
    onMagneticCornersChanged: storeToDisk()

    onSavedThemesJsonChanged: {
        refreshSavedThemesModel()
        storeToDisk()
    }

    Component.onCompleted: {
        refreshSavedThemesModel()
        restoreFromDisk()
    }

    function savedThemeList() {
        try {
            const parsed = JSON.parse(savedThemesJson)
            return Array.isArray(parsed) ? parsed : []
        } catch (e) {
            return []
        }
    }

    function saveCurrentAs(name) {
        const cleanName = String(name || "").trim()
        if (cleanName.length === 0)
            return false

        const list = savedThemeList().filter(item => String(item.name || "") !== cleanName)
        const saved = currentThemeObject()
        saved.name = cleanName
        list.push(saved)
        savedThemesJson = JSON.stringify(list)
        themeName = cleanName
        themeRevision++
        return true
    }

    function deleteSaved(name) {
        const list = savedThemeList().filter(item => String(item.name || "") !== String(name))
        savedThemesJson = JSON.stringify(list)
        themeRevision++
    }

    readonly property var themeLimits: ({ bytes: 65536, nameLength: 40, count: 200 })
    readonly property var ignoredThemeKeys: ["wallpaper", "wallpapers", "path", "paths", "source", "image", "fileManager"]

    function checkThemeText(text) {
        const result = { ok: false, errors: [], warnings: [], theme: null }
        const raw = String(text === undefined || text === null ? "" : text)
        if (raw.trim().length === 0) {
            result.errors.push({ code: "empty" })
            return result
        }
        if (raw.length > themeLimits.bytes) {
            result.errors.push({ code: "size" })
            return result
        }
        let parsed = null
        try {
            parsed = JSON.parse(raw)
        } catch (e) {
            result.errors.push({ code: "json" })
            return result
        }
        const obj = parsed && parsed.theme && typeof parsed.theme === "object" ? parsed.theme : parsed
        if (!obj || typeof obj !== "object" || Array.isArray(obj) || obj.format !== "quickshell-theme") {
            result.errors.push({ code: "format" })
            return result
        }
        if (obj.version !== undefined && !(Number(obj.version) >= 1 && Number(obj.version) <= 3))
            result.errors.push({ code: "version" })
        const theme = { format: "quickshell-theme", version: 3 }
        if (obj.name !== undefined) {
            const name = typeof obj.name === "string" ? obj.name.trim() : ""
            if (name.length === 0 || name.length > themeLimits.nameLength)
                result.errors.push({ code: "name" })
            else
                theme.name = name
        }
        const sources = {}
        if (obj.variants !== undefined) {
            if (!obj.variants || typeof obj.variants !== "object" || Array.isArray(obj.variants)) {
                result.errors.push({ code: "colors" })
            } else {
                ;["dark", "light"].forEach(name => {
                    if (obj.variants[name] !== undefined)
                        sources[name] = obj.variants[name]
                })
                for (const name in obj.variants) {
                    if (name !== "dark" && name !== "light")
                        result.warnings.push({ code: "unknown", key: "variants." + name })
                }
            }
        } else {
            const colors = obj.colors && typeof obj.colors === "object" && !Array.isArray(obj.colors) ? obj.colors : null
            if (colors === null) {
                result.errors.push({ code: "colors" })
            } else {
                sources[colors.bg !== undefined && validColor(colors.bg) && colorLuma(colors.bg) > 0.5 ? "light" : "dark"] = colors
            }
        }
        const variants = {}
        for (const name in sources) {
            const colors = sources[name]
            if (!colors || typeof colors !== "object" || Array.isArray(colors)) {
                result.errors.push({ code: "colors" })
                continue
            }
            const clean = {}
            for (const key in colors) {
                if (colorKeys.indexOf(key) < 0)
                    result.warnings.push({ code: "unknown", key: key })
                else if (validColor(colors[key]))
                    clean[key] = String(colors[key]).trim().toLowerCase()
                else
                    result.errors.push({ code: "color", key: key })
            }
            if (Object.keys(clean).length > 0)
                variants[name] = clean
        }
        if (Object.keys(variants).length === 0 && result.errors.length === 0)
            result.errors.push({ code: "colors" })
        theme.variants = variants
        theme.colors = variants.dark ? variants.dark : (variants.light ? variants.light : {})
        if (obj.cornerScale !== undefined) {
            const n = Number(obj.cornerScale)
            if (typeof obj.cornerScale === "number" && isFinite(n) && n >= 0 && n <= 1)
                theme.cornerScale = n
            else
                result.errors.push({ code: "shape", key: "cornerScale" })
        }
        ;["screenBorderEnabled", "magneticCorners"].forEach(key => {
            if (obj[key] === undefined)
                return
            if (typeof obj[key] === "boolean")
                theme[key] = obj[key]
            else
                result.errors.push({ code: "shape", key: key })
        })
        ignoredThemeKeys.forEach(key => {
            if (obj[key] !== undefined)
                result.warnings.push({ code: "ignored", key: key })
        })
        result.ok = result.errors.length === 0
        result.theme = result.ok ? theme : null
        return result
    }

    function uniqueThemeName(name) {
        const base = String(name || "").trim().substring(0, themeLimits.nameLength).trim()
        const taken = savedThemeList().map(item => String(item.name || ""))
        if (taken.indexOf(base) < 0)
            return base
        for (let i = 2; i < 1000; ++i) {
            const suffix = " " + i
            const next = base.substring(0, themeLimits.nameLength - suffix.length).trim() + suffix
            if (taken.indexOf(next) < 0)
                return next
        }
        return base
    }

    function importSaved(text) {
        const check = checkThemeText(text)
        if (!check.ok)
            return check
        if (savedThemeList().length >= themeLimits.count) {
            check.ok = false
            check.errors.push({ code: "count" })
            return check
        }
        const theme = check.theme
        theme.name = uniqueThemeName(theme.name !== undefined ? theme.name : "Imported")
        savedThemesJson = JSON.stringify(savedThemeList().concat([theme]))
        themeRevision++
        check.name = theme.name
        check.theme = theme
        return check
    }

    function addSaved(theme) {
        const name = theme && typeof theme.name === "string" ? theme.name.trim() : ""
        if (name.length === 0 || name.length > themeLimits.nameLength || savedByName(name) !== null || savedThemeList().length >= themeLimits.count)
            return false
        const copy = Object.assign({}, theme)
        copy.name = name
        savedThemesJson = JSON.stringify(savedThemeList().concat([copy]))
        themeRevision++
        return true
    }

    function updateSaved(name, theme) {
        const list = savedThemeList()
        let found = false
        for (let i = 0; i < list.length; ++i) {
            if (String(list[i].name || "") === String(name)) {
                const copy = Object.assign({}, theme)
                copy.name = String(name)
                list[i] = copy
                found = true
            }
        }
        if (!found)
            return false
        savedThemesJson = JSON.stringify(list)
        themeRevision++
        return true
    }

    function savedByName(name) {
        const list = savedThemeList()
        for (const item of list) {
            if (String(item.name || "") === String(name))
                return item
        }
        return null
    }

    function renameSaved(oldName, newName) {
        const next = String(newName || "").trim()
        if (next.length === 0 || next.length > themeLimits.nameLength)
            return false
        if (next !== String(oldName) && savedByName(next) !== null)
            return false
        const list = savedThemeList()
        let found = false
        list.forEach(item => {
            if (String(item.name || "") === String(oldName)) {
                item.name = next
                found = true
            }
        })
        if (!found)
            return false
        savedThemesJson = JSON.stringify(list)
        if (themeName === String(oldName))
            themeName = next
        themeRevision++
        return true
    }

    function shareText(name) {
        const item = savedByName(name)
        if (item === null)
            return ""
        const out = { format: "quickshell-theme", version: 3, name: String(item.name), variants: themeVariants(item) }
        if (typeof item.cornerScale === "number")
            out.cornerScale = item.cornerScale
        if (typeof item.screenBorderEnabled === "boolean")
            out.screenBorderEnabled = item.screenBorderEnabled
        if (typeof item.magneticCorners === "boolean")
            out.magneticCorners = item.magneticCorners
        return JSON.stringify(out, null, 2)
    }
}
