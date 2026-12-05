" ============================================================================
" Neovim 専用設定
" ============================================================================

" 不要なレガシーリモートプロバイダを無効化して起動高速化と checkhealth 改善を図る
let g:loaded_perl_provider = 0
let g:loaded_ruby_provider = 0
let g:loaded_node_provider = 0
let g:loaded_python3_provider = 0

" 置換プレビュー・TrueColor・カーソル形状設定
if exists('&inccommand')
  set inccommand=nosplit
endif

" ポップアップ・フロート背面の日本語テキスト透過による視認性低下を防ぐ
if exists('&pumblend')
  set pumblend=0
endif

if exists('&winblend')
  set winblend=0
endif

set termguicolors
set guicursor=

" ヤンクした範囲を一瞬ハイライトして視認性を高める
autocmd MyAutoCmd TextYankPost *
      \ lua (vim.hl or vim.highlight).on_yank({ higroup = 'IncSearch', timeout = 200 })
