" ============================================================================
" goda-cmp.vim フック設定 (旧 ddc.vim 相当のキーマップ・初期化)
" ============================================================================

" hook_add {{{
" Go 製設定モジュールのディレクトリを指定する
let g:goda_cmp#config_dir = expand($BASE_DIR . '/goda-cmp')

" 設定用の Go ファイルを保存した際に自動ビルドする
autocmd MyAutoCmd BufWritePost */goda-cmp/*.go call goda_cmp#build()

" コマンドライン補完の開始・終了時にバッファ設定を退避/復元する
" ※ 例外発生時でも : によるコマンド入力を妨げないよう try/catch で保護する
function! GodaCmpCommandlinePre(mode) abort
  if exists('b:prev_buffer_config')
    return
  endif
  try
    let b:prev_buffer_config = goda_cmp#get_buffer()

    if a:mode ==# ':'
      call goda_cmp#patch_buffer(#{
            \   sourceOptions: #{
            \     _: #{ keywordPattern: '(~\w+)?[0-9a-zA-Z_:#*/.-]*' },
            \   },
            \ })
    endif

    autocmd MyAutoCmd User GodaCmpCmdlineLeave ++once call GodaCmpCommandlinePost()
    call goda_cmp#enable_cmdline()
  catch
    unlet! b:prev_buffer_config
  endtry
endfunction

function! GodaCmpCommandlinePost() abort
  if exists('b:prev_buffer_config')
    try
      call goda_cmp#set_buffer(b:prev_buffer_config)
    catch
    endtry
    unlet b:prev_buffer_config
  endif
endfunction
" }}}

" hook_source {{{
" プラグイン読み込み後にのみ : / ? のコマンドライン補完フックを有効化する
nnoremap : <Cmd>call GodaCmpCommandlinePre(':')<CR>:
nnoremap ? <Cmd>call GodaCmpCommandlinePre('/')<CR>?
xnoremap : <Cmd>call GodaCmpCommandlinePre(':')<CR>:

" 他の組込補完と衝突した際に pum.vim 側の表示を閉じる
autocmd MyAutoCmd CompleteChanged *
      \ if pum#visible() | call goda_cmp#hide() | call pum#close() | endif
autocmd MyAutoCmd CmdlineLeave *
      \ if pum#visible() | call goda_cmp#hide() | call pum#close() | endif

" 挿入モード: <Tab> でインライン確定 / ポップアップ移動 / 手動補完を順に切り替える
inoremap <silent><expr> <TAB>
      \ goda_cmp#ui#inline#visible() ? goda_cmp#map#insert_item(0) :
      \ pum#visible() ? '<Cmd>call pum#map#insert_relative(+1, "empty")<CR>' :
      \ (col('.') <= 1 <Bar><Bar> getline('.')[col('.') - 2] =~# '\s') ? '<TAB>' :
      \ goda_cmp#map#manual_complete()
inoremap <silent><expr> <S-Tab>
      \ pum#visible() ? '<Cmd>call pum#map#insert_relative(-1, "empty")<CR>' : '<S-Tab>'
inoremap <silent><expr> <C-n>
      \ pum#visible() ? '<Cmd>call pum#map#select_relative(+1)<CR>' : '<C-n>'
inoremap <silent><expr> <C-p>
      \ pum#visible() ? '<Cmd>call pum#map#select_relative(-1)<CR>' : '<C-p>'
inoremap <silent><expr> <C-y>
      \ pum#visible() ? '<Cmd>call pum#map#confirm()<CR>' : '<C-y>'
inoremap <silent><expr> <C-e>
      \ pum#visible() ? '<Cmd>call goda_cmp#hide()<Bar>call pum#close()<CR>' : '<End>'
inoremap <expr> <C-l> goda_cmp#map#manual_complete()

" コマンドラインモード: 候補選択とコマンド履歴移動 (<Up>/<Down>) を両立する
cnoremap <expr> <Tab>
      \ goda_cmp#ui#inline#visible() ? goda_cmp#map#insert_item(0) :
      \ pum#visible() ? '<Cmd>call pum#map#insert_relative(+1)<CR>' :
      \ goda_cmp#map#manual_complete()
cnoremap <expr> <S-Tab>
      \ pum#visible() ? '<Cmd>call pum#map#insert_relative(-1)<CR>' : '<S-Tab>'
cnoremap <expr> <C-n>
      \ pum#visible() ? '<Cmd>call pum#map#select_relative(+1)<CR>' : '<Down>'
cnoremap <expr> <C-p>
      \ pum#visible() ? '<Cmd>call pum#map#select_relative(-1)<CR>' : '<Up>'
cnoremap <expr> <C-y>
      \ pum#visible() ? '<Cmd>call pum#map#confirm()<CR>' : '<C-y>'
cnoremap <expr> <C-e>
      \ pum#visible() ? '<Cmd>call goda_cmp#hide()<Bar>call pum#close()<CR>' : '<End>'

" pum.vim のプレビューウィンドウに goda-cmp 側の詳細情報を表示する
call pum#set_option(#{
      \   preview: v:true,
      \   previewer: 'goda_cmp#get_previewer',
      \ })

" Neovim では Treesitter コンテキスト判定と組込 LSP 補完ソースを有効化する
if has('nvim')
  call goda_cmp#patch_global(#{
        \   contextFiletype: 'treesitter',
        \   sources: ['nvimlsp', 'vsnip', 'around', 'buffer', 'file', 'register'],
        \ })
endif

" ターミナル補完と自動補完を有効化する
call goda_cmp#enable_terminal()
if mode() ==# 'c' && getcmdtype() ==# ':'
  call goda_cmp#enable_cmdline()
endif
call goda_cmp#enable()
" }}}
