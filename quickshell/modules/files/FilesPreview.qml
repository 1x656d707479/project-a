import Quickshell
import QtQuick
import QtQuick.Layouts
import "../"
import "FilesState.qml"
import "FilesStyle.qml"

Rectangle {
    id: root

    required property var manager
    property var info: ({ path: "", multiCount: 0 })

    readonly property string path: info.path || ""
    readonly property string name: info.name || ""
    readonly property string typeText: info.typeText || ""
    readonly property string sizeText: info.sizeText || ""
    readonly property string dateText: info.dateText || ""
    readonly property string suffix: info.suffix || ""
    readonly property bool isDir: info.isDir === true
    readonly property int multiCount: info.multiCount || 0
    readonly property string multiText: info.multiText || ""

    property string framePath: ""
    property string frameError: ""
    property bool frameLoading: false
    property var probe: ({})
    property string wantedFrame: ""

    readonly property var imageSuffixes: ["png", "jpg", "jpeg", "webp", "gif", "bmp", "svg", "avif"]
    readonly property var videoSuffixes: ["mp4", "mkv", "webm", "mov", "avi", "m4v", "ogv"]
    readonly property string lowerSuffix: suffix.toLowerCase().split(".").pop()
    readonly property bool single: path.length > 0 && multiCount === 0
    readonly property bool imageKind: single && !isDir && imageSuffixes.indexOf(lowerSuffix) >= 0
    readonly property bool videoKind: single && !isDir && videoSuffixes.indexOf(lowerSuffix) >= 0
    readonly property string cacheDir: Quickshell.cachePath("files-preview")

    color: FilesStyle.sidebar
    radius: FilesStyle.radius(12)
    border.width: 1
    border.color: FilesStyle.border
    clip: true

    function durationText(value) {
        const total = Math.round(parseFloat(value))
        if (!isFinite(total))
            return ""
        const m = Math.floor(total / 60)
        const s = total % 60
        return m + ":" + (s < 10 ? "0" : "") + s
    }

    function infoIsVideo() {
        const i = info
        return !!i.path && i.isDir !== true && !i.multiCount && videoSuffixes.indexOf(String(i.suffix || "").toLowerCase().split(".").pop()) >= 0
    }

    function requestFrame() {
        framePath = ""
        frameError = ""
        probe = ({})
        wantedFrame = ""
        if (!infoIsVideo()) {
            frameLoading = false
            return
        }
        frameLoading = true
        wantedFrame = info.path
        if (frameJob.running) {
            frameJob.queuedPath = info.path
            return
        }
        frameJob.runFor(info.path)
    }

    function applyFrame(forPath, code, output) {
        if (forPath !== wantedFrame)
            return
        frameLoading = false
        const info = {}
        let frame = ""
        let reason = ""
        const rows = String(output).split("\n")
        for (let i = 0; i < rows.length; ++i) {
            const p = rows[i].split("|")
            if (p[0] === "frame")
                frame = p.slice(1).join("|")
            else if (p[0] === "error")
                reason = rows[i].substring(6).trim()
            else if (p.length >= 2)
                info[p[0]] = p[1]
        }
        probe = info
        if (code === 0 && frame.length > 0) {
            framePath = frame
        } else {
            frameError = reason === "no-ffmpeg"
                ? UiState.tr("Нет ffmpeg: кадр видео недоступен", "ffmpeg is missing: no video frame")
                : UiState.tr("Не удалось получить кадр видео", "Could not read a video frame")
        }
    }

    onInfoChanged: requestFrame()

    ScriptRunner {
        id: frameJob

        property string queuedPath: ""
        property string activePath: ""

        function runFor(target) {
            activePath = target
            run([PaBin.path, "files-preview", "frame", target, root.cacheDir])
        }

        onFinished: (code, output, errors) => {
            root.applyFrame(frameJob.activePath, code, output)
            if (frameJob.queuedPath.length > 0) {
                const next = frameJob.queuedPath
                frameJob.queuedPath = ""
                if (next !== frameJob.activePath)
                    frameJob.runFor(next)
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 10
        spacing: 8

        RowLayout {
            Layout.fillWidth: true

            Text {
                textFormat: Text.PlainText
                Layout.fillWidth: true
                text: UiState.tr("Предпросмотр", "Preview")
                color: FilesStyle.textDim
                font.family: Theme.fontFamily
                font.pixelSize: 10
                font.weight: Theme.boldWeight
                font.letterSpacing: 1
            }

            Text {
                textFormat: Text.PlainText
                text: "×"
                color: FilesStyle.textDim
                font.family: Theme.fontFamily
                font.pixelSize: 16

                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -6
                    cursorShape: Qt.PointingHandCursor
                    onClicked: FilesState.previewOpen = false
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: 120
            radius: FilesStyle.radius(10)
            color: Theme.surfaceInput
            clip: true

            Image {
                id: picture

                anchors.fill: parent
                anchors.margins: 6
                visible: status === Image.Ready
                source: root.imageKind ? FilesPaths.pathToUrl(root.path) : (root.videoKind && root.framePath.length > 0 ? FilesPaths.pathToUrl(root.framePath) : "")
                sourceSize: Qt.size(1280, 1280)
                fillMode: Image.PreserveAspectFit
                asynchronous: true
                cache: false
                smooth: true
            }

            FileGlyph {
                anchors.centerIn: parent
                visible: picture.status !== Image.Ready && !root.frameLoading && picture.status !== Image.Loading
                size: 72
                iconName: root.isDir ? "folder" : (root.videoKind ? "video-x-generic" : (root.imageKind ? "image-x-generic" : "text-x-generic"))
                kind: root.isDir ? "folder" : "file"
                label: root.suffix
                opacity: 0.8
            }

            Text {
                textFormat: Text.PlainText
                anchors.centerIn: parent
                width: parent.width - 24
                visible: root.frameLoading || picture.status === Image.Loading
                horizontalAlignment: Text.AlignHCenter
                text: UiState.tr("Загрузка…", "Loading…")
                color: FilesStyle.textDim
                font.family: Theme.fontFamily
                font.pixelSize: 12
            }

            Text {
                textFormat: Text.PlainText
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: 10
                visible: root.path.length === 0 || root.multiCount > 0 || picture.status === Image.Error || root.frameError.length > 0 || (root.single && !root.imageKind && !root.videoKind && !root.isDir)
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: root.multiCount > 0 ? root.multiText
                    : (root.path.length === 0 ? UiState.tr("Выберите файл", "Select a file")
                        : (picture.status === Image.Error ? UiState.tr("Qt не смог прочитать этот формат изображения", "Qt cannot read this image format")
                            : (root.frameError.length > 0 ? root.frameError
                                : UiState.tr("Предпросмотр доступен для изображений и видео", "Preview is available for images and videos"))))
                color: picture.status === Image.Error || root.frameError.length > 0 ? Theme.danger : FilesStyle.textDim
                font.family: Theme.fontFamily
                font.pixelSize: 11
            }
        }

        Text {
            textFormat: Text.PlainText
            Layout.fillWidth: true
            visible: root.single
            text: root.name
            color: FilesStyle.text
            font.family: Theme.fontFamily
            font.pixelSize: 13
            font.weight: Theme.boldWeight
            wrapMode: Text.WrapAnywhere
            maximumLineCount: 3
            elide: Text.ElideMiddle
        }

        GridLayout {
            Layout.fillWidth: true
            visible: root.single
            columns: 2
            columnSpacing: 10
            rowSpacing: 3

            Text { text: UiState.tr("Тип", "Type"); color: FilesStyle.textDim; font.family: Theme.fontFamily; font.pixelSize: 11 }
            Text { Layout.fillWidth: true; text: root.typeText; textFormat: Text.PlainText; color: FilesStyle.text; font.family: Theme.fontFamily; font.pixelSize: 11; elide: Text.ElideRight }

            Text { visible: !root.isDir; text: UiState.tr("Размер", "Size"); color: FilesStyle.textDim; font.family: Theme.fontFamily; font.pixelSize: 11 }
            Text { Layout.fillWidth: true; visible: !root.isDir; text: root.sizeText; color: FilesStyle.text; font.family: Theme.fontFamily; font.pixelSize: 11 }

            Text { text: UiState.tr("Изменён", "Modified"); color: FilesStyle.textDim; font.family: Theme.fontFamily; font.pixelSize: 11 }
            Text { Layout.fillWidth: true; text: root.dateText; color: FilesStyle.text; font.family: Theme.fontFamily; font.pixelSize: 11 }

            Text { visible: root.videoKind && root.probe.width !== undefined; text: UiState.tr("Кадр", "Frame"); color: FilesStyle.textDim; font.family: Theme.fontFamily; font.pixelSize: 11 }
            Text { Layout.fillWidth: true; visible: root.videoKind && root.probe.width !== undefined; text: root.probe.width + "×" + root.probe.height + (root.probe.codec_name ? " · " + root.probe.codec_name : ""); color: FilesStyle.text; font.family: Theme.fontFamily; font.pixelSize: 11 }

            Text { visible: root.videoKind && root.durationText(root.probe.duration).length > 0; text: UiState.tr("Длительность", "Duration"); color: FilesStyle.textDim; font.family: Theme.fontFamily; font.pixelSize: 11 }
            Text { Layout.fillWidth: true; visible: root.videoKind && root.durationText(root.probe.duration).length > 0; text: root.durationText(root.probe.duration); color: FilesStyle.text; font.family: Theme.fontFamily; font.pixelSize: 11 }

            Text { visible: root.imageKind && picture.status === Image.Ready; text: UiState.tr("Размер кадра", "Dimensions"); color: FilesStyle.textDim; font.family: Theme.fontFamily; font.pixelSize: 11 }
            Text { Layout.fillWidth: true; visible: root.imageKind && picture.status === Image.Ready; text: picture.implicitWidth + "×" + picture.implicitHeight; color: FilesStyle.text; font.family: Theme.fontFamily; font.pixelSize: 11 }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 30
            visible: root.single && !root.isDir
            radius: FilesStyle.radius(9)
            color: openMouse.containsMouse ? Theme.surfaceHover : Theme.surfaceRaised

            Text {
                textFormat: Text.PlainText
                anchors.centerIn: parent
                text: root.videoKind ? UiState.tr("Открыть в плеере", "Open in player") : UiState.tr("Открыть", "Open")
                color: Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: 12
                font.weight: Theme.boldWeight
            }

            MouseArea {
                id: openMouse

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.manager.openFile(root.path)
            }
        }
    }
}
