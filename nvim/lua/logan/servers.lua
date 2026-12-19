-- Discovers and starts nvim servers. Used by the instance pickers.

---@param path string
local function realpath(path)
    return vim.uv.fs_realpath(path) or path
end

-- Whether an instance quits when a UI disconnects: one of its UI channels still has detach=false.
---@param chans table[] result of nvim_list_chans()
local function quits_on_close(chans)
    for _, c in ipairs(chans) do
        if c.mode == "rpc" and c.stream ~= "job" and c.detach == false then
            return true
        end
    end
    return false
end

---@class logan.Server
---@field addr string
---@field pid integer
---@field active number v:useractive of the server
---@field uis integer
---@field cwd string
---@field quits boolean

-- Other running nvim servers, most recently active first, with their UI count, cwd and quits_on_close.
---@return logan.Server[]
local function servers_list()
    local servers = {}
    for _, s in ipairs(vim.fn.serverlist({ info = true })) do
        if not s.own then
            local ok, chan = pcall(vim.fn.sockconnect, "pipe", s.addr, { rpc = true })
            if ok and chan > 0 then
                local ok_uis, uis = pcall(vim.rpcrequest, chan, "nvim_list_uis")
                local ok_cwd, cwd = pcall(vim.rpcrequest, chan, "nvim_call_function", "getcwd", { -1, -1 })
                local ok_chans, chans = pcall(vim.rpcrequest, chan, "nvim_list_chans")
                vim.fn.chanclose(chan)
                if ok_uis then
                    servers[#servers + 1] = {
                        addr = s.addr,
                        pid = s.pid,
                        active = s.active,
                        uis = #uis,
                        cwd = ok_cwd and realpath(cwd) or "",
                        quits = ok_chans and quits_on_close(chans) or false,
                    }
                end
            end
        end
    end
    table.sort(servers, function(a, b) return a.active > b.active end)
    return servers
end

-- Starts a background nvim server in dir and returns its address.
---@param dir string
local function servers_start(dir)
    local job = vim.fn.jobstart({ "nvim", "--headless" }, { cwd = dir, detach = true })
    if job <= 0 then
        return nil
    end
    local pid, addr = vim.fn.jobpid(job), nil
    vim.wait(5000, function()
        for _, s in ipairs(vim.fn.serverlist({ info = true })) do
            if s.pid == pid then
                addr = s.addr
                return true
            end
        end
        return false
    end, 50)
    return addr
end

-- Listed buffers of this nvim, most recently used first.
---@return table[]
local function servers_buffers()
    local result = {}
    for _, info in ipairs(vim.fn.getbufinfo({ buflisted = 1 })) do
        local buf = info.bufnr
        local entry = { buf = buf, modified = info.changed == 1, lastused = info.lastused }
        if vim.bo[buf].buftype == "terminal" then
            local cwd, cmd = info.name:match("^term://(.-)//%d+:(.*)$")
            local title = vim.b[buf].term_name or vim.b[buf].term_title
            if not title or title == info.name then
                title = cmd or info.name
            end
            entry.terminal = true
            entry.title = title
            entry.cwd = vim.fn.fnamemodify(cwd or "", ":~")
            entry.running = vim.fn.jobwait({ vim.bo[buf].channel }, 0)[1] == -1
            entry.waiting = vim.b[buf].term_waiting
            result[#result + 1] = entry
        elseif info.name ~= "" or entry.modified then
            entry.name = info.name == "" and "[No Name]" or vim.fn.fnamemodify(info.name, ":~:.")
            result[#result + 1] = entry
        end
    end
    table.sort(result, function(a, b) return a.lastused > b.lastused end)
    return result
end

return {
    realpath = realpath,
    quits_on_close = quits_on_close,
    list = servers_list,
    start = servers_start,
    buffers = servers_buffers,
}
