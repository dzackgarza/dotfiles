import type { Accessor } from "ags"
import { createState, For, With } from "ags"
import { Astal, Gdk, Gtk } from "ags/gtk4"
import app from "ags/gtk4/app"
import { execAsync } from "ags/process"
import GLib from "gi://GLib?version=2.0"

export interface ActiveRepoPlan {
  title: string
  path: string
  status: string
  total: number
  completed: number
  percent: number
}

export interface RepoPlan {
  repo: string
  plan: string
  progress: number
  activePlan?: string
  activePlanPath?: string
  activePlans?: ActiveRepoPlan[]
}

export const MOCK_REPO_PLANS: RepoPlan[] = [
  {
    repo: "dzackgarza/dotfiles",
    plan: "control-center-v2",
    progress: 73,
    activePlan: "Repo Plans panel polish",
  },
  {
    repo: "dzackgarza/notes",
    plan: "vault-audit",
    progress: 41,
    activePlan: "No plan active",
  },
  {
    repo: "dzackgarza/ai-review-ci",
    plan: "gate-harness",
    progress: 92,
    activePlan: "QC gate hardening",
  },
  {
    repo: "dzackgarza/opencode",
    plan: "plan-42-refactor",
    progress: 18,
    activePlan: "Opencode integration",
  },
  {
    repo: "dzackgarza/repo-plans",
    plan: "repo-panel-mock",
    progress: 56,
    activePlan: "No plan active",
  },
]

const REPO_MAP_PATH = `${GLib.get_home_dir()}/.config/ags/control-panel/repo-map.json`

type RepoMapEntry = { checkout: string; vault: string } | string
async function loadRepoMap(): Promise<Record<string, RepoMapEntry>> {
  try {
    const out = await execAsync(["cat", REPO_MAP_PATH])
    const parsed = JSON.parse(out) as Record<string, RepoMapEntry>
    return parsed
  } catch {
    return {}
  }
}

function getCheckout(entry: RepoMapEntry | undefined): string | null {
  if (!entry) return null
  if (typeof entry === "string") return entry !== "None" ? entry : null
  const c = (entry as { checkout: string }).checkout
  return c && c !== "None" ? c : null
}

async function fetchLiveRepoPlans(): Promise<RepoPlan[]> {
  const map = await loadRepoMap()
  try {
    const out = await execAsync([
      "gh",
      "repo",
      "list",
      "dzackgarza",
      "--limit",
      "200",
      "--json",
      "nameWithOwner,pushedAt",
    ])
    const arr = JSON.parse(out) as {
      nameWithOwner: string
      pushedAt: string
    }[]
    arr.sort((a, b) => {
      const ta = a.pushedAt ? new Date(a.pushedAt).getTime() : 0
      const tb = b.pushedAt ? new Date(b.pushedAt).getTime() : 0
      return tb - ta
    })
    const cutoff = Date.now() - 14 * 24 * 60 * 60 * 1000
    const recent = arr.filter((r) => {
      if (!r.pushedAt) return false
      const t = new Date(r.pushedAt).getTime()
      return t >= cutoff
    })
    const withProgress = await Promise.all(
      recent.map(async (r) => {
        const checkout = getCheckout(map[r.nameWithOwner])
        const hasLocal = !!checkout
        let percent = 0
        let activePlan: string = "No plan active"
        let activePlanPath: string = ""
        let activePlans: ActiveRepoPlan[] = []
        try {
          const out = await execAsync([
            "python3",
            "/home/dzack/.config/ags/control-panel/scripts/vault-progress.py",
            r.nameWithOwner,
          ])
          const j = JSON.parse(out) as {
            total: number
            completed: number
            percent: number
            vault: string
            activePlan: string
            activePlanPath: string
            activePlans?: ActiveRepoPlan[]
          }
          if (j.total > 0) {
            percent = j.percent
          } else {
            percent = 0
          }
          if (j.activePlan) activePlan = j.activePlan
          if (j.activePlanPath) activePlanPath = j.activePlanPath
          if (Array.isArray(j.activePlans)) activePlans = j.activePlans
        } catch {
          percent = hasLocal ? 78 : 12
        }
        return {
          repo: r.nameWithOwner,
          plan: hasLocal ? (checkout as string) : "No local checkout",
          progress: percent,
          activePlan,
          activePlanPath,
          activePlans,
        }
      }),
    )
    return withProgress
  } catch (e) {
    console.error(`fetchLiveRepoPlans failed: ${String(e)}`)
    const fallback = await Promise.all(
      MOCK_REPO_PLANS.map(async (r) => {
        const checkout = getCheckout(map[r.repo])
        const hasLocal = !!checkout
        let percent = 0
        let activePlan: string = "No plan active"
        let activePlanPath: string = ""
        let activePlans: ActiveRepoPlan[] = []
        try {
          const out = await execAsync([
            "python3",
            "/home/dzack/.config/ags/control-panel/scripts/vault-progress.py",
            r.repo,
          ])
          const j = JSON.parse(out) as {
            total: number
            completed: number
            percent: number
            vault: string
            activePlan: string
            activePlanPath: string
            activePlans?: ActiveRepoPlan[]
          }
          if (j.total > 0) percent = j.percent
          else percent = 0
          if (j.activePlan) activePlan = j.activePlan
          if (j.activePlanPath) activePlanPath = j.activePlanPath
          if (Array.isArray(j.activePlans)) activePlans = j.activePlans
        } catch {
          percent = hasLocal ? r.progress : 12
        }
        return {
          repo: r.repo,
          plan: hasLocal ? (checkout as string) : "No local checkout",
          progress: percent,
          activePlan,
          activePlanPath,
          activePlans,
        }
      }),
    )
    return fallback
  }
}

