import QtQuick

Loader {
    id: loader

    property string view: ""
    property var values: ({})

    function show() {
        if (view.length === 0)
            source = ""
        else
            setSource(view, values)
    }

    onViewChanged: show()
    Component.onCompleted: show()
}
