#!/bin/bash
set -e

# dotfiles のリポジトリパスを自動解決する
DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "Link dotfiles..."
for rcfile in .bash_profile .bashrc .bash_aliases; do
    if [ -f "${DOTFILES_DIR}/${rcfile}" ]; then
        echo "${rcfile}"
        if [ -e "${HOME}/${rcfile}" ] || [ -L "${HOME}/${rcfile}" ]; then
            rm -i "${HOME}/${rcfile}"
        fi
        ln -s "${DOTFILES_DIR}/${rcfile}" "${HOME}/${rcfile}"
    fi
done

if [ -f "${DOTFILES_DIR}/vimrc" ]; then
    echo "vimrc to ~/.vimrc and ~/.config/nvim/init.vim"
    if [ -e "${HOME}/.vimrc" ] || [ -L "${HOME}/.vimrc" ]; then
        rm -i "${HOME}/.vimrc"
    fi
    ln -s "${DOTFILES_DIR}/vimrc" "${HOME}/.vimrc"

    mkdir -p "${HOME}/.config/nvim"
    if [ -e "${HOME}/.config/nvim/init.vim" ] || [ -L "${HOME}/.config/nvim/init.vim" ]; then
        rm -i "${HOME}/.config/nvim/init.vim"
    fi
    ln -s "${DOTFILES_DIR}/vimrc" "${HOME}/.config/nvim/init.vim"
fi

if [ -d "${DOTFILES_DIR}/vim" ]; then
    echo "vim to ${HOME}/.vim"
    if [ -L "${HOME}/.vim" ]; then
        rm -f "${HOME}/.vim"
    elif [ -d "${HOME}/.vim" ]; then
        echo "remove ~/.vim"
        rm -fr "${HOME}/.vim"
    fi
    ln -s "${DOTFILES_DIR}/vim" "${HOME}/.vim"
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

# Rust 製補助 CLI ツール (ripgrep, eza, fd-find, tree-sitter-cli) の導入
if ! command -v cargo >/dev/null 2>&1; then
    echo "Install Rust..."
    curl --proto '=https' --tlsv1.2 https://sh.rustup.rs -sSf | sh
fi
if [ -f "${HOME}/.cargo/env" ]; then
    # shellcheck source=/dev/null
    source "${HOME}/.cargo/env"
fi

echo "Install CLI tools..."
cargo install ripgrep
cargo install eza
cargo install fd-find
cargo install tree-sitter-cli
cargo install cargo-update

echo "Done! 初回 Neovim 起動でステート生成後、一度 Neovim を再起動して :GodaPmInstall → :GodaPmMakeState を実行してください。"
