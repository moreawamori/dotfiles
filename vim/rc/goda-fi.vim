" ============================================================================
" goda-fi.vim フック設定 (旧 ddu.vim 相当のファインダー・ファイラー操作)
" ============================================================================

" hook_add {{{
" Go 製設定モジュールのディレクトリを指定する
let g:goda_fi#config_dir = expand($BASE_DIR . '/goda-fi')

" 設定用の Go ファイルを保存した際に自動ビルドする
autocmd MyAutoCmd BufWritePost */goda-fi/*.go call goda_fi#build()

" ファジーファインダー / ファイラー (<leader>f* に統一)
" <leader>ff: カーソル位置・履歴・Git管理ファイル・カレントを統合検索する
nnoremap <silent> <leader>ff <Cmd>call goda_fi#start(#{
      \   name: 'files-' . win_getid(),
      \   sources: ['filepoint', 'fileold']
      \     + (finddir('.git', ';') !=# '' ? ['filegit'] : ['filerec'])
      \     + [#{ name: 'file', params: #{ new: v:true } }],
      \   unique: v:true,
      \   resume: v:true,
      \   uiParams: #{
      \     ff: #{
      \       split: has('nvim') ? 'floating' : 'horizontal',
      \       displaySourceName: 'short',
      \     },
      \   },
      \ })<CR>

" <leader>fF: カレントディレクトリ基準のファイル一覧を開く
nnoremap <silent> <leader>fF <Cmd>call goda_fi#start(#{
      \   name: 'files',
      \   sources: [#{ name: 'file', options: #{ path: getcwd() } }],
      \   uiParams: #{
      \     ff: #{ split: has('nvim') ? 'floating' : 'horizontal' },
      \   },
      \ })<CR>

" <leader>fe / <leader>fE: ファイラーを編集中ファイルのディレクトリ / カレントで開く
nnoremap <silent> <leader>fe <Cmd>call goda_fi#start(#{
      \   name: 'filer-' . win_getid(),
      \   ui: 'filer',
      \   resume: v:false,
      \   sources: [#{
      \     name: 'file',
      \     options: #{
      \       path: isdirectory(expand('%:p:h')) ? expand('%:p:h') : getcwd(),
      \       columns: ['filename'],
      \     },
      \   }],
      \ })<CR>
nnoremap <silent> <leader>fE <Cmd>call goda_fi#start(#{
      \   name: 'filer-' . win_getid(),
      \   ui: 'filer',
      \   resume: v:true,
      \   sources: [#{
      \     name: 'file',
      \     options: #{ path: getcwd(), columns: ['filename'] },
      \   }],
      \ })<CR>

" <leader>fg / <leader>fw: ripgrep によるプロジェクト全文検索 (インタラクティブ / カーソル語即時)
nnoremap <silent> <leader>fg <Cmd>call goda_fi#start(#{
      \   name: 'search',
      \   sources: ['rg'],
      \   resume: v:false,
      \   sourceOptions: #{ rg: #{ volatile: v:true } },
      \ })<CR>
nnoremap <silent> <leader>fw <Cmd>call goda_fi#start(#{
      \   name: 'search',
      \   sources: ['rg'],
      \   resume: v:false,
      \   uiParams: #{ ff: #{ ignoreEmpty: v:true } },
      \   sourceParams: #{ rg: #{ input: input('Pattern: ', expand('<cword>')) } },
      \ })<CR>

" <leader>fb / <leader>fr / <leader>fc / <leader>fp: バッファ・レジスタ・設定ファイル・プラグイン一覧
nnoremap <silent> <leader>fb <Cmd>call goda_fi#start(#{ name: 'buffers', sources: ['buffer'] })<CR>
nnoremap <silent> <leader>fr <Cmd>call goda_fi#start(#{ name: 'register', sources: ['register'] })<CR>
nnoremap <silent> <leader>fc <Cmd>call goda_fi#start(#{
      \   name: 'files',
      \   sources: ['filerec'],
      \   sourceOptions: #{
      \     filerec: #{ path: expand($BASE_DIR), sorters: ['sorteralpha'] },
      \   },
      \   uiParams: #{
      \     ff: #{ split: has('nvim') ? 'floating' : 'horizontal' },
      \   },
      \   resume: v:true,
      \ })<CR>
nnoremap <silent> <leader>fp <Cmd>call goda_fi#start(#{ name: 'plugins', sources: ['goda_pm'] })<CR>

" /: 現在バッファの行検索をファインダーで開く
nnoremap <silent> / <Cmd>call goda_fi#start(#{
      \   name: 'search',
      \   sources: ['line'],
      \   resume: v:false,
      \   uiParams: #{ ff: #{ ignoreEmpty: v:true } },
      \   sourceParams: #{ line: #{ ignoreEmptyInput: v:true } },
      \   input: escape(input('Pattern: '), ' '),
      \ })<CR>

" <leader>gg / <leader>gb: Git ステータス (o でハンク展開 + 横並び Diff プレビュー) / ブランチ切替
nnoremap <silent> <leader>gg <Cmd>call goda_fi#start(#{
      \   name: 'git-status',
      \   sources: ['gitstatus'],
      \   resume: v:false,
      \   uiParams: #{
      \     ff: #{
      \       displayTree: v:true,
      \       split: has('nvim') ? 'floating' : 'horizontal',
      \       winRow: 2,
      \       winCol: 3,
      \       winWidth: '&columns * 42 / 100',
      \       winHeight: '&lines - 8',
      \       floatingTitle: ' Git Status (o:ハンク展開 s/Enter:Stage C:Commit a:操作) ',
      \       previewFloating: has('nvim') ? v:true : v:false,
      \       previewSplit: 'vertical',
      \       previewWidth: '&columns * 50 / 100',
      \       previewHeight: '&lines - 8',
      \       previewFloatingTitle: ' Diff Preview ',
      \     },
      \   },
      \ })<CR>
nnoremap <silent> <leader>gb <Cmd>call goda_fi#start(#{
      \   name: 'git-branch',
      \   sources: ['gitbranch'],
      \   resume: v:false,
      \   uiParams: #{
      \     ff: #{
      \       split: has('nvim') ? 'floating' : 'horizontal',
      \       winRow: 2,
      \       winCol: 3,
      \       winWidth: '&columns * 42 / 100',
      \       winHeight: '&lines - 8',
      \       floatingTitle: ' Git Branch (Enter:切替 a:作成/削除) ',
      \       previewFloating: has('nvim') ? v:true : v:false,
      \       previewSplit: 'vertical',
      \       previewWidth: '&columns * 50 / 100',
      \       previewHeight: '&lines - 8',
      \       previewFloatingTitle: ' Git Log ',
      \     },
      \   },
      \ })<CR>
" }}}

" hook_source {{{
" フィルタープロンプト中の現在行強調とカーソル上下移動 (<C-f>/<C-b>) を設定する
autocmd MyAutoCmd User GodaFi:uiOpenFilterWindow call s:goda_fi_filter_enter()
autocmd MyAutoCmd User GodaFi:uiCloseFilterWindow call s:goda_fi_filter_leave()

function! s:goda_fi_filter_enter() abort
  set cursorline
  cnoremap <buffer> <C-f> <Cmd>call goda_fi#ui#do_action('cursorNext', #{ loop: v:true })<CR>
  cnoremap <buffer> <C-b> <Cmd>call goda_fi#ui#do_action('cursorPrevious', #{ loop: v:true })<CR>
endfunction

function! s:goda_fi_filter_leave() abort
  set nocursorline
  silent! cunmap <buffer> <C-f>
  silent! cunmap <buffer> <C-b>
endfunction

" 選択中ファイル/ディレクトリを起点に ripgrep 検索へ遷移するヘルパー
function! GodaFiGrepItem() abort
  let item = goda_fi#ui#get_item()
  let path = item->get('action', {})->get('path', '')
  if empty(path)
    return
  endif
  let dir = isdirectory(path) ? path : fnamemodify(path, ':h')
  let pattern = input('Pattern: ')
  if empty(pattern)
    return
  endif
  call goda_fi#start(#{
        \   name: 'search',
        \   push: v:true,
        \   sources: [#{
        \     name: 'rg',
        \     options: #{ path: dir },
        \     params: #{ input: pattern },
        \   }],
        \ })
endfunction

" 隠しファイルフィルタ (matcherhidden) の ON/OFF を切り替えるヘルパー
function! GodaFiToggleHidden(name) abort
  let matchers = goda_fi#get_current()
        \ ->get('sourceOptions', {})
        \ ->get(a:name, {})
        \ ->get('matchers', [])
        \ ->copy()
  let idx = matchers->index('matcherhidden')
  if idx >= 0
    call remove(matchers, idx)
  else
    call add(matchers, 'matcherhidden')
  endif
  return matchers
endfunction
" }}}

" goda-fi-ff {{{
" ファジーファインダー (ff) バッファ内の標準キーマップ
nnoremap <buffer> <CR> <Cmd>call goda_fi#ui#do_action('itemAction')<CR>
nnoremap <buffer> <Space> <Cmd>call goda_fi#ui#do_action('toggleSelectItem')<CR>
nnoremap <buffer> * <Cmd>call goda_fi#ui#do_action('toggleAllItems')<CR>
nnoremap <buffer> i <Cmd>call goda_fi#ui#do_action('openFilterWindow')<CR>
nnoremap <buffer> p <Cmd>call goda_fi#ui#do_action('toggleAutoAction')<CR>
nnoremap <buffer> P <Cmd>call goda_fi#ui#do_action('preview', #{ toggle: v:true })<CR>
nnoremap <buffer> q <Cmd>call goda_fi#ui#do_action('quit')<CR>
nnoremap <buffer> a <Cmd>call goda_fi#ui#do_action('chooseAction')<CR>
nnoremap <buffer> o <Cmd>call goda_fi#ui#do_action('expandItem', #{ mode: 'toggle' })<CR>
nnoremap <buffer> c <Cmd>call goda_fi#ui#do_action('itemAction', #{ name: 'cd' })<CR>
nnoremap <buffer> <C-l> <Cmd>call goda_fi#ui#do_action('redraw')<CR>
nnoremap <buffer> d <Cmd>call goda_fi#ui#do_action('itemAction', #{ name: 'delete' })<CR>
nnoremap <buffer> e <Cmd>call goda_fi#ui#do_action('itemAction', #{ name: 'edit' })<CR>
nnoremap <buffer> v <Cmd>call goda_fi#ui#do_action('itemAction', #{ name: 'open', params: #{ command: 'vsplit' } })<CR>
nnoremap <buffer> t <Cmd>call goda_fi#ui#do_action('itemAction', #{ name: 'tabopen' })<CR>
nnoremap <buffer> r <Cmd>call goda_fi#ui#do_action('itemAction', #{ name: 'quickfix' })<CR>
nnoremap <buffer> yy <Cmd>call goda_fi#ui#do_action('itemAction', #{ name: 'yank' })<CR>
nnoremap <buffer> s <Cmd>call goda_fi#ui#do_action('itemAction', #{ name: 'toggleStage' })<CR>
nnoremap <buffer> C <Cmd>call goda_fi#ui#do_action('itemAction', #{ name: 'commit' })<CR>
nnoremap <buffer> gr <Cmd>call GodaFiGrepItem()<CR>
xnoremap <silent><buffer> <Space> <Cmd>call goda_fi#ui#do_action('toggleSelectItem')<CR>
" }}}

" goda-fi-filer {{{
" ファイラー (filer) バッファ内の標準キーマップ
nnoremap <buffer> <Space> <Cmd>call goda_fi#ui#do_action('toggleSelectItem')<CR>
nnoremap <buffer> * <Cmd>call goda_fi#ui#do_action('toggleAllItems')<CR>
nnoremap <buffer> i <Cmd>call goda_fi#ui#do_action('openFilterWindow')<CR>
nnoremap <buffer> a <Cmd>call goda_fi#ui#do_action('chooseAction')<CR>
nnoremap <buffer> o <Cmd>call goda_fi#ui#do_action('expandItem', #{ mode: 'toggle' })<CR>
nnoremap <buffer> q <Cmd>call goda_fi#ui#do_action('quit')<CR>
nnoremap <buffer> c <Cmd>call goda_fi#ui#multi_actions([
      \ ['itemAction', #{ name: 'copy' }],
      \ ['clearSelectAllItems'],
      \ ])<CR>
nnoremap <buffer> m <Cmd>call goda_fi#ui#do_action('itemAction', #{ name: 'move' })<CR>
nnoremap <buffer> p <Cmd>call goda_fi#ui#do_action('itemAction', #{ name: 'paste' })<CR>
nnoremap <buffer> P <Cmd>call goda_fi#ui#do_action('preview', #{ toggle: v:true })<CR>
nnoremap <buffer> yy <Cmd>call goda_fi#ui#multi_actions([
      \ ['itemAction', #{ name: 'yank' }],
      \ ['clearSelectAllItems'],
      \ ])<CR>
nnoremap <buffer> h <Cmd>call goda_fi#ui#do_action('itemAction', #{ name: 'narrow', params: #{ path: '..' } })<CR>
nnoremap <buffer><expr> <CR>
      \ goda_fi#ui#get_item()->get('isTree', v:false)
      \ ? "<Cmd>call goda_fi#ui#do_action('itemAction', #{ name: 'narrow' })<CR>"
      \ : "<Cmd>call goda_fi#ui#do_action('itemAction', #{ name: 'open' })<CR>"
nnoremap <buffer><expr> l
      \ goda_fi#ui#get_item()->get('isTree', v:false)
      \ ? "<Cmd>call goda_fi#ui#do_action('itemAction', #{ name: 'narrow' })<CR>"
      \ : "<Cmd>call goda_fi#ui#do_action('itemAction', #{ name: 'open' })<CR>"
nnoremap <buffer> N <Cmd>call goda_fi#ui#do_action('itemAction', #{ name: 'newFile' })<CR>
nnoremap <buffer> K <Cmd>call goda_fi#ui#do_action('itemAction', #{ name: 'newDirectory' })<CR>
nnoremap <buffer> r <Cmd>call goda_fi#ui#do_action('itemAction', #{ name: 'rename' })<CR>
nnoremap <buffer> d <Cmd>call goda_fi#ui#do_action('itemAction', #{ name: 'delete' })<CR>
nnoremap <buffer> D <Cmd>call goda_fi#ui#do_action('itemAction', #{ name: 'trash' })<CR>
nnoremap <buffer> u <Cmd>call goda_fi#ui#do_action('itemAction', #{ name: 'undo' })<CR>
nnoremap <buffer> . <Cmd>call goda_fi#ui#multi_actions([
      \ ['updateOptions', #{ sourceOptions: #{ file: #{ matchers: GodaFiToggleHidden('file') } } }],
      \ ['redraw', #{ method: 'refreshItems' }],
      \ ])<CR>
nnoremap <buffer> gr <Cmd>call GodaFiGrepItem()<CR>
nnoremap <buffer> <C-l> <Cmd>call goda_fi#ui#do_action('redraw')<CR>
" }}}
