pragma Singleton
import QtQuick

QtObject {
    readonly property var libLayouts: ([
        { id: "left-half", ru: "Левая половина", en: "Left Half", box: [0, 0, 1 / 2, 1], words: "left half половина слева" },
        { id: "right-half", ru: "Правая половина", en: "Right Half", box: [1 / 2, 0, 1 / 2, 1], words: "right half половина справа" },
        { id: "top-half", ru: "Верхняя половина", en: "Top Half", box: [0, 0, 1, 1 / 2], words: "top half upper половина сверху верх" },
        { id: "bottom-half", ru: "Нижняя половина", en: "Bottom Half", box: [0, 1 / 2, 1, 1 / 2], words: "bottom half lower половина снизу низ" },
        { id: "center-half", ru: "Центральная половина", en: "Center Half", box: [1 / 4, 0, 1 / 2, 1], words: "center half половина по центру" },
        { id: "first-third", ru: "Первая треть", en: "First Third", box: [0, 0, 1 / 3, 1], words: "first third left треть первая слева" },
        { id: "center-third", ru: "Центральная треть", en: "Center Third", box: [1 / 3, 0, 1 / 3, 1], words: "center third middle треть центральная" },
        { id: "last-third", ru: "Последняя треть", en: "Last Third", box: [2 / 3, 0, 1 / 3, 1], words: "last third right треть последняя справа" },
        { id: "first-two-thirds", ru: "Первые две трети", en: "First Two Thirds", box: [0, 0, 2 / 3, 1], words: "first two thirds две трети первые" },
        { id: "center-two-thirds", ru: "Центральные две трети", en: "Center Two Thirds", box: [1 / 6, 0, 2 / 3, 1], words: "center two thirds две трети центральные" },
        { id: "last-two-thirds", ru: "Последние две трети", en: "Last Two Thirds", box: [1 / 3, 0, 2 / 3, 1], words: "last two thirds две трети последние" },
        { id: "top-left-quarter", ru: "Верхняя левая четверть", en: "Top Left Quarter", box: [0, 0, 1 / 2, 1 / 2], words: "top left quarter четверть верх слева угол" },
        { id: "top-right-quarter", ru: "Верхняя правая четверть", en: "Top Right Quarter", box: [1 / 2, 0, 1 / 2, 1 / 2], words: "top right quarter четверть верх справа угол" },
        { id: "bottom-left-quarter", ru: "Нижняя левая четверть", en: "Bottom Left Quarter", box: [0, 1 / 2, 1 / 2, 1 / 2], words: "bottom left quarter четверть низ слева угол" },
        { id: "bottom-right-quarter", ru: "Нижняя правая четверть", en: "Bottom Right Quarter", box: [1 / 2, 1 / 2, 1 / 2, 1 / 2], words: "bottom right quarter четверть низ справа угол" },
        { id: "first-fourth", ru: "Первая четверть по ширине", en: "First Fourth", box: [0, 0, 1 / 4, 1], words: "first fourth четверть колонка первая" },
        { id: "second-fourth", ru: "Вторая четверть по ширине", en: "Second Fourth", box: [1 / 4, 0, 1 / 4, 1], words: "second fourth четверть колонка вторая" },
        { id: "third-fourth", ru: "Третья четверть по ширине", en: "Third Fourth", box: [1 / 2, 0, 1 / 4, 1], words: "third fourth четверть колонка третья" },
        { id: "last-fourth", ru: "Последняя четверть по ширине", en: "Last Fourth", box: [3 / 4, 0, 1 / 4, 1], words: "last fourth четверть колонка последняя" },
        { id: "first-three-fourths", ru: "Первые три четверти", en: "First Three Fourths", box: [0, 0, 3 / 4, 1], words: "first three fourths три четверти первые" },
        { id: "last-three-fourths", ru: "Последние три четверти", en: "Last Three Fourths", box: [1 / 4, 0, 3 / 4, 1], words: "last three fourths три четверти последние" },
        { id: "top-left-sixth", ru: "Верхняя левая шестая", en: "Top Left Sixth", box: [0, 0, 1 / 3, 1 / 2], words: "top left sixth шестая верх слева" },
        { id: "top-center-sixth", ru: "Верхняя центральная шестая", en: "Top Center Sixth", box: [1 / 3, 0, 1 / 3, 1 / 2], words: "top center sixth шестая верх центр" },
        { id: "top-right-sixth", ru: "Верхняя правая шестая", en: "Top Right Sixth", box: [2 / 3, 0, 1 / 3, 1 / 2], words: "top right sixth шестая верх справа" },
        { id: "bottom-left-sixth", ru: "Нижняя левая шестая", en: "Bottom Left Sixth", box: [0, 1 / 2, 1 / 3, 1 / 2], words: "bottom left sixth шестая низ слева" },
        { id: "bottom-center-sixth", ru: "Нижняя центральная шестая", en: "Bottom Center Sixth", box: [1 / 3, 1 / 2, 1 / 3, 1 / 2], words: "bottom center sixth шестая низ центр" },
        { id: "bottom-right-sixth", ru: "Нижняя правая шестая", en: "Bottom Right Sixth", box: [2 / 3, 1 / 2, 1 / 3, 1 / 2], words: "bottom right sixth шестая низ справа" },
        { id: "maximize", ru: "Развернуть на рабочую область", en: "Maximize", box: [0, 0, 1, 1], words: "maximize развернуть максимизировать" },
        { id: "maximize-height", ru: "На всю высоту", en: "Maximize Height", keep: "x", words: "maximize height на всю высоту" },
        { id: "maximize-width", ru: "На всю ширину", en: "Maximize Width", keep: "y", words: "maximize width на всю ширину" },
        { id: "almost-maximize", ru: "Почти развернуть", en: "Almost Maximize", size: [0.9, 0.9], words: "almost maximize почти развернуть" },
        { id: "reasonable-size", ru: "Разумный размер", en: "Reasonable Size", size: [0.6, 0.75], words: "reasonable size разумный размер" },
        { id: "center", ru: "Центр", en: "Center", centerOnly: true, words: "center centre центр по центру" },
        { id: "larger", ru: "Увеличить", en: "Make Larger", grow: 0.1, words: "larger bigger grow увеличить больше" },
        { id: "smaller", ru: "Уменьшить", en: "Make Smaller", grow: -0.1, words: "smaller shrink уменьшить меньше" },
        { id: "move-left", ru: "Сдвинуть влево", en: "Move Left", shift: [-0.1, 0], words: "move left сдвинуть влево" },
        { id: "move-right", ru: "Сдвинуть вправо", en: "Move Right", shift: [0.1, 0], words: "move right сдвинуть вправо" },
        { id: "move-up", ru: "Сдвинуть вверх", en: "Move Up", shift: [0, -0.1], words: "move up сдвинуть вверх" },
        { id: "move-down", ru: "Сдвинуть вниз", en: "Move Down", shift: [0, 0.1], words: "move down сдвинуть вниз" }
    ])
    readonly property var libCycles: ([
        ["left-half", "first-third", "first-two-thirds"],
        ["right-half", "last-third", "last-two-thirds"]
    ])

    function byId(id) {
        for (var i = 0; i < libLayouts.length; ++i) {
            if (libLayouts[i].id === id)
                return libLayouts[i]
        }
        return null
    }

    function workArea(monitor) {
        var scale = monitor.scale > 0 ? monitor.scale : 1
        var r = monitor.reserved || [0, 0, 0, 0]
        return {
            x: monitor.x + r[0],
            y: monitor.y + r[1],
            w: Math.round(monitor.width / scale) - r[0] - r[2],
            h: Math.round(monitor.height / scale) - r[1] - r[3]
        }
    }

    function near(a, b) {
        return Math.abs(a - b) <= 2
    }

    function sameRect(a, b) {
        return near(a.x, b.x) && near(a.y, b.y) && near(a.w, b.w) && near(a.h, b.h)
    }

    function cell(box, work, gap) {
        var area = { x: work.x + gap, y: work.y + gap, w: work.w - 2 * gap, h: work.h - 2 * gap }
        var left = area.x + box[0] * area.w
        var top = area.y + box[1] * area.h
        var right = area.x + (box[0] + box[2]) * area.w
        var bottom = area.y + (box[1] + box[3]) * area.h
        var half = gap / 2
        if (box[0] > 0.0001)
            left += half
        if (box[0] + box[2] < 0.9999)
            right -= half
        if (box[1] > 0.0001)
            top += half
        if (box[1] + box[3] < 0.9999)
            bottom -= half
        var x = Math.round(left)
        var y = Math.round(top)
        return { x: x, y: y, w: Math.round(right) - x, h: Math.round(bottom) - y }
    }

    function clampInto(rect, work) {
        var w = Math.min(rect.w, work.w)
        var h = Math.min(rect.h, work.h)
        var x = Math.min(Math.max(rect.x, work.x), work.x + work.w - w)
        var y = Math.min(Math.max(rect.y, work.y), work.y + work.h - h)
        return { x: x, y: y, w: w, h: h }
    }

    function rectFor(id, work, gap, win) {
        var layout = byId(id)
        if (layout === null)
            return null
        var g = gap || 0
        if (layout.box)
            return cell(layout.box, work, g)
        if (!win)
            return null
        var area = cell([0, 0, 1, 1], work, g)
        if (layout.keep === "x")
            return { x: win.x, y: area.y, w: win.w, h: area.h }
        if (layout.keep === "y")
            return { x: area.x, y: win.y, w: area.w, h: win.h }
        if (layout.size) {
            var w = Math.round(area.w * layout.size[0])
            var h = Math.round(area.h * layout.size[1])
            return { x: Math.round(area.x + (area.w - w) / 2), y: Math.round(area.y + (area.h - h) / 2), w: w, h: h }
        }
        if (layout.centerOnly) {
            var cw = Math.min(win.w, area.w)
            var ch = Math.min(win.h, area.h)
            return { x: Math.round(area.x + (area.w - cw) / 2), y: Math.round(area.y + (area.h - ch) / 2), w: cw, h: ch }
        }
        if (layout.grow !== undefined) {
            var dw = Math.round(work.w * layout.grow)
            var dh = Math.round(work.h * layout.grow)
            return clampInto({ x: win.x - Math.round(dw / 2), y: win.y - Math.round(dh / 2), w: Math.max(200, win.w + dw), h: Math.max(150, win.h + dh) }, work)
        }
        if (layout.shift) {
            return clampInto({ x: win.x + Math.round(work.w * layout.shift[0]), y: win.y + Math.round(work.h * layout.shift[1]), w: win.w, h: win.h }, work)
        }
        return null
    }

    function resolve(id, work, gap, win, cycle) {
        var chosen = id
        if (cycle === true && win) {
            for (var i = 0; i < libCycles.length; ++i) {
                var at = libCycles[i].indexOf(id)
                if (at < 0)
                    continue
                for (var j = 0; j < libCycles[i].length; ++j) {
                    if (sameRect(win, rectFor(libCycles[i][j], work, gap, win))) {
                        chosen = libCycles[i][(j + 1) % libCycles[i].length]
                        break
                    }
                }
            }
        }
        return { id: chosen, rect: rectFor(chosen, work, gap, win) }
    }

    function target(win) {
        return 'window = "address:' + String(win.address).replace(/[^0-9a-fx]/gi, "") + '"'
    }

    function plan(win, rect) {
        var t = target(win)
        var out = []
        if (win.fullscreen > 0)
            out.push('hl.dsp.window.fullscreen({ action = "unset", ' + t + ' })')
        if (!win.floating)
            out.push('hl.dsp.window.float({ action = "enable", ' + t + ' })')
        out.push('hl.dsp.window.resize({ x = ' + rect.w + ', y = ' + rect.h + ', exact = true, ' + t + ' })')
        out.push('hl.dsp.window.move({ x = ' + rect.x + ', y = ' + rect.y + ', ' + t + ' })')
        return out
    }

    function fullscreenPlan(win) {
        var t = target(win)
        if (win.fullscreen > 0)
            return ['hl.dsp.window.fullscreen({ action = "unset", ' + t + ' })']
        return ['hl.dsp.window.fullscreen({ action = "set", mode = 0, ' + t + ' })']
    }

    function restorePlan(win, saved) {
        var t = target(win)
        var out = []
        if (win.fullscreen > 0)
            out.push('hl.dsp.window.fullscreen({ action = "unset", ' + t + ' })')
        if (saved.floating) {
            if (!win.floating)
                out.push('hl.dsp.window.float({ action = "enable", ' + t + ' })')
            out.push('hl.dsp.window.resize({ x = ' + saved.w + ', y = ' + saved.h + ', exact = true, ' + t + ' })')
            out.push('hl.dsp.window.move({ x = ' + saved.x + ', y = ' + saved.y + ', ' + t + ' })')
        } else if (win.floating) {
            out.push('hl.dsp.window.float({ action = "disable", ' + t + ' })')
        }
        return out
    }

    function monitorPlan(win, monitors, delta) {
        var sorted = monitors.slice().sort(function (a, b) { return a.x - b.x || a.y - b.y })
        if (sorted.length < 2)
            return null
        var at = sorted.findIndex(function (m) { return m.id === win.monitor })
        if (at < 0)
            return null
        var next = sorted[(at + delta + sorted.length) % sorted.length]
        var from = workArea(sorted[at])
        var to = workArea(next)
        var out = ['hl.dsp.window.move({ monitor = "' + String(next.name).replace(/"/g, "") + '", ' + target(win) + ' })']
        if (win.floating) {
            var w = Math.min(win.w, to.w)
            var h = Math.min(win.h, to.h)
            var fx = from.w > 0 ? (win.x - from.x) / from.w : 0
            var fy = from.h > 0 ? (win.y - from.y) / from.h : 0
            var rect = clampInto({ x: Math.round(to.x + fx * to.w), y: Math.round(to.y + fy * to.h), w: w, h: h }, to)
            out.push('hl.dsp.window.resize({ x = ' + rect.w + ', y = ' + rect.h + ', exact = true, ' + target(win) + ' })')
            out.push('hl.dsp.window.move({ x = ' + rect.x + ', y = ' + rect.y + ', ' + target(win) + ' })')
        }
        return out
    }

    function workspacePlan(win, id) {
        var n = Math.max(1, Math.floor(Number(id)))
        return [
            'hl.dsp.window.move({ workspace = ' + n + ', ' + target(win) + ' })',
            'hl.dsp.focus({ workspace = ' + n + ' })',
            'hl.dsp.focus({ ' + target(win) + ' })'
        ]
    }

    function windowRect(w) {
        return { x: w.at[0], y: w.at[1], w: w.size[0], h: w.size[1] }
    }
}