function getRepoPath(repo: string): string {
  const short = repo.split("/").pop() ?? repo
  const home = GLib.get_home_dir()
  if (short === "dotfiles") return `${home}/dotfiles`
  if (short === "notes") return `${home}/notes`
  if (short === "ai-review-ci") return `${home}/ai-review-ci`
  const candidates = [
    `${home}/${short}`,
    `${home}/gitclones/${short}`,
    `${home}/dotfiles`,
    home,
  ]
  for (const p of candidates) {
    try {
      if (GLib.file_test(p, GLib.FileTest.IS_DIR)) return p
    } catch {}
  }
  return `${home}/${short}`
}

function getLocalPathFromPlan(plan: string): string | null {
  if (plan === "No local checkout") return null
  if (plan.startsWith("/")) return plan
  return null
}

async function fetchIssueCount(repo: string): Promise<number> {
  try {
    const out = await execAsync([
      "gh",
      "api",
      `repos/${repo}`,
      "--jq",
      ".open_issues_count",
    ])
    const n = parseInt(out.trim(), 10)
    if (!Number.isNaN(n)) return n
  } catch {}
  try {
    const out = await execAsync([
      "gh",
      "api",
      `search/issues?q=repo:${repo}+type:issue+state:open`,
      "--jq",
      ".total_count",
    ])
    const n = parseInt(out.trim(), 10)
    if (!Number.isNaN(n)) return n
  } catch {}
  return 0
}

function progressClass(pct: number): string {
  if (pct >= 80) return "repo-plan-progress-green"
  if (pct >= 50) return "repo-plan-progress-yellow"
  return "repo-plan-progress-red"
}

let keepControlCenterOpen = false

export function setRepoPlanKeepControlCenterOpen(value: boolean) {
  keepControlCenterOpen = value
}

function closeControlCenter() {
  if (keepControlCenterOpen) return
  try {
    const w = (
      app as unknown as { get_window?: (n: string) => Gtk.Window | null }
    ).get_window?.("claude-usage")
    if (w) {
      w.visible = false
      return
    }
  } catch {}
  try {
    const wins = (
      app as unknown as { get_windows?: () => Gtk.Window[] }
    ).get_windows?.()
    const target = wins?.find(
      (win) => (win as unknown as { name?: string }).name === "claude-usage",
    )
    if (target) {
      target.visible = false
      return
    }
  } catch {}
  void execAsync(["ags", "toggle", "claude-usage"]).catch(() => {})
}

