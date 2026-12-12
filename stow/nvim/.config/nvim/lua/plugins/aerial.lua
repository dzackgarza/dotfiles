return {
  "stevearc/aerial.nvim",
  dependencies = { "nvim-tree/nvim-web-devicons" },
  cmd = { "AerialToggle", "AerialOpen", "AerialNavToggle" },
  init = function()
    vim.keymap.set("n", "<Tab>", function()
      local ok, aerial = pcall(require, "aerial")
      if not ok then
        return
      end
      if vim.bo.filetype == "aerial" then
        vim.cmd("wincmd p")
      elseif aerial.is_open() then
        aerial.focus()
      else
        aerial.toggle({ focus = true })
      end
    end, { desc = "Toggle focus between outline and source" })

    vim.api.nvim_create_autocmd("FileType", {
      pattern = "aerial",
      callback = function(args)
        local buf = args.buf
        local ok_aerial, aerial = pcall(require, "aerial")
        if not ok_aerial then
          return
        end
        vim.keymap.set("n", "<CR>", function()
          aerial.select()
          aerial.close()
        end, { buffer = buf, silent = true, desc = "Jump to symbol and close Aerial" })
      end,
    })
  end,
  keys = {
    {
      ",o",
      function()
        require("aerial").toggle({ focus = true, direction = "float" })
      end,
      desc = "Aerial Outline (float)",
      silent = true,
    },
    { "<leader>an", "<cmd>AerialNavToggle<cr>", desc = "Aerial Nav", silent = true },
  },
  opts = {
    layout = {
      default_direction = "right",
      placement = "edge",
      width = 0.35,
      min_width = 40,
    },
    backends = { "lsp", "treesitter", "python" },
    filter_kind = {
      python = { "Class", "Function", "Method" },
      markdown = false,
    },
    manage_folds = false,
    link_folds_to_tree = true,
    link_tree_to_folds = true,
    show_guides = true,
  },
}
