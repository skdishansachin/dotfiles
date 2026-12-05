vim.g.mapleader = " "
vim.g.maplocalleader = " "
vim.g.netrw_banner = 0   
vim.o.relativenumber = true
vim.o.clipboard = "unnamedplus"
vim.o.undofile = true
vim.o.ignorecase = true
vim.o.smartcase = true
vim.o.completeopt = "menu,menuone,noselect,popup,fuzzy"
vim.o.complete = ".,w,b,u"
vim.o.autocomplete = true
vim.opt.laststatus = 0

vim.cmd("colorscheme gruvbox-dark-hard")   

vim.pack.add({
  'https://github.com/nvim-treesitter/nvim-treesitter',
})

require('nvim-treesitter').install({
  'c',
  'cpp',
  'zig',
  'asm',
  'markdown',
  'markdown_inline',
  'bash',
})

vim.api.nvim_create_autocmd('FileType', {
  callback = function()
    pcall(vim.treesitter.start)
  end,
})
