#!/usr/bin/env bash
# Idempotent dotfiles installer (Stow-style, no GNU Stow dependency).
#
# Usage:
#   ./install.sh [--dry-run] [--check] [--prune] [--help]

set -euo pipefail

DOTFILES_DIR="${DOTFILES_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)}"
TARGET_HOME="${HOME}"
DRY_RUN=0
CHECK=0
PRUNE=0
CHANGES=0
TIMESTAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP_DIR="${TARGET_HOME}/.dotfiles.backup.${TIMESTAMP}"

PACKAGES=(zsh git tmux nvim opencode agents claude codex gemini ghostty)
PRUNE_ROOTS=(
  "${TARGET_HOME}/.config/nvim"
  "${TARGET_HOME}/.config/opencode"
  "${TARGET_HOME}/.agents"
  "${TARGET_HOME}/.codex"
  "${TARGET_HOME}/.claude"
  "${TARGET_HOME}/.gemini/config"
  "${TARGET_HOME}/.local/bin"
  "${TARGET_HOME}/Library/Application Support/com.mitchellh.ghostty"
)

log() {
  printf '%s\n' "$*"
}

dry_prefix() {
  if [ "${DRY_RUN}" -eq 1 ]; then
    printf '[dry-run] '
  fi
}

usage() {
  cat <<'EOF'
Usage: install.sh [--dry-run] [--check] [--prune] [--help]

  --dry-run   Print what would change without modifying anything.
  --check     Report what would change; exit 1 if the profile is not up to date.
  --prune     Remove dangling symlinks only; do not link or run brew.
  --help      Show this help.
EOF
}

link_one() {
  local src="$1"
  local dst="$2"
  local dst_dir
  dst_dir="$(dirname "${dst}")"

  if [ -L "${dst}" ] && [ "$(readlink "${dst}")" = "${src}" ]; then
    log "$(dry_prefix)skip (already linked): ${dst} -> ${src}"
    return 0
  fi

  if [ -e "${dst}" ] || [ -L "${dst}" ]; then
    CHANGES=1
    if [ "${DRY_RUN}" -eq 1 ]; then
      log "[dry-run] backup: ${dst} -> ${BACKUP_DIR}/"
    else
      mkdir -p "${BACKUP_DIR}"
      chmod 700 "${BACKUP_DIR}"
      local base backup_dst n
      base="$(basename "${dst}")"
      backup_dst="${BACKUP_DIR}/${base}"
      n=1
      while [ -e "${backup_dst}" ] || [ -L "${backup_dst}" ]; do
        n=$((n + 1))
        backup_dst="${BACKUP_DIR}/${base}.${n}"
      done
      mv "${dst}" "${backup_dst}"
      log "backup: ${dst} -> ${backup_dst}"
    fi
  fi

  if [ "${DRY_RUN}" -eq 1 ]; then
    CHANGES=1
    log "[dry-run] link: ${dst} -> ${src}"
    return 0
  fi

  CHANGES=1
  mkdir -p "${dst_dir}"
  ln -s "${src}" "${dst}"
  log "link: ${dst} -> ${src}"
}

link_packages() {
  local pkg pkg_dir src rel dst f
  for pkg in "${PACKAGES[@]}"; do
    pkg_dir="${DOTFILES_DIR}/${pkg}"
    [ -d "${pkg_dir}" ] || continue
    while IFS= read -r -d '' f; do
      src="${f}"
      rel="${f#"${pkg_dir}/"}"
      dst="${TARGET_HOME}/${rel}"
      link_one "${src}" "${dst}"
    done < <(find "${pkg_dir}" \( -name '__pycache__' -o -name '.trash' -o -name 'synced' \) -prune -o -type f -print0)
  done
}

