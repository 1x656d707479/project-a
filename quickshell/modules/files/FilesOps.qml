pragma Singleton
import Quickshell
import QtQuick
import "../"
import "FilesState.qml"

Item {
    id: root

    readonly property int historyKeep: 15
    readonly property int pollMs: 700

    property var jobs: []
    property string message: ""
    property string error: ""
    property string detail: ""
    property var lastCreated: []
    property string currentAction: ""
    property int counter: 0

    readonly property var activeJob: jobs.find(j => j.state === "running") || null
    readonly property int queuedCount: jobs.filter(j => j.state === "queued").length
    readonly property int runningCount: jobs.filter(j => j.state === "running").length
    readonly property int failedCount: jobs.filter(j => j.state === "failed" && !j.quick).length
    readonly property int finishedCount: jobs.filter(j => (j.state === "done" || j.state === "failed") && !j.quick).length
    readonly property bool busy: runningCount + queuedCount > 0
    readonly property var shownJobs: jobs.filter(j => !j.quick || j.state === "failed")

    signal finished(string action, bool ok, var created)
    signal checked(string path, string kind, string purpose)

    function describe(reason) {
        switch (reason) {
        case "exists": return UiState.tr("Такое имя уже существует", "That name already exists")
        case "bad-name": return UiState.tr("Недопустимое имя", "Invalid name")
        case "missing": return UiState.tr("Файл или папка не найдены", "File or folder not found")
        case "denied": return UiState.tr("Нет прав на запись или чтение", "No permission")
        case "protected": return UiState.tr("Эта системная папка защищена", "This system folder is protected")
        case "mountpoint": return UiState.tr("Это точка монтирования, её нельзя удалить", "This is a mount point and cannot be deleted")
        case "partial": return UiState.tr("Удаление выполнено не полностью", "Deletion was not completed")
        case "relative": return UiState.tr("Путь не абсолютный", "The path is not absolute")
        case "same-folder": return UiState.tr("Уже в этой папке", "Already in this folder")
        case "into-itself": return UiState.tr("Нельзя поместить папку в саму себя", "A folder cannot go into itself")
        case "other-folder": return UiState.tr("Элементы из разных папок", "Items from different folders")
        case "no-trash-tool": return UiState.tr("Не найден gio или trash-cli: удаление в корзину отключено", "gio or trash-cli not found: moving to trash is disabled")
        case "no-archiver": return UiState.tr("Не найден bsdtar (libarchive) или tar", "bsdtar (libarchive) or tar not found")
        case "usage": return UiState.tr("Неверные аргументы операции", "Invalid operation arguments")
        case "failed": return UiState.tr("Операция не удалась", "The operation failed")
        default: return UiState.tr("Ошибка операции: ", "Operation error: ") + reason
        }
    }

    function summarize(skips) {
        const counts = {}
        for (let i = 0; i < skips.length; ++i) {
            const why = skips[i].split(" ")[0]
            counts[why] = (counts[why] || 0) + 1
        }
        return Object.keys(counts).map(k => describe(k) + (counts[k] > 1 ? " ×" + counts[k] : "")).join("; ")
    }

    function jobById(id) {
        return jobs.find(j => j.id === id) || null
    }

    function patchJob(id, fields) {
        jobs = jobs.map(j => j.id === id ? Object.assign({}, j, fields) : j)
    }

    function statusFile(id) {
        return Quickshell.cachePath("files-jobs/" + id + ".status")
    }

    function enqueue(action, args, label, quick) {
        counter += 1
        const id = Date.now() + "-" + counter
        const job = {
            id: id,
            action: action,
            args: args,
            label: label,
            quick: quick === true,
            state: "queued",
            total: 0,
            done: 0,
            speed: 0,
            eta: -1,
            itemIndex: 0,
            itemCount: 0,
            current: "",
            queuedAt: Date.now(),
            startedAt: 0,
            finishedAt: 0,
            partial: false,
            error: "",
            detail: "",
            summary: "",
            created: []
        }
        error = ""
        detail = ""
        jobs = jobs.concat([job])
        pump()
        return true
    }

    function pump() {
        if (runner.running)
            return
        const next = jobs.find(j => j.state === "queued")
        if (!next)
            return
        runner.jobId = next.id
        currentAction = next.action
        message = next.label
        lastCreated = []
        patchJob(next.id, { state: "running", startedAt: Date.now(), done: 0, speed: 0, eta: -1 })
        sample.time = Date.now()
        sample.done = 0
        runner.run([PaBin.path, "files-op", "job", statusFile(next.id), next.action].concat(next.args))
        pollTimer.restart()
    }

    function applyStatus(text, forId) {
        if (forId !== undefined && forId !== runner.jobId)
            return
        const job = jobById(runner.jobId)
        if (!job || job.state !== "running")
            return
        const fields = {}
        const rows = String(text).split("\n")
        for (let i = 0; i < rows.length; ++i) {
            const row = rows[i]
            if (row.indexOf("progress ") === 0) {
                const p = row.split(" ")
                fields.done = parseFloat(p[1]) || 0
                fields.total = parseFloat(p[2]) || 0
            } else if (row.indexOf("item ") === 0) {
                const p = row.split(" ")
                fields.itemIndex = parseInt(p[1]) || 0
                fields.itemCount = parseInt(p[2]) || 0
            } else if (row.indexOf("current ") === 0) {
                fields.current = row.substring(8)
            }
        }
        if (fields.done === undefined)
            return
        const now = Date.now()
        const dt = (now - sample.time) / 1000
        if (dt > 0.2) {
            const instant = Math.max(0, (fields.done - sample.done) / dt)
            const smooth = job.speed > 0 ? job.speed * 0.6 + instant * 0.4 : instant
            fields.speed = instant === 0 ? job.speed * 0.5 : smooth
            sample.time = now
            sample.done = fields.done
        }
        const speed = fields.speed !== undefined ? fields.speed : job.speed
        const elapsed = (now - job.startedAt) / 1000
        if (fields.total > 0 && speed > 1 && elapsed >= 2 && fields.done <= fields.total)
            fields.eta = (fields.total - fields.done) / speed
        else
            fields.eta = -1
        patchJob(job.id, fields)
    }

    function finishJob(code, output) {
        const job = jobById(runner.jobId)
        if (!job)
            return
        const created = []
        const skips = []
        let reason = ""
        let info = ""
        let doneItems = 0
        let skipped = 0
        const rows = String(output).split("\n")
        for (let i = 0; i < rows.length; ++i) {
            const row = rows[i]
            if (row.indexOf("item ok ") === 0)
                created.push(row.substring(8))
            else if (row.indexOf("skip ") === 0)
                skips.push(row.substring(5))
            else if (row.indexOf("error ") === 0)
                reason = row.substring(6).trim()
            else if (row.indexOf("detail ") === 0)
                info = row.substring(7)
            else if (row.indexOf("ok ") === 0) {
                const parts = row.split(" ")
                doneItems = parseInt(parts[1]) || 0
                skipped = parseInt(parts[2]) || 0
            }
        }
        const action = job.action
        const ok = code === 0 && reason.length === 0
        const summary = skips.length > 0 ? summarize(skips) : ""
        const fields = { finishedAt: Date.now(), created: created, summary: summary, speed: 0, eta: -1 }
        lastCreated = created
        if (ok) {
            fields.state = "done"
            fields.partial = skipped > 0
            if (job.total > 0)
                fields.done = job.total
            error = ""
            message = skipped > 0
                ? UiState.tr("Выполнено частично: ", "Partly done: ") + doneItems + UiState.tr(" из ", " of ") + (doneItems + skipped) + (summary.length > 0 ? ". " + summary : "")
                : UiState.tr("Готово", "Done")
            if (skipped > 0) {
                detail = "op=" + action + " exit=" + code + " done=" + doneItems + " skipped=" + skips.join("; ")
                console.warn("[files] " + detail)
            }
        } else {
            const why = reason.length > 0 ? reason : (skips.length > 0 ? skips[0].split(" ")[0] : "failed")
            fields.state = "failed"
            fields.error = describe(why === "into-itself" ? "into-itself" : why)
            fields.detail = "op=" + action + " exit=" + code + " reason=" + why + (info.length > 0 ? " detail=" + info : "") + (skips.length > 0 ? " skipped=" + skips.join("; ") : "")
            error = fields.error + (summary.length > 0 && why !== skips[0].split(" ")[0] ? ". " + summary : "")
            detail = fields.detail
            message = ""
            console.warn("[files] " + fields.detail)
        }
        patchJob(job.id, fields)
        runner.jobId = ""
        trimFinished()
        finished(action, ok, created)
        pump()
    }

    function trimFinished() {
        const finishedJobs = jobs.filter(j => j.state === "done" || j.state === "failed")
        if (finishedJobs.length <= historyKeep)
            return
        const drop = finishedJobs.slice(0, finishedJobs.length - historyKeep).map(j => j.id)
        jobs = jobs.filter(j => drop.indexOf(j.id) < 0)
    }

    function cancelQueued(id) {
        const job = jobById(id)
        if (job && job.state === "queued")
            jobs = jobs.filter(j => j.id !== id)
    }

    function clearFinished() {
        jobs = jobs.filter(j => j.state === "queued" || j.state === "running")
        if (!busy) {
            message = ""
            error = ""
            detail = ""
        }
    }

    function clearMessages() {
        message = ""
        error = ""
        detail = ""
    }

    function copy(dest, sources) {
        return enqueue("copy", [dest].concat(sources), UiState.tr("Копирование…", "Copying…"))
    }

    function move(dest, sources) {
        return enqueue("move", [dest].concat(sources), UiState.tr("Перемещение…", "Moving…"))
    }

    function trash(sources) {
        return enqueue("trash", sources, UiState.tr("Перемещение в корзину…", "Moving to trash…"))
    }

    function deletePermanently(sources) {
        return enqueue("delete", sources, UiState.tr("Окончательное удаление…", "Deleting permanently…"))
    }

    function rename(path, name) {
        return enqueue("rename", [path, name], UiState.tr("Переименование…", "Renaming…"), true)
    }

    function mkdir(parent, name) {
        return enqueue("mkdir", [parent, name], UiState.tr("Создание директории…", "Creating directory…"), true)
    }

    function mkfile(parent, name) {
        return enqueue("mkfile", [parent, name], UiState.tr("Создание файла…", "Creating file…"), true)
    }

    function compress(dest, name, format, sources) {
        return enqueue("compress", [dest, name, format].concat(sources), UiState.tr("Архивация…", "Archiving…"))
    }

    function extract(archive, dest, mode, entries) {
        return enqueue("extract", [archive, dest, mode].concat(entries || []), UiState.tr("Распаковка…", "Extracting…"))
    }

    function check(path, purpose) {
        checker.pending = { path: path, purpose: purpose || "" }
        if (!checker.running)
            checker.next()
    }

    QtObject {
        id: sample

        property real time: 0
        property real done: 0
    }

    Timer {
        id: pollTimer

        interval: root.pollMs
        repeat: true
        running: runner.running
        onTriggered: {
            if (!poller.running && runner.jobId.length > 0) {
                poller.forId = runner.jobId
                poller.run([PaBin.path, "files-op", "status", root.statusFile(runner.jobId)])
            }
        }
    }

    ScriptRunner {
        id: runner

        property string jobId: ""

        onFinished: (code, output, errors) => root.finishJob(code, output)
    }

    ScriptRunner {
        id: poller

        property string forId: ""

        onFinished: (code, output, errors) => root.applyStatus(output, poller.forId)
    }

    ScriptRunner {
        id: checker

        property var pending: null
        property string pendingPath: ""
        property string pendingPurpose: ""

        function next() {
            if (!pending)
                return
            pendingPath = pending.path
            pendingPurpose = pending.purpose
            const path = pending.path
            pending = null
            run([PaBin.path, "files-op", "check", path])
        }

        onFinished: (code, output, errors) => {
            root.checked(checker.pendingPath, String(output).trim(), checker.pendingPurpose)
            checker.next()
        }
    }
}
