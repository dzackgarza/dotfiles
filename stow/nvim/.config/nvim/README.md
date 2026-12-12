# Neovim

[init.lua](init.lua) loads the shared editor settings and lazy.nvim. Edit [options](lua/config/options.lua) for buffers and providers, [keymaps](lua/config/keymaps.lua) for editor shortcuts and [autocmds](lua/config/autocmds.lua) for file events. Keep plugin settings and shortcuts with their [plugin specifications](lua/plugins/).

The leader key is comma. Use `:verbose nmap`, `:verbose imap` or `:verbose xmap` with a key sequence to see its active mapping and source. For example, `:verbose nmap ,cc` shows the line comment mapping. Use `:Lazy` to inspect loaded plugins.
