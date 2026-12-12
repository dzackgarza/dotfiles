return {
  { "preservim/nerdcommenter" },
  {
    "numToStr/Comment.nvim",
    config = function()
      local toggle = require("Comment.api").toggle.linewise
      for _, key in ipairs({ "<C-_>", "<C-c>", "<C-/>" }) do
        vim.keymap.set("n", key, toggle.current, { silent = true })
        vim.keymap.set("v", key, "<Esc><cmd>lua require('Comment.api').toggle.linewise(vim.fn.visualmode())<CR>", { silent = true })
      end
    end,
  },
}
