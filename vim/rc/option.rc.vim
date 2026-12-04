" ============================================================================
" 基本オプション設定 (Vim / Neovim 共通)
" ============================================================================

if has('win32')
  set shellslash
endif

" 文字コード・改行コード設定
set fileencoding=utf-8
set fileencodings=ucs-boms,utf-8,euc-jp,cp932
set fileformats=unix,dos,mac
set ambiwidth=single

" ステータスライン・モード表示 (Neovim はグローバルステータスラインを使用)
set laststatus=2
if has('nvim')
  set laststatus=3
endif
set noshowmode
set showcmd
set ruler

" ターミナル専用オプションは Vim のみで設定し、Neovim での E518 エラーを防止する
if !has('nvim')
  if !has('gui_running')
    set t_Co=256
  endif
  set t_ut=
  set ttyfast
endif

" 検索挙動
set incsearch
set ignorecase
set smartcase
set hlsearch
set wrapscan

" 編集操作・表示関連
set backspace=indent,eol,start
set background=dark
set whichwrap=b,s,h,l,<,>,[,],~
set number
set autoindent
set smartindent
set showmatch
packadd! matchit
set matchpairs+=<:>
set virtualedit=block
set signcolumn=yes
set updatetime=300

" 分割ウィンドウは自然な右・下方向に開く（AI チャットやプレビュー用途向け）
set splitright
set splitbelow

" 永続 Undo を有効化し、セッションを跨いでも変更を戻せるようにする
let s:undo_dir = expand('~/.cache/' . (has('nvim') ? 'nvim' : 'vim') . '/undo')
if !isdirectory(s:undo_dir)
  call mkdir(s:undo_dir, 'p')
endif
let &undodir = s:undo_dir
set undofile

" AI コーディングエージェント等の外部ツールによるファイル変更を自動リロードする
set autoread
autocmd MyAutoCmd FocusGained,BufEnter,CursorHold,CursorHoldI *
      \ if mode() !~# '\v(c|r.?|!|t)' && getcmdwintype() ==# '' | silent! checktime | endif

" 補完メニュー表示設定
set completeopt=menuone,noselect
if exists('+completepopup')
  set completeopt+=popup
  set completepopup=height:4,width:60,highlight:InfoPopup
endif
set complete=
if exists('+completeslash')
  set completeslash=slash
endif
set pumheight=20

" 折り返し表示設定
if exists('+breakindent')
  set breakindent
  set wrap
else
  set nowrap
endif

" インデント・インクリメント・コマンドライン補完
set expandtab
set tabstop=4
set shiftwidth=4
set nrformats+=alpha
set wildmenu

" タイトル・TrueColor・日本語ヘルプ優先
set title
set termguicolors
set helplang=ja,en

" Markdown / LaTeX 等での文字隠し (conceal) による記号欠落を防ぐ
set conceallevel=0
let g:tex_conceal = ''
let g:ruby_no_expensive = 1
