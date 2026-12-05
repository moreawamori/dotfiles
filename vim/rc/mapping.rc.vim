" ============================================================================
" 基本キーマップ設定 (Vim / Neovim 共通)
" ============================================================================

" Leader キーと LocalLeader キーの定義
let g:mapleader = ','
let g:maplocalleader = 'm'

" Visual モードの連続インデント・クリップボードヤンク
nnoremap > >>
nnoremap < <<
xnoremap > >gv
xnoremap < <gv

if (!has('nvim') || $DISPLAY != '') && has('clipboard')
  xnoremap <silent> y "*y:let [@+,@"]=[@*,@*]<CR>
endif

" 画面再描画と <Space> プレフィックス
" ※ 旧来の nmap <Space> [Space] は which-key.nvim や timeoutlen と衝突して
"    <Space>cf / <Space>f が抜ける原因になるため、直接 <Space> マップに統一する
nnoremap <silent> <C-l> <Cmd>redraw!<CR>
if !has('nvim')
  nnoremap <Space> <Nop>
endif
nnoremap <silent> <Space>ev <Cmd>edit $MYVIMRC<CR>

" ウィンドウ操作 (s プレフィックスと <Tab> 移動・q 閉じ)
" ※ Neovim では which-key 側で s グループを定義するため重複警告を避ける
if !has('nvim')
  nnoremap s <Nop>
endif
nnoremap <silent> sp <Cmd>vsplit<CR><Cmd>wincmd w<CR>
nnoremap <silent> so <Cmd>only<CR>
nnoremap <silent> <Tab> <Cmd>wincmd w<CR>
nnoremap <silent><expr> q winnr('$') != 1 ? '<Cmd>close<CR>' : ''

" ESC 2回押しで検索ハイライトを消去する
nnoremap <silent> <ESC><ESC> <Cmd>nohlsearch<CR>

" 矢印キー上下で折り返し表示行単位に移動する
nnoremap <down> gj
nnoremap <up> gk

" Insert モードから jj で素早く抜ける
inoremap <silent> jj <ESC>

" Terminal モードから jk で Normal モードへ戻る
" ※ <ESC> は Claude Code / Codex / fzf 等の TUI アプリ側へそのまま渡す
if exists(':tnoremap')
  tnoremap jk <C-\><C-n>
  tnoremap j<Space> j
endif

" マクロ記録の Q 割り当てとコマンドライン履歴補完
nnoremap Q q
cnoremap <C-p> <Up>
cnoremap <C-n> <Down>
