# Enable Powerlevel10k instant prompt. Should stay close to the top of ~/.zshrc.
alias python=python3
alias pip=pip3
# Bare `pip install` must not write into Homebrew's shared Pythons; use pipx/venv.
export PIP_REQUIRE_VIRTUALENV=true
alias nv=nvim
alias ovh=ovhcloud
bindkey -e
bindkey '\e\e[C' forward-word
bindkey '\e\e[D' backward-word
# Initialization code that may require console input (password prompts, [y/n]
# confirmations, etc.) must go above this block; everything else may go below.
if [[ -r "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh" ]]; then
  source "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh"
fi

# If you come from bash you might have to change your $PATH.
# export PATH=$HOME/bin:$HOME/.local/bin:/usr/local/bin:$PATH
export PATH="/opt/homebrew/bin:/opt/homebrew/sbin:$PATH"
export GOPATH=$HOME/go
export PATH=$GOPATH/bin:$HOME/.local/share/nvim/mason/bin:$PATH
if command -v brew >/dev/null 2>&1; then
  _dotfiles_brew_prefix="$(brew --prefix)"
  if [ -r "${_dotfiles_brew_prefix}/share/zsh-autosuggestions/zsh-autosuggestions.zsh" ]; then
    source "${_dotfiles_brew_prefix}/share/zsh-autosuggestions/zsh-autosuggestions.zsh"
  fi
  unset _dotfiles_brew_prefix
fi
# Path to your Oh My Zsh installation.
export ZSH="$HOME/.oh-my-zsh"
# Default kubeconfig (override per-cluster as needed).
# export KUBECONFIG="$HOME/.kube/config"

# Set name of the theme to load --- if set to "random", it will
# load a random theme each time Oh My Zsh is loaded, in which case,
# to know which specific one was loaded, run: echo $RANDOM_THEME
# See https://github.com/ohmyzsh/ohmyzsh/wiki/Themes
ZSH_THEME="powerlevel10k/powerlevel10k"
# Set list of themes to pick from when loading at random
# Setting this variable when ZSH_THEME=random will cause zsh to load
# a theme from this variable instead of looking in $ZSH/themes/
# If set to an empty array, this variable will have no effect.
# ZSH_THEME_RANDOM_CANDIDATES=( "robbyrussell" "agnoster" )

# Uncomment the following line to use case-sensitive completion.
# CASE_SENSITIVE="true"

# Uncomment the following line to use hyphen-insensitive completion.
# Case-sensitive completion must be off. _ and - will be interchangeable.
# HYPHEN_INSENSITIVE="true"

# Uncomment one of the following lines to change the auto-update behavior
# zstyle ':omz:update' mode disabled  # disable automatic updates
# zstyle ':omz:update' mode auto      # update automatically without asking
# zstyle ':omz:update' mode reminder  # just remind me to update when it's time

# Uncomment the following line to change how often to auto-update (in days).
# zstyle ':omz:update' frequency 13

# Uncomment the following line if pasting URLs and other text is messed up.
# DISABLE_MAGIC_FUNCTIONS="true"

# Uncomment the following line to disable colors in ls.
# DISABLE_LS_COLORS="true"

# Uncomment the following line to disable auto-setting terminal title.
# DISABLE_AUTO_TITLE="true"

# Uncomment the following line to enable command auto-correction.
# ENABLE_CORRECTION="true"

# Uncomment the following line to display red dots whilst waiting for completion.
# You can also set it to another string to have that shown instead of the default red dots.
# e.g. COMPLETION_WAITING_DOTS="%F{yellow}waiting...%f"
# Caution: this setting can cause issues with multiline prompts in zsh < 5.7.1 (see #5765)
# COMPLETION_WAITING_DOTS="true"

# Uncomment the following line if you want to disable marking untracked files
# under VCS as dirty. This makes repository status check for large repositories
# much, much faster.
# DISABLE_UNTRACKED_FILES_DIRTY="true"

# Uncomment the following line if you want to change the command execution time
# stamp shown in the history command output.
# You can set one of the optional three formats:
# "mm/dd/yyyy"|"dd.mm.yyyy"|"yyyy-mm-dd"
# or set a custom format using the strftime function format specifications,
# see 'man strftime' for details.
# HIST_STAMPS="mm/dd/yyyy"

# Would you like to use another custom folder than $ZSH/custom?
# ZSH_CUSTOM=/path/to/new-custom-folder

