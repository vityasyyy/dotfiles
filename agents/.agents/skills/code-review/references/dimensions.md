# Code Review Dimensions and Seam Checks

Detailed checklists for each dimension in [`SKILL.md`](../SKILL.md#review-order).
Load this reference on `full` reviews or when checking a specific risk surface.

## Integration and Render Contract

A diff can pass every isolated test and still fail at the seams below. Check
each seam the change touches:

- **Composition:** middleware, limiters, routers, listeners, and schedulers are
  order- and mount-sensitive. Count executions per real request at the
  production topology; do not infer from a router mounted alone. A request that
  consumes N limiter slots for one action is a defect.
- **Field survival:** list every field the downstream consumer reads, then
  follow each one through unwrap, allowlist, normalize, and render. A fixture
  that omits a consumed field cannot catch its loss; assert the field after
  every transform.
- **Exact render unit:** UI assertions name the concrete row, pair, label,
  value, and tone class (for example, `Approved date: <ISO date>`). A
  panel-wide substring that another element can satisfy is a change detector,
  not a test.
- **UI copy and chrome:** a diff that changes visible UI carries an
  `unslop-ui` verdict and table in its evidence. Missing evidence, or a
  surviving tell the skill names (eyebrows, decorative badges or dots, edge
  stripes, botsplaining captions), is a finding.
- **Rendered external references:** every external reference in a rendered
  deploy manifest — IAM role ARNs, images and registries, hostnames and DNS,
  Services named in env vars, secrets, config or Parameter Store paths — is
  proven to exist (rendered output, registry/API lookup, or owning repo) or
  listed as an open question in the PR body. A chart default or a working
  sibling app is not proof; an isolated test with a stub upstream does not
  exercise the referenced Service.
- **Status matrix:** every provider or lifecycle state maps to a tested
  user-visible label, tone, icon, and next action. Include non-success states;
  a default branch is behavior and needs a case.
- **Matcher parity:** a path or key filter (log redaction, auth skip,
  limiter allowlist) matches every form the router or parser accepts: case,
  trailing slash, encoding. Test a variant that differs only in case.
- **Deadline budget:** sum the server's sequential downstream timeouts at
  their configured maximums. One end-to-end server deadline must bound that
  sum, and every client must wait longer than it; otherwise the client aborts
  before the server answers.
- **Untrusted-key lookup:** a table indexed by external input must not resolve
  inherited keys (JS: `Map` or `Object.hasOwn`). Test the fallback with
  `constructor` and `__proto__`.
- **Validation parity:** the client accepts exactly what the server accepts.
  A server rejection of one item must not fail the whole batch or discard the
  user's edits.
- **Context across awaits:** every await that can outlive a user context
  switch (ticket, tab, account) re-checks the context captured at start,
  including handoffs from one flow into another.
- **No silent loss:** every item reaches a user-actionable terminal state on
  every termination path (done, error, dropped stream, timeout, abort). Every
  cap or truncation is reported with its own reason; never drop or mislabel
  input silently.

Reject a claim of "tested" when the evidence is only a coverage percentage, a
whole-container text match, or a per-router test for app-level composition.
Report code or tests that exist only to satisfy a coverage threshold as a
finding ([`testing`](../../testing/SKILL.md#coverage)).
Report a test hook in production code as a finding even when the PR calls it
a testability boundary: `run`/`runWith` wrappers, reassigned package-level
function variables, options or constructor variants only tests call, and
"for tests" comments
([hook shapes](../../testing/SKILL.md#production-code-reads-as-if-tests-did-not-exist)).

## Correctness

Check:
- invariants;
- edge cases;
- null/empty values;
- state transitions;
- off-by-one behavior;
- ordering;
- race conditions;
- incorrect assumptions;
- API contract compatibility.

## Error and Failure Review

For each external operation:
- timeout?
- error propagation?
- retry policy?
- retry safety?
- idempotency?
- partial failure?
- cancellation?
- resource cleanup?

Check process-level failures:
- panic/crash;
- OOM;
- graceful shutdown;
- connection pool exhaustion;
- file descriptor exhaustion.

Check infrastructure-level assumptions:
- what if the host dies?
- what if DNS fails?
- what if a dependency is unavailable?
- what if storage is full?

## Database

Check:
- transaction boundary;
- atomicity;
- isolation requirements;
- locks;
- race conditions;
- indexes;
- N+1 queries;
- unbounded queries;
- pagination;
- migration safety;
- backward compatibility;
- rollback strategy;
- duplicate writes;
- idempotency.

For destructive migrations, require a clear recovery strategy.

## Security

Check:
- authentication;
- authorization;
- tenant/resource isolation;
- input validation;
- output encoding;
- SQL/command/template injection;
- SSRF;
- CSRF;
- path traversal;
- secret handling;
- sensitive logging;
- insecure dependencies;
- unsafe defaults;
- rate limiting where necessary.

Never assume authenticated means authorized.

## Observability

Determine whether the change needs:
- structured logs;
- metrics;
- traces;
- alerts.

Avoid noisy alerts.

A normal client error should generally not page an engineer. Repeated infrastructure failures, crashes, integrity violations, and availability-impacting conditions should be observable and alertable.

## Concurrency

Look for:
- shared mutable state;
- race conditions;
- duplicate task owners;
- double processing;
- deadlocks;
- lock contention;
- non-atomic check-then-act sequences;
- unsafe retries.

## Maintainability

Check:
- cohesion;
- coupling;
- naming;
- abstraction quality;
- duplication;
- dependency direction;
- testability;
- complexity;
- unnecessary indirection.

Prefer a simple correct abstraction over a generic framework.

## Performance

Look for concrete issues, not hypothetical micro-optimizations.

Pay attention to:
- N+1;
- O(n²) accidental behavior;
- unbounded memory;
- unnecessary serialization;
- excessive network round trips;
- blocking operations;
- missing indexes;
- uncontrolled concurrency.

## Testing

Require tests for:
- new behavior;
- important failure paths;
- regression cases;
- security-sensitive behavior;
- data integrity;
- concurrency-sensitive behavior where applicable.

Reject tests that merely assert implementation details without protecting behavior.

Check the `testing` finalize audit evidence block; do not repeat the audit.
Its absence on a code change is a finding. Spot-check one recorded mutation by
reading the test that claims to catch it; never mutate the tree to confirm it.
A low-signal, redundant, or flaky test in the diff is a finding.
