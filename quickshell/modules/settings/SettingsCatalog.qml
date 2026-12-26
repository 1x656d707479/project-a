pragma Singleton
import QtQuick
import "../"
import "../system"

QtObject {
    id: root

    Component.onCompleted: AppData.load()

    readonly property var groups: [
        {
            ru: "Ввод и вывод", en: "Input & Output",
            pages: [
                { id: "input", icon: "󰍽", ru: "Ввод", en: "Input", real: true,
                  keywords: ["мышь", "mouse", "тачпад", "touchpad", "курсор", "pointer", "прокрутка", "scroll", "касание", "tap", "ускорение", "acceleration", "sensitivity", "скорость", "клавиатура", "keyboard", "раскладка", "layout", "язык", "переключение", "повтор", "repeat", "numlock", "xkb"] },
                { id: "screen", icon: "󰍹", ru: "Экран", en: "Display", real: true,
                  keywords: ["экран", "display", "монитор", "monitor", "разрешение", "resolution", "частота", "refresh", "герцы", "hz", "масштаб", "scale", "яркость", "brightness", "поворот", "rotation", "vrr"] },
                { id: "sound", icon: "󰕾", ru: "Звук", en: "Sound", real: true,
                  keywords: ["звук", "sound", "громкость", "volume", "микрофон", "microphone", "динамики", "speakers", "наушники", "headphones", "pipewire", "audio"] },
                { id: "accessibility", icon: "󰀄", ru: "Специальные возможности", en: "Accessibility", real: true,
                  keywords: ["специальные возможности", "accessibility", "курсор", "cursor", "размер", "увеличение", "magnifier", "zoom", "анимации", "animations", "текст", "text", "размытие", "blur"] }
            ]
        },
        {
            ru: "Подключённые устройства", en: "Connected Devices",
            pages: [
                { id: "bluetooth", icon: "󰂯", ru: "Bluetooth", en: "Bluetooth", real: true,
                  keywords: ["bluetooth", "блютуз", "наушники", "headphones", "сопряжение", "pairing", "устройства", "devices"] },
                { id: "disks", icon: "󰋊", ru: "Диски и камеры", en: "Disks & Cameras", real: true,
                  keywords: ["диски", "disks", "флешка", "usb", "подключить", "mount", "извлечь", "eject", "камера", "camera", "веб-камера", "webcam", "яркость камеры"] },
                { id: "printers", icon: "󰐪", ru: "Принтеры", en: "Printers", real: true,
                  keywords: ["принтер", "printer", "печать", "print", "cups", "очередь", "queue"] }
            ]
        },
        {
            ru: "Сеть", en: "Networking",
            pages: [
                { id: "network", icon: "󰖩", ru: "Сеть", en: "Network", real: true,
                  keywords: ["wi-fi", "wifi", "интернет", "internet", "сеть", "network", "dns", "ethernet", "проводное", "режим полёта", "airplane", "пароль", "password", "vpn", "wireguard", "openvpn", "прокси", "proxy", "tor", "тор", "qr", "xray", "v2ray", "sing-box", "tailscale", "автоподключение", "autoconnect"] }
            ]
        },
        {
            ru: "Персонализация", en: "Personalization",
            pages: [
                { id: "appearance", icon: "󰏘", ru: "Оформление и стиль", en: "Appearance & Style", real: true,
                  keywords: ["обои", "wallpaper", "слайд-шоу", "slideshow", "акцент", "accent", "цвета", "colors", "палитра", "palette", "тема", "theme", "рамка", "border", "скругление", "corners", "шрифт", "font", "значки", "icons", "анимации", "animations"] },
                { id: "bar", icon: "󰕮", ru: "Панель", en: "Bar", real: true,
                  keywords: ["панель", "bar", "высота", "height", "питание", "power", "выключить", "shutdown", "перезагрузить", "restart", "заблокировать", "lock", "сон", "sleep", "выйти", "logout", "группы", "groups", "рабочие столы", "workspaces", "название окна", "window title", "размер", "size"] },
                { id: "popups", icon: "󰖲", ru: "Всплывающие окна", en: "Popup windows", real: true,
                  keywords: ["всплывающие", "popup", "окна", "вид", "view", "звук", "микшер", "mixer", "sound", "лаунчер", "launcher", "медиа", "media", "wi-fi", "bluetooth", "яркость", "brightness", "календарь", "calendar", "питание", "power"] }
            ]
        },
        {
            ru: "Приложения и окна", en: "Apps & Windows",
            pages: [
                { id: "defaults", icon: "󰀻", ru: "Приложения по умолчанию", en: "Default Applications", real: true,
                  keywords: ["по умолчанию", "default", "браузер", "browser", "почта", "mail", "открыть с помощью", "open with", "mime", "xdg-mime", "расширение", "extension", "pdf", "видео", "video", "музыка", "music", "архивы", "archives", "папки", "folders", "портал", "portal", "выбор файлов"] },
                { id: "files", icon: "󰉋", ru: "Файловый менеджер", en: "File Manager", real: true,
                  keywords: ["файлы", "files", "проводник", "предпросмотр", "preview", "история", "history", "панель", "sidebar", "архив", "archive"] },
                { id: "launcher", icon: "󰍉", ru: "Лаунчер", en: "Launcher", real: true,
                  keywords: ["лаунчер", "launcher", "поиск", "search", "псевдоним", "alias", "избранное", "favorites", "горячие клавиши", "keys", "навигация", "navigation", "emacs", "vim", "чувствительность", "sensitivity", "команды", "commands", "отключить", "disable", "raycast"] },
                { id: "capture", icon: "󰄀", ru: "Скриншоты и запись", en: "Screenshots & Recording", real: true,
                  keywords: ["скриншот", "screenshot", "снимок", "capture", "запись", "recording", "папка", "folder", "пунктир", "dashed", "рамка", "outline", "инструменты", "tools", "сброс", "reset"] },
                { id: "notifications", icon: "󰂚", ru: "Уведомления", en: "Notifications", real: true,
                  keywords: ["уведомления", "notifications", "всплывающие", "popup", "не беспокоить", "do not disturb", "dnd", "звук", "sound", "приложения", "правила", "rules", "расписание", "schedule", "концентрация", "focus"] },
                { id: "windows", icon: "󰖯", ru: "Управление окнами", en: "Window Management", real: true,
                  keywords: ["окна", "windows", "фокус", "focus", "отступы", "gaps", "рамка", "border", "скругление", "rounding", "раскладка", "layout", "dwindle", "master", "тени", "shadow", "прозрачность", "opacity", "прилипание", "snap", "курсор", "cursor", "hyprland"] }
            ]
        },
        {
            ru: "Язык и время", en: "Language & Time",
            pages: [
                { id: "datetime", icon: "󰅐", ru: "Дата и время", en: "Date & Time", real: true,
                  keywords: ["часовой пояс", "time zone", "время", "time", "ntp", "секунды", "seconds", "формат", "format"] },
                { id: "language", icon: "󰗊", ru: "Язык", en: "Language", real: true,
                  keywords: ["язык", "language", "локаль", "locale", "перевод", "translation", "русский", "english", "регион", "region", "системный язык", "system language"] }
            ]
        },
        {
            ru: "Система", en: "System",
            pages: [
                { id: "about", icon: "󰋼", ru: "О системе", en: "About this System", sections: [
                    { ru: "Project A", en: "Project A", rows: [
                        ["info", "Название", "Name", "Project A (powered by Quickshell)"],
                        ["info", "Версия", "Version", AppInfo.version],
                        ["info", "Quickshell", "Quickshell", "—"]
                    ] },
                    { ru: "Программное обеспечение", en: "Software", rows: [
                        ["info", "Композитор", "Compositor", "—"],
                        ["info", "Ядро", "Kernel", "—"],
                        ["info", "Дистрибутив", "Distribution", "—"]
                    ] },
                    { ru: "Оборудование", en: "Hardware", rows: [
                        ["info", "Процессор", "Processor", "—"],
                        ["info", "Видеокарта", "Graphics", "—"],
                        ["info", "Память", "Memory", "—"],
                        ["info", "Имя компьютера", "Hostname", "—"]
                    ] }
                ] }
            ]
        }
    ]

    readonly property var sections: [
        { id: "home", icon: "󰋜", ru: "Главная", en: "Home", pages: ["general"] },
        { id: "network", icon: "󰖩", ru: BluetoothSettings.available ? "Сеть и Bluetooth" : "Сеть", en: BluetoothSettings.available ? "Network & Bluetooth" : "Network", pages: BluetoothSettings.available ? ["network", "bluetooth"] : ["network"] },
        { id: "screen", icon: "󰍹", ru: "Экран и звук", en: "Display & Sound", pages: ["screen", "sound"] },
        { id: "input", icon: "󰍽", ru: "Ввод", en: "Input", pages: ["input"] },
        { id: "appearance", icon: "󰏘", ru: "Оформление", en: "Appearance", pages: ["appearance", "bar", "popups"] },
        { id: "alerts", icon: "󰂚", ru: "Уведомления и окна", en: "Notifications & Windows", pages: ["notifications", "windows"] },
        { id: "apps", icon: "󰀻", ru: "Приложения", en: "Apps", pages: ["defaults", "files", "launcher", "capture"] },
        { id: "time", icon: "󰅐", ru: "Дата и язык", en: "Date & Language", pages: ["datetime", "language"] },
        { id: "devices", icon: "󰋊", ru: "Устройства", en: "Devices", pages: ["disks", "printers"] },
        { id: "accessibility", icon: "󰀄", ru: "Специальные возможности", en: "Accessibility", pages: ["accessibility"] },
        { id: "system", icon: "󰒓", ru: "Система", en: "System", pages: ["about"] }
    ]

    readonly property var aliases: ({ mouse: "input", keyboard: "input", display: "screen", audio: "sound" })

    function canonical(pageId) {
        return aliases[pageId] !== undefined ? aliases[pageId] : pageId
    }

    function sectionOf(pageId) {
        for (let i = 0; i < sections.length; ++i) {
            if (sections[i].pages.indexOf(pageId) >= 0)
                return sections[i]
        }
        return null
    }

    function sectionPages(section) {
        if (!section)
            return []
        const out = []
        section.pages.forEach(id => {
            const data = find(id)
            if (data === null && id === "general")
                out.push({ id: id, ru: section.ru, en: section.en })
            else if (data !== null && matches(data, ""))
                out.push(data)
        })
        return out
    }

    function pageNames(id) {
        const page = find(id)
        const sec = sectionOf(id)
        return { page: page, section: sec }
    }

    function settingResults(query) {
        const q = String(query || "").trim().toLowerCase()
        if (q.length === 0)
            return []
        const tokens = q.split(/\s+/).filter(t => t.length > 0)
        const scored = []
        const entries = AppData.settingsIndex
        for (let i = 0; i < entries.length; ++i) {
            const e = entries[i]
            const title = (e.ru + " " + e.en).toLowerCase()
            const rest = ((e.sr || "") + " " + (e.se || "") + " " + (e.h ? e.h[0] + " " + e.h[1] : "")).toLowerCase()
            const names = pageNames(e.p)
            if (!names.page || (e.p === "printers" && PrinterSettings.cupsMissing))
                continue
            const pageText = (names.page.ru + " " + names.page.en).toLowerCase()
            let score = 3
            if (title.indexOf(q) >= 0)
                score = title.indexOf(q) === 0 || title.indexOf(" " + q) >= 0 ? 0 : 1
            else if (tokens.every(t => title.indexOf(t) >= 0))
                score = 1
            else if (tokens.every(t => (title + " " + rest + " " + pageText).indexOf(t) >= 0))
                score = 2
            if (score > 2)
                continue
            scored.push({ score: score, order: i, entry: e, names: names })
        }
        scored.sort((a, b) => a.score - b.score || (a.entry.k === b.entry.k ? 0 : (a.entry.k === "r" ? -1 : 1)) || a.order - b.order)
        return scored.slice(0, 14).map(s => {
            const e = s.entry
            const pageRu = s.names.page.ru
            const pageEn = s.names.page.en
            return {
                kind: "setting", id: e.p, icon: s.names.page.icon, ru: e.ru, en: e.en,
                sectionRu: pageRu + (e.sr ? " › " + e.sr : ""), sectionEn: pageEn + (e.se ? " › " + e.se : "")
            }
        })
    }

    function results(query) {
        const settings = settingResults(query)
        const out = []
        const q = String(query || "").trim().toLowerCase()
        const named = []
        allPages().forEach(p => {
            if (p.id === "printers" && PrinterSettings.cupsMissing)
                return
            if (String(p.ru).toLowerCase().indexOf(q) >= 0 || String(p.en).toLowerCase().indexOf(q) >= 0) {
                const sec = sectionOf(p.id)
                named.push({ kind: "page", id: p.id, icon: p.icon, ru: p.ru, en: p.en, sectionRu: sec ? sec.ru : "", sectionEn: sec ? sec.en : "" })
            }
        })
        named.forEach(n => out.push(n))
        settings.forEach(s => out.push(s))
        if (out.length > 0)
            return out
        filtered(query).forEach(g => g.pages.forEach(p => {
            const sec = sectionOf(p.id)
            out.push({ id: p.id, icon: p.icon, ru: p.ru, en: p.en, sectionRu: sec ? sec.ru : g.ru, sectionEn: sec ? sec.en : g.en })
        }))
        return out
    }

    function allPages() {
        const list = []
        for (let g = 0; g < groups.length; ++g)
            for (let p = 0; p < groups[g].pages.length; ++p)
                list.push(groups[g].pages[p])
        return list
    }

    function find(id) {
        const list = allPages()
        for (let i = 0; i < list.length; ++i) {
            if (list[i].id === id)
                return list[i]
        }
        return null
    }

    function matches(page, query) {
        if (page.id === "printers" && PrinterSettings.cupsMissing)
            return false

        const q = String(query || "").trim().toLowerCase()
        if (q.length === 0)
            return true

        if (String(page.ru).toLowerCase().indexOf(q) >= 0 || String(page.en).toLowerCase().indexOf(q) >= 0)
            return true

        const keywords = page.keywords || []
        for (let k = 0; k < keywords.length; ++k) {
            if (String(keywords[k]).toLowerCase().indexOf(q) >= 0)
                return true
        }

        const sections = page.sections || []
        for (let s = 0; s < sections.length; ++s) {
            const sec = sections[s]
            if (String(sec.ru).toLowerCase().indexOf(q) >= 0 || String(sec.en).toLowerCase().indexOf(q) >= 0)
                return true
            for (let r = 0; r < sec.rows.length; ++r) {
                const row = sec.rows[r]
                if (String(row[1]).toLowerCase().indexOf(q) >= 0 || String(row[2]).toLowerCase().indexOf(q) >= 0)
                    return true
            }
        }
        return false
    }

    function filtered(query) {
        const out = []
        for (let g = 0; g < groups.length; ++g) {
            const pages = groups[g].pages.filter(p => root.matches(p, query))
            if (pages.length > 0)
                out.push({ ru: groups[g].ru, en: groups[g].en, pages: pages })
        }
        return out
    }
}
