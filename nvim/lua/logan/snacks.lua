local snacks = require('snacks')
local servers = require('logan.servers')

-- default csv syntax column colors (wraps around)
local column_hl = {
    -- uncolored
    false,
    "Statement",
    "Constant",
    "Type",
    "PreProc",
    "Identifier",
    "Special",
    "String",
    "Comment",
}

local function toc_item(buf, label, segments, pos)
    local parts = {}
    for _, seg in ipairs(segments) do
        parts[#parts + 1] = seg.text
    end
    return {
        buf = buf,
        text = label .. " " .. table.concat(parts, " "),
        label = label,
        segments = segments,
        pos = pos,
    }
end

local function markdown_headings(buf)
    local items = {}
    local stack = {}
    local ok, parser = pcall(vim.treesitter.get_parser, buf, "markdown")
    if not ok or not parser then
        return items
    end
    local root = parser:parse()[1]:root()
    local query = vim.treesitter.query.parse("markdown", "[(atx_heading) (setext_heading)] @heading")
    for _, node in query:iter_captures(root, buf) do
        local level, text
        for child in node:iter_children() do
            local type = child:type()
            local marker = type:match("^atx_h(%d)_marker$") or type:match("^setext_h(%d)_underline$")
            if marker then
                level = tonumber(marker)
            elseif type == "inline" or type == "paragraph" then
                text = vim.treesitter.get_node_text(child, buf)
            end
        end
        if text then
            text = vim.trim(text:gsub("%s*\n%s*", " "):gsub("%s+#+$", ""))
        end
        if level and text and text ~= "" then
            while #stack > 0 and stack[#stack].level >= level do
                table.remove(stack)
            end
            local segments = {}
            for _, h in ipairs(stack) do
                segments[#segments + 1] = { text = h.text, level = h.level }
            end
            segments[#segments + 1] = { text = text, level = level }
            local row = node:range()
            items[#items + 1] = toc_item(buf, tostring(level), segments, { row + 1, 0 })
            stack[#stack + 1] = { level = level, text = text }
        end
    end
    return items
end

local function scroll_to_cursor(picker, cursor_line)
    ---@type snacks.picker.Item|nil
    local closest_item = nil
    for _, item in ipairs(picker:items()) do
        if item.pos[1] <= cursor_line then
            if not closest_item or item.pos[1] > closest_item.pos[1] then
                closest_item = item
            end
        end
    end
    if not closest_item then
        closest_item = picker:items()[1]
    end
    if closest_item then
        local row = picker.list:idx2row(closest_item.idx)
        picker.list:view(row)
        snacks.picker.actions.list_scroll_center(picker)
    end
end

local function show_headings(items, cursor_line)
    local label_width = 0
    for _, item in ipairs(items) do
        label_width = math.max(label_width, #item.label)
    end
    snacks.picker({
        title = "Headings",
        items = items,
        format = function (item)
            local ret = { { snacks.picker.util.align(item.label, label_width) .. " ", "Comment" } }
            for i, seg in ipairs(item.segments) do
                if i > 1 then
                    ret[#ret + 1] = { " " }
                end
                local hl = column_hl[(i - 1) % #column_hl + 1]
                if hl then
                    ret[#ret + 1] = { seg.text, hl }
                else
                    ret[#ret + 1] = { seg.text }
                end
            end
            return ret
        end,
        on_show = function (picker)
            scroll_to_cursor(picker, cursor_line)
        end,
    })
end

local function snacks_toc()
    local buf = vim.api.nvim_get_current_buf()
    if vim.bo[buf].filetype == "markdown" then
        show_headings(markdown_headings(buf), vim.fn.line('.'))
        return
    end
    snacks.picker.lsp_symbols()
end

---@param root string
---@param args string[]
local function git_diff_job(root, args)
    local cmd = { "git", "-c", "core.quotepath=false", "--no-pager", "diff", "--color=always", "--no-ext-diff", "--no-prefix", "--diff-filter=u" }
    return vim.system(vim.list_extend(cmd, args), { cwd = root, text = true })
end

---@param output string
local function split_output(output)
    return vim.split(output, "\n", { plain = true, trimempty = true })
end

---@param line string
local function strip_ansi(line)
    return (line:gsub("\27%[[%d;]*m", ""))
end

---@param n integer
local function ansi_color(n)
    if n < 16 then
        return vim.g["terminal_color_" .. n]
    elseif n >= 232 then
        local v = 8 + (n - 232) * 10
        return string.format("#%02x%02x%02x", v, v, v)
    end
    local function level(x) return x == 0 and 0 or 55 + x * 40 end
    n = n - 16
    return string.format("#%02x%02x%02x", level(math.floor(n / 36)), level(math.floor(n / 6) % 6), level(n % 6))
end

local sgr_attrs = {
    [1] = { "bold", true }, [3] = { "italic", true }, [4] = { "underline", true }, [7] = { "reverse", true },
    [22] = { "bold" }, [23] = { "italic" }, [24] = { "underline" }, [27] = { "reverse" }, [39] = { "fg" }, [49] = { "bg" },
}

---@param state table
---@param params string
local function apply_sgr(state, params)
    local codes = {}
    for _, part in ipairs(vim.split(params, ";", { plain = true })) do
        codes[#codes + 1] = tonumber(part) or 0
    end
    local i = 1
    while i <= #codes do
        local c = codes[i]
        if c == 0 then
            for k in pairs(state) do state[k] = nil end
        elseif sgr_attrs[c] then
            state[sgr_attrs[c][1]] = sgr_attrs[c][2]
        elseif c >= 30 and c <= 37 then
            state.fg = ansi_color(c - 30)
        elseif c >= 40 and c <= 47 then
            state.bg = ansi_color(c - 40)
        elseif c >= 90 and c <= 97 then
            state.fg = ansi_color(c - 82)
        elseif c >= 100 and c <= 107 then
            state.bg = ansi_color(c - 92)
        elseif (c == 38 or c == 48) and codes[i + 1] == 5 then
            state[c == 38 and "fg" or "bg"] = ansi_color(codes[i + 2] or 0)
            i = i + 2
        elseif (c == 38 or c == 48) and codes[i + 1] == 2 then
            state[c == 38 and "fg" or "bg"] = string.format("#%02x%02x%02x", codes[i + 2] or 0, codes[i + 3] or 0, codes[i + 4] or 0)
            i = i + 4
        end
        i = i + 1
    end
end

---@param state table
local function ansi_hl(state)
    local parts = {}
    for _, k in ipairs({ "fg", "bg", "bold", "italic", "underline", "reverse" }) do
        parts[#parts + 1] = tostring(state[k] or "")
    end
    local name = "LoganAnsi" .. table.concat(parts, "_"):gsub("[^%w]", "_")
    vim.api.nvim_set_hl(0, name, state)
    return name
end

---@param ctx snacks.picker.preview.ctx
---@param colored string[]
local function show_ansi(ctx, colored)
    local lines, marks, state = {}, {}, {}
    for row, line in ipairs(colored) do
        local text, pos = "", 1
        while true do
            local s, e, params = line:find("\27%[([%d;]*)m", pos)
            local chunk = line:sub(pos, (s or 0) - 1)
            if #chunk > 0 and next(state) then
                marks[#marks + 1] = { row - 1, #text, #text + #chunk, ansi_hl(state) }
            end
            text = text .. chunk
            if not s then break end
            apply_sgr(state, params)
            pos = e + 1
        end
        lines[row] = text
    end
    ctx.preview:reset()
    ctx.preview:set_lines(lines)
    for _, mark in ipairs(marks) do
        vim.api.nvim_buf_set_extmark(ctx.buf, ctx.preview:ns(), mark[1], mark[2], { end_col = mark[3], hl_group = mark[4] })
    end
end

---@param line string
---@param file string|nil
local function header_file(line, file)
    local new = line:match("^%+%+%+ ([^\t]+)")
    local old = line:match("^%-%-%- ([^\t]+)")
    local path = (new ~= "/dev/null" and new) or (not file and old ~= "/dev/null" and old) or nil
    return path and path:gsub('^"(.*)"$', "%1") or file
end

---@param output string
local function parse_hunks(output)
    local hunks, header, plain_header, file, hunk = {}, {}, {}, nil, nil
    for _, colored in ipairs(split_output(output)) do
        local line = strip_ansi(colored)
        if line:find("^diff ") then
            header, plain_header, file, hunk = { colored }, { line }, nil, nil
        elseif line:find("^@@") then
            hunk = { file = file, header = header, plain_header = plain_header, lines = { line }, colored = { colored } }
            hunks[#hunks + 1] = hunk
        elseif hunk then
            hunk.lines[#hunk.lines + 1] = line
            hunk.colored[#hunk.colored + 1] = colored
        else
            header[#header + 1] = colored
            plain_header[#plain_header + 1] = line
            file = header_file(line, file)
        end
    end
    return hunks
end

---@param output string
---@param hunks table[]
local function split_word_hunks(output, hunks)
    local result, header, index, current = {}, {}, 1, nil
    for _, colored in ipairs(split_output(output)) do
        local line = strip_ansi(colored)
        if line:find("^diff ") then
            header, current = { colored }, nil
        elseif hunks[index] and line == hunks[index].lines[1] then
            current = vim.list_extend(vim.deepcopy(header), { colored })
            result[index] = current
            index = index + 1
        elseif current then
            current[#current + 1] = colored
        else
            header[#header + 1] = colored
        end
    end
    return result
end

-- file order: existing files alphabetically, then new (untracked or added) files alphabetically
---@param a { file: string, new?: boolean }
---@param b { file: string, new?: boolean }
local function file_before(a, b)
    if (a.new or false) ~= (b.new or false) then return not a.new end
    return a.file < b.file
end

---@param root string
local function git_diff_items(root)
    local jobs = {}
    local function add_job(args, staged, untracked)
        jobs[#jobs + 1] = {
            staged = staged,
            untracked = untracked,
            diff = git_diff_job(root, args),
            word = git_diff_job(root, vim.list_extend({ "--word-diff" }, args)),
            char = git_diff_job(root, vim.list_extend({ "--word-diff", "--word-diff-regex=." }, args)),
        }
    end
    add_job({}, false, false)
    add_job({ "--cached" }, true, false)
    local untracked = vim.system({ "git", "-c", "core.quotepath=false", "ls-files", "--others", "--exclude-standard" }, { cwd = root, text = true }):wait()
    for _, file in ipairs(vim.split(untracked.stdout or "", "\n", { plain = true, trimempty = true })) do
        add_job({ "--no-index", "--", "/dev/null", file }, false, true)
    end
    local items = {}
    for _, job in ipairs(jobs) do
        local hunks = parse_hunks(job.diff:wait().stdout or "")
        local words = split_word_hunks(job.word:wait().stdout or "", hunks)
        local chars = split_word_hunks(job.char:wait().stdout or "", hunks)
        for i, h in ipairs(hunks) do
            local new_start, new_count = h.lines[1]:match("^@@ %-%d+,?%d* %+(%d+),?(%d*) @@")
            new_start, new_count = tonumber(new_start) or 1, tonumber(new_count) or 1
            local line_nr, first, change = new_start, "", nil
            for i = 2, #h.lines do
                local prefix = h.lines[i]:sub(1, 1)
                if prefix == "+" or prefix == "-" then
                    first, change = h.lines[i]:sub(2), prefix
                    break
                elseif prefix == " " then
                    line_nr = line_nr + 1
                end
            end
            local last = math.max(new_start + new_count - 1, new_start, 1)
            local status = job.staged and "S" or job.untracked and "?" or "U"
            local plain_lines = vim.list_extend(vim.deepcopy(h.plain_header), h.lines)
            items[#items + 1] = {
                text = status .. " " .. h.file .. " " .. first,
                status = status,
                file = h.file,
                cwd = root,
                staged = job.staged,
                untracked = job.untracked,
                new = job.untracked or vim.list_contains(h.plain_header, "--- /dev/null"),
                pos = { math.max(math.min(line_nr, last), 1), 0 },
                hunk_range = { math.max(new_start, 1), last },
                first_line = vim.trim(first),
                change = change,
                diff_lines = vim.list_extend(vim.deepcopy(h.header), h.colored),
                word_lines = words[i],
                char_lines = chars[i],
                patch = table.concat(plain_lines, "\n") .. "\n",
            }
        end
    end
    table.sort(items, function(a, b)
        if a.file ~= b.file then return file_before(a, b) end
        if a.hunk_range[1] ~= b.hunk_range[1] then return a.hunk_range[1] < b.hunk_range[1] end
        return not a.staged and b.staged
    end)
    return items
end

---@param picker snacks.Picker
---@param line integer
---@param match fun(item: snacks.picker.Item): boolean
---@return boolean
local function select_hunk(picker, line, match)
    local inside, next_item, prev_item
    for _, item in ipairs(picker:items()) do
        if match(item) then
            local range = item.hunk_range
            if range[1] <= line and line <= range[2] then
                if not inside or (inside.staged and not item.staged) then inside = item end
            elseif range[1] > line then
                if not next_item or range[1] < next_item.hunk_range[1] then next_item = item end
            elseif not prev_item or range[1] > prev_item.hunk_range[1] then
                prev_item = item
            end
        end
    end
    local item = inside or next_item or prev_item
    if item then
        picker.list:view(picker.list:idx2row(item.idx))
        snacks.picker.actions.list_scroll_center(picker)
    end
    return item ~= nil
end

local function snacks_git_diff()
    local root = vim.fs.root(0, ".git")
    if not root then
        vim.notify("git diff: not in a git repository", vim.log.levels.WARN)
        return
    end
    local all = git_diff_items(root)
    if #all == 0 then
        vim.notify("git diff: no changes", vim.log.levels.INFO)
        return
    end
    local current_file = vim.api.nvim_buf_get_name(0)
    local cursor_line = vim.fn.line(".")
    local diff_modes = { "diff_lines", "word_lines", "char_lines" } -- normal, --word-diff, --word-diff-regex=.
    local diff_mode = 1
    local show_staged = false
    local saved = {} -- cursor position per view: saved[show_staged] = { file, new, line }
    local function view_items(items)
        return vim.tbl_filter(function(item) return item.staged == show_staged end, items)
    end
    local function item_pos(item)
        return { file = item.file, new = item.new, line = item.hunk_range[1] }
    end
    -- same file: hunk at/after/before the line; otherwise the first hunk of a later file, else the last hunk
    local function select_pos(picker, pos)
        if select_hunk(picker, pos.line, function(item) return item.file == pos.file end) then return end
        local items = picker:items()
        local target = items[#items]
        for _, item in ipairs(items) do
            if file_before(pos, item) then
                target = item
                break
            end
        end
        if target then
            picker.list:view(picker.list:idx2row(target.idx))
            snacks.picker.actions.list_scroll_center(picker)
        end
    end
    local function refresh(picker, pos)
        picker.list:set_selected()
        picker.opts.items = view_items(git_diff_items(root))
        picker:find({
            on_done = function()
                if pos then select_pos(picker, pos) end
            end,
        })
    end
    snacks.picker({
        title = "Git Diff",
        items = view_items(all),
        show_empty = true,
        format = function(item, picker)
            local status_hl = item.staged and "SnacksPickerGitStatusStaged"
                or item.untracked and "SnacksPickerGitStatusUntracked"
                or "SnacksPickerGitStatusModified"
            local ret = { { item.status .. " ", status_hl } }
            vim.list_extend(ret, snacks.picker.format.filename(item, picker))
            ret[#ret + 1] = { item.change .. " ", item.change == "-" and "Removed" or "Added" }
            snacks.picker.highlight.format(item, item.first_line, ret)
            return ret
        end,
        preview = function(ctx)
            show_ansi(ctx, ctx.item[diff_modes[diff_mode]] or ctx.item.diff_lines)
        end,
        actions = {
            cycle_diff_mode = function(picker)
                diff_mode = diff_mode % #diff_modes + 1
                picker.preview:show(picker, { force = true })
            end,
            toggle_staged = function(picker)
                local selected = picker:selected({ fallback = true })
                if #selected == 0 then return end
                for _, item in ipairs(selected) do
                    local cmd = { "git", "apply", "--cached", "-p0" }
                    if item.staged then cmd[#cmd + 1] = "--reverse" end
                    local result = vim.system(cmd, { cwd = root, stdin = item.patch, text = true }):wait()
                    if result.code ~= 0 then
                        vim.notify("git apply: " .. vim.trim(result.stderr), vim.log.levels.ERROR)
                    end
                end
                refresh(picker, item_pos(selected[1]))
            end,
            toggle_view = function(picker)
                local item = picker:current()
                if item then saved[show_staged] = item_pos(item) end
                show_staged = not show_staged
                refresh(picker, saved[show_staged] or saved[not show_staged])
            end,
        },
        win = {
            input = {
                keys = {
                    ["<c-e>"] = { "cycle_diff_mode", mode = { "i", "n" } },
                    ["<c-y>"] = { "toggle_staged", mode = { "i", "n" } },
                    ["<c-x>"] = { "toggle_view", mode = { "i", "n" } },
                },
            },
            preview = {
                wo = { number = false, relativenumber = false },
            },
        },
        on_show = function(picker)
            select_hunk(picker, cursor_line, function(item)
                return root .. "/" .. item.file == current_file
            end)
        end,
    })
end

-- Last non-blank line of a buffer (terminals pad the screen with empty lines).
---@param buf integer
local function last_line(buf)
    local last = vim.api.nvim_buf_line_count(buf)
    for l = last, 1, -1 do
        if vim.api.nvim_buf_get_lines(buf, l - 1, l, false)[1]:find("%S") then
            return l
        end
    end
    return last
end

-- Alphabetical by text; items with the same text keep a fixed order by `id` (buffer number or pid).
---@param items table[]
local function sort_by_text(items)
    table.sort(items, function(a, b)
        local at, bt = a.text:lower(), b.text:lower()
        if at ~= bt then return at < bt end
        return (a.id or 0) < (b.id or 0)
    end)
end

-- Puts the cursor on the most recently used item that isn't the current one
-- (item.recent: higher is more recent; ties go to the higher item.id).
---@param picker snacks.Picker
local function select_recent(picker)
    local best
    for _, item in ipairs(picker:items()) do
        if not item.current and item.recent and (not best or item.recent > best.recent
            or (item.recent == best.recent and (item.id or 0) > (best.id or 0))) then
            best = item
        end
    end
    if best then
        picker.list:view(picker.list:idx2row(best.idx))
    end
end

-- turns off the buffers source's close keys
local no_bufdelete_keys = {
    input = { keys = { ["<c-x>"] = false } },
    list = { keys = { ["dd"] = false } },
}

-- snacks' buffers picker limited to file buffers (no terminals)
local function snacks_buffers()
    local current = vim.api.nvim_get_current_buf()
    snacks.picker.buffers({
        filter = { filter = function(item) return item.buftype ~= "terminal" end },
        win = no_bufdelete_keys,
        transform = function(item)
            item.current = item.buf == current
            item.recent, item.id = item.info.lastused, item.buf
        end,
        format = function(item, picker)
            local ret = snacks.picker.format.buffer(item, picker)
            if item.current then
                ret[#ret + 1] = { " current", "Comment" }
            end
            return ret
        end,
        on_show = select_recent,
    })
end

-- snacks' buffers picker limited to terminals: shows name and buffer number
local function snacks_terminals()
    local current = vim.api.nvim_get_current_buf()
    local terminals = {}
    snacks.picker.buffers({
        title = "Terminals",
        layout = { preview = false },
        win = no_bufdelete_keys,
        filter = { filter = function(item) return item.buftype == "terminal" end },
        finder = function(opts, ctx)
            terminals = {}
            for _, b in ipairs(servers.buffers()) do
                if b.terminal then terminals[b.buf] = b end
            end
            return require("snacks.picker.source.buffers").buffers(opts, ctx)
        end,
        transform = function(item)
            local t = terminals[item.buf]
            if not t then return false end
            item.term = t
            item.current = item.buf == current
            item.recent, item.id = item.info.lastused, item.buf
            item.text = t.title .. " " .. item.buf .. (t.waiting and " waiting" or "")
            item.pos = { last_line(item.buf), 0 }
        end,
        format = function(item)
            return {
                { item.term.title, item.term.running and "Normal" or "Comment" },
                { " " .. item.buf, "SnacksPickerBufNr" },
                { item.current and " current" or "", "Comment" },
                { item.term.waiting and " waiting" or "", "WarningMsg" },
            }
        end,
        on_show = select_recent,
    })
end

---@param path string
local function dir_chunks(path)
    path = vim.fn.fnamemodify(path, ":~")
    local base = vim.fs.basename(path)
    return { { path:sub(1, #path - #base), "Comment" }, { base, "Directory" } }
end

---@param addr string
local function connect(addr)
    vim.schedule(function() vim.cmd.connect(vim.fn.fnameescape(addr)) end)
end

local function snacks_nvim_instances()
    local cwd = servers.realpath(vim.fn.getcwd(-1, -1))
    local items = { {
        text = vim.fn.fnamemodify(cwd, ":~"),
        file = cwd,
        id = vim.fn.getpid(),
        current = true,
        recent = vim.v.useractive,
        quits = servers.quits_on_close(vim.api.nvim_list_chans()),
    } }
    for _, s in ipairs(servers.list()) do
        items[#items + 1] = {
            text = vim.fn.fnamemodify(s.cwd, ":~"),
            file = s.cwd,
            id = s.pid,
            addr = s.addr,
            attached = s.uis > 0,
            quits = s.quits,
            recent = s.active,
        }
    end
    -- most recently active first (the current instance is the one in use)
    table.sort(items, function(a, b)
        if a.recent ~= b.recent then return a.recent > b.recent end
        return a.id > b.id
    end)
    snacks.picker({
        title = "Nvim Instances",
        items = items,
        layout = { preview = false },
        format = function(item)
            local ret = dir_chunks(item.file)
            if item.current then
                ret[#ret + 1] = { " current", "Comment" }
            end
            if item.attached then
                ret[#ret + 1] = { " attached", "Comment" }
            end
            if item.quits then
                ret[#ret + 1] = { " quits on close", "Comment" }
            end
            return ret
        end,
        on_show = select_recent,
        confirm = function(picker, item)
            picker:close()
            if item and not item.current then connect(item.addr) end
        end,
    })
end

-- Roots offer each immediate subdirectory; projects offer the directory itself.
local project_roots = { "~/workplace", "~/Documents/repos" }
local project_dirs = { "~/.local/share/nvim/site/pack", "~/.kiro/sessions" }

-- Candidate project directories (realpaths).
local function projects_list()
    local dirs = {}
    for _, root in ipairs(project_roots) do
        root = vim.fn.expand(root)
        if vim.fn.isdirectory(root) == 1 then
            for name, type in vim.fs.dir(root) do
                if type == "directory" and name:sub(1, 1) ~= "." then
                    dirs[#dirs + 1] = servers.realpath(root .. "/" .. name)
                end
            end
        end
    end
    for _, dir in ipairs(project_dirs) do
        dir = vim.fn.expand(dir)
        if vim.fn.isdirectory(dir) == 1 then
            dirs[#dirs + 1] = servers.realpath(dir)
        end
    end
    return dirs
end

local function snacks_nvim_projects()
    local running = {}
    for _, s in ipairs(servers.list()) do
        running[s.cwd] = running[s.cwd] or s.addr
    end
    local current = servers.realpath(vim.fn.getcwd(-1, -1))
    local items = {}
    for _, dir in ipairs(projects_list()) do
        items[#items + 1] = {
            text = vim.fn.fnamemodify(dir, ":~"),
            file = dir,
            addr = running[dir],
            current = dir == current,
        }
    end
    sort_by_text(items)
    snacks.picker({
        title = "Nvim Projects",
        items = items,
        layout = { preview = false },
        format = function(item) return dir_chunks(item.file) end,
        confirm = function(picker, item)
            picker:close()
            if not item or item.current then return end
            local addr = item.addr or servers.start(item.file)
            if not addr then
                vim.notify("nvim: failed to start an instance in " .. item.file, vim.log.levels.ERROR)
                return
            end
            connect(addr)
        end,
    })
end

return {
    toc = snacks_toc,
    git_diff = snacks_git_diff,
    buffers = snacks_buffers,
    terminals = snacks_terminals,
    nvim_instances = snacks_nvim_instances,
    nvim_projects = snacks_nvim_projects,
}
