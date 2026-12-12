vim.g.netrw_liststyle = 3
vim.g.copilot_node_command = vim.fn.exepath("node")
vim.g.node_host_prog = vim.fn.expand("~/.local/bin/neovim-node-host")

local opt = vim.opt
opt.undodir = vim.fn.expand("~/.vim/undodir")
opt.undofile = true
opt.swapfile = true

opt.relativenumber = true
opt.number = true

opt.tabstop = 4
opt.shiftwidth = 4
opt.expandtab = true

opt.wrap = true
opt.linebreak = true

opt.ignorecase = true
opt.smartcase = true

opt.cursorline = true

opt.termguicolors = true
opt.background = "dark"
opt.signcolumn = "yes"

opt.backspace = "indent,eol,start"

opt.splitright = true
opt.splitbelow = true

opt.foldmethod = "expr"
opt.foldexpr = "v:lua.vim.treesitter.foldexpr()"
opt.foldcolumn = "1"
opt.foldlevel = 99
opt.foldlevelstart = 99
opt.foldenable = true

opt.mouse = 'a'