function RepoPlanRow({
  entry,
  issueCount,
  hideProgress,
}: {
  entry: RepoPlan
  issueCount?: Accessor<number>
  hideProgress?: boolean
}) {
  const pct = Math.round(Math.min(Math.max(entry.progress, 0), 100))
  const fraction = pct / 100
  const isMissing = entry.plan === "No local checkout"
  const localPath = getLocalPathFromPlan(entry.plan)
  const repoPath = isMissing ? "" : (localPath ?? getRepoPath(entry.repo))
  const hasLocal = !isMissing

  return (
    <Gtk.Grid
      class="repo-plan-row"
      columnSpacing={8}
      rowSpacing={4}
      hexpand
      halign={Gtk.Align.FILL}
      columnHomogeneous={false}
      rowHomogeneous={false}
      $={(self: Gtk.Grid) => {
        const folderBtn = (
          <button
            class={
              isMissing
                ? "repo-folder-btn repo-folder-btn-missing"
                : "repo-folder-btn"
            }
            widthRequest={28}
            halign={Gtk.Align.CENTER}
            valign={Gtk.Align.CENTER}
            tooltipText={
              hasLocal
                ? `Open ${repoPath} in file manager`
                : "No local checkout"
            }
            sensitive={hasLocal}
            onClicked={() => {
              if (!hasLocal) return
              closeControlCenter()
              void execAsync(["xdg-open", repoPath]).catch((e) =>
                console.error(`xdg-open folder failed: ${String(e)}`),
              )
            }}
          >
            <image
              iconName="xsi-folder-symbolic"
              pixelSize={18}
              valign={Gtk.Align.CENTER}
              halign={Gtk.Align.CENTER}
              class="repo-plan-icon"
            />
          </button>
        ) as unknown as Gtk.Widget
        const launchersBox = (
          <box
            class="repo-launchers"
            orientation={Gtk.Orientation.HORIZONTAL}
            spacing={4}
            widthRequest={84}
            halign={Gtk.Align.START}
            valign={Gtk.Align.CENTER}
          >
            <button
              class="repo-launcher-btn"
              tooltipText={
                hasLocal
                  ? `Open claude --dangerously-skip-permissions in ${repoPath}`
                  : "No local checkout — cannot launch"
              }
              sensitive={hasLocal}
              onClicked={() => {
                if (!hasLocal) return
                closeControlCenter()
                void execAsync([
                  "kitty",
                  "-d",
                  repoPath,
                  "claude",
                  "--dangerously-skip-permissions",
                ]).catch((e) =>
                  console.error(`kitty claude failed: ${String(e)}`),
                )
              }}
            >
              <image iconName="claude-ai-symbolic" pixelSize={14} />
            </button>
            <button
              class="repo-launcher-btn"
              tooltipText={
                hasLocal
                  ? `Open codex --yolo --search in ${repoPath}`
                  : "No local checkout — cannot launch"
              }
              sensitive={hasLocal}
              onClicked={() => {
                if (!hasLocal) return
                closeControlCenter()
                void execAsync([
                  "kitty",
                  "-d",
                  repoPath,
                  "codex",
                  "--yolo",
                  "--search",
                ]).catch((e) =>
                  console.error(`kitty codex failed: ${String(e)}`),
                )
              }}
            >
              <image iconName="openai-symbolic" pixelSize={14} />
            </button>
            <button
              class="repo-launcher-btn"
              tooltipText={
                hasLocal
                  ? `Open opencode in ${repoPath}`
                  : "No local checkout — cannot launch"
              }
              sensitive={hasLocal}
              onClicked={() => {
                if (!hasLocal) return
                closeControlCenter()
                void execAsync(["kitty", "-d", repoPath, "opencode"]).catch(
                  (e) => console.error(`kitty opencode failed: ${String(e)}`),
                )
              }}
            >
              <image iconName="opencode-symbolic" pixelSize={14} />
            </button>
          </box>
        ) as unknown as Gtk.Widget
        const repoBtn = (
          <button
            class="repo-plan-repo-btn"
            tooltipText={
              hasLocal
                ? `Open ${repoPath} in kitty`
                : `Open ${repoPath} — No local checkout`
            }
            hexpand
            halign={Gtk.Align.FILL}
            valign={Gtk.Align.CENTER}
            sensitive={hasLocal}
            onClicked={() => {
              if (!hasLocal) return
              closeControlCenter()
              void execAsync(["kitty", "-d", repoPath]).catch((e) =>
                console.error(`kitty -d ${repoPath} failed: ${String(e)}`),
              )
            }}
          >
            <label
              class="repo-plan-repo"
              xalign={0}
              ellipsize={3}
              maxWidthChars={24}
              label={entry.repo}
            />
          </button>
        ) as unknown as Gtk.Widget
        const ghBtn = (
          <button
            class="gh-plan-btn"
            hexpand
            halign={Gtk.Align.FILL}
            valign={Gtk.Align.CENTER}
            tooltipText={`Open https://github.com/${entry.repo}`}
            onClicked={() => {
              closeControlCenter()
              void execAsync([
                "xdg-open",
                `https://github.com/${entry.repo}`,
              ]).catch((e) => console.error(`xdg-open failed: ${String(e)}`))
            }}
          >
            <box
              orientation={Gtk.Orientation.HORIZONTAL}
              spacing={6}
              hexpand
              halign={Gtk.Align.FILL}
              valign={Gtk.Align.CENTER}
            >
              <image
                iconName="xsi-github-symbolic"
                pixelSize={12}
                class="gh-plan-icon"
              />
              <label
                class={
                  issueCount
                    ? issueCount((n) =>
                        n > 0
                          ? "issue-badge issue-badge-has-issues"
                          : "issue-badge",
                      )
                    : "issue-badge"
                }
                halign={Gtk.Align.CENTER}
                valign={Gtk.Align.CENTER}
                label={
                  issueCount
                    ? issueCount((n) => (n > 99 ? "99+" : String(n)))
                    : "0"
                }
              />
              <label
                class={
                  isMissing
                    ? "repo-plan-plan repo-plan-plan-missing"
                    : hasLocal && localPath
                      ? "repo-plan-plan repo-plan-checkout"
                      : "repo-plan-plan"
                }
                xalign={0}
                ellipsize={3}
                maxWidthChars={isMissing ? 20 : 28}
                label={entry.plan}
                hexpand
              />
            </box>
          </button>
        ) as unknown as Gtk.Widget
        const progressBox = (
          <box
            class="progress-col"
            orientation={Gtk.Orientation.VERTICAL}
            spacing={6}
            widthRequest={hideProgress ? 1 : 112}
            halign={Gtk.Align.FILL}
            valign={Gtk.Align.CENTER}
            visible={!hideProgress}
          >
            <box
              orientation={Gtk.Orientation.HORIZONTAL}
              halign={Gtk.Align.FILL}
              hexpand
            >
              <label
                class="repo-plan-progress-label"
                xalign={0}
                label="progress"
                hexpand
              />
              <label
                class="repo-plan-progress-value"
                xalign={1}
                label={`${pct}%`}
              />
            </box>
            <Gtk.ProgressBar
              class={`repo-plan-progress ${progressClass(pct)}`}
              fraction={fraction}
              hexpand
              halign={Gtk.Align.FILL}
            />
          </box>
        ) as unknown as Gtk.Widget
        const activePlanPaths =
          entry.activePlans?.map((plan) => plan.path).filter(Boolean) ??
          (entry.activePlanPath ? [entry.activePlanPath] : [])
        const hasActivePath =
          activePlanPaths.length > 0 && entry.activePlan !== "No plan active"
        const activeLabelInner = (
          <label
            class={
              entry.activePlan && entry.activePlan !== "No plan active"
                ? "repo-plan-active"
                : "repo-plan-active repo-plan-active-missing"
            }
            xalign={0}
            ellipsize={3}
            maxWidthChars={32}
            label={entry.activePlan ?? "No plan active"}
            hexpand
          />
        ) as unknown as Gtk.Widget
        const activeBtn = (
          <button
            class={
              hasActivePath
                ? "repo-plan-active-btn"
                : "repo-plan-active-btn repo-plan-active-btn-missing"
            }
            hexpand
            halign={Gtk.Align.FILL}
            valign={Gtk.Align.CENTER}
            sensitive={hasActivePath}
            tooltipText={
              hasActivePath
                ? activePlanPaths.length > 1
                  ? `Render ${activePlanPaths.length} current plans to HTML`
                  : `Render ${activePlanPaths[0]} to HTML`
                : (entry.activePlan ?? "No plan active")
            }
            onClicked={() => {
              if (activePlanPaths.length === 0) return
              closeControlCenter()
              const safeRepo = entry.repo.replaceAll("/", "-")
              const base =
                activePlanPaths.length > 1
                  ? "current-plans"
                  : (activePlanPaths[0]
                      .split("/")
                      .pop()
                      ?.replace(/\.md$/, "") ?? "plan")
              const out = `/tmp/${safeRepo}-${base}.html`
              const helper =
                "/home/dzack/.config/ags/control-panel/scripts/render-plan.py"
              const template =
                "/home/dzack/.config/ags/control-panel/templates/elegant-plan.html"
              const args =
                activePlanPaths.length > 1
                  ? [
                      "python3",
                      helper,
                      "--plans-json",
                      JSON.stringify(activePlanPaths),
                      entry.repo,
                      template,
                      out,
                    ]
                  : [
                      "python3",
                      helper,
                      activePlanPaths[0],
                      entry.repo,
                      template,
                      out,
                    ]
              void execAsync(args)
                .then(() => execAsync(["xdg-open", out]))
                .catch((e) =>
                  console.error(
                    `render-plan failed for ${activePlanPaths.join(", ")}: ${String(e)}`,
                  ),
                )
            }}
          >
            {activeLabelInner}
          </button>
        ) as unknown as Gtk.Widget
        const dagBtn = (
          <button
            class="repo-dag-btn"
            valign={Gtk.Align.CENTER}
            halign={Gtk.Align.CENTER}
            tooltipText={`Open plan DAG for ${entry.repo}`}
            onClicked={() => {
              closeControlCenter()
              const helper =
                "/home/dzack/.config/ags/control-panel/scripts/render-dag.py"
              const dagTemplate =
                "/home/dzack/.config/ags/control-panel/templates/dag.html"
              void execAsync(["python3", helper, entry.repo, dagTemplate])
                .then((out) => {
                  const htmlPath = out.trim().split("\n").pop()?.trim()
                  if (htmlPath) void execAsync(["xdg-open", htmlPath])
                })
                .catch((e) =>
                  console.error(
                    `render-dag failed for ${entry.repo}: ${String(e)}`,
                  ),
                )
            }}
          >
            <image iconName="view-grid-symbolic" pixelSize={12} />
          </button>
        ) as unknown as Gtk.Widget
        const bottomBox = (
          <box
            orientation={Gtk.Orientation.HORIZONTAL}
            spacing={4}
            hexpand
            halign={Gtk.Align.FILL}
            valign={Gtk.Align.CENTER}
          >
            {activeBtn}
            {dagBtn}
          </box>
        ) as unknown as Gtk.Widget
        self.attach(folderBtn, 0, 0, 1, 3)
        self.attach(launchersBox, 1, 0, 1, 1)
        self.attach(repoBtn, 2, 0, 1, 1)
        self.attach(ghBtn, 1, 1, 2, 1)
        self.attach(bottomBox, 1, 2, 2, 1)
        self.attach(progressBox, 3, 0, 1, 3)
      }}
    />
  )
}

