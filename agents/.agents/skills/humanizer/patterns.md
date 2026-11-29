# English prose patterns

## AI tells

1. **Rule of three.** Before: "Fast, reliable, and easy to use." After:
   "Returns results in under a second."
2. **Em dash overuse.** Before: "The build failed — again — and the cache —
   which we just fixed — was stale." After: "The build failed again. The cache
   we just fixed was stale."
3. **Negative parallelism.** Before: "It's not just a cache; it's a reliability
   layer." After: "The cache also absorbs traffic spikes."
4. **Inflated verbs.** Before: "The dashboard serves as a hub that underscores
   progress." After: "The dashboard shows each team's progress."
5. **Promotional adjectives.** Before: "A robust, seamless, world-class
   platform." After: "A platform that retries failed jobs and logs every
   request."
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
11. **"It is important to note that".** Before: "It is important to note that
    the cache is cleared on restart." After: "Restarting clears the cache."
12. **"In order to".** Before: "In order to deploy, run the script." After:
    "To deploy, run the script."
13. **"Due to the fact that".** Before: "The job failed due to the fact that
    the token expired." After: "The job failed because the token expired."
14. **"A wide range of" / "a variety of".** Before: "The tool supports a wide
    range of formats." After: "The tool reads JSON, YAML, and TOML."
15. **"Leverage" / "utilize" / "harness".** Before: "Utilize the cache to
    leverage faster reads." After: "Use the cache for faster reads."
16. **"Delve into" / "dive deep".** Before: "Let's delve into the retry
    logic." After: "The retry logic runs three times with exponential backoff."
17. **"Navigate the landscape" / "in the realm of".** Before: "In the realm of
    observability, teams navigate a complex landscape." After: "Teams collect
    traces, metrics, and logs."
18. **False range.** Before: "From beginners to experts, everyone can use it."
    After: "It works for a first script and for a production job."
19. **"Whether you're a ... or a ...".** Before: "Whether you're a developer or
    a manager, you'll love it." After: "Developers use it to ship; managers use
    the dashboard."
20. **"At the end of the day".** Before: "At the end of the day, the cache is
    the bottleneck." After: "The cache is the bottleneck."

## Fact traps

- **Number.** Source: 4.2 s gap, 5 s poll. Wrong: "close to half of the
  five-second interval". Right: "close to the five-second interval".
- **Mechanism.** Sumber: prosedur imperatif otomatis. Salah: "operator
  mengetik perintah". Benar: "pemeriksa otomatis menjalankan runbook".

Style edits must not change numbers, mechanisms, or claims.

## Plain chat

| Cut | Replace with |
|---|---|
| "Great question!" | The answer. |
| "Certainly!" / "Sure thing!" | The answer. |
| "I'd be happy to help." | The answer, or a specific question. |
| "That's a great point." | Agreement plus the next fact. |
| "Let me know if you need anything else." | Nothing, unless a next step is real. |
| "Hope this helps!" | Nothing. |
| "Feel free to reach out." | Nothing, or one concrete contact path. |
| "I apologize for the confusion." | "You're right; the flag is `--force`." |
| "As an AI language model..." | Nothing. |
| "It might potentially be possible that..." | "This may..." |
| "I think that perhaps we could..." | "We could..." |

Keep chat replies to one screen. Use three bullets at most unless the user
asks for a list. If the answer needs more than a screen, ask first.

## Plain docs

- **Active voice.** "The config is read by the loader." → "The loader reads the
  config."
- **Concrete subjects.** "There is a need for validation." → "The API validates
  input."
- **Short paragraphs.** Three to five sentences. One topic each.
- **State the note.** "It is important to note that..." → the note itself.
- **Cut the padding.** "In order to" → "to"; "prior to" → "before"; "utilize" →
  "use"; "facilitate" → "help"; "a number of" → "several"; "is able to" →
  "can"; "due to the fact that" → "because".
- **Define jargon once.** Use the same term after that.
- **Keep caveats and citations.** Plain prose is not less precise prose.

## Register traps

| Register | AI-sounding | Human |
|---|---|---|
| Chat | "I would like to inform you that the deployment has completed successfully." | "Deployed. It's live." |
| Doc | "It is imperative that operators ensure that the configuration is validated prior to deployment." | "Operators must validate the config before deployment." |
| Essay | "In today's rapidly evolving digital landscape, software teams must navigate unprecedented complexity." | "Software teams now deploy daily, often across dozens of services." |
| Slide | "Our robust, seamless platform empowers teams to unlock their full potential." | "Teams ship in minutes, not days." |
