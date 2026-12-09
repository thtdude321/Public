-- Bloodlines loader. Put this file in a PUBLIC repo or gist (it holds no secrets), then in autoexec:
--
--   script_key = "your GitHub token"
--   loadstring(game:HttpGet("https://raw.githubusercontent.com/thtdude321/Public/refs/heads/main/loader.lua"))()
--
-- Completely silent: nothing goes to the console. Everything RainHub writes lives in the workspace's rainhub/
-- folder; log lines from every script go to rainhub/logs/<date>.txt (and RainHub's Logs tab).
-- It downloads skill_gui.lua from the private repo with the token in script_key and runs it. If GitHub can't be
-- reached it falls back to rainhub/scripts/skill_gui.lua. On failure it copies the reason to the clipboard.
-- The token is kept as getgenv().BloodlinesToken for RainHub's own lazy loads; script_key itself is cleared.

local PLACE_ID = 10266164381
local REPO     = "thtdude321/Bloodlines"
local FILE     = "skill_gui.lua"

if game.PlaceId ~= PLACE_ID then return end

local env = (getgenv and getgenv()) or _G

---------------------------------------------------------------- shared silent logger (env.RainLog)
-- env.RainLog(source, message): appends "[time] [source] message" to rainhub/logs/YYYY-MM-DD.txt (written every
-- 2 s) and keeps the last 500 lines in memory for RainHub's Logs tab (env.RainLogBuffer()).
if not env.RainLog then
    local DIR, LOGDIR = "rainhub", "rainhub/logs"
    pcall(function()
        if makefolder and isfolder then
            if not isfolder(DIR) then makefolder(DIR) end
            if not isfolder(LOGDIR) then makefolder(LOGDIR) end
            if not isfolder(DIR .. "/scripts") then makefolder(DIR .. "/scripts") end
        end
    end)
    local buf, pending = {}, {}
    local function flush()
        if #pending == 0 or not writefile then return end
        local chunk = table.concat(pending, "\n") .. "\n"
        pending = {}
        local f = LOGDIR .. "/" .. os.date("%Y-%m-%d") .. ".txt"
        pcall(function()
            if isfile and isfile(f) then
                if appendfile then appendfile(f, chunk) else writefile(f, readfile(f) .. chunk) end
            else
                writefile(f, chunk)
            end
        end)
    end
    env.RainLog = function(src, msg)
        local plr = game:GetService("Players").LocalPlayer
        local acct = plr and plr.Name or "?"
        local line = ("[%s] [%s] [%s] %s"):format(os.date("%H:%M:%S"), acct, tostring(src), tostring(msg))
        buf[#buf + 1] = {src = tostring(src), line = line}
        if #buf > 500 then table.remove(buf, 1) end
        pending[#pending + 1] = line
        if #pending > 200 then flush() end
    end
    env.RainLogBuffer = function() return buf end
    env.RainLogFlush = flush
    task.spawn(function() while true do task.wait(2) pcall(flush) end end)
end
local function log(msg) env.RainLog("loader", msg) end

local key = env.script_key or script_key or _G.script_key
env.script_key = nil
pcall(function() script_key = nil end)

local function fail(msg)
    log("FAILED: " .. msg)
    if env.RainLogFlush then pcall(env.RainLogFlush) end
    if setclipboard then pcall(setclipboard, "[loader] " .. msg) end
end

if type(key) ~= "string" or key:gsub("%s+", "") == "" then
    return fail('no script_key: put  script_key = "your token"  above the loadstring line')
end
key = key:gsub("%s+", "")
env.BloodlinesToken = key

if not game:IsLoaded() then game.Loaded:Wait() end
task.wait(3)

local function download()
    local req = (syn and syn.request) or http_request or request
    if not req then return nil, "this executor has no request function" end
    local ok, r = pcall(req, {
        Url = ("https://api.github.com/repos/%s/contents/%s"):format(REPO, FILE),
        Method = "GET",
        Headers = {Authorization = "Bearer " .. key, Accept = "application/vnd.github.raw"},
    })
    if not ok or not r then return nil, "request failed: " .. tostring(r) end
    if r.StatusCode == 401 then return nil, "GitHub says the token is wrong or expired (401)" end
    if r.StatusCode == 404 then return nil, "GitHub can't see " .. FILE .. " with this token (404: wrong repo, or the token has no access)" end
    if r.StatusCode ~= 200 then return nil, "GitHub returned " .. tostring(r.StatusCode) end
    return r.Body
end

local src, err = download()
if not src then
    local localCopy = "rainhub/scripts/" .. FILE
    if isfile and isfile(localCopy) then
        src = readfile(localCopy)
        log(err .. " -- using " .. localCopy .. " instead")
    else
        return fail(err)
    end
end

local fn, cerr = loadstring(src, "=skill_gui")
if not fn then return fail("compile error: " .. tostring(cerr)) end

log("loading " .. FILE)
local ok, rerr = pcall(fn)
if not ok then fail("error while running: " .. tostring(rerr)) end
