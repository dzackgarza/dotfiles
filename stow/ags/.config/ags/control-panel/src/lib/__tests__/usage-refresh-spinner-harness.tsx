import app from "ags/gtk4/app"
import GLib from "gi://GLib?version=2.0"
import { Gtk } from "ags/gtk4"
import { ControlCenterWindow } from "../../windows/control-center"
import { getControlCenterService } from "../../services/control-center"
import { initializeLogger } from "../logger"
import style from "../../../style.scss"

initializeLogger()

const instanceName = GLib.getenv("USAGE_TEST_INSTANCE")
if (instanceName === null) throw new Error("USAGE_TEST_INSTANCE is required")

type ChildSnapshot = {
  type: "container" | "provider" | "spinner"
  visible: boolean
}

type SpinnerSnapshot = {
  visible: boolean
  spinning: boolean
  width: number
  height: number
}

function children(root: Gtk.Widget): Gtk.Widget[] {
  const result: Gtk.Widget[] = []
  let child = root.get_first_child()
  while (child !== null) {
    result.push(child)
    child = child.get_next_sibling()
  }
  return result
}

function widgetsByClass(root: Gtk.Widget, name: string): Gtk.Widget[] {
  return children(root).flatMap((child) => [
    ...(child.get_css_classes().includes(name) ? [child] : []),
    ...widgetsByClass(child, name),
  ])
}

function spinnerSnapshot(widget: Gtk.Widget | null): SpinnerSnapshot | null {
  if (!(widget instanceof Gtk.Spinner)) return null
  return {
    visible: widget.visible,
    spinning: widget.spinning,
    width: widget.get_width(),
    height: widget.get_height(),
  }
}

function rowChildren(row: Gtk.Widget | null): ChildSnapshot[] {
  if (row === null) return []
  return children(row).map((child) => ({
    type:
      child instanceof Gtk.Spinner
        ? "spinner"
        : child instanceof Gtk.Button
          ? "provider"
          : "container",
    visible: child.visible,
  }))
}

app.start({
  instanceName,
  css: style,
  icons: "/home/dzack/gitclones/dotfiles/stow/ags/.config/ags/control-panel/icons",
  requestHandler(argv, response) {
    const control = getControlCenterService()
    const window = app.get_window("claude-usage")
    const popover = app.get_window("claude-usage-popover")
    const [command] = argv
    const snapshot = () => {
      const providerRow = window
        ? (widgetsByClass(window, "provider-icons-row")[0] ?? null)
        : null
      const providerSpinner = providerRow
        ? (children(providerRow).find(
            (child) => child instanceof Gtk.Spinner,
          ) ?? null)
        : null
      const popoverSpinner = popover
        ? (widgetsByClass(popover, "usage-refresh-spinner")[0] ?? null)
        : null
      const refreshButton = popover
        ? (widgetsByClass(popover, "popover-refresh-btn")[0] ?? null)
        : null
      const updatedLabel = popover
        ? (widgetsByClass(popover, "popover-updated-text")[0] ?? null)
        : null
      const refreshStatusLabel = popover
        ? (widgetsByClass(popover, "popover-refresh-status")[0] ?? null)
        : null
      return JSON.stringify({
        command,
        ready: control.ready.peek(),
        loading: control.usageLoading.peek(),
        actionError: control.actionError.peek(),
        windowVisible: window?.visible ?? false,
        popoverVisible: popover?.visible ?? false,
        providerChildren: rowChildren(providerRow),
        providerCount: providerRow
          ? widgetsByClass(providerRow, "provider-icon-btn").length
          : 0,
        providerSpinner: spinnerSnapshot(providerSpinner),
        popoverSpinner: spinnerSnapshot(popoverSpinner),
        refreshSensitive: refreshButton?.sensitive ?? null,
        updatedText: updatedLabel instanceof Gtk.Label ? updatedLabel.label : null,
        refreshStatus:
          refreshStatusLabel instanceof Gtk.Label
            ? refreshStatusLabel.label
            : null,
        progressOrientations: window
          ? widgetsByClass(window, "progress-col").map(
              (widget) => (widget as Gtk.Box).orientation,
            )
          : [],
      })
    }
    const respond = () => {
      if (window?.visible) {
        window.add_tick_callback(() => {
          window.add_tick_callback(() => {
            response(snapshot())
            return false
          })
          return false
        })
        return
      }
      response(snapshot())
    }
    if (command === "show" && window) window.visible = true
    if (command === "show-popover" && window) {
      const providerButton = widgetsByClass(window, "provider-icon-btn")[0]
      if (providerButton instanceof Gtk.Button) providerButton.emit("clicked")
    }
    if (command === "refresh") control.refreshUsage()
    if (command === "await-settled") {
      void Promise.resolve(control.refreshUsage()).then(respond)
      return
    }
    if (command === "refresh-three") {
      const pending = control.refreshUsage()
      control.refreshUsage()
      control.refreshUsage()
      void Promise.resolve(pending).then(respond)
      return
    }
    respond()
  },
  main() {
    return <ControlCenterWindow />
  },
})
