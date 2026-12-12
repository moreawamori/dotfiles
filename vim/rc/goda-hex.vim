" ============================================================================
" goda-hex.vim フック設定 (旧 vinarise.vim 相当のバイナリエディタ)
" ============================================================================

" hook_add {{{
" Go 製設定モジュールのディレクトリを指定する
let g:goda_hex#config_dir = expand($BASE_DIR . '/goda-hex')

" 設定用の Go ファイルを保存した際に自動ビルドする
autocmd MyAutoCmd BufWritePost */goda-hex/*.go call goda_hex#build()

" <leader>tx / :GodaHex で現在のファイルをバイナリエディタで開く
nnoremap <silent> <leader>tx <Cmd>call goda_hex#start(#{ path: expand('%:p') })<CR>
command! -nargs=? -complete=file GodaHex call goda_hex#start(#{
      \   path: empty(<q-args>) ? expand('%:p') : expand(<q-args>),
      \ })
" }}}

" hook_source {{{
" }}}

" goda-hex-hex {{{
" バイナリエディタバッファ内の標準キーマップ
nnoremap <buffer> q <Cmd>call goda_hex#ui#hex#do_action('quit')<CR>
nnoremap <buffer> e <Cmd>call goda_hex#ui#hex#do_action('change')<CR>
nnoremap <buffer> E <Cmd>call goda_hex#ui#hex#do_action('change', #{ type: 'string' })<CR>
nnoremap <buffer> i <Cmd>call goda_hex#ui#hex#do_action('insert')<CR>
nnoremap <buffer> I <Cmd>call goda_hex#ui#hex#do_action('insert', #{ type: 'string' })<CR>
nnoremap <buffer> x <Cmd>call goda_hex#ui#hex#do_action('remove')<CR>
nnoremap <buffer> u <Cmd>call goda_hex#ui#hex#do_action('undo')<CR>
nnoremap <buffer> <C-r> <Cmd>call goda_hex#ui#hex#do_action('redo')<CR>
nnoremap <buffer> / <Cmd>call goda_hex#ui#hex#do_action('search', #{ type: 'string' })<CR>
nnoremap <buffer> F <Cmd>call goda_hex#ui#hex#do_action('search')<CR>
nnoremap <buffer> n <Cmd>call goda_hex#ui#hex#do_action('nextSearch')<CR>
nnoremap <buffer> p <Cmd>call goda_hex#ui#hex#do_action('inspect')<CR>
nnoremap <buffer> S <Cmd>call goda_hex#ui#hex#do_action('save')<CR>
" }}}
