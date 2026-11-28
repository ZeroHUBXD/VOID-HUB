local MAIN = "https://raw.githubusercontent.com/ZeroHUBXD/VOID-HUB/main/Nexara-VOIDGUI/Nexarasourcecode_VOIDGUI_v3.lua?cache=4e6c144ae37b144ac28a6d2dbbee51da8e3555d2"
local UI = "https://raw.githubusercontent.com/ZeroHUBXD/VOID-HUB/main/Nexara-VOIDGUI/VOIDGUI_Converted_v2.lua?cache=9b28991dac903eb41bde9f2c6598c8e87ca6ee6f"
local LIB = "https://raw.githubusercontent.com/ZeroHUBXD/VOID-HUB/9303a0767f2e05d2e435a212a5ac83b27133409/Nexara-VOIDGUI/VOIDGUI_Library.lua"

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
    pcall(function() if setclipboard then setclipboard(msg) end end)
    pcall(function() game:GetService("StarterGui"):SetCore("SendNotification", {Title="Nexara Loader Error", Text="ดูรายละเอียดใน F9", Duration=8}) end)
end

local ok, result = xpcall(function()
    local libFn, libErr = loadstring(get(LIB))
    if type(libFn) ~= "function" then error("VOIDGUI_Library compile failed: " .. tostring(libErr), 0) end
    local bitUI = libFn()
    _G.BitUI = bitUI
    if type(getgenv) == "function" then getgenv().BitUI = bitUI end
    local uiSource = get(UI)
    _G.Nexara_VoidUI_Source = uiSource
    if type(getgenv) == "function" then getgenv().Nexara_VoidUI_Source = uiSource end
    local mainFn, mainErr = loadstring(get(MAIN))
    if type(mainFn) ~= "function" then error("Nexara main compile failed: " .. tostring(mainErr), 0) end
    return mainFn()
end, debug.traceback)

if not ok then report(result) return nil end
return result
