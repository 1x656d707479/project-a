import QtQuick
import QtQuick.Layouts
import "../"
import "../kit"
import "../system"

ColumnLayout {
    id: tor

    Layout.fillWidth: true
    spacing: 12

    KitNote {
        visible: TorSettings.lastError.length > 0
        text: TorSettings.lastError
        color: Theme.danger
    }

    KitSection {
        title: UiState.tr("Клиент Tor", "Tor client")

        KitRow {
            objectName: "torNotInstalled"
            visible: TorSettings.checked && !TorSettings.installed
            title: UiState.tr("Tor не установлен", "Tor is not installed")
            hint: UiState.tr("Установка в терминале: sudo pacman -S --needed tor", "Installs in a terminal: sudo pacman -S --needed tor")

            KitButton {
                objectName: "torInstall"
                label: UiState.tr("Установить", "Install")
                primary: true
                onClicked: NetClients.install("tor")
            }
        }

        KitRow {
            visible: TorSettings.installed
            title: UiState.tr("Запустить Tor", "Run Tor")
            hint: !TorSettings.running ? UiState.tr("Выключен. Данные хранятся в каталоге состояния оболочки.", "Off. The data is kept in the state directory of the shell.")
                : (TorSettings.ready ? UiState.tr("Работает: SOCKS-прокси 127.0.0.1:", "Running: SOCKS proxy 127.0.0.1:") + TorSettings.socksPort
                    : UiState.tr("Подключается к сети Tor: ", "Connecting to the Tor network: ") + TorSettings.bootstrap + "%")

            KitSwitch {
                objectName: "torSwitch"
                checked: TorSettings.running
                onToggled: (value) => {
                    if (value)
                        TorSettings.start()
                    else
                        TorSettings.stop()
                }
            }
        }

        KitRow {
            visible: TorSettings.installed && TorSettings.version.length > 0
            title: UiState.tr("Версия", "Version")
            value: TorSettings.version
        }
    }

    KitSection {
        title: UiState.tr("Как пользоваться", "How to use")
        visible: TorSettings.installed

        KitNote {
            text: UiState.tr("Когда Tor подключится, на странице «Прокси» нажмите «Пустить через Tor»: приложения, читающие системные настройки, пойдут через него. Остальным программам укажите SOCKS5 127.0.0.1:", "When Tor has connected, press Route through Tor on the Proxy page: applications that read the system settings go through it. Tell other programs SOCKS5 127.0.0.1:") + TorSettings.socksPort + "."
        }

        KitNote {
            text: UiState.tr("Tor скрывает адрес только для программ, которые идут через него. Для анонимности лучше использовать Tor Browser.", "Tor hides the address only for programs that go through it. For anonymity Tor Browser is the better choice.")
            color: Theme.warn
        }
    }
}
