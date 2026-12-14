# Deduplicated PATH
typeset -U path
export GOPATH="$HOME/go"
export BUN_INSTALL="$HOME/.bun"
export PNPM_HOME="$HOME/Library/pnpm"
path=(
  /opt/homebrew/opt/python@3.13/libexec/bin
  /opt/homebrew/bin
  /opt/homebrew/sbin
  "$HOME/.local/bin"
  "$GOPATH/bin"
  "$HOME/.local/share/nvim/mason/bin"
  "$BUN_INSTALL/bin"
  "$PNPM_HOME"
  /Library/TeX/texbin
  $path
)

# Environment
export EDITOR="nvim"
export VISUAL="nvim"
export ENV="dev"
export PIP_REQUIRE_VIRTUALENV=true
export SOPS_AGE_KEY_FILE="$HOME/.config/sops/age/keys.txt"
[ -f "$HOME/.config/opencode/.figma-mcp-oauth" ] && source "$HOME/.config/opencode/.figma-mcp-oauth"
[ -f "$HOME/google-cloud-sdk/path.zsh.inc" ] && source "$HOME/google-cloud-sdk/path.zsh.inc"

# History & keybindings
HISTFILE="$HOME/.zsh_history"
HISTSIZE=10000
SAVEHIST=10000
setopt HIST_IGNORE_DUPS HIST_IGNORE_SPACE SHARE_HISTORY INTERACTIVE_COMMENTS

bindkey -e
bindkey '\e\e[C' forward-word
bindkey '\e\e[D' backward-word

# Completion (rebuild dump at most once per day)
autoload -Uz compinit
if [[ -n "$HOME/.zcompdump"(#qN.mh+24) ]]; then
  compinit
else
  compinit -C
fi
[ -s "$HOME/.bun/_bun" ] && source "$HOME/.bun/_bun"

# Minimal pure-zsh prompt: cwd (git-branch*) >
autoload -Uz vcs_info
setopt PROMPT_SUBST
zstyle ':vcs_info:*' enable git
zstyle ':vcs_info:git:*' check-for-changes true
zstyle ':vcs_info:git:*' unstagedstr '*'
zstyle ':vcs_info:git:*' stagedstr '+'
zstyle ':vcs_info:git:*' formats ' %F{yellow}(%b%u%c)%f'
zstyle ':vcs_info:git:*' actionformats ' %F{yellow}(%b|%a%u%c)%f'
precmd() { vcs_info }
PROMPT='%F{blue}%~%f${vcs_info_msg_0_} %(?.%F{green}.%F{red})❯%f '

# Autosuggestions (Homebrew)
if [ -r /opt/homebrew/share/zsh-autosuggestions/zsh-autosuggestions.zsh ]; then
  source /opt/homebrew/share/zsh-autosuggestions/zsh-autosuggestions.zsh
fi

# Aliases
alias python=python3
alias pip=pip3
alias nv=nvim
alias ovh=ovhcloud
alias lzd=lazydocker
alias oc=opencode
alias kc=kubectl
alias tf=terraform
alias cld=claude
alias tx=tmux

# Cross-profile clipboard sharing (macOS pasteboards don't cross users; plain text only).
share-push() {
  pbpaste > /Users/Shared/clipboard.txt
  echo "shared $(wc -c < /Users/Shared/clipboard.txt) bytes — switch profile and run share-pull"
}
share-pull() {
  [ -f /Users/Shared/clipboard.txt ] || { echo "nothing shared yet"; return 1; }
  pbcopy < /Users/Shared/clipboard.txt
  echo "clipboard loaded — paste away (rm /Users/Shared/clipboard.txt when done)"
}
