local BASE = "https://raw.githubusercontent.com/ZeroHUBXD/VOID-HUB/main/Nexara-VOIDGUI/"
local MAIN = BASE .. "Nexarasourcecode_VOIDGUI.lua"
local UI = BASE .. "VOIDGUI_Converted.lua"
local LIB = BASE .. "VOIDGUI_Library.lua"

local function get(url)
    local ok, body = pcall(function() return game:HttpGet(url) end)
    if not ok or type(body) ~= "string" or #body < 100 then
        error("Nexara loader could not download: " .. url, 0)
    end
    return body
end

local function save(path, body)
    if type(writefile) ~= "function" then
        error("This loader requires an executor with writefile support", 0)
    end
    pcall(function()
        if type(makefolder) == "function" then makefolder("Nexara Studio") end
    end)
    pcall(function()
        if type(makefolder) == "function" then makefolder("Nexara Studio/Ui") end
    end)
    writefile(path, body)
end

save("Nexara Studio/Ui/VOIDGUI_Converted.lua", get(UI))
save("Nexara Studio/Ui/VOIDGUI_Library.lua", get(LIB))
return loadstring(get(MAIN))()
