#!/bin/bash
set -e

# dotfiles のリポジトリパスを自動解決する
DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# 既存ファイルがある場合はタイムスタンプ付きで退避してからシンボリックリンクを張る
link_file() {
    local src="$1"
    local dst="$2"
    mkdir -p "$(dirname "${dst}")"
    if [ -L "${dst}" ]; then
        rm -f "${dst}"
    elif [ -e "${dst}" ]; then
        local backup="${dst}.bak.$(date +%Y%m%d%H%M%S)"
        echo "Backup existing ${dst} -> ${backup}"
        mv "${dst}" "${backup}"
    fi
    ln -s "${src}" "${dst}"
}

echo "Link dotfiles..."
for rcfile in .bash_profile .bashrc .bash_aliases; do
    if [ -f "${DOTFILES_DIR}/${rcfile}" ]; then
        echo "${rcfile}"
        link_file "${DOTFILES_DIR}/${rcfile}" "${HOME}/${rcfile}"
    fi
done

if [ -f "${DOTFILES_DIR}/vimrc" ]; then
    echo "vimrc -> ~/.vimrc and ~/.config/nvim/init.vim"
    link_file "${DOTFILES_DIR}/vimrc" "${HOME}/.vimrc"
    link_file "${DOTFILES_DIR}/vimrc" "${HOME}/.config/nvim/init.vim"
fi

if [ -d "${DOTFILES_DIR}/vim" ]; then
    echo "vim -> ${HOME}/.vim"
    link_file "${DOTFILES_DIR}/vim" "${HOME}/.vim"
fi

echo "...Link dotfiles Completed"

# 最新の Neovim AppImage (x86_64) を取得する
echo "Install neovim..."
mkdir -p "${HOME}/bin/nvim"
curl -fLo "${HOME}/bin/nvim/nvim.appimage" \
    https://github.com/neovim/neovim/releases/latest/download/nvim-linux-x86_64.appimage
chmod u+x "${HOME}/bin/nvim/nvim.appimage"
echo "...Installed neovim"

# goda 系プラグインは Deno ではなく Go (1.26+) のみでビルド・動作する
echo "Checking Go toolchain (Go 1.26+ required for goda plugins)..."
if command -v go >/dev/null 2>&1; then
    go version
else
    echo "[WARN] Go が見つかりません。Go 1.26 以上をインストールしてください: https://go.dev/dl/"
fi

# 補助 CLI ツール (ripgrep, fd, eza, tree-sitter-cli) の導入
# Debian / Ubuntu 系では apt で高速導入し、不足分のみ cargo にフォールバックする
echo "Install CLI tools..."
if command -v apt-get >/dev/null 2>&1; then
    APT_PKGS=()
    command -v rg >/dev/null 2>&1 || APT_PKGS+=(ripgrep)
    (command -v fd >/dev/null 2>&1 || command -v fdfind >/dev/null 2>&1) || APT_PKGS+=(fd-find)
    if [ "${#APT_PKGS[@]}" -gt 0 ]; then
        sudo apt-get update -qq && sudo apt-get install -y -qq "${APT_PKGS[@]}"
    fi
    if command -v fdfind >/dev/null 2>&1 && ! command -v fd >/dev/null 2>&1; then
        mkdir -p "${HOME}/.local/bin"
        ln -sf "$(command -v fdfind)" "${HOME}/.local/bin/fd"
    fi
fi

NEED_CARGO=()
command -v rg >/dev/null 2>&1 || NEED_CARGO+=(ripgrep)
(command -v fd >/dev/null 2>&1 || command -v fdfind >/dev/null 2>&1) || NEED_CARGO+=(fd-find)
command -v eza >/dev/null 2>&1 || NEED_CARGO+=(eza)
command -v tree-sitter >/dev/null 2>&1 || NEED_CARGO+=(tree-sitter-cli)

if [ "${#NEED_CARGO[@]}" -gt 0 ]; then
    if ! command -v cargo >/dev/null 2>&1; then
        echo "Install Rust..."
        curl --proto '=https' --tlsv1.2 https://sh.rustup.rs -sSf | sh -s -- -y
    fi
    if [ -f "${HOME}/.cargo/env" ]; then
        # shellcheck source=/dev/null
        source "${HOME}/.cargo/env"
    fi
    for crate in "${NEED_CARGO[@]}"; do
        cargo install "${crate}"
    done
fi

echo "Done! 初回 Neovim 起動でステート生成後、一度 Neovim を再起動して :GodaPmInstall → :GodaPmMakeState を実行してください。"
