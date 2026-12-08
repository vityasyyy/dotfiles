import assert from "node:assert/strict";
import test from "node:test";

import plugin, {
  budgetFor,
  budgetWarning,
  laneFromMessages,
  roleFromSystem,
} from "../../opencode/.config/opencode/plugins/context-rollover.js";

const system = (text) => [{ type: "text", text }];
const message = (text) => [{ role: "user", content: [{ type: "text", text }] }];

test("detects the agent role from the system prompt", () => {
  assert.equal(roleFromSystem(system("You are the independent reviewer. You measure.")), "review");
  assert.equal(roleFromSystem(system("You are the default coding agent.")), "build");
  assert.equal(roleFromSystem(system("You explore the codebase for the parent agent.")), "explore");
  assert.equal(roleFromSystem(system("You are a bounded subagent.")), "unknown");
  assert.equal(roleFromSystem("You are the independent reviewer."), "review");
  assert.equal(roleFromSystem(undefined), "unknown");
});

test("detects the lane from the last labeled message", () => {
  assert.equal(laneFromMessages(message("Lane: high-impact")), "high-impact");
  assert.equal(laneFromMessages(message("Lane: trivial")), "trivial");
  assert.equal(laneFromMessages(message("Lane: standard")), "standard");
  assert.equal(
    laneFromMessages([
      { role: "user", content: "Lane: trivial" },
      { role: "user", content: [{ type: "text", text: "Lane: high-impact" }] },
    ]),
    "high-impact",
  );
  assert.equal(laneFromMessages(message("no lane here")), "standard");
  assert.equal(laneFromMessages(undefined), "standard");
});

test("budgets scale by role and lane and cap at 80% of model window", () => {
  assert.equal(budgetFor("build", "trivial"), 200000);
  assert.equal(budgetFor("review", "trivial"), 0);
  assert.equal(budgetFor("explore", "trivial"), 100000);
  assert.equal(budgetFor("build", "standard"), 600000);
  assert.equal(budgetFor("review", "standard"), 300000);
  assert.equal(budgetFor("explore", "standard"), 250000);
  assert.equal(budgetFor("build", "high-impact"), 800000);
  assert.equal(budgetFor("review", "high-impact"), 400000);
  assert.equal(budgetFor("explore", "high-impact"), 400000);
  assert.equal(budgetFor("unknown", "standard"), 600000);
  assert.equal(budgetFor("build", "nonsense"), 600000);

  // Cap at 80% of the model context window when smaller than the lane budget.
  assert.equal(budgetFor("build", "high-impact", 1000000), 800000);
  assert.equal(budgetFor("build", "standard", 1000000), 600000);
  assert.equal(budgetFor("build", "standard", 400000), 320000);
  assert.equal(budgetFor("build", "high-impact", 400000), 320000);
  assert.equal(budgetFor("review", "trivial", 400000), 0);
});

test("warnings fire at 60, 80, and 100 percent", () => {
  assert.equal(budgetWarning(0.59, "build", "standard"), null);
  assert.equal(budgetWarning(-1, "build", "standard"), null);
  assert.equal(budgetWarning(Number.NaN, "build", "standard"), null);

  const checkpoint = budgetWarning(0.6, "build", "standard");
  assert.equal(checkpoint.level, 0.6);
  assert.match(checkpoint.text, /ledger/i);

  const retrieve = budgetWarning(0.8, "build", "high-impact");
  assert.equal(retrieve.level, 0.8);
  assert.match(retrieve.text, /index|retrieve/i);

  const stop = budgetWarning(1, "review", "high-impact");
  assert.equal(stop.level, 1);
  assert.match(stop.text, /handoff|stop/i);
});

test("the hook injects a budget warning and never throws", async () => {
  let handler
  const ctx = {
    model: {
      list: async () => [
        {
          providerID: "opencode-go",
          id: "deepseek-v4.1-flash",
          limit: { context: 1000000 },
        },
        {
          providerID: "openai",
          id: "gpt-5.4",
          limit: { context: 400000 },
        },
      ],
    },
    session: {
      hook: async (_name, fn) => {
        handler = fn
      },
    },
  };

  await plugin.setup(ctx);

  const event = {
    sessionID: "session-budget",
    model: { providerID: "opencode-go", id: "deepseek-v4.1-flash" },
    system: [{ type: "text", text: "You are the default coding agent." }],
    messages: [
      { role: "user", content: [{ type: "text", text: "Lane: standard" }] },
    ],
    tools: {},
  };
  // ~370k tokens against the 600k standard build budget (>60%).
  event.messages.push({ role: "user", content: "x".repeat(1480000) });

  await handler(event);
  assert.ok(
    event.system.some((part) => part.text?.includes("[context-budget]") && part.text?.includes("600000 tokens")),
    "budget warning was not injected for 600k standard budget",
  );

  const smallWindowEvent = {
    sessionID: "session-capped",
    model: { providerID: "openai", id: "gpt-5.4" },
    system: [{ type: "text", text: "You are the default coding agent." }],
    messages: [
      { role: "user", content: [{ type: "text", text: "Lane: high-impact" }] },
      // ~200k tokens against the 320k capped budget (80% of 400k, >60%).
      { role: "user", content: "x".repeat(800000) },
    ],
    tools: {},
  };
  await handler(smallWindowEvent);
  assert.ok(
    smallWindowEvent.system.some((part) => part.text?.includes("[context-budget]") && part.text?.includes("320000 tokens")),
    "capped budget warning was not injected for 400k model window",
  );

  // At 100% of a capped budget (80% of 400k = 320k), only [context-budget]
  // should fire — not the contradictory 80% [context-rollover] "Continue" note.
  const atCapEvent = {
    sessionID: "session-at-cap",
    model: { providerID: "openai", id: "gpt-5.4" },
    system: [{ type: "text", text: "You are the default coding agent." }],
    messages: [
      { role: "user", content: [{ type: "text", text: "Lane: high-impact" }] },
      { role: "user", content: "x".repeat(1280000) },
    ],
    tools: {},
  };
  await handler(atCapEvent);
  assert.ok(
    atCapEvent.system.some((part) => part.text?.includes("[context-budget]") && part.text?.includes("handoff now")),
    "100% budget stop warning was not injected at cap",
  );
  assert.equal(
    atCapEvent.system.some((part) => part.text?.includes("[context-rollover]")),
    false,
    "contradictory 80% window note should be suppressed when budget stop fires",
  );

  // If ctx.model.list() rejects, lane-budget warnings still fire uncapped.
  let fallbackHandler;
  await plugin.setup({
    model: { list: async () => { throw new Error("provider down"); } },
    session: { hook: async (_name, fn) => { fallbackHandler = fn; } },
  });
  const fallbackEvent = {
    sessionID: "session-model-error",
    model: { providerID: "opencode-go", id: "deepseek-v4.1-flash" },
    system: [{ type: "text", text: "You are the default coding agent." }],
    messages: [
      { role: "user", content: [{ type: "text", text: "Lane: standard" }] },
      { role: "user", content: "x".repeat(1480000) },
    ],
    tools: {},
  };
  await fallbackHandler(fallbackEvent);
  assert.ok(
    fallbackEvent.system.some((part) => part.text?.includes("[context-budget]") && part.text?.includes("600000 tokens")),
    "budget warning should still fire when model lookup fails",
  );

  await assert.doesNotReject(() => handler(null));
  await assert.doesNotReject(() => handler({}));
});
