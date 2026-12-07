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

test("budgets scale by role and lane", () => {
  assert.equal(budgetFor("build", "trivial"), 48000);
  assert.equal(budgetFor("review", "trivial"), 0);
  assert.equal(budgetFor("build", "standard"), 128000);
  assert.equal(budgetFor("review", "standard"), 64000);
  assert.equal(budgetFor("explore", "standard"), 96000);
  assert.equal(budgetFor("build", "high-impact"), 192000);
  assert.equal(budgetFor("review", "high-impact"), 96000);
  assert.equal(budgetFor("explore", "high-impact"), 160000);
  assert.equal(budgetFor("unknown", "standard"), 128000);
  assert.equal(budgetFor("build", "nonsense"), 128000);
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
  // ~80k tokens against the 128k standard build budget.
  event.messages.push({ role: "user", content: "x".repeat(320000) });

  await handler(event);
  assert.ok(
    event.system.some((part) => part.text?.includes("[context-budget]")),
    "budget warning was not injected",
  );

  await assert.doesNotReject(() => handler(null));
  await assert.doesNotReject(() => handler({}));
});
