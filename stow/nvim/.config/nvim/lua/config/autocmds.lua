local autocmd_group = vim.api.nvim_create_augroup("CustomPythonFolds", { clear = true })

vim.api.nvim_create_autocmd("BufReadPost", {
    pattern = "*.py",
    desc = "Apply code folds after reading Python file",
    callback = function()
        vim.schedule(function()
            vim.cmd("normal! zx")
        end)
    end,
    group = autocmd_group,
})
