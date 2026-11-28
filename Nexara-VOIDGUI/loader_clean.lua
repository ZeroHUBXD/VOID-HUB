local MAIN = "https://raw.githubusercontent.com/ZeroHUBXD/VOID-HUB/main/Nexara-VOIDGUI/Nexarasourcecode_VOIDGUI_v3.lua?cache=4e6c144ae37b144ac28a6d2dbbee51da8e3555d2"
local UI = "https://raw.githubusercontent.com/ZeroHUBXD/VOID-HUB/main/Nexara-VOIDGUI/Nexara_VOID_Clean.lua?cache=5e8b4d6d03c0def3c1f4ef0586721bbd8bd1725f"
local LIB = "https://raw.githubusercontent.com/Kaia-Zero/VOID/refs/heads/main/Library/VOIDGUI_Library.lua"
local function get(url)
    local ok, body = pcall(function() return game:HttpGet(url) end)
    if not ok or type(body) ~= "string" or #body < 100 then error("Download failed: " .. url .. " | " .. tostring(body), 0) end
    return body
end
local function report(err)
    local msg = "[Nexara VOID clean loader error]\n" .. tostring(err)
    warn(msg)
    pcall(function() if setclipboard then setclipboard(msg) end end)
    pcall(function() game:GetService("StarterGui"):SetCore("SendNotification", {Title="Nexara Clean Loader Error", Text="ดูรายละเอียดใน F9", Duration=8}) end)
end
local ok, result = xpcall(function()
    local libFn, libErr = loadstring(get(LIB))
    if type(libFn) ~= "function" then error("VOID library compile failed: " .. tostring(libErr), 0) end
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
