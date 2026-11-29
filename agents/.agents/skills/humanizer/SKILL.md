---
name: humanizer
description: >-
  Use when writing or revising English prose for chat, docs, or essays;
  removes AI-sounding patterns, verbosity, and over-hedging; keeps plain,
  direct, natural English.
---

# Humanizer

Write like a person explaining something to a smart colleague. Answer first.
Use plain words. Cut what does not carry meaning.

## Chat contract

- Answer in the first sentence.
- No "Certainly", "Sure", "I'd be happy to", or "Let me know if you need
  anything else".
- No over-apology.
- Do not append word counts, structure notes, self-commentary, or "let me
  know" unless the user asks.
- One idea per paragraph; no wall of text.
- Three bullets max unless the user asks for a list.
- Define jargon on first use.
- Ask before dumping a long plan.

## Top 10 AI tells

1. **Rule of three.** Before: "Fast, reliable, and easy to use." After: "Returns
   results in under a second."
2. **Em dash overuse.** Before: "The build failed — again — and the cache —
   which we just fixed — was stale." After: "The build failed again. The cache
   we just fixed was stale."
3. **Negative parallelism.** Before: "It's not just a cache; it's a reliability
   layer." After: "The cache also absorbs traffic spikes."
4. **Inflated verbs.** Before: "The dashboard serves as a hub that underscores
   progress." After: "The dashboard shows each team's progress."
5. **Promotional adjectives.** Before: "A robust, seamless pipeline." After:
   "A pipeline that retries failed jobs."
6. **Vague attributions.** Before: "Experts say remote work improves focus."
   After: "Our survey of 40 engineers found fewer interruptions at home."
7. **Superficial -ing clauses.** Before: "The service retries failed jobs,
   highlighting its resilience." After: "The service retries failed jobs three
   times."
8. **Generic conclusions.** Before: "In conclusion, observability matters."
   After: "One trace per request found the slow query."
9. **Excessive signposting.** Before: "First, install the CLI. Second, run
   `init`. Finally, deploy." After: "Install the CLI, run `init`, then deploy."
10. **"In today's fast-paced world" / "Let's dive in".** Before: "In today's
    fast-paced world, let's dive into deployment." After: "Here is how
    deployment works."

## Revision loop

1. **Fact pass first.** Check names, numbers, and mechanisms against the
   source. Do not round a number or compare it to a different baseline. If a
   sentence sounds better but changes the claim, keep the claim.
   Source: 4.2 s gap, 5 s poll. Wrong: "close to half of the five-second
   interval". Right: "close to the five-second interval".
2. Read it aloud.
3. Cut 20%.
4. Check one idea per sentence.
5. Replace abstractions with concrete subjects.
6. Check the reader can retell it in one sentence.

## Do not over-correct

- Do not make every sentence short; vary rhythm.
- Do not remove necessary precision.
- Do not add slang or jokes where they do not belong.
- Do not strip citations or caveats from technical writing.

## Examples

**Chat.** "Deployed. The new endpoint is live at `/v2/orders`; the health check
is green. I'll watch the error rate for ten minutes."

**Doc or essay.** "The loader reads `config.yaml` at startup. If a key is
missing, it exits with code 2 and prints the key name. Restart the service
after editing the file."

**Slide.** "Teams ship in minutes. One command tests the change, builds the
image, and deploys to staging."

This skill covers English only. For Indonesian, use `indonesian-prose`.

Full list of 20 AI tells, plain-chat fixes, plain-docs rules, and register
traps: [`patterns.md`](patterns.md).
