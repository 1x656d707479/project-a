import QtQuick
import QtQuick.Layouts
import "../"
import "../kit"

KitPage {
    id: page

    title: UiState.tr("Дата и время", "Date & Time")
    subtitle: UiState.tr("Часовой пояс берётся из системы. Изменение требует авторизации (polkit).", "The time zone comes from the system. Changing it needs authorization (polkit).")

    Component.onCompleted: {
        TimeZone.refresh()
        TimeZone.loadZones()
    }

    KitCard {
        title: UiState.tr("Часовой пояс", "Time zone")
        hint: TimeZone.zone.length > 0 ? TimeZone.zone : UiState.tr("не определён", "unknown")

        KitNote {
            text: UiState.tr("Смещение от UTC сейчас: ", "Offset from UTC now: ")
                + (TimeZone.offsetMinutes < 0 ? "−" : "+")
                + Math.floor(Math.abs(TimeZone.offsetMinutes) / 60) + ":" + (Math.abs(TimeZone.offsetMinutes) % 60 < 10 ? "0" : "") + Math.abs(TimeZone.offsetMinutes) % 60
        }

        KitDropdown {
            options: TimeZone.zones
            value: TimeZone.zone
            placeholder: UiState.tr("Начните вводить регион или город: Europe/Moscow, Dubai…", "Start typing a region or city: Europe/Moscow, Dubai…")
            onPicked: (name) => TimeZone.setZone(name)
        }

        KitNote {
            visible: TimeZone.error.length > 0
            text: TimeZone.error
            color: Theme.danger
        }

        KitNote {
            visible: TimeZone.zones.length === 0
            text: UiState.tr("Список часовых поясов недоступен: нужен timedatectl (systemd).", "The time zone list is unavailable: timedatectl (systemd) is required.")
        }
    }

    KitCard {
        title: UiState.tr("Время", "Time")

        KitSwitchRow {
            label: UiState.tr("Устанавливать время автоматически", "Set the time automatically")
            hint: UiState.tr("Синхронизация по сети (NTP), требует авторизации.", "Network synchronization (NTP), needs authorization.")
            checked: TimeZone.ntp
            active: !TimeZone.busy
            onToggled: (value) => TimeZone.setNtp(value)
        }

        KitSwitchRow {
            label: UiState.tr("24-часовой формат", "24-hour clock")
            checked: TimeZone.use24h
            onToggled: (value) => TimeZone.setUse24h(value)
        }

        KitSwitchRow {
            label: UiState.tr("Показывать секунды на панели", "Show seconds in the bar")
            checked: TimeZone.showSeconds
            onToggled: (value) => TimeZone.setShowSeconds(value)
        }
    }
}
