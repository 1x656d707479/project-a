pragma Singleton
import Quickshell
import QtQuick
import "../"

Item {
    id: root

    property bool watching: false
    property var disks: []
    property bool loaded: false
    property bool failed: false
    property string lastError: ""
    property string lastResult: ""

    readonly property var protectedMounts: ["/", "/boot", "/boot/efi", "/efi", "/home", "/usr", "/var", "/etc", "/nix"]

    function validPath(p) {
        return /^\/dev\/[A-Za-z0-9][A-Za-z0-9/_-]*$/.test(String(p))
    }

    function formatSize(bytes) {
        const b = Number(bytes)
        if (!isFinite(b) || b <= 0)
            return "0"
        const units = ["B", "KB", "MB", "GB", "TB"]
        let i = 0
        let v = b
        while (v >= 1000 && i < units.length - 1) {
            v /= 1000
            i += 1
        }
        return (v >= 100 || i === 0 ? Math.round(v) : Math.round(v * 10) / 10) + " " + units[i]
    }

    function isProtected(part) {
        return protectedMounts.indexOf(String(part.mountpoint || "")) >= 0
    }

    function refresh() {
        tasks.enqueue([PaBin.path, "disks", "list"], "list")
    }

    function parse(text) {
        let data = null
        try {
            data = JSON.parse(text)
        } catch (e) {
            failed = true
            return
        }
        const out = []
        ;(data.blockdevices || []).forEach(d => {
            if (d.type !== "disk" || /^(zram|loop|ram)/.test(String(d.name)))
                return
            const flat = []
            const walk = (list, depth) => list.forEach(c => {
                flat.push(Object.assign({}, c, { depth: depth }))
                if (c.children && c.children.length > 0)
                    walk(c.children, depth + 1)
            })
            walk(d.children && d.children.length > 0 ? d.children : [d], 0)
            const parts = flat.filter(c => ["part", "disk", "crypt", "lvm", "dm"].indexOf(c.type) >= 0)
            out.push({
                name: d.name,
                path: d.path,
                model: String(d.model || d.name).trim(),
                size: Number(d.size) || 0,
                removable: d.rm === true || d.hotplug === true,
                tran: d.tran || "",
                partitions: parts.map(p => ({
                    name: p.name,
                    path: p.path,
                    label: p.label || "",
                    size: Number(p.size) || 0,
                    fstype: p.fstype || "",
                    mountpoint: p.mountpoint || "",
                    used: Number(p.fsused) || 0,
                    avail: Number(p.fsavail) || 0,
                    readOnly: p.ro === true,
                    depth: p.depth,
                    kind: p.type,
                    mountable: (p.fstype || "").length > 0 && p.fstype !== "swap" && p.fstype !== "crypto_LUKS" && p.fstype !== "LVM2_member"
                }))
            })
        })
        if (JSON.stringify(out) !== JSON.stringify(disks))
            disks = out
        loaded = true
        failed = false
    }

    function act(action, path) {
        if (!validPath(path) || ["mount", "unmount", "power-off"].indexOf(action) < 0)
            return false
        const disk = disks.find(d => d.path === path || d.partitions.some(p => p.path === path))
        const part = disk ? disk.partitions.find(p => p.path === path) : null
        if (action === "unmount" && part && isProtected(part))
            return false
        tasks.enqueue([PaBin.path, "disks", action, path], "act")
        soon.restart()
        return true
    }

    function eject(disk) {
        if (!disk || !disk.removable)
            return false
        disk.partitions.filter(p => p.mountpoint.length > 0 && !isProtected(p)).forEach(p => tasks.enqueue([PaBin.path, "disks", "unmount", p.path], "act"))
        tasks.enqueue([PaBin.path, "disks", "power-off", disk.path], "act")
        soon.restart()
        return true
    }

    TaskQueue {
        id: tasks

        onDone: (tag, code, output, errors) => {
            if (tag === "list") {
                if (code === 0)
                    root.parse(output)
                else
                    root.failed = true
            } else if (tag === "act") {
                root.lastResult = String(output).trim().split("\n").pop()
                root.lastError = code !== 0 || /error|fail|not authorized/i.test(root.lastResult) ? root.lastResult : ""
                root.refresh()
            }
        }
    }

    Timer {
        id: soon

        interval: 1000
        onTriggered: root.refresh()
    }

    Timer {
        interval: 5000
        running: root.watching
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!tasks.busy)
                root.refresh()
        }
    }
}
