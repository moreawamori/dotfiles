" ============================================================================
" 起動高速化: 使用しない標準バンドルプラグインの読み込みを抑止する
" ============================================================================

" netrw や圧縮アーカイブ系など、外部プラグインや標準機能で代替するものを無効化する
" ※ shada / matchit は履歴 (fileold) や括弧ジャンプで利用するため無効化しない
let g:loaded_logiPat           = 1
let g:loaded_getscriptPlugin   = 1
let g:loaded_gzip              = 1
let g:loaded_man               = 1
let g:loaded_matchparen        = 1
let g:loaded_netrwFileHandlers = 1
let g:loaded_netrwPlugin       = 1
let g:loaded_netrwSettings     = 1
let g:loaded_rrhelper          = 1
let g:loaded_spellfile_plugin  = 1
let g:loaded_tarPlugin         = 1
let g:loaded_tutor_mode_plugin = 1
let g:loaded_vimballPlugin     = 1
let g:loaded_zipPlugin         = 1
