-- Bloodlines loader. Put this file in a PUBLIC repo or gist (it holds no secrets), then in autoexec:
--
--   script_key = "your GitHub token"
--   loadstring(game:HttpGet("https://raw.githubusercontent.com/<you>/<public-repo>/main/loader.lua"))()
--
-- It downloads skill_gui.lua from the private repo with that token and runs it. If GitHub can't be reached it
-- falls back to a skill_gui.lua in the workspace folder. Silent when it works; on failure it warns once and copies
-- the reason to the clipboard. The token is kept as getgenv().BloodlinesToken for RainHub's own lazy loads
-- (esp.lua, autokill.lua, ...), and script_key itself is cleared.

local PLACE_ID = 10266164381
local REPO     = "thtdude321/Bloodlines"
local FILE     = "skill_gui.lua"

if game.PlaceId ~= PLACE_ID then return end

local env = (getgenv and getgenv()) or _G
local key = env.script_key or script_key or _G.script_key
env.script_key = nil
pcall(function() script_key = nil end)

local function fail(msg)
    msg = "[loader] " .. msg
    warn(msg)
    if setclipboard then pcall(setclipboard, msg) end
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
    if isfile and isfile(FILE) then
        src = readfile(FILE)
        warn("[loader] " .. err .. " -- using the local " .. FILE .. " instead")
    else
        return fail(err)
    end
end

local fn, cerr = loadstring(src, "=skill_gui")
if not fn then return fail("compile error: " .. tostring(cerr)) end

local ok, rerr = pcall(fn)
if not ok then fail("error while running: " .. tostring(rerr)) end
