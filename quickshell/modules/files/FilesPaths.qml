pragma Singleton
import QtQuick

QtObject {
    function escapeGlob(text) {
        return String(text).replace(/[\[\]\*\?]/g, c => "[" + c + "]")
    }

    function pathToUrl(path) {
        if (!path || path.length === 0)
            return ""
        return "file://" + path.split("/").map(encodeURIComponent).join("/")
    }

    function normalizePath(path) {
        const parts = String(path).split("/")
        const out = []
        for (let i = 0; i < parts.length; ++i) {
            const part = parts[i]
            if (part === "" || part === ".")
                continue
            if (part === "..")
                out.pop()
            else
                out.push(part)
        }
        return "/" + out.join("/")
    }

    function parentOf(path) {
        const clean = normalizePath(path)
        if (clean === "/")
            return "/"
        return normalizePath(clean + "/..")
    }

    function baseName(path) {
        const clean = normalizePath(path)
        return clean === "/" ? "/" : clean.substring(clean.lastIndexOf("/") + 1)
    }

    function buildCrumbs(path) {
        if (!path)
            return []
        const list = [{ label: "/", path: "/" }]
        const parts = normalizePath(path).split("/").filter(p => p.length > 0)
        let acc = ""
        for (let i = 0; i < parts.length; ++i) {
            acc += "/" + parts[i]
            list.push({ label: parts[i], path: acc })
        }
        return list
    }

    function humanSize(bytes) {
        const units = ["B", "KiB", "MiB", "GiB", "TiB"]
        let size = bytes
        let index = 0
        while (size >= 1024 && index < units.length - 1) {
            size /= 1024
            index += 1
        }
        return (index === 0 ? String(size) : size.toFixed(1)) + " " + units[index]
    }

    function humanSpeed(bytesPerSecond) {
        return humanSize(bytesPerSecond) + "/s"
    }

    function durationParts(seconds) {
        const s = Math.max(0, Math.round(seconds))
        if (s < 5)
            return { unit: "few", a: 0, b: 0 }
        if (s < 60)
            return { unit: "s", a: Math.ceil(s / 5) * 5, b: 0 }
        if (s < 3600)
            return { unit: "min", a: Math.round(s / 60), b: 0 }
        return { unit: "h", a: Math.floor(s / 3600), b: Math.round((s % 3600) / 60) }
    }

    function cleanTyped(text, home, cwd) {
        let value = String(text).replace(/[\r\n]+/g, "").trim()
        if (value.length === 0)
            return ""
        if (value.length >= 2) {
            const first = value.charAt(0)
            const last = value.charAt(value.length - 1)
            if ((first === "\"" && last === "\"") || (first === "'" && last === "'"))
                value = value.substring(1, value.length - 1).trim()
        }
        if (value.indexOf("file://") === 0) {
            try {
                value = decodeURIComponent(value.substring(7))
            } catch (e) {
                return ""
            }
        }
        if (value.indexOf("\u0000") >= 0 || value.length === 0)
            return ""
        if (value === "~" || value.indexOf("~/") === 0)
            value = home + value.substring(1)
        else if (value.charAt(0) === "~")
            return ""
        if (value.charAt(0) !== "/")
            value = cwd + "/" + value
        return normalizePath(value)
    }

    function encodeLoc(archive, inner) {
        return "arc:" + JSON.stringify({ a: archive, i: inner || "" })
    }

    function isLoc(value) {
        return typeof value === "string" && value.indexOf("arc:") === 0
    }

    function decodeLoc(value) {
        const text = String(value)
        if (text.indexOf("arc:") === 0) {
            try {
                const data = JSON.parse(text.substring(4))
                if (data && typeof data.a === "string" && data.a.charAt(0) === "/")
                    return { path: parentOf(data.a), arc: data.a, inner: String(data.i || "") }
            } catch (e) {
            }
            return { path: "/", arc: "", inner: "" }
        }
        return { path: text, arc: "", inner: "" }
    }

    function buildArchiveCrumbs(path, archive, inner) {
        const list = buildCrumbs(path)
        list.push({ label: baseName(archive), path: encodeLoc(archive, ""), archive: true })
        const parts = String(inner || "").split("/").filter(p => p.length > 0)
        let acc = ""
        for (let i = 0; i < parts.length; ++i) {
            acc += (acc.length > 0 ? "/" : "") + parts[i]
            list.push({ label: parts[i], path: encodeLoc(archive, acc), archive: true })
        }
        return list
    }

    function escapePattern(name) {
        return String(name).replace(/[\\\*\?\[\]]/g, c => "\\" + c)
    }

    function parseArchiveTime(text) {
        const m = String(text).match(/^(\w{3})\s+(\d{1,2})\s+(\d{1,2}):(\d{2})$/)
        const months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        const now = new Date()
        if (m) {
            const month = months.indexOf(m[1])
            if (month < 0)
                return 0
            let d = new Date(now.getFullYear(), month, parseInt(m[2]), parseInt(m[3]), parseInt(m[4]))
            if (d.getTime() > now.getTime() + 86400000)
                d = new Date(now.getFullYear() - 1, month, parseInt(m[2]), parseInt(m[3]), parseInt(m[4]))
            return d.getTime()
        }
        const y = String(text).match(/^(\w{3})\s+(\d{1,2})\s+(\d{4})$/)
        if (y) {
            const month = months.indexOf(y[1])
            return month < 0 ? 0 : new Date(parseInt(y[3]), month, parseInt(y[2])).getTime()
        }
        return 0
    }

    function parseArchiveListing(text) {
        const rows = String(text).split("\n")
        const result = { ok: false, error: "", encrypted: false, truncated: 0, entries: [] }
        for (let i = 0; i < rows.length; ++i) {
            const row = rows[i]
            if (row === "ok") {
                result.ok = true
            } else if (row.indexOf("error ") === 0) {
                result.error = row.substring(6).trim()
            } else if (row === "note encrypted") {
                result.encrypted = true
            } else if (row.indexOf("note truncated ") === 0) {
                result.truncated = parseInt(row.substring(15)) || 0
            } else if (row.indexOf("entry\t") === 0) {
                const p = row.split("\t")
                if (p.length >= 5 && p[4].length > 0)
                    result.entries.push({ path: p.slice(4).join("\t"), dir: p[1] === "d", link: p[1] === "l", size: parseInt(p[2]) || 0, mtime: parseArchiveTime(p[3]) })
            }
        }
        return result
    }

    function archiveChildren(entries, inner) {
        const prefix = inner.length > 0 ? inner + "/" : ""
        const seen = {}
        const out = []
        for (let i = 0; i < entries.length; ++i) {
            const e = entries[i]
            if (prefix.length > 0 && e.path.indexOf(prefix) !== 0)
                continue
            const rest = e.path.substring(prefix.length)
            if (rest.length === 0)
                continue
            const slash = rest.indexOf("/")
            const name = slash >= 0 ? rest.substring(0, slash) : rest
            const isDir = slash >= 0 || e.dir
            const key = name
            if (seen[key] !== undefined) {
                if (isDir && !out[seen[key]].dir)
                    out[seen[key]].dir = true
                continue
            }
            seen[key] = out.length
            out.push({ name: name, path: prefix + name, dir: isDir, link: slash < 0 && e.link, size: slash < 0 && !e.dir ? e.size : 0, mtime: slash < 0 ? e.mtime : 0 })
        }
        return out
    }

    function archiveHasDir(entries, inner) {
        if (inner.length === 0)
            return true
        const prefix = inner + "/"
        for (let i = 0; i < entries.length; ++i) {
            if ((entries[i].path === inner && entries[i].dir) || entries[i].path.indexOf(prefix) === 0)
                return true
        }
        return false
    }
}
