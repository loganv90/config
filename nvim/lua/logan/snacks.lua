local snacks = require('snacks')

local function snacks_markdown_toc()
    local buf = vim.api.nvim_get_current_buf()
    local cursor_line = vim.fn.line('.')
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
    snacks.picker({
        title = "Headings",
        format = function (item)
            local ret = { { item.segments[#item.segments].level .. " ", "Comment" } }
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
        end,
        finder = function ()
            local items = {}
            local stack = {}
            local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
            local in_fence = false
            for l, line in ipairs(lines) do
                if line:match("^%s*```") then
                    in_fence = not in_fence
                elseif not in_fence then
                    local hashes, text = line:match("^(#+)%s+(.+)$")
                    if hashes and #hashes <= 6 then
                        local level = #hashes
                        while #stack > 0 and stack[#stack].level >= level do
                            table.remove(stack)
                        end
                        local segments = {}
                        for _, h in ipairs(stack) do
                            segments[#segments + 1] = { text = h.text, level = h.level }
                        end
                        segments[#segments + 1] = { text = text, level = level }
                        local parts = {}
                        for _, seg in ipairs(segments) do
                            parts[#parts + 1] = seg.text
                        end
                        items[#items + 1] = {
                            buf = buf,
                            text = level .. " " .. table.concat(parts, " "),
                            segments = segments,
                            pos = { l, 0 },
                        }
                        stack[#stack + 1] = { level = level, text = text }
                    end
                end
            end
            return items
        end,
    })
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

---@param root string
local function git_diff_items(root)
    local jobs = {}
    local function add_job(args, staged, untracked)
        jobs[#jobs + 1] = {
            staged = staged,
            untracked = untracked,
            diff = git_diff_job(root, args),
            word = git_diff_job(root, vim.list_extend({ "--word-diff" }, args)),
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
                pos = { math.max(math.min(line_nr, last), 1), 0 },
                hunk_range = { math.max(new_start, 1), last },
                first_line = vim.trim(first),
                change = change,
                diff_lines = vim.list_extend(vim.deepcopy(h.header), h.colored),
                word_lines = words[i],
                patch = table.concat(plain_lines, "\n") .. "\n",
            }
        end
    end
    table.sort(items, function(a, b)
        if a.file ~= b.file then return a.file < b.file end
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
    local items = git_diff_items(root)
    if #items == 0 then
        vim.notify("git diff: no changes", vim.log.levels.INFO)
        return
    end
    local current_file = vim.api.nvim_buf_get_name(0)
    local cursor_line = vim.fn.line(".")
    local word_diff = false
    snacks.picker({
        title = "Git Diff",
        items = items,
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
            show_ansi(ctx, word_diff and ctx.item.word_lines or ctx.item.diff_lines)
        end,
        actions = {
            toggle_word_diff = function(picker)
                word_diff = not word_diff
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
                local target = selected[1]
                picker.list:set_selected()
                picker.opts.items = git_diff_items(root)
                picker:find({
                    on_done = function()
                        local line = target.hunk_range[1]
                        local moved = select_hunk(picker, line, function(item)
                            return item.file == target.file and item.staged ~= target.staged
                        end)
                        if not moved then
                            select_hunk(picker, line, function(item) return item.file == target.file end)
                        end
                    end,
                })
            end,
        },
        win = {
            input = {
                keys = {
                    ["<a-e>"] = { "toggle_word_diff", mode = { "i", "n" } },
                    ["<a-s>"] = { "toggle_staged", mode = { "i", "n" } },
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

return {
    markdown_toc = snacks_markdown_toc,
    git_diff = snacks_git_diff,
}
