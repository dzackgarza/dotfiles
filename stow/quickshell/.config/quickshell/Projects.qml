import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "root:/widgets"
import "root:/config"

ColumnLayout {
    id: root
    spacing: Appearance.spacing.normal
    property var rows: []
    property string error: ""
    property string rendered: ""
    Component.onCompleted: fetch.running = true
    Process {
        id: fetch
        command: ["python3","-B",Desktop.scripts+"projects.py"]
        stdout: StdioCollector { onStreamFinished: if (text.trim()) root.rows = JSON.parse(text) }
        onExited: code => { if (code) root.error = "Could not load repositories from GitHub. Check gh and network connectivity." }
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
            text: fetch.running ? "Reading GitHub and local plans…" : builder.running ? "Rendering…" : root.rows.length+" repositories updated in the past 14 days"
            color: Theme.subtle
        }
        Pill { text: Desktop.pinned ? "Unpin" : "Keep open"; active: Desktop.pinned; onClicked: Desktop.pinned = !Desktop.pinned }
        Pill { text: "Refresh"; enabled: !fetch.running; onClicked: { root.error=""; fetch.running = true } }
        Pill { text: "Close"; onClicked: Desktop.close() }
    }
    Label { visible: !!root.error; text: root.error; color: Theme.red; Layout.fillWidth: true }
    ListView {
        id: list
        clip: true
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(580,contentHeight)
        spacing: 8
        model: root.rows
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
