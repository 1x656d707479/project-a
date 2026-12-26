pragma Singleton
import QtQuick

QtObject {
    readonly property var systemMounts: (["/", "/boot", "/boot/efi", "/efi", "/home", "/var", "/var/log", "/var/cache", "/var/tmp", "/.snapshots", "/swap", "/usr", "/opt", "/nix"])
    readonly property var skipTypes: (["swap", "LVM2_member", "linux_raid_member", "isw_raid_member", "ddf_raid_member", "zfs_member", "squashfs"])
    readonly property var lockedTypes: (["crypto_LUKS", "BitLocker"])
    readonly property var volumeTypes: (["part", "disk", "crypt", "lvm", "rom", "md", "dm"])

    function isSystemMount(mount) {
        if (systemMounts.indexOf(mount) >= 0)
            return true
        return mount.indexOf("/boot/") === 0 || mount.indexOf("/var/lib/") === 0 || mount.indexOf("/snap/") === 0
    }

    function mountsOf(node) {
        const raw = node.mountpoints !== undefined ? node.mountpoints : (node.mountpoint !== undefined ? [node.mountpoint] : [])
        return (raw || []).filter(m => typeof m === "string" && m.length > 0 && m.charAt(0) === "/")
    }

    function kindOf(node) {
        if (node.type === "rom")
            return "optical"
        if (node.type === "disk")
            return "disk"
        if (node.type === "part")
            return "partition"
        return "volume"
    }

    function titleOf(node) {
        if (node.label)
            return node.label
        if (node.partlabel)
            return node.partlabel
        if (node.parttypename === "EFI System")
            return "EFI " + node.name
        return node.name
    }

    function walk(node, disk, out) {
        const nextDisk = node.type === "disk" ? node : disk
        const children = node.children || []
        const mounts = mountsOf(node)
        const fstype = node.fstype || ""
        const type = String(node.type || "")
        const isVolumeType = volumeTypes.indexOf(type) >= 0 || type.indexOf("raid") === 0
        if (isVolumeType && fstype.length > 0 && skipTypes.indexOf(fstype) < 0) {
            const locked = lockedTypes.indexOf(fstype) >= 0
            const hasMappedChild = children.length > 0
            const allSystem = mounts.length > 0 && mounts.every(isSystemMount)
            if (!allSystem && !(locked && hasMappedChild)) {
                const visibleMounts = mounts.filter(m => !isSystemMount(m))
                const mountpoint = visibleMounts.length > 0 ? visibleMounts[0] : (mounts.length > 0 ? mounts[0] : "")
                out.push({
                    device: node.path || ("/dev/" + node.name),
                    name: node.name,
                    title: titleOf(node),
                    size: node.size || "",
                    fstype: fstype,
                    kind: kindOf(node),
                    removable: node.rm === true || node.rm === "1" || node.hotplug === true || node.hotplug === "1",
                    readOnly: node.ro === true || node.ro === "1",
                    transport: (disk && disk.tran) || node.tran || "",
                    diskModel: nextDisk && nextDisk.model ? String(nextDisk.model).trim() : "",
                    locked: locked,
                    mounted: mountpoint.length > 0,
                    mountpoint: mountpoint,
                    mounts: mounts
                })
            }
        }
        for (let i = 0; i < children.length; ++i)
            walk(children[i], nextDisk, out)
    }

    function parseVolumes(text) {
        let data = null
        try {
            data = JSON.parse(String(text))
        } catch (e) {
            return []
        }
        const out = []
        const nodes = data && Array.isArray(data.blockdevices) ? data.blockdevices : []
        for (let i = 0; i < nodes.length; ++i)
            walk(nodes[i], null, out)
        const seen = {}
        return out.filter(v => {
            if (seen[v.device])
                return false
            seen[v.device] = true
            return true
        })
    }

    function accessMap(text) {
        const map = {}
        const rows = String(text).split("\n")
        for (let i = 0; i < rows.length; ++i) {
            const tab = rows[i].indexOf("\t")
            if (tab > 0)
                map[rows[i].substring(tab + 1)] = rows[i].substring(0, tab)
        }
        return map
    }
}
