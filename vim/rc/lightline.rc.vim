" Vim 用の軽量ステータスライン設定 (Neovim では lualine.nvim を使用)
let g:lightline = {
      \ 'enable': {'tabline': 1},
      \ 'colorscheme': 'iceberg',
      \ 'active': {
      \   'left': [
      \     [ 'mode', 'paste' ],
      \     [ 'readonly', 'relativepath', 'modified' ],
      \   ],
      \   'right': [
      \     [ 'lineinfo' ],
      \     [ 'percent' ],
      \     [ 'fileformat', 'fileencoding', 'filetype' ],
      \   ],
      \ },
      \ 'inactive': {
      \   'left': [ [ 'relativepath', 'modified' ] ],
      \   'right': [ [ 'lineinfo' ], [ 'percent' ] ],
      \ },
      \ 'separator': {'left': "\ue0b0", 'right': "\ue0b2"},
      \ 'subseparator': {'left': "\ue0b1", 'right': "\ue0b3"}
      \ }
