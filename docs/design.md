# Design

The [README](../README.md) is the single source of truth. Invariants:

- The repo carries config only: no secrets, UIDs, ACL state, or auth.
- `/opt/homebrew` may be single-user or shared;
  [`scripts/brew-share.sh`](../scripts/brew-share.sh) detects and repairs the
  shared case.
- Each profile has its own `$HOME`, clone, caches, Neovim plugin data, and auth.
- Brew owns every managed CLI/GUI tool except Claude Code while its cask is
  broken; [Brewfile](../Brewfile) is the tool spec.
