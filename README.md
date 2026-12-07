# dotfiles

Public, secrets-free macOS dev configs for a **multi-profile Mac**: one
source of truth, many independent homes, synced by git — never by file
writes across profiles. Source: [github.com/vityasyyy/dotfiles](https://github.com/vityasyyy/dotfiles).

> A new profile on a Mac that already has Homebrew goes from blank to full
> environment with `clone` + [`./install.sh`](install.sh). A truly blank Mac
> uses `clone` + [`./bootstrap.sh`](bootstrap.sh), which installs Homebrew
> first.
> Everything under `~/dotfiles` is the truth; every dotfile in `$HOME` is a
> symlink into it.

---

## 1. The big picture

```
             ┌────────────── SOURCE OF TRUTH ───────────────┐
             │  github.com/<you>/dotfiles                   │
             │  shell · git · tmux · ghostty · opencode ·   │
             │  codex · shared skills · install.sh · CI     │
             └───────┬──────────────────────────────┬───────┘
       git pull/push │                              │ git pull/push
                     ▼                              ▼
      /Users/<profile-a>/dotfiles     /Users/<profile-n>/dotfiles
        (may own brew)                  (shared or own brew)
             │ symlinks                       │ symlinks
             ▼                                ▼
      its $HOME dotfiles                its $HOME dotfiles
      (~/.zshrc → clone copy)           (~/.zshrc → clone copy)
```

*Roles, not identities:* Profile A is the account that installed Homebrew
first, if any; every other profile either shares that prefix (with the
ACL) or uses its own. Swap in your own usernames — that is the only
personalization the sharing model needs. Add as many profiles as you need.

One clone per profile, symlinks pointing **inward** to it. Sync ritual:

```
edit anywhere → git add/commit/push → git pull + ./install.sh in every profile
```

Profiles cannot write into each other's `$HOME` (filesystem boundary +
macOS ACL) — git *is* the bridge. Conflicts surface as git conflicts
before anything live is touched.

---

## 2. The three buckets

Everything in this setup is one of three things. "Why didn't X carry
over?" is always answered by the row it lands in.

| Bucket | What | Synced? |
| --- | --- | --- |
| **Config** | [`.zshrc`](zsh/.zshrc), [`.gitconfig`](git/.gitconfig), [`.tmux.conf`](tmux/.tmux.conf), Ghostty, OpenCode, Codex instructions, shared agent skills, [Brewfile](Brewfile) | Yes — repo + symlinks (the whole point) |
| **Per-profile state** | shell history, tool caches, `~/.oh-my-zsh`, `~/.config/nvim` clones | No — installed per profile by [`install.sh`](install.sh), never shared |
| **Secrets / auth** | `~/.ssh`, gh/gcloud/OpenCode/Codex tokens, `~/.kube`, sops age key | **Never** — gitignored, CI-scanned; re-auth per profile by design |

---

## 3. Homebrew across profiles and laptops

The repo does not assume a particular brew owner. Each machine detects its
own layout:

| Layout | What happens |
| --- | --- |
| One owner, no other profiles | [`scripts/brew-share.sh`](scripts/brew-share.sh) `--check` reports owner-only; no ACL needed. |
| Shared Mac, multiple admins | Run [`scripts/brew-share.sh`](scripts/brew-share.sh) `--apply` once. It backfills group write and adds an inheriting ACL for group `admin`. |
| New laptop | Clone, run [`bootstrap.sh`](bootstrap.sh) if brew is missing, then [`install.sh`](install.sh). Auth and secrets are recreated per machine. |

The ACL covers normal new kegs and lock files, but Homebrew's cask/copy
operations do not always inherit it. Re-run `--apply` after installing or
upgrading casks; `--check` reports whether repair is needed. [`install.sh`](install.sh)
only warns when the prefix is shared and not writable; it never runs `sudo`.

If a permission error still appears:

```sh
~/dotfiles/scripts/brew-share.sh --check
~/dotfiles/scripts/brew-share.sh --apply
```

The `admin` group is macOS's administrator group. The ACL does not add
anyone to it; it only gives existing admins write access to the shared
prefix. If a profile should not be able to modify brew code, do not make it
an admin, or give it its own brew prefix.

---

## 4. Auth model

