import Quickshell
import QtQuick
import QtQuick.Layouts
import "../"
import "../kit"

RowLayout {
    id: links

    Layout.alignment: Qt.AlignHCenter
    spacing: 8

    KitIconButton {
        objectName: "aboutGithub"
        name: "GitHub"
        glyph: "󰊤"
        onClicked: Quickshell.execDetached(["xdg-open", AppInfo.githubUrl])
    }

    KitIconButton {
        objectName: "aboutGitlab"
        name: "GitLab"
        glyph: "󰮠"
        onClicked: Quickshell.execDetached(["xdg-open", AppInfo.gitlabUrl])
    }
}
