import { Plugin } from "@opencode/plugin/tui"
import { createSignal, For, Show } from "solid-js"
import { exec, execFile } from "node:child_process"
import { existsSync, readFileSync } from "node:fs"
import { basename, dirname, join } from "node:path"
import { homedir } from "node:os"
import { fileURLToPath } from "node:url"
import { promisify } from "node:util"

const __dirname = dirname(fileURLToPath(import.meta.url))
const execFileAsync = promisify(execFile)
const execAsync = promisify(exec)

interface StatusItem {
  type: "git-branch" | "git-diff" | "openspec" | "custom"
  format?: string
  command?: string
  maxLength?: number
}

interface PluginConfig {
  items: StatusItem[]
  refreshInterval: number
  periodicInterval: number
}

interface TextPanelItem {
  kind: "text"
  value: string
}

interface OpenSpecPanelItem {
  kind: "openspec"
  title: string
  details: string[]
}

type PanelItem = TextPanelItem | OpenSpecPanelItem

interface PanelState {
  items: PanelItem[]
  updatedAt?: Date
}

const DEFAULT_CONFIG: PluginConfig = {
  items: [
    { type: "git-branch", format: "🌿 {branch}" },
    { type: "git-diff", format: "📝 +{added} ~{deleted}" },
    { type: "openspec", format: "{status}" },
  ],
  refreshInterval: 500,
  periodicInterval: 3000,
}

const CONFIG_PATHS = [
  join(homedir(), ".config", "opencode", "sidebar.json"),
  join(homedir(), ".config", "opencode", "statusline.json"),
]

function loadConfig(): PluginConfig {
  for (const path of CONFIG_PATHS) {
    if (!existsSync(path)) continue
    try {
      const parsed = JSON.parse(readFileSync(path, "utf-8")) as Partial<PluginConfig>
      return {
        items: parsed.items ?? DEFAULT_CONFIG.items,
        refreshInterval: parsed.refreshInterval ?? DEFAULT_CONFIG.refreshInterval,
        periodicInterval: Math.max(500, parsed.periodicInterval ?? DEFAULT_CONFIG.periodicInterval),
      }
    } catch {}
  }
  return DEFAULT_CONFIG
}

function truncate(value: string, maxLength?: number): string {
  if (maxLength === undefined || value.length <= maxLength) return value
  return `${value.slice(0, Math.max(0, maxLength - 1))}…`
}

function formatItem(item: StatusItem, data: Record<string, string | number>): string {
  let format = item.format ?? ""
  for (const [key, value] of Object.entries(data)) {
    format = format.replaceAll(`{${key}}`, String(value))
  }
  return truncate(format, item.maxLength)
}

async function commandOutput(command: string, directory: string): Promise<string> {
  try {
    const { stdout } = await execAsync(command, { cwd: directory, timeout: 5000 })
    return stdout.trim()
  } catch {
    return ""
  }
}

async function collectItem(item: StatusItem, directory: string): Promise<PanelItem[]> {
  switch (item.type) {
    case "git-branch": {
      const branch = await commandOutput("git branch --show-current", directory)
      return branch ? [{ kind: "text", value: formatItem(item, { branch }) }] : []
    }
    case "git-diff": {
      const output = await commandOutput("git diff --numstat", directory)
      let added = 0
      let deleted = 0
      for (const line of output.split("\n").filter(Boolean)) {
        const [addedText, deletedText] = line.split("\t")
        added += Number.parseInt(addedText, 10) || 0
        deleted += Number.parseInt(deletedText, 10) || 0
      }
      return added || deleted ? [{ kind: "text", value: formatItem(item, { added, deleted }) }] : []
    }
    case "openspec": {
      try {
        const script = join(__dirname, "..", "scripts", "openspec-status.sh")
        if (existsSync(script)) {
          const { stdout } = await execFileAsync("bash", [script, "--all"], { cwd: directory, timeout: 5000 })
          const lines = stdout
            .trim()
            .split("\n")
            .map((line) => line.trim())
            .filter((line) => line && !line.includes("no active change"))
          if (lines.length === 0) return []
          return lines.map((status) => {
            const parts = formatItem(item, { status }).split("│").map((part) => part.trim()).filter(Boolean)
            return { kind: "openspec" as const, title: parts[0], details: parts.slice(1) }
          })
        }
      } catch {}
      return []
    }
    case "custom": {
      const output = item.command ? await commandOutput(item.command, directory) : ""
      return output ? [{ kind: "text", value: formatItem(item, { output }) }] : []
    }
  }
}

function CollapseHeader(props: {
  expanded: () => boolean
  label: string
  color: any
  bold?: boolean
  onToggle: () => void
}) {
  return (
    <box
      flexDirection="row"
      gap={1}
      width="100%"
      onMouseDown={(event: any) => {
        event?.stopPropagation?.()
        props.onToggle()
      }}
    >
      <text fg={props.color} selectable={false}>
        {props.expanded() ? "▼" : "▶"}
      </text>
      <text fg={props.color} selectable={false}>
        {props.bold ? <b>{props.label}</b> : props.label}
      </text>
    </box>
  )
}

function OpenSpecItem(props: {
  item: OpenSpecPanelItem
  context: any
  expanded: () => boolean
  onToggle: () => void
}) {
  return (
    <box flexDirection="column" width="100%">
      <CollapseHeader
        expanded={props.expanded}
        label={props.item.title}
        color={props.context.theme.text.base}
        onToggle={props.onToggle}
      />
      <Show when={props.expanded() && props.item.details.length > 0}>
        <box flexDirection="column" paddingLeft={1} width="100%">
          <For each={props.item.details}>
            {(detail) => <text fg={props.context.theme.text.muted}>{detail}</text>}
          </For>
        </box>
      </Show>
    </box>
  )
}