# Which plugins would you like to load?
# Standard plugins can be found in $ZSH/plugins/
# Custom plugins may be added to $ZSH_CUSTOM/plugins/
# Example format: plugins=(rails git textmate ruby lighthouse)
# Add wisely, as too many plugins slow down shell startup.
plugins=(git)

source $ZSH/oh-my-zsh.sh

# User configuration

# export MANPATH="/usr/local/man:$MANPATH"

# You may need to manually set your language environment
# export LANG=en_US.UTF-8

# Preferred editor for local and remote sessions
# if [[ -n $SSH_CONNECTION ]]; then
#   export EDITOR='vim'
# else
#   export EDITOR='nvim'
# fi

# Compilation flags
# export ARCHFLAGS="-arch $(uname -m)"

# Set personal aliases, overriding those provided by Oh My Zsh libs,
# plugins, and themes. Aliases can be placed here, though Oh My Zsh
# users are encouraged to define aliases within a top-level file in
# the $ZSH_CUSTOM folder, with .zsh extension. Examples:
# - $ZSH_CUSTOM/aliases.zsh
# - $ZSH_CUSTOM/macos.zsh
# For a full list of active aliases, run `alias`.
#
# Example aliases
# alias zshconfig="mate ~/.zshrc"
# alias ohmyzsh="mate ~/.oh-my-zsh"

# To customize prompt, run `p10k configure` or edit ~/.p10k.zsh.
[[ ! -f ~/.p10k.zsh ]] || source ~/.p10k.zsh
# Apache Jena (optional; uncomment when installed)
# export JENA_HOME=$HOME/jena
# export PATH=$PATH:$JENA_HOME/bin

export ENV=dev

# Created by `pipx`
export PATH="$PATH:$HOME/.local/bin"
export PATH="/Library/TeX/texbin:$PATH"
alias lzd=lazydocker

# bun completions
[ -s "$HOME/.bun/_bun" ] && source "$HOME/.bun/_bun"

export BUN_INSTALL="$HOME/.bun"
export PATH="$BUN_INSTALL/bin:$PATH"
export EDITOR="nvim"
export VISUAL="nvim"
alias oc="opencode"
alias kc="kubectl"

export PYENV_ROOT="$HOME/.pyenv"
export PATH="$PYENV_ROOT/bin:$PATH"
eval "$(pyenv init --path)"
eval "$(pyenv init -)"
alias tf='terraform'
alias cld='claude'
alias tx='tmux'

# pnpm
export PNPM_HOME="$HOME/Library/pnpm"
case ":$PATH:" in
  *":$PNPM_HOME:"*) ;;
  *) export PATH="$PNPM_HOME:$PATH" ;;
esac
# pnpm end

# SOPS: point sops at the age key (sops 3.13 does not auto-discover ~/.config/sops/age/keys.txt)
export SOPS_AGE_KEY_FILE="$HOME/.config/sops/age/keys.txt"

# Figma MCP OAuth client credentials (real file at ~/.config/opencode/.figma-mcp-oauth, gitignored — never commit).
[ -f "$HOME/.config/opencode/.figma-mcp-oauth" ] && source "$HOME/.config/opencode/.figma-mcp-oauth"

# Cross-profile sharing (macOS pasteboards don't cross users).
# Files: drop into /Users/Shared/ from one profile, pick up from the other.
# Clipboard: `share-push` here, switch profile, `share-pull` there.
# Plain text only — /Users/Shared is readable by every user, never secrets.
share-push() {
  pbpaste > /Users/Shared/clipboard.txt
  echo "shared $(wc -c < /Users/Shared/clipboard.txt) bytes — switch profile and run share-pull"
}
share-pull() {
  [ -f /Users/Shared/clipboard.txt ] || { echo "nothing shared yet"; return 1; }
  pbcopy < /Users/Shared/clipboard.txt
  echo "clipboard loaded — paste away (rm /Users/Shared/clipboard.txt when done)"
}

# The next line updates PATH for the Google Cloud SDK.
if [ -f "$HOME/google-cloud-sdk/path.zsh.inc" ]; then . "$HOME/google-cloud-sdk/path.zsh.inc"; fi

# The next line enables shell command completion for gcloud.
if [ -f "$HOME/google-cloud-sdk/completion.zsh.inc" ]; then . "$HOME/google-cloud-sdk/completion.zsh.inc"; fi


# Added by Antigravity CLI installer
export PATH="$HOME/.local/bin:$PATH"
