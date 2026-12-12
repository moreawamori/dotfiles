" ============================================================================
" goda-term.vim フック設定 (シェルバッファ・組込ターミナル統合)
" ============================================================================

" hook_add {{{
" Go 製設定モジュールのディレクトリを指定する
let g:goda_term#config_dir = expand($BASE_DIR . '/goda-term')

" 設定用の Go ファイルを保存した際に自動ビルドする
autocmd MyAutoCmd BufWritePost */goda-term/*.go call goda_term#build()

" 組込ターミナルの表示方法 (floating / horizontal / vertical)。最後に使ったものを覚える
let g:goda_term_split = get(g:, 'goda_term_split', has('nvim') ? 'floating' : 'horizontal')

" 表示方法ごとの UI パラメータ (サイズは呼び出し時の画面サイズから計算する)
function! GodaTermParams(split) abort
  if a:split ==# 'floating' && has('nvim')
    let width = float2nr(&columns * 0.85)
    let height = float2nr(&lines * 0.8)
    return #{
          \   split: 'floating',
          \   floatingBorder: 'rounded',
          \   winWidth: width,
          \   winHeight: height,
          \   winRow: (&lines - height) / 2 - 1,
          \   winCol: (&columns - width) / 2,
          \ }
  elseif a:split ==# 'vertical'
    return #{ split: 'farright', winWidth: float2nr(&columns * 0.4) }
  elseif a:split ==# ''
    return #{ split: '' }
  endif
  return #{ split: 'horizontal', winHeight: float2nr(&lines * 0.3) }
endfunction

" 現在のタブで最後に使ったターミナルセッション名 (無ければ全タブ共通の 'main')
function! GodaTermCurrentName() abort
  return get(t:, 'goda_term_ui_terminal_last_name', 'main')
endfunction

" セッション {name} を表示している現在タブのウィンドウ ID 一覧
function! GodaTermSessionWins(name) abort
  return range(1, winnr('$'))
        \ ->map({_, nr -> win_getid(nr)})
        \ ->filter({_, id -> getbufvar(winbufnr(id), 'goda_term_name', '') ==# a:name
        \                    && getbufvar(winbufnr(id), '&filetype') ==# 'goda-term-terminal'})
endfunction

" フローティングを除いた通常ウィンドウの数
function! GodaTermNormalWinCount() abort
  if !has('nvim')
    return winnr('$')
  endif
  return range(1, winnr('$'))
        \ ->filter({_, nr -> nvim_win_get_config(win_getid(nr)).relative ==# ''})
        \ ->len()
endfunction

" セッション {name} を {split} で開き、そのまま入力できる状態にする
function! GodaTermOpen(name, split) abort
  " 現在のタブで表示中ならウィンドウを増やさず、そこへ移動する
  let wins = GodaTermSessionWins(a:name)
  if !empty(wins)
    call win_gotoid(wins[0])
    startinsert
    return
  endif
  if a:split !=# ''
    let g:goda_term_split = a:split
  endif
  call goda_term#start(#{
        \   name: a:name,
        \   ui: 'terminal',
        \   uiParams: #{ terminal: extend(GodaTermParams(a:split), #{ startInsert: v:true }) },
        \ })
  if &buftype ==# 'terminal'
    startinsert
  endif
endfunction

" ターミナルのウィンドウを隠す (ジョブは bufhidden=hide なので生きたまま残る)。
" 最後の通常ウィンドウのときは閉じられないので、直前のバッファか空バッファに差し替える
function! GodaTermHide() abort
  let is_float = has('nvim') && nvim_win_get_config(0).relative !=# ''
  if is_float || GodaTermNormalWinCount() > 1
    close
    return
  endif
  let alt = bufnr('#')
  if alt > 0 && alt != bufnr('%') && buflisted(alt)
    buffer #
  else
    enew
  endif
endfunction

" 現在のセッションを開閉する。
" 表示中でフォーカスしていれば隠し、別ウィンドウにあればそこへ移動し、隠れていれば再表示する
function! GodaTermToggle() abort
  let name = GodaTermCurrentName()
  let wins = GodaTermSessionWins(name)
  if empty(wins)
    call GodaTermOpen(name, g:goda_term_split)
  elseif index(wins, win_getid()) >= 0
    call GodaTermHide()
  else
    call win_gotoid(wins[0])
    startinsert
  endif
endfunction

" 現在のセッションを {split} で開き直す (表示中なら一度隠してから開く)
function! GodaTermOpenAs(split) abort
  let name = GodaTermCurrentName()
  for id in GodaTermSessionWins(name)
    call win_gotoid(id)
    call GodaTermHide()
  endfor
  call GodaTermOpen(name, a:split)
endfunction

" 新しいセッションを追加して、最後に使った表示方法で開く
function! GodaTermNew() abort
  let names = goda_term#sessions()
  let n = 2
  while index(names, 'term-' . n) >= 0
    let n += 1
  endwhile
  call GodaTermOpen('term-' . n, g:goda_term_split)
endfunction

" 組込ターミナルのセッション一覧から選んで開く。
" ターミナル上で呼んだときはそのウィンドウで切り替え、それ以外では最後の表示方法で開く
function! GodaTermSelect() abort
  let names = goda_term#sessions()
        \ ->filter({_, n -> get(goda_term#get_current(n), 'ui', '') ==# 'terminal'})
  if empty(names)
    echo 'goda-term: ターミナルセッションがありません'
    return
  endif
  let split = &filetype ==# 'goda-term-terminal' ? '' : g:goda_term_split
  if has('nvim')
    " (Vim script のラムダは Lua から呼べないので、コールバックは Lua 側で作る。
    "  snacks の vim.ui.select は picker オブジェクトを返し Vim 側へ変換できないため、戻り値は捨てる)
    call luaeval('(function() vim.ui.select(_A[1], { prompt = _A[2] }, function(name)'
          \ . ' if name then vim.fn.GodaTermOpen(name, _A[3]) end end) end)()',
          \ [names, 'ターミナルセッション', split])
  else
    let i = inputlist(['ターミナルセッション:']
          \ + names->copy()->map({i, n -> (i + 1) . '. ' . n}))
    if i > 0 && i <= len(names)
      call GodaTermOpen(names[i - 1], split)
    endif
  endif
endfunction

" <leader>ts: シェル UI バッファを開く
nnoremap <silent> <leader>ts <Cmd>call goda_term#start(#{
      \   name: get(t:, 'goda_term_ui_shell_last_name', 'shell-' . win_getid()),
      \   ui: 'shell',
      \ })<CR>
" <leader>tt: 組込ターミナルを開閉 (誤って閉じても同じキーで同じセッションに戻れる)
nnoremap <silent> <leader>tt <Cmd>call GodaTermToggle()<CR>
" <leader>tf / tj / tl: フローティング / 下分割 / 右分割で開き直す
nnoremap <silent> <leader>tf <Cmd>call GodaTermOpenAs('floating')<CR>
nnoremap <silent> <leader>tj <Cmd>call GodaTermOpenAs('horizontal')<CR>
nnoremap <silent> <leader>tl <Cmd>call GodaTermOpenAs('vertical')<CR>
" <leader>tn: 新しいセッション / <leader>tL: セッション一覧から選ぶ
nnoremap <silent> <leader>tn <Cmd>call GodaTermNew()<CR>
nnoremap <silent> <leader>tL <Cmd>call GodaTermSelect()<CR>
" }}}

" hook_source {{{
" }}}

" goda-term-terminal {{{
" ターミナルバッファ用キーマップ
nnoremap <buffer> <CR> <Cmd>call goda_term#ui#do_action('executeLine')<CR>
" q はウィンドウを隠すだけ (ジョブは終了しない)。本当に終了したいときは :bdelete!
nnoremap <buffer><silent> q <Cmd>call GodaTermHide()<CR>
" Terminal モードからノーマルモードへ (<Esc><Esc> は単発 <Esc> を遅らせるので避ける)
tnoremap <buffer> <C-]> <C-\><C-n>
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