export default Plugin.define({
  id: "opencode-statusline",
  setup(context) {
    const config = loadConfig()
    const [panel, setPanel] = createSignal<PanelState>({ items: [] })
    const [revision, setRevision] = createSignal(0)
    const [sidebarExpanded, setSidebarExpanded] = createSignal(true)
    const [openSpecExpanded, setOpenSpecExpanded] = createSignal<Record<string, boolean>>({})

    let pending: ReturnType<typeof setTimeout> | undefined
    let refreshing = false

    const toggleSidebar = () => {
      setSidebarExpanded(!sidebarExpanded())
    }

    const isOpenSpecExpanded = (title: string) => openSpecExpanded()[title] === true
    const toggleOpenSpec = (title: string) => {
      setOpenSpecExpanded({ ...openSpecExpanded(), [title]: !isOpenSpecExpanded(title) })
    }

    const getDirectory = (sessionID?: string) => {
      if (sessionID) {
        try {
          const sess = context.data.session.get(sessionID)
          if (sess?.location?.directory) {
            return sess.location.directory
          }
        } catch {}
      }
      return context.location?.directory ?? context.data.location.default().directory
    }

    const refresh = async (targetDir?: string) => {
      if (refreshing) return
      refreshing = true
      try {
        const dir = targetDir ?? getDirectory()
        const items = (await Promise.all(config.items.map((item) => collectItem(item, dir)))).flat()
        setPanel({ items, updatedAt: new Date() })
      } finally {
        refreshing = false
        setRevision((v) => v + 1)
      }
    }

    const scheduleRefresh = () => {
      if (pending) return
      pending = setTimeout(() => {
        pending = undefined
        void refresh()
      }, config.refreshInterval)
    }

    const stopListen = context.data.listen(() => scheduleRefresh())
    const interval = setInterval(scheduleRefresh, config.periodicInterval)

    void refresh()

    const getSessionStatus = (sessionID?: string) => {
      if (!sessionID) return "idle"
      revision()
      try {
        const st = context.data.session.status(sessionID) as any
        if (typeof st === "string") return st
        if (st && typeof st === "object" && typeof st.type === "string") return st.type
      } catch {}
      return "idle"
    }

    const getTodos = (sessionID?: string) => {
      if (!sessionID) return []
      revision()
      try {
        const messages = context.data.session.message.list(sessionID) ?? []
        for (let i = messages.length - 1; i >= 0; i--) {
          const msg = messages[i]
          if (msg.type === "assistant" && Array.isArray(msg.content)) {
            for (let j = msg.content.length - 1; j >= 0; j--) {
              const part = msg.content[j]
              if (part.type === "tool" && part.name === "todowrite" && part.state?.input?.todos) {
                return Array.isArray(part.state.input.todos) ? part.state.input.todos : []
              }
            }
          }
        }
      } catch {}
      return []
    }

    context.ui.slot({
      append: "sidebar.content",
      render: (slotProps: { sessionID?: string }) => {
        const sessionID = slotProps?.sessionID
        const sessionStatus = () => getSessionStatus(sessionID)
        const todos = () => getTodos(sessionID)
        const completedTodos = () => todos().filter((t: any) => t.status === "completed").length
        const currentDir = () => getDirectory(sessionID)
        const dirName = () => basename(currentDir())

        return (
          <box
            flexDirection="column"
            width="100%"
            borderStyle="rounded"
            borderColor={context.theme.border?.base ?? context.theme.text?.muted}
            paddingLeft={1}
            paddingRight={1}
          >
            <CollapseHeader
              expanded={sidebarExpanded}
              label={`Status · ${dirName()}`}
              color={context.theme.text.base}
              bold
              onToggle={toggleSidebar}
            />
            <Show when={sidebarExpanded()}>
              <box flexDirection="column" width="100%">
                <Show when={sessionID}>
                  <text
                    fg={
                      sessionStatus() === "running" || sessionStatus() === "busy"
                        ? context.theme.text.feedback.warning.base
                        : context.theme.text.muted
                    }
                  >
                    ● Session {sessionStatus()}
                  </text>
                </Show>
                <For each={panel().items}>
                  {(item) =>
                    item.kind === "openspec" ? (
                      <OpenSpecItem
                        item={item}
                        context={context}
                        expanded={() => isOpenSpecExpanded(item.title)}
                        onToggle={() => toggleOpenSpec(item.title)}
                      />
                    ) : (
                      <text fg={context.theme.text.base}>{item.value}</text>
                    )
                  }
                </For>
                <Show when={todos().length > 0}>
                  <text fg={context.theme.text.muted}>
                    ✓ Tasks {completedTodos()}/{todos().length}
                  </text>
                </Show>
                <box
                  width="100%"
                  onMouseDown={(event: any) => {
                    event?.stopPropagation?.()
                    void refresh(currentDir())
                  }}
                >
                  <text fg={context.theme.text.muted} selectable={false}>
                    ↻ Refresh {panel().updatedAt?.toLocaleTimeString() ?? "…"}
                  </text>
                </box>
              </box>
            </Show>
          </box>
        )
      },
    })

    return () => {
      if (pending) clearTimeout(pending)
      clearInterval(interval)
      stopListen()
    }
  },
})
