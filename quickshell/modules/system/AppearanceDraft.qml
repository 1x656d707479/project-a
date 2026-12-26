pragma Singleton
import QtQuick
import "../"

QtObject {
    id: root

    property var draft: ({})
    property int adaptiveDraft: -1
    property var manualDraft: null
    property var remembered: ({})
    property var shapeDraft: ({})
    property string nameDraft: ""
    readonly property var followKeys: ["bg", "fg"]
    property int revision: 0

    readonly property var accentChoices: Theme.accentChoices

    readonly property bool adaptiveWanted: adaptiveDraft < 0 ? WallpaperManager.adaptiveEnabled : adaptiveDraft === 1
    readonly property bool dirty: revision >= 0 && (Object.keys(draft).length > 0 || Object.keys(shapeDraft).length > 0 || (adaptiveDraft >= 0 && adaptiveWanted !== WallpaperManager.adaptiveEnabled))
    readonly property bool accentFromWallpaper: adaptiveWanted

    function live(key) {
        return String(Theme[key])
    }

    readonly property var cachedMap: PaletteManager.palette ? PaletteEngine.toThemeColors(PaletteManager.palette) : ({})

    function adaptiveMap() {
        return cachedMap
    }

    function value(key) {
        const rev = revision
        if (adaptiveWanted) {
            const map = adaptiveMap()
            return map[key] !== undefined ? map[key] : live(key)
        }
        return draft[key] !== undefined ? draft[key] : live(key)
    }

    function manualNow() {
        return manualDraft !== null ? manualDraft : Theme.manualKeys
    }

    function markManual(key) {
        const list = manualNow().slice()
        if (list.indexOf(key) < 0)
            list.push(key)
        manualDraft = list
    }

    function set(key, hex) {
        if (!Theme.validColor(hex))
            return false
        const next = Object.assign({}, adaptiveWanted ? snapshot() : draft)
        next[key] = String(hex).trim().toLowerCase()
        draft = next
        markManual(key)
        adaptiveDraft = 0
        revision++
        return true
    }

    function baseOf() {
        const rev = revision
        return PaletteEngine.luminance(PaletteEngine.fromHex(value("bg"))) > 0.5 ? "light" : "dark"
    }

    function setBase(scheme) {
        if (scheme !== "auto" && scheme !== "dark" && scheme !== "light")
            return false
        if (adaptiveWanted) {
            WallpaperManager.setPaletteScheme(scheme)
            return true
        }
        const leaving = baseOf()
        if (scheme !== "auto") {
            const memory = Object.assign({}, remembered)
            memory[leaving] = { colors: snapshot(), manual: manualNow() }
            remembered = memory
            if (scheme !== leaving && remembered[scheme] !== undefined) {
                const back = remembered[scheme]
                loadColors(back.colors)
                manualDraft = back.manual
                remembered = memory
                return true
            }
        }
        if (scheme !== "auto") {
            const ref = Theme.themeByName(nameDraft.length > 0 ? nameDraft : Theme.themeName)
            const stored = ref !== null ? Theme.themeVariants(ref)[scheme] : undefined
            if (stored !== undefined && scheme !== leaving) {
                const mem = remembered
                loadColors(stored)
                remembered = mem
                return true
            }
        }
        const map = PaletteManager.baseColors(scheme, value("bg"), value("accent"))
        if (map === null)
            return false
        const kept = manualNow().filter(key => followKeys.indexOf(key) < 0)
        for (const key of kept) {
            if (Theme.validColor(value(key)))
                map[key] = value(key)
        }
        const manual = manualNow()
        const mem = remembered
        loadColors(map)
        remembered = mem
        manualDraft = manual
        return true
    }

    function snapshot() {
        const map = {}
        for (const key of Theme.colorKeys)
            map[key] = value(key)
        return map
    }

    function derivedFor(hex) {
        const accent = PaletteEngine.fromHex(hex)
        const panel = PaletteEngine.fromHex(value("popupBg"))
        const bg = PaletteEngine.fromHex(value("bg"))
        const lightBase = PaletteEngine.luminance(bg) > 0.5
        return {
            accent: hex,
            surfaceSelected: PaletteEngine.toHex(PaletteEngine.mix(panel, accent, lightBase ? 0.22 : 0.24)),
            groupHover: PaletteEngine.toHex(PaletteEngine.mix(panel, accent, lightBase ? 0.22 : 0.24)),
            launcherSelection: PaletteEngine.toHex(PaletteEngine.mix(panel, accent, 0.3))
        }
    }

    function setAccent(hex) {
        if (!Theme.validColor(hex))
            return false
        const next = Object.assign({}, adaptiveWanted ? snapshot() : draft)
        const derived = derivedFor(String(hex).trim().toLowerCase())
        for (const key in derived)
            next[key] = derived[key]
        draft = next
        markManual("accent")
        adaptiveDraft = 0
        revision++
        return true
    }

    function useWallpaper() {
        remembered = ({})
        draft = ({})
        adaptiveDraft = 1
        revision++
    }

    function stopWallpaper() {
        if (!adaptiveWanted)
            return
        draft = snapshot()
        adaptiveDraft = 0
        revision++
    }

    function loadColors(map) {
        const next = {}
        const full = Theme.completeColors(map)
        for (const key of Theme.colorKeys) {
            if (full && Theme.validColor(full[key]))
                next[key] = String(full[key]).toLowerCase()
        }
        draft = next
        adaptiveDraft = 0
        manualDraft = []
        remembered = ({})
        revision++
    }

    function variantsFor(name) {
        const key = String(name)
        const ref = Theme.themeByName(key) !== null ? Theme.themeByName(key) : (nameDraft.length > 0 ? Theme.themeByName(nameDraft) : null)
        const vars = ref !== null ? Object.assign({}, Theme.themeVariants(ref)) : {}
        for (const base of ["dark", "light"]) {
            if (remembered[base] !== undefined)
                vars[base] = Theme.cleanColors(remembered[base].colors)
        }
        vars[baseOf()] = snapshot()
        return vars
    }

    function variantKeys(name) {
        const vars = variantsFor(name)
        return ["dark", "light"].filter(base => vars[base] !== undefined)
    }

    function themeObject(name, which) {
        const shape = shapeDraft
        const all = variantsFor(name)
        const variants = {}
        for (const base of ["dark", "light"]) {
            if (all[base] !== undefined && (which !== "dark" && which !== "light" || which === base))
                variants[base] = all[base]
        }
        if (Object.keys(variants).length === 0)
            Object.assign(variants, all)
        return {
            format: "quickshell-theme",
            version: 3,
            name: String(name),
            cornerScale: shape.cornerPercent !== undefined ? shape.cornerPercent / 100 : Theme.cornerScale,
            screenBorderEnabled: shape.screenBorderEnabled !== undefined ? shape.screenBorderEnabled : Theme.screenBorderEnabled,
            magneticCorners: shape.magneticCorners !== undefined ? shape.magneticCorners : Theme.magneticCorners,
            manualKeys: manualNow(),
            colors: variants.dark !== undefined ? variants.dark : variants.light,
            variants: variants
        }
    }

    function loadTheme(theme) {
        if (!theme || typeof theme !== "object")
            return false
        const variants = Theme.themeVariants(theme)
        const wanted = baseOf()
        const chosen = variants[wanted] !== undefined ? wanted : (variants.dark !== undefined ? "dark" : "light")
        if (variants[chosen] === undefined)
            return false
        loadColors(variants[chosen])
        const shape = {}
        if (typeof theme.cornerScale === "number")
            shape.cornerPercent = Math.round(Math.max(0, Math.min(1, theme.cornerScale)) * 100)
        if (typeof theme.screenBorderEnabled === "boolean")
            shape.screenBorderEnabled = theme.screenBorderEnabled
        if (typeof theme.magneticCorners === "boolean")
            shape.magneticCorners = theme.magneticCorners
        shapeDraft = shape
        nameDraft = typeof theme.name === "string" ? theme.name : ""
        revision++
        return true
    }

    function discard() {
        shapeDraft = ({})
        nameDraft = ""
        remembered = ({})
        draft = ({})
        adaptiveDraft = -1
        manualDraft = null
        revision++
    }

    function apply() {
        if (manualDraft !== null)
            Theme.setManualKeys(manualDraft)
        if (adaptiveWanted) {
            if (!WallpaperManager.adaptiveEnabled)
                WallpaperManager.setAdaptiveEnabled(true)
        } else {
            if (WallpaperManager.adaptiveEnabled) {
                const frozen = {}
                for (const key of Theme.colorKeys)
                    frozen[key] = live(key)
                for (const key in frozen) {
                    if (draft[key] === undefined)
                        Theme.persistColor(key, frozen[key])
                }
            }
            for (const key in draft)
                Theme.persistColor(key, draft[key])
            if (WallpaperManager.adaptiveEnabled)
                WallpaperManager.setAdaptiveEnabled(false)
        }
        const shape = shapeDraft
        if (shape.cornerPercent !== undefined)
            Theme.setCornerPercent(shape.cornerPercent)
        if (shape.screenBorderEnabled !== undefined)
            Theme.setScreenBorderEnabled(shape.screenBorderEnabled)
        if (shape.magneticCorners !== undefined)
            Theme.setMagneticCorners(shape.magneticCorners)
        if (nameDraft.length > 0)
            Theme.themeName = nameDraft
        discard()
    }
}
