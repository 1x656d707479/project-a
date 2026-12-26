pragma Singleton
import QtQuick

QtObject {
    readonly property var qtCodes: ({ N: 0x4e, P: 0x50, J: 0x4a, K: 0x4b, E: 0x45, W: 0x57, D: 0x44 })
    readonly property var xkbCodes: ({ N: 57, P: 33, J: 44, K: 45, E: 26, W: 25, D: 40 })

    function is(key, scan, letter) {
        return key === qtCodes[letter] || scan === xkbCodes[letter]
    }
}
