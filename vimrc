" ============================================================================
" Vim / Neovim 共通エントリーポイント
" ============================================================================

" Neovim は内部文字コードが UTF-8 固定のため、Vim のみ encoding を設定する
if !has('nvim')
  set encoding=utf-8
endif
scriptencoding utf-8

if &compatible
  set nocompatible
endif

" 設定全体で共通利用する autocmd グループを初期化する
augroup MyAutoCmd
  autocmd!
augroup END

if has('nvim')
  " Neovim 0.9+ の Lua バイトコードキャッシュを有効化して起動を高速化する
  lua if vim.loader then vim.loader.enable() end
endif

" キャッシュディレクトリを準備する
let $CACHE = expand('~/.cache')
if !isdirectory($CACHE)
  call mkdir($CACHE, 'p')
endif

" シンボリックリンク経由でも dotfiles 側の vim/rc を確実に参照できるようにする
let s:vimrc_dir = resolve(expand('<sfile>:p:h'))
let $BASE_DIR = isdirectory(s:vimrc_dir . '/vim/rc')
      \ ? s:vimrc_dir . '/vim/rc'
      \ : expand('~/.vim/rc')

" 環境固有の秘密設定があれば安全に読み込む（存在しなくてもエラーにしない）
for s:secret in ['secret.rc.vim', 'secret_dein.rc.vim']
  let s:secret_path = expand($BASE_DIR . '/' . s:secret)
  if filereadable(s:secret_path)
    execute 'source' fnameescape(s:secret_path)
  endif
endfor

" プラグインマネージャー (goda-pm.vim) と各種設定を読み込む
execute 'source' fnameescape(expand($BASE_DIR . '/goda-pm.vim'))

syntax enable
filetype plugin indent on

set secure
