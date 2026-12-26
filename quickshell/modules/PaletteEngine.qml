pragma Singleton
import QtQuick

QtObject {
    readonly property var themeKeys: ([
        "bg", "panelBg", "barBg", "fg", "accent", "accentSecondary", "dim", "subtle",
        "danger", "ok", "warn", "surface", "surfaceInput", "surfaceRow",
        "surfaceRaised", "surfaceHover", "surfaceStrong", "borderStrong",
        "surfaceSelected", "groupHover", "surfaceDanger", "surfaceDangerHover", "popupBg",
        "popupBorder", "launcherSelection"
    ])

    readonly property var semanticKeys: ([
        "background", "surface", "surfaceVariant", "accent", "accentSecondary",
        "text", "textMuted", "border", "success", "warning", "error"
    ])

    readonly property var contrastTargets: ([
        { id: "textBackground", a: "text", b: "background", min: 4.5 },
        { id: "mutedBackground", a: "textMuted", b: "background", min: 4.5 },
        { id: "textSurface", a: "text", b: "surface", min: 4.5 },
        { id: "accentSurface", a: "accent", b: "surface", min: 3 },
        { id: "borderSurface", a: "border", b: "surface", min: 1.3 }
    ])

    readonly property real lightAbove: 0.64
    readonly property real darkBelow: 0.54

    function clamp(v, lo, hi) {
        return v < lo ? lo : (v > hi ? hi : v)
    }

    function toLinear(c) {
        var v = c / 255
        return v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4)
    }

    function fromLinear(v) {
        var x = v <= 0.0031308 ? v * 12.92 : 1.055 * Math.pow(v, 1 / 2.4) - 0.055
        return x * 255
    }

    function luminance(c) {
        return 0.2126 * toLinear(c.r) + 0.7152 * toLinear(c.g) + 0.0722 * toLinear(c.b)
    }

    function contrast(a, b) {
        var la = luminance(a)
        var lb = luminance(b)
        return (Math.max(la, lb) + 0.05) / (Math.min(la, lb) + 0.05)
    }

    function rgbToOklab(c) {
        var r = toLinear(c.r)
        var g = toLinear(c.g)
        var b = toLinear(c.b)
        var l = Math.cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b)
        var m = Math.cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b)
        var s = Math.cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)
        return {
            L: 0.2104542553 * l + 0.793617785 * m - 0.0040720468 * s,
            a: 1.9779984951 * l - 2.428592205 * m + 0.4505937099 * s,
            b: 0.0259040371 * l + 0.7827717662 * m - 0.808675766 * s
        }
    }

    function oklabToLinear(L, a, b) {
        var l = Math.pow(L + 0.3963377774 * a + 0.2158037573 * b, 3)
        var m = Math.pow(L - 0.1055613458 * a - 0.0638541728 * b, 3)
        var s = Math.pow(L - 0.0894841775 * a - 1.291485548 * b, 3)
        return {
            r: 4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
            g: -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
            b: -0.0041960863 * l - 0.7034186147 * m + 1.707614701 * s
        }
    }

    function linearToRgb(lin) {
        return {
            r: clamp(Math.round(fromLinear(clamp(lin.r, 0, 1))), 0, 255),
            g: clamp(Math.round(fromLinear(clamp(lin.g, 0, 1))), 0, 255),
            b: clamp(Math.round(fromLinear(clamp(lin.b, 0, 1))), 0, 255)
        }
    }

    function inGamut(lin) {
        var e = 0.0005
        return lin.r >= -e && lin.r <= 1 + e && lin.g >= -e && lin.g <= 1 + e && lin.b >= -e && lin.b <= 1 + e
    }

    function oklabToRgb(lab) {
        return linearToRgb(oklabToLinear(lab.L, lab.a, lab.b))
    }

    function oklchToRgb(L, C, h) {
        var ll = clamp(L, 0, 1)
        var rad = h * Math.PI / 180
        var ca = Math.cos(rad)
        var sa = Math.sin(rad)
        var cc = Math.max(0, C)
        if (!inGamut(oklabToLinear(ll, cc * ca, cc * sa))) {
            var lo = 0
            var hi = cc
            for (var i = 0; i < 22; ++i) {
                var mid = (lo + hi) / 2
                if (inGamut(oklabToLinear(ll, mid * ca, mid * sa)))
                    lo = mid
                else
                    hi = mid
            }
            cc = lo
        }
        return linearToRgb(oklabToLinear(ll, cc * ca, cc * sa))
    }

    function rgbToOklch(c) {
        var lab = rgbToOklab(c)
        var h = Math.atan2(lab.b, lab.a) * 180 / Math.PI
        return { L: lab.L, C: Math.sqrt(lab.a * lab.a + lab.b * lab.b), h: h < 0 ? h + 360 : h }
    }

    function toHex(c) {
        function part(v) {
            var s = clamp(Math.round(v), 0, 255).toString(16)
            return s.length < 2 ? "0" + s : s
        }
        return "#" + part(c.r) + part(c.g) + part(c.b)
    }

    function fromHex(hex) {
        var s = String(hex)
        return {
            r: parseInt(s.substr(1, 2), 16),
            g: parseInt(s.substr(3, 2), 16),
            b: parseInt(s.substr(5, 2), 16)
        }
    }

    function mix(a, b, t) {
        var la = rgbToOklab(a)
        var lb = rgbToOklab(b)
        return oklabToRgb({ L: la.L + (lb.L - la.L) * t, a: la.a + (lb.a - la.a) * t, b: la.b + (lb.b - la.b) * t })
    }

    function shiftLightness(c, delta) {
        var lch = rgbToOklch(c)
        return oklchToRgb(lch.L + delta, lch.C, lch.h)
    }

    function hueDistance(a, b) {
        return Math.abs(((a - b + 540) % 360) - 180)
    }

    function minContrast(color, refs) {
        var lowest = 1000
        for (var i = 0; i < refs.length; ++i)
            lowest = Math.min(lowest, contrast(color, refs[i]))
        return lowest
    }

    function ensureContrast(color, refs, minRatio, direction) {
        var lch = rgbToOklch(color)
        var best = color
        var bestRatio = minContrast(best, refs)

        if (bestRatio >= minRatio)
            return best

        var dirs = [direction, -direction]
        for (var d = 0; d < dirs.length; ++d) {
            var l = lch.L
            for (var i = 0; i < 220; ++i) {
                l = clamp(l + dirs[d] * 0.005, 0, 1)
                var candidate = oklchToRgb(l, lch.C, lch.h)
                var ratio = minContrast(candidate, refs)
                if (ratio > bestRatio) {
                    best = candidate
                    bestRatio = ratio
                }
                if (ratio >= minRatio)
                    return candidate
                if (l <= 0 || l >= 1)
                    break
            }
        }

        return best
    }

    function parsePixelLines(lines) {
        var out = []
        for (var i = 0; i < lines.length; ++i) {
            var parts = String(lines[i]).trim().split(/\s+/)
            if (parts.length !== 3)
                continue
            var r = Number(parts[0])
            var g = Number(parts[1])
            var b = Number(parts[2])
            if (!isFinite(r) || !isFinite(g) || !isFinite(b))
                continue
            out.push(clamp(r, 0, 255), clamp(g, 0, 255), clamp(b, 0, 255))
        }
        return out
    }

    function analyze(pixels) {
        var count = Math.floor(pixels.length / 3)
        if (count < 16)
            throw new Error("not-enough-pixels")

        var bins = 36
        var binW = []
        var binSin = []
        var binCos = []
        var binC = []
        var binL = []
        var hist = []
        var i

        for (i = 0; i < bins; ++i) {
            binW.push(0)
            binSin.push(0)
            binCos.push(0)
            binC.push(0)
            binL.push(0)
        }

        for (i = 0; i <= 100; ++i)
            hist.push(0)

        var totalW = 0
        var chromaSum = 0
        var lightSum = 0
        var labL = []
        var labA = []
        var labB = []

        var refL = 0
        var refA = 0
        var refB = 0
        for (i = 0; i < count; ++i) {
            var lab0 = rgbToOklab({ r: pixels[i * 3], g: pixels[i * 3 + 1], b: pixels[i * 3 + 2] })
            refL += lab0.L
            refA += lab0.a
            refB += lab0.b
        }
        refL /= count
        refA /= count
        refB /= count

        for (i = 0; i < count; ++i) {
            var lch = rgbToOklch({ r: pixels[i * 3], g: pixels[i * 3 + 1], b: pixels[i * 3 + 2] })
            hist[Math.round(clamp(lch.L, 0, 1) * 100)] += 1
            labL.push(lch.L)
            labA.push(lch.C * Math.cos(lch.h * Math.PI / 180))
            labB.push(lch.C * Math.sin(lch.h * Math.PI / 180))
            lightSum += lch.L
            chromaSum += lch.C

            if (lch.C < 0.012)
                continue

            var edge = Math.abs(2 * lch.L - 1)
            var visible = clamp(1 - edge * edge * edge, 0.1, 1)
            var radc = lch.h * Math.PI / 180
            var dL = lch.L - refL
            var dA = lch.C * Math.cos(radc) - refA
            var dB = lch.C * Math.sin(radc) - refB
            var salient = clamp(Math.sqrt(dL * dL + dA * dA + dB * dB) / 0.2, 0, 1)
            var w = Math.pow(lch.C, 1.5) * visible * (0.05 + 20 * salient * salient)
            var rad = lch.h * Math.PI / 180
            var idx = Math.floor(lch.h / (360 / bins)) % bins
            binW[idx] += w
            binSin[idx] += w * Math.sin(rad)
            binCos[idx] += w * Math.cos(rad)
            binC[idx] += w * lch.C
            binL[idx] += w * lch.L
            totalW += w
        }

        function percentile(fraction) {
            var running = 0
            for (var h = 0; h <= 100; ++h) {
                running += hist[h]
                if (running >= count * fraction)
                    return h / 100
            }
            return 1
        }

        var median = percentile(0.5)
        var low = percentile(0.1)
        var high = percentile(0.9)
        var basis = "mixed"
        if (median >= lightAbove + 0.04)
            basis = "light"
        else if (median <= darkBelow - 0.08)
            basis = "dark"

        function peak(excludeHue, minDistance) {
            var bestScore = 0
            var bestIdx = -1
            for (var b = 0; b < bins; ++b) {
                var center = (b + 0.5) * (360 / bins)
                if (excludeHue !== null && hueDistance(center, excludeHue) < minDistance)
                    continue
                var prev = (b + bins - 1) % bins
                var next = (b + 1) % bins
                var score = binW[b] + 0.5 * (binW[prev] + binW[next])
                if (score > bestScore) {
                    bestScore = score
                    bestIdx = b
                }
            }
            if (bestIdx < 0)
                return null

            var sw = 0
            var sc = 0
            var sl = 0
            var sn = 0
            var cs = 0
            var group = [(bestIdx + bins - 1) % bins, bestIdx, (bestIdx + 1) % bins]
            for (var g = 0; g < group.length; ++g) {
                sw += binW[group[g]]
                sc += binC[group[g]]
                sl += binL[group[g]]
                sn += binSin[group[g]]
                cs += binCos[group[g]]
            }
            if (sw <= 0)
                return null

            var hue = Math.atan2(sn, cs) * 180 / Math.PI
            if (hue < 0)
                hue += 360
            return { h: hue, c: sc / sw, l: sl / sw, weight: bestScore }
        }

        var domL = 0
        var domA = 0
        var domB = 0
        var domN = 0
        for (i = 0; i < count; ++i) {
            if (Math.abs(labL[i] - median) < 0.08) {
                domL += labL[i]
                domA += labA[i]
                domB += labB[i]
                domN += 1
            }
        }
        var dominant = null
        if (domN > 0) {
            domL /= domN
            domA /= domN
            domB /= domN
            var domH = Math.atan2(domB, domA) * 180 / Math.PI
            dominant = { l: domL, c: Math.sqrt(domA * domA + domB * domB), h: domH < 0 ? domH + 360 : domH, share: domN / count }
        }

        var colorfulness = chromaSum / count
        var primary = totalW > 0 && colorfulness >= 0.004 ? peak(null, 0) : null
        var secondary = null
        if (primary) {
            secondary = peak(primary.h, 45)
            if (secondary && secondary.weight < primary.weight * 0.3)
                secondary = null
        }

        return {
            count: count,
            medianL: median,
            lowL: low,
            highL: high,
            meanL: lightSum / count,
            medianLstar: Math.round(median * 100),
            lowLstar: Math.round(low * 100),
            highLstar: Math.round(high * 100),
            basis: basis,
            isLight: basis === "light",
            isDark: basis === "dark",
            colorfulness: colorfulness,
            primary: primary,
            secondary: secondary,
            dominant: dominant
        }
    }

    function resolveScheme(analysis, scheme, previous) {
        if (scheme === "light" || scheme === "dark")
            return scheme
        var l = analysis.medianL !== undefined ? analysis.medianL : (analysis.medianLstar || 0) / 100
        if (l >= lightAbove)
            return "light"
        if (l <= darkBelow)
            return "dark"
        if (previous === "light" || previous === "dark")
            return previous
        return l >= (lightAbove + darkBelow) / 2 ? "light" : "dark"
    }

    function deriveBg(background, light) {
        return shiftLightness(background, light ? -0.025 : -0.035)
    }

    function buildPalette(analysis, scheme, previous) {
        var mode = resolveScheme(analysis, scheme, previous)
        var light = mode === "light"
        var dir = light ? -1 : 1
        var primary = analysis.primary
        var measured = analysis.medianL !== undefined ? analysis.medianL : (analysis.medianLstar || 50) / 100
        var lift = clamp((measured - 0.2) / 0.5, 0, 1)
        var dom = analysis.dominant
        var baseHue = dom && dom.c >= 0.012 ? dom.h : (primary ? primary.h : 265)
        var chromaRef = primary ? primary.c : 0
        var tint = primary
            ? (light ? clamp(chromaRef * 0.16, 0.006, 0.03) : clamp(chromaRef * 0.22, 0.008, 0.04))
            : 0.006
        if (dom && dom.c >= 0.012)
            tint = clamp(dom.c, 0.008, light ? 0.03 : 0.04)
        var panelL = light ? 0.965 : 0.19 + 0.04 * lift
        if (dom && (light ? dom.l >= 0.6 : dom.l <= 0.4))
            panelL = light ? clamp(dom.l, 0.93, 0.985) : clamp(dom.l, 0.15, 0.34)

        var background = oklchToRgb(panelL, tint, baseHue)
        var deep = deriveBg(background, light)
        var surface = oklchToRgb(panelL + (light ? -0.04 : 0.045), tint * 1.1, baseHue)
        var variant = oklchToRgb(panelL + (light ? -0.075 : 0.09), tint * 1.2, baseHue)
        var bgRefs = [background, deep, surface, variant]

        var text = ensureContrast(oklchToRgb(light ? 0.2 : 0.95, light ? 0.02 : 0.012, baseHue), bgRefs, 7, -dir)
        var muted = ensureContrast(mix(text, background, 0.35), [background, deep, surface], 4.5, -dir)

        var accentHue = primary ? primary.h : 255
        var accentChroma = primary ? clamp(primary.c * 1.15, 0.07, 0.2) : 0.1
        var accent = ensureContrast(oklchToRgb(light ? 0.5 : 0.78, accentChroma, accentHue), [deep, surface], 4.5, dir)

        var secondHue = analysis.secondary ? analysis.secondary.h : accentHue + 55
        if (hueDistance(secondHue, accentHue) < 25)
            secondHue = accentHue + 55
        var secondChroma = analysis.secondary ? clamp(analysis.secondary.c * 1.1, 0.06, 0.18) : accentChroma * 0.9
        var secondary = ensureContrast(oklchToRgb(light ? 0.5 : 0.78, secondChroma, secondHue), [deep, surface], 4.5, dir)

        var border = ensureContrast(mix(surface, text, 0.16), [surface], 1.4, -dir)

        var stateL = light ? 0.5 : 0.76
        var success = ensureContrast(oklchToRgb(stateL, 0.13, 145), [background, surface], 4.5, dir)
        var warning = ensureContrast(oklchToRgb(stateL, 0.13, 85), [background, surface], 4.5, dir)
        var error = ensureContrast(oklchToRgb(stateL, 0.15, 25), [background, surface], 4.5, dir)

        return {
            scheme: mode,
            basis: analysis.basis || "mixed",
            background: toHex(background),
            surface: toHex(surface),
            surfaceVariant: toHex(variant),
            accent: toHex(accent),
            accentSecondary: toHex(secondary),
            text: toHex(text),
            textMuted: toHex(muted),
            border: toHex(border),
            success: toHex(success),
            warning: toHex(warning),
            error: toHex(error)
        }
    }

    function isValidPalette(p) {
        if (!p || typeof p !== "object")
            return false
        for (var i = 0; i < semanticKeys.length; ++i) {
            if (!/^#[0-9a-fA-F]{6}$/.test(String(p[semanticKeys[i]])))
                return false
        }
        return p.scheme === "light" || p.scheme === "dark"
    }

    function toThemeColors(palette) {
        var light = palette.scheme === "light"
        var dir = light ? -1 : 1
        var c = {}
        for (var i = 0; i < semanticKeys.length; ++i)
            c[semanticKeys[i]] = fromHex(palette[semanticKeys[i]])

        var panel = c.background
        var deep = deriveBg(panel, light)
        var dimColor = ensureContrast(mix(c.textMuted, panel, 0.35), [panel, c.surface], 3, dir)

        var out = {
            bg: deep,
            panelBg: panel,
            barBg: panel,
            popupBg: panel,
            fg: c.text,
            accent: c.accent,
            accentSecondary: c.accentSecondary,
            dim: dimColor,
            subtle: c.textMuted,
            danger: c.error,
            ok: c.success,
            warn: c.warning,
            surface: c.surface,
            surfaceInput: shiftLightness(panel, light ? -0.03 : -0.02),
            surfaceRow: shiftLightness(panel, light ? -0.02 : 0.015),
            surfaceRaised: c.surfaceVariant,
            surfaceHover: shiftLightness(panel, light ? -0.05 : 0.045),
            surfaceStrong: shiftLightness(panel, light ? -0.058 : 0.052),
            borderStrong: c.border,
            popupBorder: c.border,
            surfaceSelected: mix(panel, c.accent, light ? 0.22 : 0.24),
            groupHover: mix(panel, c.accent, light ? 0.22 : 0.24),
            surfaceDanger: mix(c.surface, c.error, 0.22),
            surfaceDangerHover: mix(c.surface, c.error, 0.32),
            launcherSelection: mix(panel, c.accent, 0.3)
        }

        var hex = {}
        for (var k in out)
            hex[k] = toHex(out[k])
        return hex
    }

    function contrastReport(palette) {
        var report = []
        for (var i = 0; i < contrastTargets.length; ++i) {
            var t = contrastTargets[i]
            var ratio = contrast(fromHex(palette[t.a]), fromHex(palette[t.b]))
            report.push({ id: t.id, ratio: ratio, min: t.min, ok: ratio >= t.min })
        }
        return report
    }

    function paletteDistance(a, b) {
        if (!a || !b || a.scheme !== b.scheme)
            return 255
        var worst = 0
        for (var i = 0; i < semanticKeys.length; ++i) {
            var ca = fromHex(a[semanticKeys[i]])
            var cb = fromHex(b[semanticKeys[i]])
            worst = Math.max(worst, Math.abs(ca.r - cb.r), Math.abs(ca.g - cb.g), Math.abs(ca.b - cb.b))
        }
        return worst
    }
}
