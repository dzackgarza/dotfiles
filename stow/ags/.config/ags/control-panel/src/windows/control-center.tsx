import type { Accessor } from "ags"
import { createState, For } from "ags"
import { Astal, Gdk, Gtk } from "ags/gtk4"
import app from "ags/gtk4/app"
import { formatRelative } from "../../lib/utils"
import {
  creditBalanceText,
  type ProviderSnapshot,
  savedResetsText,
  type UsageCollection,
} from "../../services/claude-usage-fetcher"
import { ClaudeUsagePopover } from "../../widget/ClaudeUsagePopover"
import {
  RepoPlanPanel,
  setRepoPlanKeepControlCenterOpen,
} from "../../widget/RepoPlanPanel"
import { InfoTile } from "../components/InfoTile"
import { PowerProfileTile } from "../components/PowerProfileTile"
import { SliderRow } from "../components/SliderRow"
import { StatusLine } from "../components/StatusLine"
import { ToggleTile } from "../components/ToggleTile"
import { UsageTile } from "../components/UsageTile"
import { createLogger } from "../lib/logger"
import { getControlCenterService } from "../services/control-center"

const ICON_SIZE = {
  status: 12,
  tile: 22,
  tileAction: 18,
  slider: 18,
  statusMain: 20,
  statusAction: 16,
} as const

function getControlCenterMaxHeight(): number {
  try {
    const m = Gdk.Display.get_default()
      ?.get_monitors()
      .get_item(0) as Gdk.Monitor | null
    const h = m?.get_geometry().height ?? 1080
    const capped = Math.floor(h * 0.8)
    return Math.max(400, Math.min(900, capped))
  } catch {
    return 700
  }
}

function joinClasses(
  ...classes: Array<string | false | null | undefined>
): string {
  return classes.filter((value) => Boolean(value)).join(" ")
}

import { PROVIDER_ICONS } from "../lib/provider-icons"

type ProviderAvail = "ok" | "rate_limited" | "unavailable"

function getProviderAvail(provider: ProviderSnapshot): ProviderAvail {
  if (provider.status === "rate_limited") return "rate_limited"
  if (provider.status === "error") return "unavailable"
  if (provider.availability.length > 0) {
    return provider.availability.some((m) => m.available_now)
      ? "ok"
      : "unavailable"
  }
  const anyOpen =
    provider.rows.length === 0 || provider.rows.some((r) => !r.is_exhausted)
  return anyOpen ? "ok" : "unavailable"
}

function providerEta(provider: ProviderSnapshot): string | null {
  const avail = provider.availability[0]
  if (!avail || avail.available_now || !avail.available_when) return null
  return formatRelative(new Date(avail.available_when))
}

function getProviderTooltipText(provider: ProviderSnapshot): string {
  let title = provider.display_name
  if (provider.account && provider.account !== "default") {
    title += ` (${provider.account})`
  }

  if (provider.errors?.length) {
    return `${title}: ${provider.errors[0].message}`
  }

  const parts = [title]
  if (provider.rows?.length) {
    for (const row of provider.rows) {
      const resets = row.time_until_reset
        ? ` (resets ${row.time_until_reset})`
        : ""
      parts.push(`• ${row.identifier}: ${Math.round(row.pct_used)}%${resets}`)
    }
  } else if (provider.status === "rate_limited") {
    parts.push("Rate limited")
  } else {
    parts.push("Usage available")
  }
  if (provider.credit_balance) {
    parts.push(creditBalanceText(provider.credit_balance))
  }
  if (provider.saved_resets) {
    parts.push(savedResetsText(provider.saved_resets))
  }

  return parts.join("\n")
}

function getSmallestWindowResetTime(provider: ProviderSnapshot): string | null {
  if (!provider.rows || provider.rows.length === 0) return null
  const smallest =
    provider.rows.find((r) => {
      const id = r.identifier.toLowerCase()
      return id.includes("5h") || id.includes("hour")
    }) || provider.rows[0]

  const time = smallest.time_until_reset
  if (time === "now" && smallest.identifier.toLowerCase().includes("5h")) {
    return "5h"
  }
  if (!time || time === "now" || time === "") return null
  return time.startsWith("in ") ? time.slice(3) : time
}

function formatDollars(value: number): string {
  return value < 0 ? `-$${(-value).toFixed(2)}` : `$${value.toFixed(2)}`
}

