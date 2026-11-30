import app from "ags/gtk4/app"
import GLib from "gi://GLib?version=2.0"
import { Gtk } from "ags/gtk4"
import { runCommandWithTimeout } from "../usage-limits-command"

const instanceName = GLib.getenv("USAGE_TEST_INSTANCE")
if (instanceName === null) throw new Error("USAGE_TEST_INSTANCE is required")

app.start({
  instanceName,
  requestHandler(argv, response) {
    void runCommandWithTimeout(
      ["bash", "-c", "sleep 1; printf completed"],
      25,
    ).then((result) => response(JSON.stringify(result)))
  },
  main() {
    return (
      <window
        name="usage-command-runner-test"
        application={app}
        visible={false}
      >
        <Gtk.Box />
      </window>
    )
  },
})
