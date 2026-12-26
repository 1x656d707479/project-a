import QtQuick
import "../"

Canvas {
    id: probe

    property string file: ""
    property int px: -1
    property int py: -1
    property string hex: ""
    readonly property string url: Screenshot.fileUrl(file)
    property string loaded: ""

    function look(x, y) {
        px = Math.floor(x)
        py = Math.floor(y)
        requestPaint()
    }

    width: 1
    height: 1
    renderStrategy: Canvas.Immediate

    onUrlChanged: {
        hex = ""
        if (loaded.length > 0 && loaded !== url)
            unloadImage(loaded)
        loaded = url
        if (url.length > 0)
            loadImage(url)
    }
    onImageLoaded: requestPaint()
    Component.onCompleted: {
        loaded = url
        if (url.length > 0)
            loadImage(url)
    }
    onPaint: {
        if (url.length === 0 || px < 0 || py < 0 || !isImageLoaded(url))
            return
        const ctx = getContext("2d")
        ctx.reset()
        ctx.imageSmoothingEnabled = false
        ctx.drawImage(url, px, py, 1, 1, 0, 0, 1, 1)
        const data = ctx.getImageData(0, 0, 1, 1).data
        let value = "#"
        for (let k = 0; k < 3; ++k)
            value += ("0" + data[k].toString(16)).slice(-2)
        hex = value
    }
}
