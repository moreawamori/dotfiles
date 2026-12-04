if [ -x /usr/bin/dircolors ]; then
    test -r ~/.dircolors && eval "$(dircolors -b ~/.dircolors)" || eval "$(dircolors -b)"
    alias ls='ls --color=auto'
    alias grep='grep --color=auto'
    alias fgrep='fgrep --color=auto'
    alias egrep='egrep --color=auto'
fi

# some more ls aliases
alias ll='ls -alF'
alias la='ls -A'
alias l='ls -CF'

# some more aliases
if [ -x "$HOME/bin/nvim/nvim.appimage" ]; then
    alias nvim="$HOME/bin/nvim/nvim.appimage"
fi
if command -v nvim >/dev/null 2>&1 || [ -x "$HOME/bin/nvim/nvim.appimage" ]; then
    alias vim='nvim'
fi
alias du='du -c -h'
alias du1='du --max-depth=1'
alias hist='history | grep'
alias pstree='ps awwfux | less -S'

# exa 後継の eza (未導入環境では exa にフォールバック)
if command -v eza >/dev/null 2>&1; then
    alias e='eza --icons'
    alias l=e
    alias ls=e
    alias ea='eza -a --icons'
    alias la=ea
    alias ee='eza -aal --icons'
    alias ll=ee
    alias et='eza -T -L 3 -a -I "node_modules|.git|.cache" --icons'
    alias lt=et
    alias eta='eza -T -a -I "node_modules|.git|.cache" --color=always --icons | less -r'
    alias lta=eta
elif command -v exa >/dev/null 2>&1; then
    alias e='exa --icons'
    alias l=e
    alias ls=e
    alias ea='exa -a --icons'
    alias la=ea
    alias ee='exa -aal --icons'
    alias ll=ee
    alias et='exa -T -L 3 -a -I "node_modules|.git|.cache" --icons'
    alias lt=et
    alias eta='exa -T -a -I "node_modules|.git|.cache" --color=always --icons | less -r'
    alias lta=eta
fi

if command -v btm >/dev/null 2>&1; then
    alias btm='btm --color nord'
fi
