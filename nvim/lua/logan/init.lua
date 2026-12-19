-- To quit vim normally: ":q", ":qa", ":wq"
-- To quit vim with an error code to abort git commands: ":cq"
-- To view messages which includes print statements and debug statements: ":messages", ":mes"
-- To clear messages and to put messages content in the buffer: ":messages clear", ":mes clear", ":put =execute('messages')"
-- To re-source the config, ":source {path to config or % from init.lua}"
-- To run some lua code visually select the code then do, ":source"
-- To see installed plugins, save to update plugins, ":packupdate"
-- To remove installed plugin, ":packdel <plugin_name>"
-- To see LSP status, ":checkhealth vim.lsp"
-- To restart LSP, ":lsp restart"
-- To stop LSP, ":lsp stop"
-- To see Treesitter info at cursor, ":Inspect"
-- To see all keymaps, ":h index"
-- To run command, ":'<,'>norm {command}"
-- To run command in matching positions, ":'<,'>g/{pattern}/norm {command}"
-- To replace in matching positions, ":'<,'>s/{pattern}/{replacement}/g", ":'<,'>s{no|m}/{pattern}/{replacement}/g{i|I}"
-- To use magic and case sensitivity in search, ":\v{pattern}", ":\V{pattern}", ":\C{pattern}", ":\c{pattern}"
-- To see lua objects, ":lua =vim"
-- To run lua code, ":lua print('what')"
-- To run a lua file, ":luafile {path to lua file}"
-- To refresh the buffer, ":e!"
-- To go to alternative buffer, "<C-6>"
-- To move window to new tab, "<C-w>T"
-- To use terminal: ":term", "i", "<C-\><C-n>"
-- To use quickfix list: ":copen", ":cclose", ":cnext", ":cprev", "[q", "]q"
-- To use quickfix list history: ":chi", ":chistory", ":{number}chi"
-- To use location list: ":lopen", ":lclose", ":lnext", ":lprev", "[l", "]l"
-- To use quickfix list history: ":lhi", ":lhistory", ":{number}lhi"
-- To use tag stack: "<C-]>", "<C-t>"
-- To reset "C-u" and "C-d" scrolling distance, ":set scroll=0"
-- To scroll horizontally: "zh", "zl", "zH", "zL"
-- To remove search highlight: ":nohl", "<C-l>"
-- To move between words: "w", "W", "b", "B", "e", "E", "ge", "gE"
-- To edit command-line command in command-line window: "<C-f>"
-- To return from command-line window with command: "<C-c>"
-- To search through command history: "q:"
-- To search through search history: "q/"
-- To edit macros, paste from and yank to registers: ""{register}p", ""{register}y"
-- To paste from registers in insert mode, and use expression register: "<C-r>{register}", "<C-r>="
-- To record macros, and clear recorded macros: "q{register}{recording}q", "q{register}q"
-- To set and jump to marks: "m{mark}", "'{mark}", "`{mark}"
-- To open the link under the cursor in a browser (use norm to open multiple links): "gx"
-- To open the file path under the cursor (use norm to open mulitple files): "gf", "<C-w>f", "<C-w>gf"
-- To view undo branches: ":undol", ":undolist"
-- To jump to an undo branch: ":undo {number}"
-- To get a list of recent buffers: ":ls", ":ls t"
-- To get a list of previous files: ":browse oldfiles", ":bro ol"
-- To get a list of all keymaps: ":map"
-- To view and set the conceal level of text: ":set cole?", ":set cole={number}"
-- To list available commands: ":<C-d>", ":<C-space>"
-- To create and start editing a new file: ":e {filename}"
-- To execute the current file as bash script: ":!chmod +x %", ":!bash %:p"
-- To diff files and use changes: ":windo diffthis", ":bufdo diffoff", "dp", "do"
-- To sort lines of text: ":'<,'>sort"
-- To make all windows the same size: "<C-w>="
-- To set and reset the height of the current window: ":resize{number}", ":res{number}", ":res", "horizontal resize{number}", ":hor res{number}", ":hor res"
-- To set and reset the width of the current window: ":vertical resize{number}", ":vert res{number}", ":vert res"
-- To set args to many files and to navigate args: ":args {file name or path with wildcards}", "[a", "]a"
-- To set, unset, and view setting for fixing eol on save: ":set nofixeol", ":set fixeol", ":set nofixeol?", ":set fixeol?"
-- To select a treesitter node, and expand/shift selection by repeating the command ending: "van", "vin", "v[n", "v]n", "an", "in", "[n", "]n"
-- To update treesitter parsers: ":TSUpdate"
-- To use multi-cursors:
-- - Q: place cursor
-- - c-l: clear cursors
-- - gQ: restore cursors
-- - q=: toggle follow mode
-- - ]C [C: cycle through cursors
-- - zq{motion} zq*: place cursors
-- completion commands:
-- - "<C-x> <C-o>": omni complete (includes lsp)
-- - "<C-x> <C-n>" or "<C-x> <C-p>": buffer words completion
-- - "<C-x> <C-l>": buffer line completion
-- - "<C-x> <C-f>": file path completion
-- Imporant registers:
-- - /: last search
-- - ": last yank/delete/cut
-- - +: system clipboard
-- - 0: last yank
-- Important marks:
-- - a-z: local file
-- - A-Z: global

vim.opt.tabstop = 4
vim.opt.shiftwidth = 4
vim.opt.expandtab = true

vim.opt.splitbelow = true
vim.opt.splitright = true

vim.opt.list = true
vim.opt.listchars = {
    tab = '> ',
    trail = '-',
    nbsp = '+',
}

vim.opt.cursorline = true

vim.opt.wrap = true
vim.opt.breakindent = true

vim.opt.incsearch = true
vim.opt.hlsearch = true

vim.opt.termguicolors = true
vim.opt.updatetime = 80

vim.opt.completeopt = 'menu,menuone,noselect,popup,fuzzy'

vim.opt.mouse = ''

vim.g.mapleader = ' '
vim.g.maplocalleader = '\\'

vim.keymap.set("n", "-", "<CMD>Explore<CR>", {})
vim.keymap.set("n", "+", "<CMD>tab split<CR>", {})





vim.pack.add({
    { src='https://github.com/ellisonleao/gruvbox.nvim' },
    { src='https://github.com/folke/snacks.nvim' },
    { src='https://github.com/nvim-treesitter/nvim-treesitter' },
    { src='https://github.com/folke/lazydev.nvim' },
    { src='https://github.com/neovim/nvim-lspconfig' },
    { src='https://github.com/lopi-py/luau-lsp.nvim' },
    { src='https://github.com/folke/flash.nvim' },
})





local gruvbox = require("gruvbox")
gruvbox.setup({
    overrides = {
        PmenuMatch = { fg = gruvbox.palette.bright_orange },
        PmenuKind = { fg = gruvbox.palette.bright_purple },
        FlashLabel = { fg = gruvbox.palette.dark0, bg = gruvbox.palette.bright_aqua },
    },
})
vim.cmd("colorscheme gruvbox")





local snacks = require('snacks')
local pickers = require('logan.snacks')
snacks.setup({
    picker = {
        prompt = "> ",
        actions = {
            toggle_full_path = function(picker)
                local file = picker.opts.formatters.file
                file.min_width = file.min_width == 1000 and 40 or 1000
                picker.list.dirty = true
                picker.list:render()
            end,
        },
        win = {
            input = {
                keys = {
                    ["<a-g>"] = { "toggle_full_path", mode = { "i", "n" } },
                    ["<c-n>"] = { "history_forward", mode = { "i", "n" } },
                    ["<c-p>"] = { "history_back", mode = { "i", "n" } },
                },
            },
            -- To toggle live grep: ctrl-g
            -- To toggle preview: alt-p
            -- To toggle help: ?
            -- To switch focus: /
            -- To open in new tab: ctrl-t
            -- To open in split: ctrl-s
            -- To open in vsplit: ctrl-v
            -- To open in quickfix: ctrl-q
        },
        layout = {
            fullscreen = true,
            layout = {
                box = "horizontal",
                {
                    box = "vertical",
                    border = "right",
                    { win = "input", border = "none", height = 1 },
                    { win = "list", border = "none" },
                },
                { win = "preview", border = "none", width = 0.5 },
            },
        },
        icons = {
            files = {
                enabled = false,
            },
            diagnostics = {
                Error = "E ",
                Warn  = "W ",
                Hint  = "H ",
                Info  = "I ",
            },
            kinds = {
                Array         = "Array",
                Boolean       = "Boolean",
                Class         = "Class",
                Color         = "Color",
                Control       = "Control",
                Collapsed     = "Collapsed",
                Constant      = "Constant",
                Constructor   = "Constructor",
                Copilot       = "Copilot",
                Enum          = "Enum",
                EnumMember    = "EnumMember",
                Event         = "Event",
                Field         = "Field",
                File          = "File",
                Folder        = "Folder",
                Function      = "Function",
                Interface     = "Interface",
                Key           = "Key",
                Keyword       = "Keyword",
                Method        = "Method",
                Module        = "Module",
                Namespace     = "Namespace",
                Null          = "Null",
                Number        = "Number",
                Object        = "Object",
                Operator      = "Operator",
                Package       = "Package",
                Property      = "Property",
                Reference     = "Reference",
                Snippet       = "Snippet",
                String        = "String",
                Struct        = "Struct",
                Text          = "Text",
                TypeParameter = "TypeParameter",
                Unit          = "Unit",
                Unknown       = "Unknown",
                Value         = "Value",
                Variable      = "Variable",
            },
        },
    },
})

vim.keymap.set('n', '<leader>sf', function () snacks.picker.files({ hidden = true }) end, {})
vim.keymap.set('n', '<leader>sg', function () snacks.picker.grep() end, {})
vim.keymap.set('n', '<leader>sd', pickers.git_diff, {})
vim.keymap.set('n', '<leader>sh', pickers.toc, {})
vim.keymap.set('n', '<leader>sb', pickers.buffers, {})
vim.keymap.set('n', '<leader>st', pickers.terminals, {})
vim.keymap.set('n', '<leader>sn', pickers.nvim_instances, {})
vim.keymap.set('n', '<leader>sp', pickers.nvim_projects, {})





local flash = require('flash')
flash.setup({
    highlight = { backdrop = false },
    modes = { char = { enabled = false } },
    prompt = { prefix = { { "> ", "FlashPromptIcon" } } },
})
vim.keymap.set({ 'n', 'x', 'o' }, 's', flash.jump, {})





local ts = require('nvim-treesitter')
ts.install({
    "c",
    "lua",
    "markdown",
    "markdown_inline",
    "vim",
    "vimdoc",
    "query",
    "cpp",
    "luau",
    "go",
    "javascript",
    "typescript",
    "rust",
    "html",
    "css",
    "tsx",
    "json",
    "python",
})





local lazydev = require('lazydev')
lazydev.setup({
    library = {
        { path = "${3rd}/luv/library", words = { "vim%.uv" } },
    }
})

local luau_lsp = require('luau-lsp')

vim.api.nvim_create_autocmd("LspAttach", {
    callback = function(args)
        local bufnr = args.buf
        vim.keymap.set('n', '<leader>lr', function () snacks.picker.lsp_references() end, { buffer = bufnr, remap = false })
        vim.keymap.set('n', '<leader>le', function () snacks.picker.diagnostics() end, { buffer = bufnr, remap = false })
        vim.keymap.set('n', '<leader>lf', vim.diagnostic.open_float, { buffer = bufnr, remap = false })
        vim.keymap.set('n', '<leader>lg', ':LuauLsp regenerate_sourcemap<CR>', { buffer = bufnr, remap = false})
        local client = vim.lsp.get_client_by_id(args.data.client_id)
        if client and client:supports_method('textDocument/completion') then
            vim.lsp.completion.enable(true, client.id, bufnr, { autotrigger = true })
        end
    end,
    -- To show hover: K
    -- To show signature help: ctrl-s
    -- To do code action: gra
    -- To do rename: grn
    -- To open type definition: grt
    -- To open implementation: gri
})

vim.diagnostic.config({
    signs = false,
    virtual_lines = false,
    virtual_text = true,
})

vim.lsp.config('ts_ls', {
    settings = {},
})
vim.lsp.enable('ts_ls')

vim.lsp.config('gopls', {
    settings = {},
})
vim.lsp.enable('gopls')

vim.lsp.config('pyright', {
    settings = {},
})
vim.lsp.enable('pyright')

vim.lsp.config('lua_ls', {
    settings = {},
})
vim.lsp.enable('lua_ls')

vim.lsp.config('rust_analyzer', {
    settings = {},
})
vim.lsp.enable('rust_analyzer')

vim.lsp.config('clangd', {
    settings = {},
})
vim.lsp.enable('clangd')

luau_lsp.config({
    capabilities = {
        workspace = {
            didChangeWatchedFiles = {
                dynamicRegistration = true,
            },
        },
    },
    settings = {
        ['luau-lsp'] = {
            completion = {
                imports = {
                    enabled = true,
                },
            },
        },
    },
})





local git = require('logan.git')
vim.api.nvim_create_user_command('GitOpen', git.open_provider)

local terminal = require('logan.terminal')
vim.api.nvim_create_user_command('TermName', terminal.name, { nargs = '*' })
vim.api.nvim_create_autocmd('ExitPre', { callback = terminal.guard_exit })
vim.api.nvim_create_autocmd('TermRequest', { callback = terminal.notify })
vim.api.nvim_create_autocmd('BufEnter', { callback = terminal.seen })