Tokens are **state**, not config — they live per profile and per machine.
Running the CLI in a profile is what puts auth *in* that profile; the
browser is just a UI step and can happen anywhere.

| Context | gh token lives in | gcloud token in | ssh keys |
| --- | --- | --- | --- |
| Profile A | its `~/.config/gh` + its Keychain | its `~/.config/gcloud` | its `~/.ssh` |
| Profile B | the other `~/.config/gh` + *that* Keychain | the other `~/.config/gcloud`, etc. | the other `~/.ssh` |
| A remote box over ssh | that box's `~/.config/gh` | that box's gcloud | that box's keys |

Every new context = one auth. Device flows (browser anywhere, tool code):

```sh
gh auth login -w                          # prints a code → https://github.com/login/device
gcloud auth login --no-launch-browser     # prints URL → paste auth code back
BROWSER=echo <other-tool> login           # forces URL-print for tools that insist on a browser
```

Copy a URL out of ssh: select it, `C-Space`, `v`, `y` (see [§5](#5-tmux--ghostty-user-guide)) — it lands
on the local pasteboard.

Optional one-time copies for "exact" reproduction (not synced by design,
fine on the same physical Mac):

```sh
cp -Rp /Users/<profile-a>/.ssh ~/.ssh   # then take ownership: chown -R "$USER" ~/.ssh
# same for ~/.kube, sops age key — move via /Users/Shared
```

---

## 5. tmux & Ghostty user guide

```
Ghostty ── shell-integration zsh ── tmux (outer prefix C-Space)
              │
              └─ ssh → remote tmux (auto-detects nesting → prefix flips to C-a,
                                     status bar turns blue with "[ssh]" label)
```

| Key | Effect | Where |
| --- | --- | --- |
| `C-Space` | prefix: local tmux | always |
| `C-Space C-Space` | legacy double-press: forwards prefix to nested tmux | fallback, works everywhere |
| `C-a` | prefix: ssh-nested tmux | inside remote tmux (auto-switch via config) |
| `C-Space` inside nested | passes through — still controls the **outer** tmux | |
| `C-a C-a` | forwards `C-a` to the next-inner level | deep nesting |
| `C-Space r` | reload config | caveat: reload from a *local* pane — reloading from an ssh pane flips the outer prefix to C-a (blue bar makes it visible) |
| `C-Space [` → `v` → `y` | copy mode: select + copy-to-real-clipboard (OSC 52) | |
| `Shift + drag` | native selection bypassing tmux → copy-on-select | in tmux panes |
| `Cmd+V` | paste (works into ssh/tmux) | always |
| `Ctrl+click` on URL | opens in default browser | Ghostty |

Copy-from-ssh plumbing (why it works):

```
inner tmux y → OSC52 esc ──ssh──▶ outer tmux (set-clipboard on) ──▶ Ghostty
                              (allow-passthrough)               (clipboard-write)
                                                              → macOS pasteboard
```

Config locations that point into the repo: [`~/.tmux.conf`](tmux/.tmux.conf),
[`~/Library/Application Support/com.mitchellh.ghostty/config`](<ghostty/Library/Application Support/com.mitchellh.ghostty/config>)
(note: the file is called `config`, not `config.ghostty` — Ghostty only reads
`config`).

### AI surface (T3 Code)

T3 Code is the AI surface and harness manager: it spawns the same `claude`,
`codex`, `opencode`, and Antigravity CLIs, so the repo's agents, skills, and
permissions still apply; the task ledger stays
in `~/.local/share/agent-memory`. tmux + Ghostty stay for shell navigation and
as the fallback.

- Set **Settings → Project defaults and overrides → Default permissions** to
  **Supervised** before work. Full access runs destructive commands without
  asking; Supervised waits for approval. Projects can override the default.
- One thread per task, started with `--worktree`/`--branch` so the task, branch,
  and ledger line up. The thread link lives in task state, never in code or PRs.
- T3 Code creates the thread worktree; `git-pr-workflow` owns commits, the PR
  body, and CI. Do not add a second worktree.
- If T3 Code fails, run `opencode` in tmux with the same config.

---

## 6. Runbooks

### New profile on a Mac with Homebrew

```sh
git clone https://github.com/vityasyyy/dotfiles.git ~/dotfiles
cd ~/dotfiles && ./install.sh
gh auth login -w && gcloud auth login --no-launch-browser
```

### Blank Mac

```sh
git clone https://github.com/vityasyyy/dotfiles.git ~/dotfiles
cd ~/dotfiles && ./bootstrap.sh
```

[`bootstrap.sh`](bootstrap.sh) installs Homebrew after an explicit
confirmation, then runs [`install.sh`](install.sh). The full
[Brewfile](Brewfile) includes large casks (`mactex`, GUI apps), so the first
run takes a while.

[Brewfile](Brewfile) trust is encoded with `trusted: true` on the two
third-party formulae; no per-profile `brew trust` step is needed unless you
add a new tap or formula.

This repository is the shared source of truth for every profile. Clone it once
per profile; after that, pull the latest changes and re-run the installer:

```sh
git -C ~/dotfiles pull --ff-only
~/dotfiles/install.sh
```

To publish a config change, commit and push it from one profile, then run
those two commands in each other profile. All clones use the same GitHub
repository, while authentication and runtime state stay local to each profile.

### Weekly / any-change ritual

```sh
git -C ~/dotfiles pull && ~/dotfiles/install.sh
# + tmux reload (C-Space r) if .tmux.conf changed; new Ghostty window if it changed
```

### Verify a profile is fully healthy

```sh
./install.sh --check                     # links + brew bundle + shared-brew state
brew bundle check --no-upgrade --file=Brewfile
gh auth status && gcloud auth list
ls -la ~/.zshrc ~/.tmux.conf ~/.gitconfig    # → symlinks into ~/dotfiles
```

`--check` exits 1 until the [Brewfile](Brewfile) is fully installed; run the
migration first on an existing machine.

Skip knobs: `DOTFILES_SKIP_BREW=1`, `DOTFILES_SKIP_OHMYZSH=1`,
`DOTFILES_SKIP_P10K=1`, `DOTFILES_SKIP_NVIM=1`, `DOTFILES_SKIP_JUPYTEXT=1`.

### Make it yours

| File | Personalize |
| --- | --- |
| [`git/.gitconfig`](git/.gitconfig) | `[user]` name/email; `[includeIf]` paths if your work repos don't live in `~/work/` |
| [`agents/.agents/skills/`](agents/.agents/skills/) | Shared workflow conventions and skills used by OpenCode, Codex, Claude Code, and Antigravity |
| [`agents/.agents/AGENTS.md`](agents/.agents/AGENTS.md) | Global workflow, review gate, skill routing, memory tiers, and standing rules — one file linked into every harness |
| [`claude/.claude/`](claude/.claude/) | Claude Code permissions and subagents (`explore`, `review`, `document`, `general`) |
| [`codex/.codex/`](codex/.codex/) | Codex command guardrails (`rules/dotfiles.rules`) and the `guard-shell` hook registration (`hooks.json`) |
| [`gemini/.gemini/config/`](gemini/.gemini/config/) | Antigravity `PreToolUse` hook registration (`hooks.json`) for `guard-shell` |
| [`agents/.agents/hooks/guard-shell`](agents/.agents/hooks/guard-shell) | `PreToolUse` hook for Claude, Codex, and Antigravity (denies force/mirror/prune pushes; enforces full deny/ask guardrails in Antigravity) |
| [`install.sh`](install.sh) (`NVIM_REPO`) | your own nvim-config fork, or skip cloning (`DOTFILES_SKIP_NVIM=1`) |
| [`install.sh`](install.sh) (`DOTFILES_SKIP_JUPYTEXT=1`) | skip the `pipx install jupytext` step used for `.ipynb` rendering |
| [Brewfile](Brewfile) | add your own tools; keep `trusted: true` scoped to formulae you actually use |
| [`scripts/brew-share.sh`](scripts/brew-share.sh) | shared Mac: `--check` monthly and after cask updates; `--apply` when it reports repair |
| git remote | `fork` first, then `git remote set-url origin <your-fork-url>` in each profile's clone |

---

## 7. Troubleshooting

| Symptom | Root cause | Fix |
| --- | --- | --- |
| `Permission denied @ rb_sysopen …/locks/X.formula.lock` from non-owner profile | brew prefix files owned by the owner, no group write | `scripts/brew-share.sh --check`, then `--apply` |
| `fatal: detected dubious ownership in repository` after that chmod | git refuses group-writable repos owned by another uid | the [`.gitconfig`](git/.gitconfig) taps glob covers every tap; no per-tap edit |
| `Refusing to load formula <tap> from untrusted tap` | brew 7 formula trust | formula-level `trusted: true` in the [Brewfile](Brewfile) |
| `Could not symlink bin/minikube — target already exists` | hand-copied binary occupied `bin/`; brew keg unlinked | `brew link --overwrite minikube` |
| Ghostty theme/settings not applying | stray plain file `config.ghostty` (wrong name) instead of symlinked `config` | re-run [`./install.sh`](install.sh); never hand-edit the Application Support copy |
| Outer tmux prefix suddenly C-a with blue bar | config reloaded from an ssh pane | reload from a local pane; double-press still works meanwhile |

---

## 8. Reference

### Layout (stow-style: folder mirrors `$HOME`)

| Repo path | Installs to |
| --- | --- |
| [`zsh/.zshrc`](zsh/.zshrc), [`.p10k.zsh`](zsh/.p10k.zsh), [`.bashrc`](zsh/.bashrc), [`.profile`](zsh/.profile) | `~/…` |
| [`git/.gitconfig`](git/.gitconfig), [`git/.config/git/config-work`](git/.config/git/config-work) | `~/.gitconfig`, `~/.config/git/config-work` (work identity auto-includes for the `[includeIf]` paths you define — e.g. an org subfolder under `$HOME`) |
| [`tmux/.tmux.conf`](tmux/.tmux.conf) | `~/.tmux.conf` |
| [`opencode/.config/opencode/**`](opencode/.config/opencode/) | `~/.config/opencode/**` (config, agents, OpenCode-only skills, plugins) |
| [`agents/.agents/AGENTS.md`](agents/.agents/AGENTS.md) | `~/.agents/AGENTS.md`, linked as `~/.config/opencode/AGENTS.md`, `~/.claude/CLAUDE.md`, `~/.codex/AGENTS.md`, and `~/.gemini/config/AGENTS.md` |
| [`agents/.agents/skills/**`](agents/.agents/skills/) | `~/.agents/skills/**`, `~/.claude/skills`, `~/.gemini/config/skills`, and `~/.codex/skills/<name>` |
| [`claude/.claude/**`](claude/.claude/) | `~/.claude/settings.json` and `~/.claude/agents/*.md` |
| [`codex/.codex/**`](codex/.codex/) | `~/.codex/hooks.json` and `~/.codex/rules/dotfiles.rules` |
| [`gemini/.gemini/config/**`](gemini/.gemini/config/) | `~/.gemini/config/hooks.json` |
| [`ghostty/Library/…/com.mitchellh.ghostty/config`](<ghostty/Library/Application Support/com.mitchellh.ghostty/config>) | `~/Library/Application Support/com.mitchellh.ghostty/config` |

Meta files (not linked): [`README.md`](README.md), [Brewfile](Brewfile),
[`install.sh`](install.sh), [`bootstrap.sh`](bootstrap.sh), [`scripts/`](scripts/),
[`docs/`](docs/), [`.github/`](.github/), [`.gitignore`](.gitignore).

### [install.sh](install.sh)

Idempotent Stow-style linker (no [GNU Stow](https://www.gnu.org/software/stow/)). Backs up pre-existing
non-symlink targets to `~/.dotfiles.backup.<timestamp>/` with mode `700`;
clones oh-my-zsh / powerlevel10k / nvim before brew; runs `brew bundle`
only when `brew bundle check --no-upgrade` is unsatisfied; installs
`jupytext` via pipx when missing; respects `DOTFILES_DIR` and `HOME`
overrides (CI uses a temp `HOME`).

`--check` is a read-only health check (exit 1 when the profile is not up to
date). `--prune` is standalone: it only removes symlinks that point into the
repo but whose target was deleted. It does not link, clone, or run brew.
Backups are kept, not auto-deleted.

### Neovim (not vendored)

```sh
git clone https://github.com/<you>/nvim-config.git ~/.config/nvim
```

([`install.sh`](install.sh) clones whatever `NVIM_REPO` points at, only when
`~/.config/nvim` is missing — existing installs are never touched.)

`.ipynb` notebooks render as markdown via `jupytext.nvim` +
`render-markdown.nvim`. [`install.sh`](install.sh) installs the `jupytext` CLI
with `pipx`, and the [Brewfile](Brewfile) installs `utftex` for LaTeX math.
Keys and troubleshooting live in the nvim-config README.

```sh
pipx install jupytext   # manual equivalent
pipx upgrade jupytext   # update
```

### Brew

```sh
brew bundle --file=Brewfile                    # install
brew bundle check --no-upgrade --file=Brewfile # verify presence
brew update                                    # weekly, explicit
brew outdated && brew upgrade                  # shared Cellar — one run serves every profile
```

### Tool ownership

Brew owns every managed CLI and GUI tool except Claude Code, which stays
manual while its cask is broken. Auth and runtime state stay per profile.

| Tool | Brew entry | Update path |
| --- | --- | --- |
| OpenCode V2 | `anomalyco/tap/opencode-v2` | `brew upgrade opencode-v2` |
| Codex | `cask "codex"` | `brew upgrade --cask codex` |
| Claude Code | manual `~/.local/bin/claude` | vendor installer |
| jupytext | `pipx install jupytext` (run by [`install.sh`](install.sh)) | `pipx upgrade jupytext` |
| utftex | `brew "utftex"` | `brew upgrade utftex` |
| Antigravity | `cask "antigravity"`, `cask "antigravity-cli"` | `brew upgrade --cask ...` |
| Ghostty | `cask "ghostty"` | `brew upgrade --cask ghostty` |

Do not use self-updaters (`opencode upgrade`, npm `codex`) on the brew-owned
tools; brew is the single owner. The `claude-code` cask is omitted because its
binary hangs on macOS 26; install Claude Code manually.

### Portability across laptops

The repo carries config only. It never carries UIDs, ACL state, SSH keys,
gh/gcloud tokens, or sops keys. On a new Apple Silicon laptop:

1. Clone the repo.
2. Run [`./bootstrap.sh`](bootstrap.sh) (blank Mac) or
   [`./install.sh`](install.sh) (brew already present).
3. Re-auth per machine: `gh auth login -w`, `gcloud auth login --no-launch-browser`, SSH/sops keys as needed.
4. Run `scripts/brew-share.sh --check`; if the prefix is shared, `--apply`.

`safe.directory` uses `/opt/homebrew/Library/Taps/*`, so new taps do not need
a per-tap edit.

### Secrets policy

Never committed, never printed:
`~/.git-credentials`, `~/.config/gh/hosts.yml`,
`~/.config/opencode/antigravity-accounts.json`,
`~/.config/opencode/.figma-token`, `~/.config/sops/age/keys.txt`,
`~/.ssh/`, `~/.kube/`, `~/.docker/`, `node_modules/`, `.DS_Store`.
Covered by [`.gitignore`](.gitignore) + CI `gitleaks detect`. If unsure whether
a file holds a secret, exclude it and do not commit it.

### CI

[`.github/workflows/ci.yml`](.github/workflows/ci.yml): shellcheck and `bash -n`
for [`install.sh`](install.sh), [`bootstrap.sh`](bootstrap.sh), and
[`scripts/`](scripts/); documentation hygiene
([`scripts/check-doc-hygiene.sh`](scripts/check-doc-hygiene.sh)), its regression
test
([`scripts/tests/check-doc-hygiene.sh`](scripts/tests/check-doc-hygiene.sh)),
relative-link validation
([`scripts/check-doc-links.py`](scripts/check-doc-links.py)), and the skill
trigger matrix
([`scripts/check-skill-triggers.py`](scripts/check-skill-triggers.py)) backed
by
[`trigger-matrix.md`](agents/.agents/skills/writing-skills/trigger-matrix.md),
plus its regression test
([`scripts/tests/check-skill-triggers.sh`](scripts/tests/check-skill-triggers.sh));
gitleaks; symlink-integrity including `codex`; prune test;
[Brewfile](Brewfile) entry resolution on macOS. External clones are skipped in
the temp-HOME job. Target < ~2 min.

### Sanitization rules

- [`zsh/.zshrc`](zsh/.zshrc) uses a `KUBECONFIG` placeholder rather than a
  machine-specific Downloads path.
- [`git/.gitconfig`](git/.gitconfig) keeps `[user]` and the `osxkeychain`
  credential helper.
