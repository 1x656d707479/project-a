import QtQuick

QtObject {
    id: sample

    readonly property var player: ({ identity: "Player", trackTitle: "Track title", trackArtist: "Artist", trackArtUrl: "", length: 175, lengthSupported: true, positionSupported: true, canSeek: true, canGoNext: true, canGoPrevious: true, isPlaying: true, loopSupported: false })
    readonly property var players: [player]
    readonly property bool seeking: false
    readonly property real seekValue: 0
    readonly property QtObject mixer: QtObject {}

    function currentPosition() { return 62 }
    function formatTime(s) { return Math.floor(s / 60) + ":" + String(Math.floor(s % 60)).padStart(2, "0") }
    function seekTo(ratio) {}
    function commitSeek() {}
    function togglePlaying() {}
    function toggleRepeat() {}
    function openPlayerWindow() {}
    function selectPlayer(p) {}
}
