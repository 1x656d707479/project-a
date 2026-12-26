import QtQuick

Canvas {
    id: strip

    property string url: ""
    property bool vertical: false
    property int span: 1
    property int at: 0
    property int paintedAt: -1
    property var pixels: null
    property string loaded: ""

    signal scanned()

    function edges(from, tolerance) {
        if (!pixels || from < 0 || from >= span)
            return null
        const base = from * 4
        const near = (i) => Math.abs(pixels[i * 4] - pixels[base]) <= tolerance
            && Math.abs(pixels[i * 4 + 1] - pixels[base + 1]) <= tolerance
            && Math.abs(pixels[i * 4 + 2] - pixels[base + 2]) <= tolerance
        let low = from
        let high = from
        while (low > 0 && near(low - 1))
            low -= 1
        while (high < span - 1 && near(high + 1))
            high += 1
        return { low: low, high: high, size: high - low + 1 }
    }

    function load() {
        if (loaded.length > 0 && loaded !== url)
            unloadImage(loaded)
        loaded = url
        pixels = null
        paintedAt = -1
        if (url.length > 0)
            loadImage(url)
        requestPaint()
    }

    width: vertical ? 1 : span
    height: vertical ? span : 1
    renderStrategy: Canvas.Immediate

    onUrlChanged: load()
    onAtChanged: requestPaint()
    onImageLoaded: requestPaint()
    onAvailableChanged: requestPaint()
    Component.onCompleted: load()
    onPaint: {
        if (url.length === 0 || !isImageLoaded(url))
            return
        const ctx = getContext("2d")
        ctx.reset()
        ctx.imageSmoothingEnabled = false
        if (vertical)
            ctx.drawImage(url, at, 0, 1, span, 0, 0, 1, span)
        else
            ctx.drawImage(url, 0, at, span, 1, 0, 0, span, 1)
        pixels = ctx.getImageData(0, 0, width, height).data
        paintedAt = at
        scanned()
    }
}