type RepoPlanPanelProps = {
  items?: RepoPlan[] | Accessor<RepoPlan[]>
  title?: string
  live?: boolean
  keepOpen?: Accessor<boolean>
  onKeepOpenChange?: (value: boolean) => void
}

export function RepoPlanPanel({
  items,
  title = "Repo Plans",
  live = true,
  keepOpen,
  onKeepOpenChange,
}: RepoPlanPanelProps) {
  const isAccessor = typeof items === "function"
  const staticItems = (items as RepoPlan[] | undefined) ?? MOCK_REPO_PLANS
  const accessorItems = items as Accessor<RepoPlan[]> | undefined

  const [liveItems, setLiveItems] = createState<RepoPlan[] | null>(null)
  const [issueCounts, setIssueCounts] = createState<Record<string, number>>({})

  const fetchAll = async (repos: string[]) => {
    try {
      const results = await Promise.all(
        repos.map(async (repo) => {
          const n = await fetchIssueCount(repo)
          return [repo, n] as const
        }),
      )
      const next: Record<string, number> = {}
      for (const [repo, n] of results) next[repo] = n
      setIssueCounts(next)
    } catch (e) {
      console.error(`fetch issue counts failed: ${String(e)}`)
    }
  }

  const initLive = async () => {
    console.log("[RepoPlan] initLive start")
    if (isAccessor || !live) {
      const repos = isAccessor
        ? (() => {
            try {
              const peeked = (
                accessorItems as unknown as { peek?: () => RepoPlan[] }
              )?.peek?.()
              if (peeked && Array.isArray(peeked))
                return peeked.map((r) => r.repo)
            } catch {}
            return staticItems.map((r) => r.repo)
          })()
        : staticItems.map((r) => r.repo)
      void fetchAll(repos)
      return
    }
    const liveData = await fetchLiveRepoPlans()
    console.log("[RepoPlan] fetchLiveRepoPlans done", liveData.length)
    setLiveItems(liveData)
    void fetchAll(liveData.map((r) => r.repo))
  }

  setTimeout(() => {
    void initLive()
  }, 300)

  const effectiveTitle = live && !isAccessor ? "Active Repos" : title

  return (
    <box
      class="repo-plan-panel"
      orientation={Gtk.Orientation.VERTICAL}
      spacing={0}
    >
      <box
        class="repo-plan-header"
        orientation={Gtk.Orientation.HORIZONTAL}
        spacing={8}
        halign={Gtk.Align.FILL}
      >
        <label
          class="repo-plan-title"
          xalign={0}
          label={effectiveTitle}
          hexpand
        />
        <label
          class="repo-plan-count"
          xalign={1}
          label={
            isAccessor && accessorItems
              ? accessorItems((v) => `${v.length} repos`)
              : liveItems((v) =>
                  v ? `${v.length} repos` : `${staticItems.length} repos`,
                )
          }
        />
        {keepOpen && onKeepOpenChange && (
          <button
            class={keepOpen((value) =>
              value ? "repo-plan-pin repo-plan-pin-active" : "repo-plan-pin",
            )}
            tooltipText="Keep this popup open while interacting with other windows"
            onClicked={() => onKeepOpenChange(!keepOpen.peek())}
          >
            <label
              label={keepOpen((value) => (value ? "Pinned" : "Keep open"))}
            />
          </button>
        )}
      </box>
      <box class="repo-plan-divider" />
      {isAccessor && accessorItems ? (
        <box
          class="repo-plan-list"
          orientation={Gtk.Orientation.VERTICAL}
          spacing={6}
        >
          <For each={accessorItems}>
            {(entry: RepoPlan) => (
              <RepoPlanRow
                entry={entry}
                issueCount={issueCounts((m) => m[entry.repo] ?? 0)}
              />
            )}
          </For>
        </box>
      ) : live ? (
        <With value={liveItems((v) => v ?? staticItems)}>
          {(items: RepoPlan[]) => {
            if (!items || items.length === 0) return <box />
            return (
              <Gtk.Grid
                class="repo-plan-list-grid"
                columnSpacing={8}
                rowSpacing={6}
                columnHomogeneous={false}
                rowHomogeneous={false}
                hexpand
                halign={Gtk.Align.FILL}
                vexpand={false}
                $={(self: Gtk.Grid) => {
                  items.forEach((entry: RepoPlan, idx: number) => {
                    const pct = Math.round(
                      Math.min(Math.max(entry.progress, 0), 100),
                    )
                    const fraction = pct / 100
                    const isMissing = entry.plan === "No local checkout"
                    const localPath = getLocalPathFromPlan(entry.plan)
                    const repoPath = isMissing
                      ? ""
                      : (localPath ?? getRepoPath(entry.repo))
                    const hasLocal = !isMissing
                    const row = idx * 3
                    const bg = (
                      <box
                        class="repo-plan-row-bg"
                        hexpand
                        halign={Gtk.Align.FILL}
                        valign={Gtk.Align.FILL}
                      />
                    ) as unknown as Gtk.Widget
                    self.attach(bg, 0, row, 4, 3)
                    const folderBtn = (
                      <button
                        class={
                          isMissing
                            ? "repo-folder-btn repo-folder-btn-missing"
                            : "repo-folder-btn"
                        }
                        widthRequest={28}
                        halign={Gtk.Align.CENTER}
                        valign={Gtk.Align.CENTER}
                        tooltipText={
                          hasLocal
                            ? `Open ${repoPath} in file manager`
                            : "No local checkout"
                        }
                        sensitive={hasLocal}
                        onClicked={() => {
                          if (!hasLocal) return
                          closeControlCenter()
                          void execAsync(["xdg-open", repoPath]).catch((e) =>
                            console.error(
                              `xdg-open folder failed: ${String(e)}`,
                            ),
                          )
                        }}
                      >
                        <image
                          iconName="xsi-folder-symbolic"
                          pixelSize={18}
                          valign={Gtk.Align.CENTER}
                          halign={Gtk.Align.CENTER}
                          class="repo-plan-icon"
                        />
                      </button>
                    ) as unknown as Gtk.Widget
                    const launchersBox = (
                      <box
                        class="repo-launchers"
                        orientation={Gtk.Orientation.HORIZONTAL}
                        spacing={4}
                        widthRequest={84}
                        halign={Gtk.Align.START}
                        valign={Gtk.Align.CENTER}
                      >
                        <button
                          class="repo-launcher-btn"
                          tooltipText={
                            hasLocal
                              ? `Open claude --dangerously-skip-permissions in ${repoPath}`
                              : "No local checkout — cannot launch"
                          }
                          sensitive={hasLocal}
                          onClicked={() => {
                            if (!hasLocal) return
                            closeControlCenter()
                            void execAsync([
                              "kitty",
                              "-d",
                              repoPath,
                              "claude",
                              "--dangerously-skip-permissions",
                            ]).catch((e) =>
                              console.error(
                                `kitty claude failed: ${String(e)}`,
                              ),
                            )
                          }}
                        >
                          <image iconName="claude-ai-symbolic" pixelSize={14} />
                        </button>
                        <button
                          class="repo-launcher-btn"
                          tooltipText={
                            hasLocal
                              ? `Open codex --yolo --search in ${repoPath}`
                              : "No local checkout — cannot launch"
                          }
                          sensitive={hasLocal}
                          onClicked={() => {
                            if (!hasLocal) return
                            closeControlCenter()
                            void execAsync([
                              "kitty",
                              "-d",
                              repoPath,
                              "codex",
                              "--yolo",
                              "--search",
                            ]).catch((e) =>
                              console.error(`kitty codex failed: ${String(e)}`),
                            )
                          }}
                        >
                          <image iconName="openai-symbolic" pixelSize={14} />
                        </button>
                        <button
                          class="repo-launcher-btn"
                          tooltipText={
                            hasLocal
                              ? `Open opencode in ${repoPath}`
                              : "No local checkout — cannot launch"
                          }
                          sensitive={hasLocal}
                          onClicked={() => {
                            if (!hasLocal) return
                            closeControlCenter()
                            void execAsync([
                              "kitty",
                              "-d",
                              repoPath,
                              "opencode",
                            ]).catch((e) =>
                              console.error(
                                `kitty opencode failed: ${String(e)}`,
                              ),
                            )
                          }}
                        >
                          <image iconName="opencode-symbolic" pixelSize={14} />
                        </button>
                      </box>
                    ) as unknown as Gtk.Widget
                    const repoBtn = (
                      <button
                        class="repo-plan-repo-btn"
                        hexpand
                        halign={Gtk.Align.FILL}
                        valign={Gtk.Align.CENTER}
                        tooltipText={
                          hasLocal
                            ? `Open ${repoPath} in kitty`
                            : `Open ${repoPath} — No local checkout`
                        }
                        sensitive={hasLocal}
                        onClicked={() => {
                          if (!hasLocal) return
                          closeControlCenter()
                          void execAsync(["kitty", "-d", repoPath]).catch((e) =>
                            console.error(
                              `kitty -d ${repoPath} failed: ${String(e)}`,
                            ),
                          )
                        }}
                      >
                        <label
                          class="repo-plan-repo"
                          xalign={0}
                          ellipsize={3}
                          maxWidthChars={24}
                          label={entry.repo}
                        />
                      </button>
                    ) as unknown as Gtk.Widget
                    const ghBtn = (
                      <button
                        class="gh-plan-btn"
                        hexpand
                        halign={Gtk.Align.FILL}
                        valign={Gtk.Align.CENTER}
                        tooltipText={`Open https://github.com/${entry.repo}`}
                        onClicked={() => {
                          closeControlCenter()
                          void execAsync([
                            "xdg-open",
                            `https://github.com/${entry.repo}`,
                          ]).catch((e) =>
                            console.error(`xdg-open failed: ${String(e)}`),
                          )
                        }}
                      >
                        <box
                          orientation={Gtk.Orientation.HORIZONTAL}
                          spacing={6}
                          hexpand
                          halign={Gtk.Align.FILL}
                          valign={Gtk.Align.CENTER}
                        >
                          <image
                            iconName="xsi-github-symbolic"
                            pixelSize={12}
                            class="gh-plan-icon"
                          />
                          <label
                            class={issueCounts((m) => {
                              const n = m[entry.repo] ?? 0
                              return n > 0
                                ? "issue-badge issue-badge-has-issues"
                                : "issue-badge"
                            })}
                            halign={Gtk.Align.CENTER}
                            valign={Gtk.Align.CENTER}
                            label={issueCounts((m) => {
                              const n = m[entry.repo] ?? 0
                              return n > 99 ? "99+" : String(n)
                            })}
                          />
                          <label
                            class={
                              isMissing
                                ? "repo-plan-plan repo-plan-plan-missing"
                                : hasLocal && localPath
                                  ? "repo-plan-plan repo-plan-checkout"
                                  : "repo-plan-plan"
                            }
                            xalign={0}
                            ellipsize={3}
                            maxWidthChars={isMissing ? 20 : 28}
                            label={entry.plan}
                            hexpand
                          />
                        </box>
                      </button>
                    ) as unknown as Gtk.Widget
                    const progressBox = (
                      <box
                        class="progress-col"
                        orientation={Gtk.Orientation.VERTICAL}
                        spacing={6}
                        widthRequest={112}
                        halign={Gtk.Align.FILL}
                        valign={Gtk.Align.CENTER}
                      >
                        <box
                          orientation={Gtk.Orientation.HORIZONTAL}
                          halign={Gtk.Align.FILL}
                          hexpand
                        >
                          <label
                            class="repo-plan-progress-label"
                            xalign={0}
                            label="progress"
                            hexpand
                          />
                          <label
                            class="repo-plan-progress-value"
                            xalign={1}
                            label={`${pct}%`}
                          />
                        </box>
                        <Gtk.ProgressBar
                          class={`repo-plan-progress ${progressClass(pct)}`}
                          fraction={fraction}
                          hexpand
                          halign={Gtk.Align.FILL}
                        />
                      </box>
                    ) as unknown as Gtk.Widget
                    const activePlanPathsLive =
                      entry.activePlans
                        ?.map((plan) => plan.path)
                        .filter(Boolean) ??
                      (entry.activePlanPath ? [entry.activePlanPath] : [])
                    const hasActivePathLive =
                      activePlanPathsLive.length > 0 &&
                      entry.activePlan !== "No plan active"
                    const activeLabelLiveInner = (
                      <label
                        class={
                          entry.activePlan &&
                          entry.activePlan !== "No plan active"
                            ? "repo-plan-active"
                            : "repo-plan-active repo-plan-active-missing"
                        }
                        xalign={0}
                        ellipsize={3}
                        maxWidthChars={32}
                        label={entry.activePlan ?? "No plan active"}
                        hexpand
                      />
                    ) as unknown as Gtk.Widget
                    const activeBtnLive = (
                      <button
                        class={
                          hasActivePathLive
                            ? "repo-plan-active-btn"
                            : "repo-plan-active-btn repo-plan-active-btn-missing"
                        }
                        hexpand
                        halign={Gtk.Align.FILL}
                        valign={Gtk.Align.CENTER}
                        sensitive={hasActivePathLive}
                        tooltipText={
                          hasActivePathLive
                            ? activePlanPathsLive.length > 1
                              ? `Render ${activePlanPathsLive.length} current plans to HTML`
                              : `Render ${activePlanPathsLive[0]} to HTML`
                            : (entry.activePlan ?? "No plan active")
                        }
                        onClicked={() => {
                          if (activePlanPathsLive.length === 0) return
                          closeControlCenter()
                          const safeRepo = entry.repo.replaceAll("/", "-")
                          const base =
                            activePlanPathsLive.length > 1
                              ? "current-plans"
                              : (activePlanPathsLive[0]
                                  .split("/")
                                  .pop()
                                  ?.replace(/\.md$/, "") ?? "plan")
                          const out = `/tmp/${safeRepo}-${base}.html`
                          const helper =
                            "/home/dzack/.config/ags/control-panel/scripts/render-plan.py"
                          const template =
                            "/home/dzack/.config/ags/control-panel/templates/elegant-plan.html"
                          const args =
                            activePlanPathsLive.length > 1
                              ? [
                                  "python3",
                                  helper,
                                  "--plans-json",
                                  JSON.stringify(activePlanPathsLive),
                                  entry.repo,
                                  template,
                                  out,
                                ]
                              : [
                                  "python3",
                                  helper,
                                  activePlanPathsLive[0],
                                  entry.repo,
                                  template,
                                  out,
                                ]
                          void execAsync(args)
                            .then(() => execAsync(["xdg-open", out]))
                            .catch((e) =>
                              console.error(
                                `render-plan failed for ${activePlanPathsLive.join(", ")}: ${String(e)}`,
                              ),
                            )
                        }}
                      >
                        {activeLabelLiveInner}
                      </button>
                    ) as unknown as Gtk.Widget
                    const dagBtnLive = (
                      <button
                        class="repo-dag-btn"
                        valign={Gtk.Align.CENTER}
                        halign={Gtk.Align.CENTER}
                        tooltipText={`Open plan DAG for ${entry.repo}`}
                        onClicked={() => {
                          closeControlCenter()
                          const helper =
                            "/home/dzack/.config/ags/control-panel/scripts/render-dag.py"
                          const dagTemplate =
                            "/home/dzack/.config/ags/control-panel/templates/dag.html"
                          void execAsync([
                            "python3",
                            helper,
                            entry.repo,
                            dagTemplate,
                          ])
                            .then((out) => {
                              const htmlPath = out
                                .trim()
                                .split("\n")
                                .pop()
                                ?.trim()
                              if (htmlPath)
                                void execAsync(["xdg-open", htmlPath])
                            })
                            .catch((e) =>
                              console.error(
                                `render-dag failed for ${entry.repo}: ${String(e)}`,
                              ),
                            )
                        }}
                      >
                        <image iconName="view-grid-symbolic" pixelSize={12} />
                      </button>
                    ) as unknown as Gtk.Widget
                    const bottomBoxLive = (
                      <box
                        orientation={Gtk.Orientation.HORIZONTAL}
                        spacing={4}
                        hexpand
                        halign={Gtk.Align.FILL}
                        valign={Gtk.Align.CENTER}
                      >
                        {activeBtnLive}
                        {dagBtnLive}
                      </box>
                    ) as unknown as Gtk.Widget
                    self.attach(folderBtn, 0, row, 1, 3)
                    self.attach(launchersBox, 1, row, 1, 1)
                    self.attach(repoBtn, 2, row, 1, 1)
                    self.attach(ghBtn, 1, row + 1, 2, 1)
                    self.attach(bottomBoxLive, 1, row + 2, 2, 1)
                    self.attach(progressBox, 3, row, 1, 3)
                  })
                }}
              />
            )
          }}
        </With>
      ) : (
        <box
          class="repo-plan-list"
          orientation={Gtk.Orientation.VERTICAL}
          spacing={6}
        >
          {staticItems.map((entry) => (
            <RepoPlanRow
              entry={entry}
              issueCount={issueCounts((m) => m[entry.repo] ?? 0)}
            />
          ))}
        </box>
      )}
    </box>
  )
}

export function RepoPlanPanelMockWindow() {
  const { TOP, RIGHT } = Astal.WindowAnchor
  return (
    <window
      name="repo-plan-panel-mock"
      title="Repo Plans Mock"
      class="RepoPlanPanelMock"
      application={app}
      visible
      anchor={TOP | RIGHT}
      marginTop={20}
      marginRight={20}
      layer={Astal.Layer.OVERLAY}
      keymode={Astal.Keymode.ON_DEMAND}
      exclusivity={Astal.Exclusivity.IGNORE}
      $={(self: Gtk.Window) => {
        const key = Gtk.EventControllerKey.new()
        key.set_propagation_phase(Gtk.PropagationPhase.CAPTURE)
        key.connect(
          "key-pressed",
          (_: Gtk.EventControllerKey, keyval: number) => {
            if (keyval !== Gdk.KEY_Escape) return false
            self.visible = false
            return true
          },
        )
        self.add_controller(key)
      }}
    >
      <box class="repo-plan-window-root">
        <RepoPlanPanel items={MOCK_REPO_PLANS} live={false} />
      </box>
    </window>
  )
}
