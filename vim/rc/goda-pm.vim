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

" エディタのバージョン文字列を取得する（アップグレード時の古いステート破棄判定用）
function! s:detect_editor_version() abort
  if has('nvim')
    return matchstr(execute('version'), 'NVIM\s\+\zs\S\+')
  endif
  return string(v:versionlong)
endfunction

" AppImage 起動ごとに変わる /tmp/.mount_* パスやエディタ更新時の古いステートを自動補正する
function! s:sync_startup_runtime(base_path) abort
  let state_name = fnamemodify(v:progname, ':r')
  let state_dir = a:base_path . '/' . state_name
  let startup_file = state_dir . '/startup.vim'
  let state_file = state_dir . '/state.vim'
  let version_file = state_dir . '/editor_version'
  let current_version = s:detect_editor_version()

  " エディタのバージョンが変わっていたら古いステートを破棄して再生成させる
  if filereadable(version_file) && get(readfile(version_file), 0, '') !=# current_version
    call delete(startup_file)
    call delete(state_file)
  endif
  if isdirectory(state_dir)
    call writefile([current_version], version_file)
  endif

  if !filereadable(startup_file)
    return
  endif

  let lines = readfile(startup_file)
  let current_runtime = substitute(goda_pm#util#_substitute_path($VIMRUNTIME), '[/\\]$', '', '')
  let changed = v:false
  let found_rtp = v:false

  for i in range(len(lines))
    if lines[i] =~# '^let &runtimepath = '
      let found_rtp = v:true
      " AppImage (/tmp/.mount_*) は毎回マウント先が変わるため、現在のマウント先へ即時書き換える
      if current_runtime =~# '^/tmp/\.mount_'
        let mount_root = matchstr(current_runtime, '^/tmp/\.mount_[^/]\+')
        let updated = substitute(lines[i], '/tmp/\.mount_[^/,''"]\+', mount_root, 'g')
        if updated !=# lines[i]
          let lines[i] = updated
          let changed = v:true
        endif
      endif

      " 書き換え後も現在の $VIMRUNTIME が含まれない場合はステート自体を再生成させる
      if stridx(lines[i], current_runtime) < 0
        call delete(startup_file)
        call delete(state_file)
        return
      endif
      break
    endif
  endfor

  if changed && found_rtp
    call writefile(lines, startup_file)
  endif
endfunction

call s:sync_startup_runtime(s:goda_pm_base)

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

" ステート生成完了を通知し、現在のエディタバージョンを記録する
autocmd MyAutoCmd User GodaPm:makeStatePost
      \ : let s:vdir = s:goda_pm_base . '/' . fnamemodify(v:progname, ':r')
      \ | if isdirectory(s:vdir)
      \ |   call writefile([s:detect_editor_version()], s:vdir . '/editor_version')
      \ | endif
      \ | echohl MoreMsg
      \ | echomsg 'goda-pm: ステート生成が完了しました (初回は Neovim 再起動後に :GodaPmInstall → :GodaPmMakeState を実行してください)'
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