function getProviderBalance(provider: ProviderSnapshot): string | null {
  if (provider.provider === "claude-console") {
    return formatDollars(provider.metadata.balance as number)
  }
  if (
    provider.provider === "deepseek" &&
    provider.metadata &&
    typeof provider.metadata.total_balance === "string"
  ) {
    const val = parseFloat(provider.metadata.total_balance)
    if (!isNaN(val)) {
      return formatDollars(val)
    }
  }
  return null
}

function getProviderSubLabel(provider: ProviderSnapshot): string | null {
  return getProviderBalance(provider) ?? getSmallestWindowResetTime(provider)
}

export function ProviderIcon({
  provider,
  onClicked,
}: {
  provider: ProviderSnapshot
  onClicked: () => void
}) {
  const iconName =
    PROVIDER_ICONS[provider.provider] ?? "xsi-help-browser-symbolic"
  const avail = getProviderAvail(provider)
  const eta = providerEta(provider)

  let dotClass = "provider-dot-unknown"
  let subLabel: string | null = null
  let subLabelClass = "provider-reset-time"

  if (avail === "ok") {
    dotClass = "provider-dot-ok"
    subLabel = getProviderSubLabel(provider)
  } else if (avail === "rate_limited") {
    dotClass = "provider-dot-unknown"
  } else {
    dotClass = "provider-dot-error"
    subLabel = eta ?? getProviderBalance(provider) ?? "?"
    subLabelClass = "provider-reset-time-red"
  }

  return (
    <button
      class="provider-icon-btn"
      onClicked={onClicked}
      tooltipText={getProviderTooltipText(provider)}
    >
      <box
        orientation={Gtk.Orientation.VERTICAL}
        spacing={2}
        halign={Gtk.Align.CENTER}
      >
        <image iconName={iconName} pixelSize={24} halign={Gtk.Align.CENTER} />
        <box
          orientation={Gtk.Orientation.VERTICAL}
          spacing={4}
          halign={Gtk.Align.CENTER}
        >
          <box
            class={dotClass}
            halign={Gtk.Align.CENTER}
            widthRequest={6}
            heightRequest={6}
          />
          {subLabel && (
            <label
              class={subLabelClass}
              label={subLabel}
              halign={Gtk.Align.CENTER}
              marginTop={6}
            />
          )}
          {provider.credit_balance && (
            <box
              class="provider-credits"
              orientation={Gtk.Orientation.HORIZONTAL}
              spacing={2}
              halign={Gtk.Align.CENTER}
            >
              <image iconName="ai-credits-symbolic" pixelSize={8} />
              <label
                class="provider-reset-time"
                label={String(provider.credit_balance.amount)}
              />
            </box>
          )}
        </box>
      </box>
    </button>
  )
}

function AiProviderIcons({
  claudeUsageData,
  loading,
  onClicked,
}: {
  claudeUsageData: Accessor<UsageCollection>
  loading: Accessor<boolean>
  onClicked: () => void
}) {
  return (
    <box
      class="provider-icons-row"
      orientation={Gtk.Orientation.HORIZONTAL}
      spacing={4}
      halign={Gtk.Align.CENTER}
    >
      <box
        class="provider-icons-list"
        orientation={Gtk.Orientation.HORIZONTAL}
        spacing={4}
      >
        <For each={claudeUsageData((d) => d.providers)}>
          {(provider: ProviderSnapshot) => (
            <ProviderIcon provider={provider} onClicked={onClicked} />
          )}
        </For>
      </box>
      <Gtk.Spinner
        class="provider-icons-spinner"
        spinning={loading}
        visible={loading}
        valign={Gtk.Align.CENTER}
      />
    </box>
  )
}

