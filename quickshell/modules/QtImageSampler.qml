import Quickshell
import QtQuick

Scope {
    id: sampler

    property string source: ""
    property bool active: false
    property bool settled: false
    readonly property int size: 48

    signal sampled(var lines, string source)
    signal failed(string detail, string source)

    function start(path) {
        if (active)
            return false
        source = path
        settled = false
        active = true
        timeout.restart()
        return true
    }

    function finish() {
        timeout.stop()
        active = false
    }

    function succeed(lines) {
        if (settled)
            return
        settled = true
        const path = source
        finish()
        sampled(lines, path)
    }

    function fail(detail) {
        if (settled)
            return
        settled = true
        const path = source
        finish()
        failed(detail, path)
    }

    Timer {
        id: timeout

        interval: 6000
        repeat: false
        onTriggered: sampler.fail("qt: timeout while decoding")
    }

    PanelWindow {
        visible: sampler.active
        implicitWidth: sampler.size
        implicitHeight: sampler.size
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        focusable: false
        mask: Region { width: 0; height: 0 }

        Loader {
            anchors.fill: parent
            active: sampler.active

            sourceComponent: Canvas {
                id: canvas

                readonly property string url: "file://" + sampler.source.split("/").map(encodeURIComponent).join("/")

                width: sampler.size
                height: sampler.size
                renderTarget: Canvas.Image
                renderStrategy: Canvas.Immediate

                Component.onCompleted: loadImage(url)
                onImageLoaded: requestPaint()

                Timer {
                    interval: 250
                    repeat: true
                    running: true
                    onTriggered: {
                        if (canvas.isImageError(canvas.url))
                            sampler.fail("qt: image could not be decoded")
                    }
                }

                onPaint: {
                    if (!isImageLoaded(url))
                        return
                    const ctx = getContext("2d")
                    ctx.clearRect(0, 0, sampler.size, sampler.size)
                    ctx.drawImage(url, 0, 0, sampler.size, sampler.size)
                    const data = ctx.getImageData(0, 0, sampler.size, sampler.size).data
                    const lines = []
                    for (let i = 0; i + 3 < data.length; i += 4)
                        lines.push(data[i] + " " + data[i + 1] + " " + data[i + 2])
                    if (lines.length < 16)
                        sampler.fail("qt: empty pixel buffer")
                    else
                        sampler.succeed(lines)
                }
            }
        }
    }
}
