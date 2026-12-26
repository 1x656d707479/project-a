pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

Scope {
    id: root

    property int nextId: 1
    property var pending: ({})
    property var queue: []
    property bool alive: false

    function call(name, args, callback) {
        const id = root.nextId++
        const next = Object.assign({}, root.pending)
        next[id] = callback
        root.pending = next
        const line = JSON.stringify({ "id": id, "fn": name, "args": args }) + "\n"
        if (root.alive)
            proc.write(line)
        else
            root.queue = root.queue.concat([line])
        return id
    }

    function settle(id, ok, result) {
        const callback = root.pending[id]
        if (callback === undefined)
            return
        const next = Object.assign({}, root.pending)
        delete next[id]
        root.pending = next
        callback(ok ? result : null)
    }

    function consume(line) {
        let reply = null
        try {
            reply = JSON.parse(line)
        } catch (e) {
            return
        }
        if (reply && reply.id !== undefined && reply.id !== null)
            root.settle(reply.id, reply.ok === true, reply.result)
    }

    function failAll() {
        const ids = Object.keys(root.pending)
        ids.forEach(id => root.settle(id, false, null))
        root.queue = []
    }

    Process {
        id: proc

        command: [PaBin.path, "worker"]
        running: true
        stdinEnabled: true

        stdout: SplitParser {
            onRead: line => root.consume(line)
        }

        onStarted: {
            root.alive = true
            root.queue.forEach(line => proc.write(line))
            root.queue = []
        }

        onExited: {
            root.alive = false
            root.failAll()
            restart.start()
        }
    }

    Timer {
        id: restart

        interval: 1000
        onTriggered: proc.running = true
    }
}
