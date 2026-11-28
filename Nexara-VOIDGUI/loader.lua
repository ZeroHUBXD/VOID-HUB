local BASE = "https://raw.githubusercontent.com/ZeroHUBXD/VOID-HUB/main/Nexara-VOIDGUI/"
local function get(url)
    local ok, body = pcall(function() return game:HttpGet(url) end)
    if not ok or type(body) ~= "string" or #body < 100 then error("Nexara loader could not download: " .. url, 0) end
    return body
end
return loadstring(get(BASE .. "Nexarasourcecode_VOIDGUI.lua"))()
