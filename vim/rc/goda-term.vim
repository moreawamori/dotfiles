" ============================================================================
" goda-term.vim フック設定 (シェルバッファ・組込ターミナル統合)
" ============================================================================

" hook_add {{{
" Go 製設定モジュールのディレクトリを指定する
let g:goda_term#config_dir = expand($BASE_DIR . '/goda-term')

" <leader>ts: シェル UI バッファを開く / <leader>tt: 組込ターミナルを開く
nnoremap <silent> <leader>ts <Cmd>call goda_term#start(#{
      \   name: get(t:, 'goda_term_ui_shell_last_name', 'shell-' . win_getid()),
      \   ui: 'shell',
      \ })<CR>
nnoremap <silent> <leader>tt <Cmd>call goda_term#start(#{
      \   name: get(t:, 'goda_term_ui_terminal_last_name', 'terminal-' . win_getid()),
      \   ui: 'terminal',
      \ })<CR>
" }}}

" hook_source {{{
" }}}

" goda-term-terminal {{{
" ターミナルバッファ用キーマップ
nnoremap <buffer> <CR> <Cmd>call goda_term#ui#do_action('executeLine')<CR>
nnoremap <buffer><silent><expr> q winnr('$') != 1 ? '<Cmd>close<CR>' : '<Cmd>bdelete!<CR>'
" }}}

" goda-term-shell {{{
" バッファ型シェル UI でのコマンド実行・プロンプト移動・割り込みキーマップ
nnoremap <buffer> <CR> <Cmd>call goda_term#ui#do_action('executeLine')<CR>
inoremap <buffer> <CR> <Cmd>call goda_term#ui#do_action('executeLine')<CR>
nnoremap <buffer> <C-n> <Cmd>call goda_term#ui#do_action('nextPrompt')<CR>
nnoremap <buffer> <C-p> <Cmd>call goda_term#ui#do_action('previousPrompt')<CR>
inoremap <buffer> <C-c> <Cmd>call goda_term#ui#do_action('terminate')<CR>
nnoremap <buffer><silent><expr> q winnr('$') != 1 ? '<Cmd>close<CR>' : '<Cmd>bdelete!<CR>'
" }}}
