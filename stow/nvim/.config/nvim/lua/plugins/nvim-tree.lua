return {
  "nvim-tree/nvim-tree.lua",
  dependencies = "nvim-tree/nvim-web-devicons",
  lazy = false,
  opts = {
    disable_netrw = true,
    hijack_netrw = false,
    view = { side = "right", relativenumber = true },
    actions = {
      open_file = { quit_on_open = true, window_picker = { enable = false } },
    },
    renderer = { indent_markers = { enable = true } },
    filters = { custom = { ".DS_Store" } },
    git = { ignore = false },
  },
  keys = {
    { "<C-b>", "<cmd>NvimTreeToggle<CR>", desc = "Toggle file explorer" },
    { "<A-f>", "<cmd>NvimTreeFindFileToggle<CR>", desc = "Toggle file explorer on current file" },
    { "<leader>c", "<cmd>NvimTreeCollapse<CR>", desc = "Collapse file explorer" },
    { "<leader>r", "<cmd>NvimTreeRefresh<CR>", desc = "Refresh file explorer" },
  },
}
