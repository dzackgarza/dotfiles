import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "root:/widgets"
import "root:/config"

ColumnLayout {
    id: root
    spacing: Appearance.spacing.normal
    property string error: ""
    property string rendered: ""
    Component.onCompleted: ProjectData.refresh()
    Timer {
        interval: 15000
        repeat: true
        running: true
        onTriggered: ProjectData.refresh()
    }
    function render(repo, graph) {
        if (builder.running) return
        error = ""
        const paths = repo.activePlans.map(p=>p.path)
        const templates = Quickshell.shellPath("templates")+"/"
        const target = Quickshell.env("XDG_RUNTIME_DIR")+"/"+repo.name.replace("/","-")+(graph?"-dag":"-plans")+".html"
        rendered = target
        builder.exec(graph ? ["python3",Desktop.scripts+"render-dag.py",repo.name,target,templates+"dag.html"] :
            ["python3",Desktop.scripts+"render-plan.py","--plans-json",JSON.stringify(paths),repo.name,templates+"elegant-plan.html",target])
    }
    Process {
        id: builder
        onExited: code => {
            if (!code) Desktop.launch(["xdg-open",root.rendered])
            else root.error = "Rendering failed. Check the project vault and Pandoc."
        }
    }
    RowLayout {
        StyledText {
            Layout.fillWidth: true
            text: builder.running ? "Rendering…" : !ProjectData.updated
                ? (ProjectData.refreshing ? "Loading repositories…" : "Repositories unavailable")
                : ProjectData.rows.length + " repos in 14 days · GitHub " +
                  Qt.formatDateTime(new Date(ProjectData.updated), "MMM d, HH:mm") +
                  (ProjectData.refreshing ? " · Refreshing…" : "")
            color: Theme.subtle
        }
        Pill { text: Desktop.pinned ? "Unpin" : "Keep open"; active: Desktop.pinned; onClicked: Desktop.pinned = !Desktop.pinned }
        Pill { text: "Refresh"; enabled: !ProjectData.refreshing; onClicked: { root.error=""; ProjectData.refresh(true) } }
        Pill { text: "Close"; onClicked: Desktop.close() }
    }
    Label { visible: !!text; text: root.error || ProjectData.error; color: Theme.red; Layout.fillWidth: true }
    ListView {
        id: list
        clip: true
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(580,contentHeight)
        spacing: 8
        model: ProjectData.rows
        boundsBehavior: Flickable.StopAtBounds
        delegate: Card {
            id: row
            width: ListView.view.width
            required property var modelData
            readonly property var repo: modelData
            readonly property string path: repo.checkout
            RowLayout {
                Layout.fillWidth: true
                Pill {
                    text: row.repo.name.split("/").pop()
                    size: 16
                    ink: Theme.aqua
                    fill: Theme.raised
                    visible: !!row.path
                    tip: "Terminal · "+row.path
                    onClicked: Desktop.launch(["kitty","-d",row.path])
                }
                Label { visible: !row.path; text: row.repo.name.split("/").pop(); color: Theme.aqua }
                Pill {
                    text: row.repo.issues+" issues ↗"
                    tip: row.repo.name
                    onClicked: Desktop.launch(["xdg-open","https://github.com/"+row.repo.name])
                    onRightClick: Desktop.launch(["xdg-open","https://github.com/"+row.repo.name+"/issues"])
                }
                Item { Layout.fillWidth: true }
                Pill { text: "Folder"; enabled: !!row.path; onClicked: Desktop.launch(["xdg-open",row.path]) }
                Repeater {
                    model: [["Claude","claude","--dangerously-skip-permissions"],["Codex","codex","--yolo","--search"],["OpenCode","opencode"]]
                    Pill {
                        required property var modelData
                        enabled: !!row.path
                        text: modelData[0]
                        tip: modelData.slice(1).join(" ")+"  ·  "+row.path
                        fill: Theme.raised
                        onClicked: Desktop.launch(["kitty","-d",row.path,...modelData.slice(1)])
                    }
                }
                Pill { text: "Graph"; enabled: !builder.running; ink: Theme.amber; onClicked: root.render(row.repo,true) }
            }
            RowLayout {
                Layout.fillWidth: true
                Pill {
                    text: row.repo.activePlan
                    Layout.fillWidth: true
                    enabled: row.repo.activePlans.length>0 && !builder.running
                    tip: row.repo.activePlans.map(p=>p.title).join("\n")
                    onClicked: root.render(row.repo,false)
                }
                Meter { Layout.maximumWidth: 180; visible: row.repo.total>0; value: row.repo.percent/100 }
                Label { visible: row.repo.total>0; text: row.repo.completed+"/"+row.repo.total+"    "+row.repo.percent+"%"; color: Theme.subtle }
            }
        }
    }
}
