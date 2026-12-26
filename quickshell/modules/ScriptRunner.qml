import Quickshell
import Quickshell.Io
import QtQuick

Scope {
    id: runner

    property var command: []
    property string pendingInput: ""
    property bool hasInput: false
    property int exitCode: -1
    property string stdoutText: ""
    property string stderrText: ""
    property bool exitSeen: false
    property bool outSeen: false
    property bool errSeen: false
    property bool completed: true
    readonly property bool running: !completed

    signal finished(int code, string output, string errors)

    function run(argv, input) {
        if (!completed)
            return false
        command = argv
        hasInput = input !== undefined && input !== null
        pendingInput = hasInput ? String(input) : ""
        exitCode = -1
        stdoutText = ""
        stderrText = ""
        exitSeen = false
        outSeen = false
        errSeen = false
        completed = false
        proc.command = argv
        proc.stdinEnabled = hasInput
        proc.running = true
        return true
    }

    function settle() {
        if (!completed && exitSeen && outSeen && errSeen)
            complete()
    }

    function complete() {
        if (completed)
            return
        completed = true
        graceTimer.stop()
        if (exitCode !== 0)
            console.warn("[script] exit=" + exitCode + " cmd=" + String(command && command.length ? command[0] : "") + " args=" + (command ? command.length - 1 : 0) + " stderr=" + stderrText.trim().substring(0, 300))
        finished(exitCode, stdoutText, stderrText)
    }

    Process {
        id: proc

        stdout: StdioCollector {
            onStreamFinished: {
                runner.stdoutText = text
                runner.outSeen = true
                runner.settle()
            }
        }

        stderr: StdioCollector {
            onStreamFinished: {
                runner.stderrText = text
                runner.errSeen = true
                runner.settle()
            }
        }

        onStarted: {
            if (runner.hasInput) {
                write(runner.pendingInput + "\n")
                runner.pendingInput = ""
                stdinEnabled = false
            }
        }

        onExited: (code) => {
            runner.exitCode = code
            runner.exitSeen = true
            graceTimer.restart()
            runner.settle()
        }

        onRunningChanged: {
            if (!running && !runner.completed && !runner.exitSeen)
                graceTimer.restart()
        }
    }

    Timer {
        id: graceTimer

        interval: 600
        repeat: false
        onTriggered: runner.complete()
    }
}
