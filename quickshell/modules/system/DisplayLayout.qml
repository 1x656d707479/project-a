pragma Singleton
import QtQuick

QtObject {
    function overlaps(a, b) {
        return a.x < b.x + b.w && a.x + a.w > b.x && a.y < b.y + b.h && a.y + a.h > b.y
    }

    function overlapsAny(rect, others) {
        return others.some(o => overlaps(rect, o))
    }

    function touches(a, b) {
        const sideX = (a.x + a.w === b.x || b.x + b.w === a.x) && a.y < b.y + b.h && a.y + a.h > b.y
        const sideY = (a.y + a.h === b.y || b.y + b.h === a.y) && a.x < b.x + b.w && a.x + a.w > b.x
        return sideX || sideY
    }

    function touchesAny(rect, others) {
        return others.length === 0 || others.some(o => touches(rect, o))
    }

    function nearest(deltas, limit) {
        let best = null
        for (const d of deltas) {
            if (Math.abs(d) <= limit && (best === null || Math.abs(d) < Math.abs(best)))
                best = d
        }
        return best
    }

    function snap(rect, others, limit) {
        let dx = null
        let dy = null
        for (const o of others) {
            const nx = nearest([o.x + o.w - rect.x, o.x - (rect.x + rect.w), o.x - rect.x, o.x + o.w - (rect.x + rect.w)], limit)
            const ny = nearest([o.y + o.h - rect.y, o.y - (rect.y + rect.h), o.y - rect.y, o.y + o.h - (rect.y + rect.h)], limit)
            if (nx !== null && (dx === null || Math.abs(nx) < Math.abs(dx)))
                dx = nx
            if (ny !== null && (dy === null || Math.abs(ny) < Math.abs(dy)))
                dy = ny
        }
        return { x: rect.x + (dx === null ? 0 : dx), y: rect.y + (dy === null ? 0 : dy) }
    }

    function bounds(rects) {
        if (rects.length === 0)
            return { x: 0, y: 0, w: 1920, h: 1080 }
        let x0 = Infinity
        let y0 = Infinity
        let x1 = -Infinity
        let y1 = -Infinity
        let big = 0
        for (const r of rects) {
            x0 = Math.min(x0, r.x)
            y0 = Math.min(y0, r.y)
            x1 = Math.max(x1, r.x + r.w)
            y1 = Math.max(y1, r.y + r.h)
            big = Math.max(big, r.w, r.h)
        }
        return { x: x0 - big * 0.3, y: y0 - big * 0.3, w: x1 - x0 + big * 0.6, h: y1 - y0 + big * 0.6 }
    }

    function view(box, width, height) {
        const k = Math.min(width / box.w, height / box.h)
        return { k: k, ox: (width - box.w * k) / 2 - box.x * k, oy: (height - box.h * k) / 2 - box.y * k }
    }
}
