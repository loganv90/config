local servers = require('logan.servers')

-- :TermName {name}: names the current terminal for the pickers, overriding its title. No name clears it.
---@param opts vim.api.keyset.create_user_command.command_args
local function terminal_name(opts)
    if vim.bo.buftype ~= 'terminal' then
        vim.notify('TermName: not a terminal buffer', vim.log.levels.WARN)
        return
    end
    vim.b.term_name = opts.args ~= '' and opts.args or nil
end

-- ExitPre: refuses to exit while terminal jobs are running; a "!" (":qa!") still quits.
local function terminal_guard_exit()
    if vim.fn.histget(':', -1):match('!%s*$') then return end
    local running = {}
    for _, b in ipairs(servers.buffers()) do
        if b.terminal and b.running then running[#running + 1] = b.buf end
    end
    if #running == 0 then return end
    table.sort(running)
    -- nvim cancels the quit when the window it ran in gets closed, so swap it for a copy
    local win = vim.api.nvim_get_current_win()
    vim.cmd('split')
    vim.api.nvim_win_close(win, true)
    -- like Vim, go to a running terminal (the oldest) unless already in one
    if not vim.tbl_contains(running, vim.api.nvim_get_current_buf()) then
        vim.api.nvim_win_set_buf(0, running[1])
    end
    vim.api.nvim_echo({ { #running .. ' terminal job(s) still running (add ! to quit anyway)', 'ErrorMsg' } }, true, {})
end

-- TermRequest: an OSC 9 notification (kiro-cli with chat.notificationMethod=osc9) marks the terminal
-- as waiting, unless it is already on screen in the current tab.
---@param ev vim.api.keyset.create_autocmd.callback_args
local function terminal_notify(ev)
    local msg = ev.data.sequence:match('^\27%]9;(.*)$')
    -- skip ConEmu-style "9;<n>;..." codes such as progress reports
    if not msg or msg:match('^%d;') then return end
    if #vim.api.nvim_list_uis() > 0 then
        for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
            if vim.api.nvim_win_get_buf(win) == ev.buf then return end
        end
    end
    vim.b[ev.buf].term_waiting = msg ~= '' and msg or 'waiting'
end

-- BufEnter: entering a terminal clears its waiting mark.
---@param ev vim.api.keyset.create_autocmd.callback_args
local function terminal_seen(ev)
    if vim.b[ev.buf].term_waiting then
        vim.b[ev.buf].term_waiting = nil
    end
end

return {
    name = terminal_name,
    guard_exit = terminal_guard_exit,
    notify = terminal_notify,
    seen = terminal_seen,
}
