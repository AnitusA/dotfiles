import { Plugin } from "@opencode/plugin"
import { spawn } from "node:child_process"
import { homedir } from "node:os"
import { basename } from "node:path"

const NOTIFY = `${homedir()}/.local/bin/agent-notify`

// Fire and forget: a notification must never delay or break the agent.
function notify(message: string) {
  try {
    spawn(NOTIFY, ["OpenCode", message, "󰚩"], {
      detached: true,
      stdio: "ignore",
    }).unref()
  } catch {}
}

export default Plugin.define({
  id: "agent-notify",
  async setup(ctx) {
    const controller = new AbortController()

    void (async () => {
      try {
        for await (const event of ctx.event.subscribe({
          types: ["session.idle"],
          signal: controller.signal,
        })) {
          const sessionID = event.properties.sessionID
          let title = basename(ctx.location.directory)

          try {
            const session = await ctx.session.get({ sessionID })
            // Child sessions are subagents; only notify for the main session.
            if (session?.parentID) continue
            if (session?.title) title = session.title
          } catch {}

          notify(title)
        }
      } catch {
        // Stream ends when the plugin unloads.
      }
    })()

    return () => controller.abort()
  },
})