prune_links() {
  local root link target pkg pkg_dir f rel dst

  for root in "${PRUNE_ROOTS[@]}"; do
    [ -d "${root}" ] || continue
    while IFS= read -r -d '' link; do
      target="$(readlink "${link}")"
      case "${target}" in
        "${DOTFILES_DIR}"/*) ;;
        *) continue ;;
      esac
      if [ ! -e "${link}" ]; then
        CHANGES=1
        if [ "${DRY_RUN}" -eq 1 ]; then
          log "[dry-run] prune: ${link} -> ${target}"
        else
          rm -f "${link}"
          log "prune: ${link} -> ${target}"
        fi
      fi
    done < <(find "${root}" -type l -print0)
  done

  for pkg in "${PACKAGES[@]}"; do
    pkg_dir="${DOTFILES_DIR}/${pkg}"
    [ -d "${pkg_dir}" ] || continue
    while IFS= read -r -d '' f; do
      rel="${f#"${pkg_dir}/"}"
      case "${rel}" in */*) continue ;; esac
      dst="${TARGET_HOME}/${rel}"
      [ -L "${dst}" ] || continue
      target="$(readlink "${dst}")"
      case "${target}" in
        "${DOTFILES_DIR}"/*) ;;
        *) continue ;;
      esac
      if [ ! -e "${dst}" ]; then
        CHANGES=1
        if [ "${DRY_RUN}" -eq 1 ]; then
          log "[dry-run] prune: ${dst} -> ${target}"
        else
          rm -f "${dst}"
          log "prune: ${dst} -> ${target}"
        fi
      fi
    done < <(find "${pkg_dir}" -maxdepth 1 -type f -print0)
  done

  # Also prune dangling top-level links in $HOME (e.g. removed .p10k.zsh).
  while IFS= read -r -d '' link; do
    target="$(readlink "${link}")"
    case "${target}" in
      "${DOTFILES_DIR}"/*) ;;
      *) continue ;;
    esac
    if [ ! -e "${link}" ]; then
      CHANGES=1
      if [ "${DRY_RUN}" -eq 1 ]; then
        log "[dry-run] prune: ${link} -> ${target}"
      else
        rm -f "${link}"
        log "prune: ${link} -> ${target}"
      fi
    fi
  done < <(find "${TARGET_HOME}" -maxdepth 1 -type l -print0)
}

# One canonical instruction file; every harness reads the same text.
link_agent_entrypoints() {
  local canonical="${DOTFILES_DIR}/agents/.agents/AGENTS.md"
  link_one "${canonical}" "${TARGET_HOME}/.config/opencode/AGENTS.md"
  link_one "${canonical}" "${TARGET_HOME}/.claude/CLAUDE.md"
  link_one "${canonical}" "${TARGET_HOME}/.codex/AGENTS.md"
  link_one "${canonical}" "${TARGET_HOME}/.gemini/config/AGENTS.md"
  link_one "${DOTFILES_DIR}/agents/.agents/skills" "${TARGET_HOME}/.claude/skills"
  link_one "${DOTFILES_DIR}/agents/.agents/skills" "${TARGET_HOME}/.gemini/config/skills"
  link_t3_antigravity_config "${canonical}"
  link_codex_skills
}

link_t3_antigravity_config() {
  local canonical="$1"
  local hooks="${DOTFILES_DIR}/gemini/.gemini/config/hooks.json"
  local base="${TARGET_HOME}/.t3/userdata/providers/antigravity"
  local cfg_dir
  [ -d "${base}" ] || return 0
  for cfg_dir in "${base}"/*/config; do
    [ -d "${cfg_dir}" ] || continue
    link_one "${canonical}" "${cfg_dir}/AGENTS.md"
    link_one "${hooks}" "${cfg_dir}/hooks.json"
  done
}

link_codex_skills() {
  local src="${DOTFILES_DIR}/agents/.agents/skills"
  local dst="${TARGET_HOME}/.codex/skills"
  local skill_dir name
  for skill_dir in "${src}"/*/; do
    [ -f "${skill_dir}SKILL.md" ] || continue
    name="$(basename "${skill_dir%/}")"
    link_one "${skill_dir%/}" "${dst}/${name}"
  done
}

maybe_brew_bundle() {
  if [ "${DOTFILES_SKIP_BREW:-0}" = "1" ]; then
    log "skip: brew bundle (DOTFILES_SKIP_BREW=1)"
    return 0
  fi
  if [ "$(uname -s)" != "Darwin" ]; then
    log "skip: brew bundle (not macOS)"
    return 0
  fi
  if ! command -v brew >/dev/null 2>&1; then
    log "skip: brew not found (run ./bootstrap.sh on a blank Mac)"
    if [ "${CHECK}" -eq 1 ]; then
      CHANGES=1
    fi
    return 0
  fi

  if [ "${CHECK}" -eq 1 ]; then
    if HOMEBREW_NO_AUTO_UPDATE=1 brew bundle check --no-upgrade --file="${DOTFILES_DIR}/Brewfile" >/dev/null 2>&1; then
      log "ok: brew bundle is satisfied"
    else
      log "brew bundle: unsatisfied"
      CHANGES=1
    fi
    return 0
  fi

  if [ "${DRY_RUN}" -eq 1 ]; then
    log "[dry-run] run: brew bundle --file=${DOTFILES_DIR}/Brewfile"
    CHANGES=1
    return 0
  fi

  if HOMEBREW_NO_AUTO_UPDATE=1 brew bundle check --no-upgrade --file="${DOTFILES_DIR}/Brewfile" >/dev/null 2>&1; then
    log "ok: brew bundle is satisfied"
    return 0
  fi

  log "run: brew bundle --file=${DOTFILES_DIR}/Brewfile"
  HOMEBREW_NO_AUTO_UPDATE=1 brew bundle --file="${DOTFILES_DIR}/Brewfile"
}

maybe_check_brew_share() {
  local script="${DOTFILES_DIR}/scripts/brew-share.sh"
  [ -x "${script}" ] || return 0
  "${script}" --check || true
}

main() {
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --dry-run)
        DRY_RUN=1
        shift
        ;;
      --check)
        CHECK=1
        DRY_RUN=1
        shift
        ;;
      --prune)
        PRUNE=1
        shift
        ;;
      --help|-h)
        usage
        exit 0
        ;;
      *)
        printf 'unknown argument: %s\n' "$1" >&2
        usage >&2
        exit 1
        ;;
    esac
  done

  log "dotfiles: ${DOTFILES_DIR}"
  log "home: ${TARGET_HOME}"
  if [ "${CHECK}" -eq 1 ]; then
    log "mode: check (no changes)"
  elif [ "${DRY_RUN}" -eq 1 ]; then
    log "mode: dry-run (no changes)"
  fi

  if [ "${PRUNE}" -eq 1 ]; then
    prune_links
    if [ "${CHECK}" -eq 1 ] && [ "${CHANGES}" -ne 0 ]; then
      log "check: profile is not up to date"
      exit 1
    fi
    log "done."
    return 0
  fi

  link_packages
  link_agent_entrypoints
  maybe_brew_bundle
  maybe_check_brew_share

  if [ "${CHECK}" -eq 1 ] && [ "${CHANGES}" -ne 0 ]; then
    log "check: profile is not up to date"
    exit 1
  fi

  log "done."
}

main "$@"
