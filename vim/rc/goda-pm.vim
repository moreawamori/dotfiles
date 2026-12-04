" ============================================================================
" goda-pm.vim ブートストラップ設定 (Vim / Neovim 両対応)
" ============================================================================

" プラグイン本体とキャッシュの保存先ディレクトリを準備する
const s:goda_pm_base = expand('~/.cache/goda-pm')
if !isdirectory(s:goda_pm_base)
  call mkdir(s:goda_pm_base, 'p')
endif

" 未インストールの起動必須プラグインを自動 clone して runtimepath に追加する
function! s:goda_pm_init_plugin(plugin) abort
  let dir = s:goda_pm_base . '/repos/github.com/' . a:plugin
  if !isdirectory(dir)
    execute '!git clone'
          \ shellescape('https://github.com/' . a:plugin)
          \ shellescape(dir)
  endif
  if !isdirectory(dir)
    throw printf('Plugin directory was not created: %s', dir)
  endif
  execute 'set runtimepath^=' . fnameescape(substitute(fnamemodify(dir, ':p'), '[/\\]$', '', ''))
endfunction

" goda-pm.vim と通信基盤 goda.vim は管理コマンド実行時にも必要なため常時読み込む
call s:goda_pm_init_plugin('Shougo/goda-pm.vim')
call s:goda_pm_init_plugin('Shougo/goda.vim')

" Go 製のプラグイン管理設定モジュール (main.go) の配置先を指定する
let g:goda_pm#config_dir = expand($BASE_DIR . '/goda-pm')

" キャッシュ済みステートの読み込みに失敗した場合（初回起動や更新後）に再生成する
if goda_pm#min#load_state(s:goda_pm_base)
  call s:goda_pm_init_plugin('Shougo/goda-pm-ext-lazy.vim')

  " ステート未生成時でも最低限の操作ができるよう基本設定をフォールバック読込する
  for s:rc in ['init.rc.vim', 'option.rc.vim', 'mapping.rc.vim']
    execute 'source' fnameescape(expand($BASE_DIR . '/' . s:rc))
  endfor
  if has('nvim')
    execute 'source' fnameescape(expand($BASE_DIR . '/neovim.rc.vim'))
  endif

  autocmd MyAutoCmd VimEnter * ++once
        \ : echohl WarningMsg
        \ | echomsg 'goda-pm: 初回起動または設定変更のためステートを生成します...'
        \ | echohl NONE
        \ | call goda_pm#make_state(s:goda_pm_base)
endif

" ステート生成完了を通知する
autocmd MyAutoCmd User GodaPm:makeStatePost
      \ : echohl MoreMsg
      \ | echomsg 'goda-pm: ステート生成が完了しました (:GodaPmInstall で未導入プラグインを取得できます)'
      \ | echohl NONE

" Vim 環境でも TOML 内のフック構文ハイライトを有効にする
if !has('nvim')
  autocmd MyAutoCmd CursorHold */vim/rc/*.toml call goda_pm#toml_syntax()
endif

" プラグイン管理用の便利コマンドを定義する
command! GodaPmMakeState call goda_pm#make_state(s:goda_pm_base)
command! GodaPmClearState call goda_pm#clear_state()
command! GodaPmBuild call goda_pm#build()
command! GodaPmInstall call goda_pm#async_ext_action('installer', 'install')
command! -nargs=* GodaPmUpdate call goda_pm#async_ext_action('installer', 'update',
      \ empty([<f-args>]) ? {} : #{ names: [<f-args>] })
