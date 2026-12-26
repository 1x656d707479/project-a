pragma Singleton
import QtQuick

QtObject {
    readonly property var registry: ([
        {
            type: "static",
            exts: ["png", "jpg", "jpeg", "webp", "bmp", "tif", "tiff", "avif", "jxl"],
            names: [],
            ru: "Статическое изображение",
            en: "Static image"
        },
        {
            type: "animated",
            exts: ["gif", "apng"],
            names: [],
            ru: "Анимированное изображение",
            en: "Animated image"
        },
        {
            type: "video",
            exts: ["mp4", "webm", "mkv", "mov", "avi", "m4v"],
            names: [],
            ru: "Видео",
            en: "Video"
        },
        {
            type: "interactive",
            exts: [],
            names: ["project.json"],
            ru: "Интерактивные обои",
            en: "Interactive"
        }
    ])

    function normalize(source) {
        var s = String(source || "").trim()
        if (s.indexOf("file://") === 0)
            s = decodeURIComponent(s.substring(7))
        return s
    }

    function baseName(path) {
        var parts = String(path).split("/")
        return parts.length > 0 ? parts[parts.length - 1] : String(path)
    }

    function detect(path) {
        var name = baseName(path).toLowerCase()
        var dot = name.lastIndexOf(".")
        var ext = dot >= 0 ? name.substring(dot + 1) : ""

        for (var i = 0; i < registry.length; ++i) {
            var entry = registry[i]
            if (entry.names.indexOf(name) >= 0)
                return entry.type
            if (ext.length > 0 && entry.exts.indexOf(ext) >= 0)
                return entry.type
        }
        return ""
    }

    function label(type, language) {
        for (var i = 0; i < registry.length; ++i) {
            if (registry[i].type === type)
                return language === "en" ? registry[i].en : registry[i].ru
        }
        return language === "en" ? "Unknown" : "Неизвестно"
    }

    function patterns(enabledTypes) {
        var out = []
        for (var i = 0; i < registry.length; ++i) {
            var entry = registry[i]
            if (enabledTypes && enabledTypes.indexOf(entry.type) < 0)
                continue
            for (var e = 0; e < entry.exts.length; ++e) {
                out.push("*." + entry.exts[e])
                out.push("*." + entry.exts[e].toUpperCase())
            }
            for (var n = 0; n < entry.names.length; ++n)
                out.push(entry.names[n])
        }
        return out.join(" ")
    }

    function isDynamic(type) {
        return type === "animated" || type === "video" || type === "interactive"
    }
}