export function ControlCenterWindow() {
  const logger = createLogger(["ags", "control-center"])
  const control = getControlCenterService()
  const [claudeUsagePopoverVisible, setClaudeUsagePopoverVisible] =
    createState(false)
  const [keepControlCenterOpen, setKeepControlCenterOpenState] =
    createState(false)
  let controlCenterWindow: Gtk.Window | null = null
  let controlCenterCatcher: Astal.Window | null = null

  const setKeepControlCenterOpen = (value: boolean) => {
    setKeepControlCenterOpenState(value)
    setRepoPlanKeepControlCenterOpen(value)
    if (controlCenterCatcher) {
      controlCenterCatcher.visible =
        Boolean(controlCenterWindow?.visible) && !value
    }
  }

  logger.info`Initializing service [SERVICE]`
  void control
    .initializeService()
    .then(() => {
      logger.info`Service initialized [SERVICE]`
      return true
    })
    .catch((error) => {
      const message = error instanceof Error ? error.message : String(error)
      logger.error`Service initialization failed: ${message} [SERVICE]`
      return true
    })

  setTimeout(() => {
    logger.info`Starting polling service [POLLING]`
    control.startPollingService()
  }, 0)

  const { TOP, RIGHT, LEFT, BOTTOM } = Astal.WindowAnchor

  const tileRows: JSX.Element[][] = [
    [
      <ToggleTile
        iconOn="xsi-bluetooth-active-symbolic"
        iconOff="xsi-bluetooth-disabled-symbolic"
        state={control.bluetooth}
        onToggle={control.toggleBluetooth}
      />,
      <ToggleTile
        iconOn="xsi-network-wireless-signal-excellent-symbolic"
        iconOff="xsi-network-wireless-offline-symbolic"
        state={control.wifi}
        onToggle={control.toggleWifi}
      />,
    ],
    [
      <PowerProfileTile
        state={control.powerProfile}
        onSetProfile={control.setPowerProfile}
      />,
      <ToggleTile
        iconOn="xsi-weather-clear-night-symbolic"
        iconOff="xsi-weather-clear-symbolic"
        state={control.appearance}
        onToggle={control.toggleAppearance}
      />,
    ],
    [
      <ToggleTile
        iconOn="xsi-notifications-disabled-symbolic"
        iconOff="xsi-notifications-symbolic"
        state={control.silent}
        onToggle={control.toggleSilent}
      />,
      <ToggleTile
        iconOn="xsi-microphone-sensitivity-muted-symbolic"
        iconOff="xsi-audio-input-microphone-symbolic"
        state={control.mic}
        onToggle={control.toggleMic}
      />,
    ],
    [
      <InfoTile
        icon="xsi-software-update-available-symbolic"
        state={control.updates}
      />,
      <InfoTile
        icon="xsi-notifications-symbolic"
        state={control.notifications}
        onActivate={control.openNotificationCenter}
      />,
    ],
    [
      <UsageTile icon="xsi-cpu-symbolic" state={control.cpu} />,
      <UsageTile icon="ram-symbolic" state={control.memory} />,
    ],
    [
      <UsageTile icon="xsi-drive-harddisk-symbolic" state={control.disk} />,
      <box />,
    ],
  ]

  const panel = (
    <box class="nc-root" orientation={Gtk.Orientation.VERTICAL} spacing={12}>
      <box
        class="tile-grid"
        orientation={Gtk.Orientation.VERTICAL}
        spacing={12}
      >
        {tileRows.map((row) => (
          <box
            class="tile-row"
            orientation={Gtk.Orientation.HORIZONTAL}
            spacing={12}
            homogeneous
            hexpand
            halign={Gtk.Align.FILL}
          >
            <box
              class="tile-cell"
              hexpand
              widthRequest={200}
              halign={Gtk.Align.FILL}
            >
              {row[0]}
            </box>
            <box
              class="tile-cell"
              hexpand
              widthRequest={200}
              halign={Gtk.Align.FILL}
            >
              {row[1]}
            </box>
          </box>
        ))}
      </box>
      <AiProviderIcons
        claudeUsageData={control.claudeUsageData}
        loading={control.usageLoading}
        onClicked={() => setClaudeUsagePopoverVisible(true)}
      />
      <SliderRow
        icon="xsi-audio-volume-high-symbolic"
        state={control.volume}
        onSetValue={control.setVolume}
      />
      <SliderRow
        icon="xsi-display-brightness-symbolic"
        state={control.brightness}
        onSetValue={control.setBrightness}
      />
      <RepoPlanPanel
        keepOpen={keepControlCenterOpen}
        onKeepOpenChange={setKeepControlCenterOpen}
      />
      <box
        class={control.battery((value) =>
          joinClasses("status-row", value.error && "error"),
        )}
        orientation={Gtk.Orientation.HORIZONTAL}
        spacing={12}
        tooltipText={control.battery((value) => value.detail)}
      >
        <image
          class="status-icon"
          iconName={control.battery((value) => value.iconName)}
          pixelSize={ICON_SIZE.statusMain}
        />
        <box orientation={Gtk.Orientation.VERTICAL} hexpand>
          <StatusLine
            icon="battery-bolt-symbolic"
            text={control.battery((value) => value.percentText)}
          />
          <StatusLine
            icon="hourglass-symbolic"
            text={control.battery((value) => value.etaText)}
          />
          <StatusLine
            icon="wattage-symbolic"
            text={control.battery((value) => value.wattageText)}
          />
        </box>
        <box
          class="status-actions"
          orientation={Gtk.Orientation.HORIZONTAL}
          spacing={6}
          halign={Gtk.Align.END}
        >
          <button
            class="status-action"
            onClicked={() => void control.suspend()}
          >
            <image
              iconName="media-playback-pause-symbolic"
              pixelSize={ICON_SIZE.statusAction}
            />
          </button>
          <button
            class="status-action"
            onClicked={() => void control.hibernate()}
          >
            <image
              iconName="media-playback-stop-symbolic"
              pixelSize={ICON_SIZE.statusAction}
            />
          </button>
          <button
            class="status-action"
            onClicked={() => void control.poweroff()}
          >
            <image
              iconName="xsi-shutdown-symbolic"
              pixelSize={ICON_SIZE.statusAction}
            />
          </button>
        </box>
      </box>
      <label
        class="last-updated"
        xalign={0}
        label={control.lastUpdated((val) => val)}
      />
      <label
        class="action-error"
        xalign={0}
        visible={control.actionError((value) => value.length > 0)}
        label={control.actionError((val) => val)}
      />
    </box>
  )

  const usagePopover = ClaudeUsagePopover({
    visible: claudeUsagePopoverVisible,
    onVisibleChange: setClaudeUsagePopoverVisible,
    claudeUsageData: control.claudeUsageData,
    loading: control.usageLoading,
    refreshStartedAt: control.usageRefreshStartedAt,
    refreshError: control.usageRefreshError,
    onRefresh: control.refreshUsage,
  })

  return (
    <window
      name="claude-usage"
      title="Usage Limits"
      class="NotificationCenter"
      application={app}
      visible={false}
      $={(self: Gtk.Window) => {
        controlCenterWindow = self
        const bindEscapeToggle = (widget: Gtk.Widget) => {
          const key = Gtk.EventControllerKey.new()
          key.set_propagation_phase(Gtk.PropagationPhase.CAPTURE)
          key.connect(
            "key-pressed",
            (_: Gtk.EventControllerKey, keyval: number) => {
              if (keyval !== Gdk.KEY_Escape) return false
              if (self.visible) self.visible = false
              return true
            },
          )
          widget.add_controller(key)
        }

        bindEscapeToggle(self)

        const backdrop = (
          <box
            class="nc-backdrop"
            hexpand
            vexpand
            canTarget
            halign={Gtk.Align.FILL}
            valign={Gtk.Align.FILL}
          />
        ) as Gtk.Box

        const click = Gtk.GestureClick.new()
        click.set_button(0)
        click.set_propagation_phase(Gtk.PropagationPhase.CAPTURE)
        click.connect("pressed", () => {
          if (self.visible && !keepControlCenterOpen.peek())
            self.visible = false
        })
        backdrop.add_controller(click)

        const catcher = new Astal.Window({
          name: "claude-usage-catcher",
          application: app,
          visible: false,
          anchor: TOP | RIGHT | LEFT | BOTTOM,
          layer: Astal.Layer.TOP,
          keymode: Astal.Keymode.ON_DEMAND,
          exclusivity: Astal.Exclusivity.IGNORE,
          child: backdrop,
        })
        controlCenterCatcher = catcher

        bindEscapeToggle(catcher)
        catcher.add_css_class("NotificationCenter")

        self.connect("notify::visible", () => {
          if (self.visible && !control.ready.peek()) {
            self.visible = false
            return
          }
          if (self.visible) {
            control.refreshUpdates()
            control.refreshUsage()
          }
          catcher.visible = self.visible && !keepControlCenterOpen.peek()
        })
        self.connect("destroy", () => {
          if (controlCenterCatcher === catcher) controlCenterCatcher = null
          if (controlCenterWindow === self) controlCenterWindow = null
          usagePopover.destroy()
          catcher.destroy()
        })
      }}
      anchor={TOP | RIGHT}
      marginTop={20}
      marginRight={20}
      layer={Astal.Layer.OVERLAY}
      keymode={Astal.Keymode.ON_DEMAND}
      exclusivity={Astal.Exclusivity.IGNORE}
    >
      <Gtk.ScrolledWindow
        class="nc-scroller"
        hscrollbarPolicy={Gtk.PolicyType.NEVER}
        vscrollbarPolicy={Gtk.PolicyType.AUTOMATIC}
        hexpand
        vexpand={false}
        maxContentHeight={getControlCenterMaxHeight()}
        propagateNaturalHeight={true}
      >
        {panel}
      </Gtk.ScrolledWindow>
    </window>
  )
}
