// Warn before the hard context limit: 80% is a plan checkpoint, 90% is the
// handoff fallback when automatic compaction did not free room.
// The hook must never throw: it runs inside the model request path.
// Editing this file requires `opencode service restart`: the runtime watcher
// cannot import a symlinked plugin file and logs a failed-load warning.
const WARN_LEVELS = [0.8, 0.9]
const CHARS_PER_TOKEN = 4
const BUDGETS = {
  trivial: {
    worker: 24000,
    lead: 48000,
    build: 24000,
    review: 0,
    explore: 24000,
    unknown: 24000,
  },
  standard: {
    worker: 96000,
    review: 64000,
    lead: 128000,
    build: 96000,
    explore: 96000,
    unknown: 96000,
  },
  "high-impact": {
    worker: 160000,
    review: 96000,
    lead: 192000,
    build: 160000,
    explore: 160000,
    unknown: 160000,
  },
}

function estimateTokens(event) {
  try {
    const chars =
      JSON.stringify(event.messages ?? []).length +
      JSON.stringify(event.system ?? []).length +
      JSON.stringify(event.tools ?? {}).length
    return Math.ceil(chars / CHARS_PER_TOKEN)
  } catch {
    return 0
  }
}

function systemText(system) {
  if (typeof system === "string") {
    return system
  }
  if (!Array.isArray(system)) {
    return ""
  }
  return system
    .map((part) => (typeof part === "string" ? part : (part?.text ?? "")))
    .join("\n")
}

function messageText(messages) {
  if (!Array.isArray(messages)) {
    return ""
  }
  return messages
    .map((message) => {
      if (typeof message === "string") {
        return message
      }
      const content = message?.content
      if (typeof content === "string") {
        return content
      }
      if (!Array.isArray(content)) {
        return ""
      }
      return content
        .map((part) => (typeof part === "string" ? part : (part?.text ?? "")))
        .join("\n")
    })
    .join("\n")
}

export function roleFromSystem(system) {
  const text = systemText(system).toLowerCase()
  if (text.includes("you are the lead agent")) {
    return "lead"
  }
  if (text.includes("you are a herd worker")) {
    return "worker"
  }
  if (text.includes("you are the independent reviewer")) {
    return "review"
  }
  if (text.includes("you are the default coding agent")) {
    return "build"
  }
  if (text.includes("explore the codebase for the parent agent")) {
    return "explore"
  }
  return "unknown"
}

export function laneFromMessages(messages) {
  const text = messageText(messages)
  const matches = [...text.matchAll(/\bLane:\s*(trivial|standard|high-impact)\b/gi)]
  return matches.at(-1)?.[1]?.toLowerCase() ?? "standard"
}

export function budgetFor(role, lane) {
  const selected = BUDGETS[lane] ? lane : "standard"
  return BUDGETS[selected][role] ?? BUDGETS[selected].unknown
}

export function budgetWarning(ratio, role, lane) {
  if (!Number.isFinite(ratio) || ratio < 0.6) {
    return null
  }
  const budget = budgetFor(role, lane)
  const percent = Math.round(ratio * 100)
  if (ratio >= 1) {
    return {
      level: 1,
      text: `[context-budget] ${role} is at ${percent}% of its ${lane} budget (${budget} tokens). Stop starting new work; write the ledger and handoff now.`,
    }
  }
  if (ratio >= 0.8) {
    return {
      level: 0.8,
      text: `[context-budget] ${role} is at ${percent}% of its ${lane} budget (${budget} tokens). Retrieve only specific files with agent-index; compact or hand off at the next boundary; do not carry full history.`,
    }
  }
  return {
    level: 0.6,
    text: `[context-budget] ${role} is at ${percent}% of its ${lane} budget (${budget} tokens). Checkpoint: update the ledger with decisions, files, commands, and next; drop dead ends.`,
  }
}

export default {
  id: "context-rollover",
  async setup(ctx) {
    const limits = new Map()
    const warned = new Map()
    const budgetWarned = new Map()
    const reported = new Set()
    console.error("[context-rollover] loaded")

    const contextLimit = async (model) => {
      const key = `${model.providerID}/${model.id}`
      if (limits.has(key)) {
        return limits.get(key)
      }
      // ctx.model is the client API: list() resolves to { location, data: ModelInfo[] }.
      const result = await ctx.model.list()
      const models = Array.isArray(result) ? result : (result?.data ?? [])
      const found = models.find(
        (candidate) =>
          candidate.providerID === model.providerID && candidate.id === model.id,
      )
      const limit = found?.limit?.context
      // Only cache hits, so a model that appears after a provider reload is picked up.
      if (limit) {
        limits.set(key, limit)
      }
      return limit
    }

    await ctx.session.hook("context", async (event) => {
      try {
        if (!event?.sessionID || !Array.isArray(event.system)) {
          return
        }

        const role = roleFromSystem(event.system)
        const lane = laneFromMessages(event.messages)
        const budget = budgetFor(role, lane)
        const budgetRatio = budget > 0 ? estimateTokens(event) / budget : 0
        const budgetNote = budgetWarning(budgetRatio, role, lane)
        if (budgetNote) {
          const previousBudget = budgetWarned.get(event.sessionID) ?? 0
          if (budgetNote.level > previousBudget) {
            budgetWarned.set(event.sessionID, budgetNote.level)
            event.system.push({ type: "text", text: budgetNote.text })
          }
        } else {
          budgetWarned.delete(event.sessionID)
        }

        const model = event?.model
        if (!model?.providerID || !model?.id) {
          return
        }
        const limit = await contextLimit(model)
        if (!limit) {
          return
        }

        const ratio = estimateTokens(event) / limit
        const level =
          [...WARN_LEVELS].reverse().find((value) => ratio >= value) ?? 0
        if (!level) {
          warned.delete(event.sessionID)
          return
        }

        const previous = warned.get(event.sessionID) ?? 0
        if (level <= previous) {
          return
        }
        warned.set(event.sessionID, level)

        const text =
          level >= 0.9
            ? `[context-rollover] Context use is about ${Math.round(ratio * 100)}% of the ${limit}-token model window. Automatic compaction has not freed room. Load the "handoff" skill now, write the handoff, then run ~/.agents/skills/handoff/scripts/session-handoff start --handoff <path>. Tell the user the successor session id and title. Do not start new work in this session.`
            : `[context-rollover] Context use is about ${Math.round(ratio * 100)}% of the ${limit}-token model window. Update the task plan with decisions, files, commands, and next; if it lives only in chat, persist it with ~/.agents/skills/memory/scripts/mem plan --task "<task>". Continue this session unless the task is at a boundary or the user asks; automatic compaction handles within-task overflow.`

        event.system.push({ type: "text", text })
      } catch (error) {
        // A broken warning must not fail the model request.
        if (!reported.has(event?.sessionID)) {
          reported.add(event?.sessionID)
          console.error("[context-rollover] warning skipped", error)
        }
      }
    })
  },
}
