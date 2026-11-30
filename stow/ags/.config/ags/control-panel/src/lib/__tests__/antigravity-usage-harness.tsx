import app from "ags/gtk4/app"
import GLib from "gi://GLib?version=2.0"
import { interval } from "ags/time"
import { getControlCenterService } from "../../services/control-center"

const instanceName = GLib.getenv("USAGE_TEST_INSTANCE")
if (instanceName === null) throw new Error("USAGE_TEST_INSTANCE is required")

app.start({
  instanceName,
  main() {
    const control = getControlCenterService()
    control.refreshUsage()
    setTimeout(() => {
      console.error("Timed out waiting for usage data")
      app.quit()
    }, 90_000)
    interval(100, () => {
      const providers = control.claudeUsageData.peek().providers
      if (providers.length === 0) return true
      const rows = providers
        .filter((provider) => provider.provider === "antigravity")
        .flatMap((provider) =>
          provider.rows.map((row) => ({
            account: provider.account,
            identifier: row.identifier,
          })),
        )
      print(`USAGE_ROWS=${JSON.stringify(rows)}`)
      app.quit()
      return false
    })
  },
})
