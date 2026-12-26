pragma Singleton
import QtQuick

QtObject {
    function innerRect(width, height, border, top) {
        return { l: border, t: top, r: width - border, b: height - border }
    }

    function sides(inner) {
        return [
            { edge: "left", line: inner.l, from: inner.t, to: inner.b },
            { edge: "right", line: inner.r, from: inner.t, to: inner.b },
            { edge: "top", line: inner.t, from: inner.l, to: inner.r },
            { edge: "bottom", line: inner.b, from: inner.l, to: inner.r }
        ]
    }

    function windowEdge(rect, edge) {
        if (edge === "left")
            return { pos: rect.x, lo: rect.y, hi: rect.y + rect.h, far: rect.x + rect.w }
        if (edge === "right")
            return { pos: rect.x + rect.w, lo: rect.y, hi: rect.y + rect.h, far: rect.x }
        if (edge === "top")
            return { pos: rect.y, lo: rect.x, hi: rect.x + rect.w, far: rect.y + rect.h }
        return { pos: rect.y + rect.h, lo: rect.x, hi: rect.x + rect.w, far: rect.y }
    }

    function gap(edge, line, pos) {
        return (edge === "left" || edge === "top") ? pos - line : line - pos
    }

    function point(edge, line, along) {
        return (edge === "left" || edge === "right") ? { x: line, y: along } : { x: along, y: line }
    }

    function inward(edge) {
        if (edge === "left")
            return { x: 1, y: 0 }
        if (edge === "right")
            return { x: -1, y: 0 }
        if (edge === "top")
            return { x: 0, y: 1 }
        return { x: 0, y: -1 }
    }

    function along(edge, sign) {
        return (edge === "left" || edge === "right") ? { x: 0, y: sign } : { x: sign, y: 0 }
    }

    function neighbourAt(rects, self, side, e, tol, seam) {
        for (const other of rects) {
            if (other === self || other.floating !== false || self.floating !== false)
                continue
            const oe = windowEdge(other, side.edge)
            if (gap(side.edge, side.line, oe.pos) > tol || gap(side.edge, side.line, oe.far) <= 0)
                continue
            const apart = e.sign > 0 ? oe.lo - e.at : e.at - oe.hi
            if (apart >= 0 && apart <= seam)
                return true
        }
        return false
    }

    function seamNotch(out, rect, edge, end, rounding, key, rects) {
        const we = windowEdge(rect, edge)
        const at = end > 0 ? we.hi : we.lo
        const p = point(edge, we.pos, at)
        if (coveredBy(rects, p.x - 1, p.y - 1, 2, 2))
            return
        const inside = along(edge, -end)
        const n = inward(edge)
        out.push({ key: key, kind: "notch", x: p.x, y: p.y, ax: inside.x, ay: inside.y, nx: n.x, ny: n.y, r: Math.min(rounding, we.hi - we.lo) })
    }

    function coveredBy(rects, x, y, w, h) {
        for (const f of rects) {
            if (f.floating === false)
                continue
            if (x < f.x + f.w && x + w > f.x && y < f.y + f.h && y + h > f.y)
                return true
        }
        return false
    }

    function pushBridge(out, rects, key, x, y, w, h) {
        const vertical = h >= w
        const start = vertical ? y : x
        const length = vertical ? h : w
        let cuts = [[start, start + length]]
        for (const f of rects) {
            if (f.floating === false)
                continue
            if (!(x < f.x + f.w && x + w > f.x && y < f.y + f.h && y + h > f.y))
                continue
            const lo = vertical ? f.y : f.x
            const hi = vertical ? f.y + f.h : f.x + f.w
            const next = []
            for (const c of cuts) {
                if (hi <= c[0] || lo >= c[1]) {
                    next.push(c)
                    continue
                }
                if (lo > c[0])
                    next.push([c[0], lo])
                if (hi < c[1])
                    next.push([hi, c[1]])
            }
            cuts = next
        }
        for (let i = 0; i < cuts.length; ++i) {
            const len = cuts[i][1] - cuts[i][0]
            if (len <= 0)
                continue
            const k = cuts.length === 1 && cuts[0][0] === start && len === length ? key : key + "c" + i
            out.push(vertical ? { key: k, kind: "bridge", x: x, y: cuts[i][0], w: w, h: len } : { key: k, kind: "bridge", x: cuts[i][0], y: y, w: len, h: h })
        }
    }

    function seamReach(room, width, tol) {
        return room > width && room <= tol ? room : width
    }

    function seams(rects, inner, opts, out) {
        const seam = opts.seam || 0
        const rounding = opts.rounding
        const tol = opts.tolerance
        if (seam <= 0)
            return
        for (let i = 0; i < rects.length; ++i) {
            for (let j = 0; j < rects.length; ++j) {
                const a = rects[i]
                const b = rects[j]
                if (i === j || a.floating !== false || b.floating !== false)
                    continue
                const gx = b.x - (a.x + a.w)
                const gy = b.y - (a.y + a.h)
                let lo = 0
                let hi = 0
                let edgeA = ""
                let edgeB = ""
                let width = 0
                if (gx >= 0 && gx <= seam) {
                    lo = Math.max(a.y, b.y)
                    hi = Math.min(a.y + a.h, b.y + b.h)
                    edgeA = "right"
                    edgeB = "left"
                    width = gx
                } else if (gy >= 0 && gy <= seam) {
                    lo = Math.max(a.x, b.x)
                    hi = Math.min(a.x + a.w, b.x + b.w)
                    edgeA = "bottom"
                    edgeB = "top"
                    width = gy
                } else {
                    continue
                }
                if (hi - lo <= 0)
                    continue
                const tag = i + "-" + j + edgeA
                if (width > 0) {
                    const upright = edgeA === "right"
                    const start = lo - seamReach(lo - (upright ? inner.t : inner.l), width, tol)
                    const end = hi + seamReach((upright ? inner.b : inner.r) - hi, width, tol)
                    if (upright)
                        pushBridge(out, rects, tag + "s", a.x + a.w, start, width, end - start)
                    else
                        pushBridge(out, rects, tag + "s", start, a.y + a.h, end - start, width)
                }
                if (rounding <= 0)
                    continue
                for (const end of [-1, 1]) {
                    const ea = windowEdge(a, edgeA)
                    const eb = windowEdge(b, edgeB)
                    const ca = end > 0 ? ea.hi : ea.lo
                    const cb = end > 0 ? eb.hi : eb.lo
                    if (ca >= lo - 1 && ca <= hi + 1)
                        seamNotch(out, a, edgeA, end, rounding, tag + end + "na", rects)
                    if (cb >= lo - 1 && cb <= hi + 1)
                        seamNotch(out, b, edgeB, end, rounding, tag + end + "nb", rects)
                }
            }
        }
    }

    function pieces(rects, inner, opts) {
        const tol = opts.tolerance
        const r = opts.fillet
        const rounding = opts.rounding
        const seam = opts.seam || 0
        const out = []
        seams(rects, inner, opts, out)
        for (let index = 0; index < rects.length; ++index) {
            const rect = rects[index]
            for (const side of sides(inner)) {
                const we = windowEdge(rect, side.edge)
                const g = gap(side.edge, side.line, we.pos)
                if (g > tol)
                    continue
                const depth = gap(side.edge, side.line, we.far)
                if (depth <= 0)
                    continue
                const lo = Math.max(we.lo, side.from)
                const hi = Math.min(we.hi, side.to)
                if (hi - lo <= 0)
                    continue
                const ends = [{ at: we.lo, sign: -1, sideEdge: side.from, other: side.to }, { at: we.hi, sign: 1, sideEdge: side.to, other: side.from }]
                if (g > 0) {
                    const upright = side.edge === "left" || side.edge === "right"
                    const a = point(side.edge, we.pos, upright && lo - side.from <= tol ? side.from : lo)
                    const b = point(side.edge, side.line, upright && side.to - hi <= tol ? side.to : hi)
                    out.push({ key: index + side.edge + "b", kind: "bridge", x: Math.min(a.x, b.x), y: Math.min(a.y, b.y), w: Math.abs(b.x - a.x), h: Math.abs(b.y - a.y) })
                }
                for (const e of ends) {
                    const room = e.sign < 0 ? e.at - side.from : side.to - e.at
                    if (room < 1)
                        continue
                    const n = inward(side.edge)
                    if (room > tol && !(seam > 0 && neighbourAt(rects, rect, side, e, tol, seam))) {
                        const out1 = along(side.edge, e.sign)
                        const p = point(side.edge, side.line, e.at)
                        out.push({ key: index + side.edge + e.sign + "f", kind: "fillet", x: p.x, y: p.y, ax: out1.x, ay: out1.y, nx: n.x, ny: n.y, r: Math.min(r, room) })
                    }
                    if (rounding > 0) {
                        const real = point(side.edge, we.pos, e.at)
                        const inside = along(side.edge, -e.sign)
                        out.push({ key: index + side.edge + e.sign + "n", kind: "notch", x: real.x, y: real.y, ax: inside.x, ay: inside.y, nx: n.x, ny: n.y, r: Math.min(rounding, hi - lo) })
                    }
                }
            }
        }
        return out
    }

    function signature(list) {
        return list.map(p => [p.kind, Math.round(p.x), Math.round(p.y), Math.round(p.w || 0), Math.round(p.h || 0), p.ax, p.ay, Math.round(p.r || 0)].join(",")).join(";")
    }

    function monitorMap(list) {
        var info = {}
        for (var i = 0; i < list.length; ++i) {
            var m = list[i]
            info[m.id] = {
                name: m.name,
                x: m.x,
                y: m.y,
                workspace: m.activeWorkspace ? m.activeWorkspace.id : 0,
                special: m.specialWorkspace && m.specialWorkspace.name ? String(m.specialWorkspace.name) : ""
            }
        }
        return info
    }

    function buildWindows(list, monitors) {
        const out = {}
        for (const c of list) {
            if (!c.mapped || c.hidden || c.fullscreen > 0 || !c.at || !c.size || c.size[0] <= 0 || c.size[1] <= 0)
                continue
            const mon = monitors[c.monitor]
            if (!mon || !c.workspace)
                continue
            const special = c.workspace.id < 0 || String(c.workspace.name).indexOf("special") === 0
            if (special) {
                if (mon.special !== String(c.workspace.name))
                    continue
            } else if (mon.workspace !== c.workspace.id || mon.special !== "") {
                continue
            }
            if (!out[mon.name])
                out[mon.name] = []
            out[mon.name].push({ id: c.address || "", x: c.at[0] - mon.x, y: c.at[1] - mon.y, w: c.size[0], h: c.size[1], floating: !!c.floating, cls: c.class || "" })
        }
        return out
    }

    function fullscreenMonitors(list, monitors) {
        const out = {}
        for (const c of list) {
            if (!c.mapped || c.hidden || !(c.fullscreen > 0) || !c.workspace)
                continue
            const mon = monitors[c.monitor]
            if (!mon)
                continue
            const special = c.workspace.id < 0 || String(c.workspace.name).indexOf("special") === 0
            const shown = special ? mon.special === String(c.workspace.name) : (mon.workspace === c.workspace.id && mon.special === "")
            if (shown)
                out[mon.name] = true
        }
        return out
    }

    function parseClients(text, monitors) {
        let list = []
        try {
            list = JSON.parse(text)
        } catch (e) {
            return null
        }
        return buildWindows(list, monitors)
    }

    function parseGap(text) {
        try {
            const o = JSON.parse(text)
            const v = o.css !== undefined ? String(o.css) : (o.custom !== undefined ? String(o.custom) : String(o.int))
            const n = Math.max(...v.split(/\s+/).map(x => parseInt(x)).filter(x => !isNaN(x)))
            return isFinite(n) ? n : 0
        } catch (e) {
            return 0
        }
    }

    function parseInt0(text) {
        try {
            const n = JSON.parse(text).int
            return typeof n === "number" ? n : 0
        } catch (e) {
            return 0
        }
    }
}
