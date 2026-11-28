local BASE = "https://raw.githubusercontent.com/ZeroHUBXD/VOID-HUB/main/Nexara-VOIDGUI/"

local function get(url)
    local ok, body = pcall(function() return game:HttpGet(url) end)
    if not ok or type(body) ~= "string" or #body < 100 then
        error("Download failed: " .. url .. " | " .. tostring(body), 0)
    end
    return body
end

local function report(err)
    local msg = "[Nexara VOIDGUI loader error]\n" .. tostring(err)
    warn(msg)
    pcall(function()
        if setclipboard then setclipboard(msg) end
    end)
    pcall(function()
        game:GetService("StarterGui"):SetCore("SendNotification", {
            Title = "Nexara Loader Error",
            Text = "กด F9 หรือดู console เพื่อดูรายละเอียด",
            Duration = 8
        })
    end)
end

local ok, result = xpcall(function()
    -- Preload the library and converted UI into memory only.
    local libSource = get(BASE .. "VOIDGUI_Library.lua")
    local libFn, libErr = loadstring(libSource)
    if type(libFn) ~= "function" then error("VOIDGUI_Library compile failed: " .. tostring(libErr), 0) end
    local bitUI = libFn()
    _G.BitUI = bitUI
    if type(getgenv) == "function" then getgenv().BitUI = bitUI end

    local uiSource = get(BASE .. "VOIDGUI_Converted.lua")
    _G.Nexara_VoidUI_Source = uiSource
    if type(getgenv) == "function" then getgenv().Nexara_VoidUI_Source = uiSource end

    local mainSource = get(BASE .. "Nexarasourcecode_VOIDGUI.lua")
    local mainFn, mainErr = loadstring(mainSource)
    if type(mainFn) ~= "function" then error("Nexara main compile failed: " .. tostring(mainErr), 0) end
    return mainFn()
end, debug.traceback)

if not ok then
    report(result)
    return nil
end
return result
