local function CreateNexaraCustomUI(ctx)
    ctx = ctx or {}
    local Config = ctx.Config or _G.Nexara_Config or (getgenv and getgenv().Config) or {}
    local ApplyFullbrightNow = ctx.ApplyFullbrightNow
    local RestoreOriginalLighting = ctx.RestoreOriginalLighting
    local ApplyCustomRedStainNow = ctx.ApplyCustomRedStainNow
    local TofCombat = ctx.TofCombat or _G.TofCombat or (getgenv and getgenv().TofCombat) or _G.Nexara_VD_TofCombat or {}
    local AutoParry = ctx.AutoParry or _G.AutoParry or (getgenv and getgenv().AutoParry) or _G.Nexara_VD_AutoParry or {}
    local PumpkinAuras = ctx.PumpkinAuras
    _G.Nexara_IsCapturingKeybind = false

    local Players = game:GetService("Players")
    local LocalPlayer = Players.LocalPlayer

    local ConfigSys = {
        Folder = "Nexara Studio Config",
        CurrentProfile = "Default",
        AutoloadProfile = "none",
        Restoring = false,
        SaveToken = 0,
        PendingSave = false,
        Defaults = nil,
        SyncHandlers = {},
        KeyedWidgets = {},
    }
    do
        local HttpService = game:GetService("HttpService")
        function ConfigSys.FormatKey(key)
            if not key then return "None" end
            if key == Enum.UserInputType.MouseButton3 or key == "MouseButton3" or key == "MB3" then
                return "MB3"
            end
            if typeof(key) == "EnumItem" then return key.Name end
            return tostring(key)
        end
        function ConfigSys.ResolveKey(rawCode, rawName)
            if typeof(rawCode) == "EnumItem" then return rawCode end
            local n = (type(rawName) == "string") and rawName or (type(rawCode) == "string" and rawCode or nil)
            if not n or n == "" or n == "None" then return nil end
            if n == "MB3" or n == "Middle Click" or n == "MouseButton3" then
                return Enum.UserInputType.MouseButton3
            end
            local ok, res = pcall(function() return Enum.KeyCode[n] end)
            if ok and typeof(res) == "EnumItem" then return res end
            return nil
        end
        local function serializeVal(v)
            local tv = typeof(v)
            if tv == "Color3" then
                return { __type = "Color3", R = v.R, G = v.G, B = v.B }
            elseif tv == "EnumItem" then
                return { __type = "EnumItem", EnumType = tostring(v.EnumType), Name = v.Name }
            elseif tv == "boolean" or tv == "number" or tv == "string" then
                return v
            elseif tv == "table" and v.__type == nil then
                local sub = {}
                for sk, sv in pairs(v) do
                    if type(sk) == "string" or type(sk) == "number" then
                        local ser = serializeVal(sv)
                        if ser ~= nil then sub[sk] = ser end
                    end
                end
                return sub
            end
            return nil
        end
        function ConfigSys.Serialize(tbl)
            local out = {}
            for k, v in pairs(tbl) do
                local ser = serializeVal(v)
                if ser ~= nil then out[k] = ser end
            end
            return out
        end
        function ConfigSys.Deserialize(v)
            if type(v) == "table" and v.__type == "Color3" then
                return Color3.new(tonumber(v.R) or 1, tonumber(v.G) or 1, tonumber(v.B) or 1)
            elseif type(v) == "table" and v.__type == "EnumItem" and v.EnumType and v.Name then
                local enumName = tostring(v.EnumType):gsub("^Enum%.", "")
                local ok, res = pcall(function() return Enum[enumName][v.Name] end)
                if ok and res then return res end
            elseif type(v) == "table" then
                local sub = {}
                for sk, sv in pairs(v) do
                    sub[sk] = ConfigSys.Deserialize(sv)
                end
                return sub
            end
            return v
        end
        function ConfigSys.NormalizeConfig()
            for _, p in ipairs({ "Tof_Aim", "Veil_Aim", "AutoParry_" }) do
                local kc = ConfigSys.ResolveKey(Config[p .. "KeyCode"], Config[p .. "KeyName"])
                Config[p .. "KeyCode"] = kc
                if kc then
                    Config[p .. "KeyName"] = ConfigSys.FormatKey(kc)
                    Config[p .. "KeyType"] = (kc.EnumType == Enum.UserInputType) and "Mouse" or "Keyboard"
                else
                    Config[p .. "KeyName"] = "None"
                    Config[p .. "KeyType"] = "None"
                end
            end
            local mKey = ConfigSys.ResolveKey(Config.MenuToggleKey, type(Config.MenuToggleKey) == "string" and Config.MenuToggleKey or nil)
            Config.MenuToggleKey = mKey or Enum.KeyCode.RightControl
            if Config.NoFog ~= nil or Config.RemoveFog ~= nil then
                local nf = (Config.NoFog == true or Config.RemoveFog == true)
                Config.NoFog = nf
                Config.RemoveFog = nf
            end
            if Config.CustomFOV ~= nil or Config.CustomFOVEnabled ~= nil then
                local cf = (Config.CustomFOVEnabled == true or Config.CustomFOV == true)
                Config.CustomFOV = cf
                Config.CustomFOVEnabled = cf
            end
            if Config.FOVValue ~= nil or Config.FOV ~= nil then
                local fv = Config.FOV or Config.FOVValue or 80
                Config.FOV = fv
                Config.FOVValue = fv
            end
            if Config.ESP_WindowAura ~= nil or Config.ESP_WindowChams ~= nil then
                local wc = (Config.ESP_WindowAura == true or Config.ESP_WindowChams == true)
                Config.ESP_WindowAura = wc
                Config.ESP_WindowChams = wc
            end
            if Config.ESP_SurvivorSkills ~= nil or Config.ESP_SurvivorCooldown ~= nil then
                local sc = (Config.ESP_SurvivorSkills == true or Config.ESP_SurvivorCooldown == true)
                Config.ESP_SurvivorSkills = sc
                Config.ESP_SurvivorCooldown = sc
            end
            local scMode = Config.AutoSkillCheckMode
            if scMode ~= "Random" and scMode ~= "Perfect" and scMode ~= "Normal" then
                Config.AutoSkillCheckMode = "Perfect"
            end
            local avoidD = tonumber(Config.AutoFarm_AvoidDist)
            if not avoidD or avoidD ~= avoidD then
                Config.AutoFarm_AvoidDist = 48
            else
                Config.AutoFarm_AvoidDist = math.clamp(math.floor(avoidD + 0.5), 20, 90)
            end
            if Config.AutoFarm_SmartChase == nil then Config.AutoFarm_SmartChase = true end
            if Config.ServerHop_SameRegion == nil then Config.ServerHop_SameRegion = true end
            if Config.ConfigAutoSaveEnabled == nil then Config.ConfigAutoSaveEnabled = true end
            if Config.AvatarCopy_Enabled == nil then Config.AvatarCopy_Enabled = false end
            if Config.AvatarCopy_Username == nil then Config.AvatarCopy_Username = "" end
            if Config.AvatarCopy_BlurName == nil then Config.AvatarCopy_BlurName = false end
            if type(Config.AvatarCopy_SavedNames) ~= "table" then Config.AvatarCopy_SavedNames = {} end
        end
        function ConfigSys.GetAutoloadPaths()
            local uid = LocalPlayer and tostring(LocalPlayer.UserId) or "0"
            return ConfigSys.Folder .. "/autoload_" .. uid .. ".txt", ConfigSys.Folder .. "/autoload.txt"
        end
        function ConfigSys.SaveProfile(name)
            ConfigSys.PendingSave = false
            ConfigSys.SaveToken = ConfigSys.SaveToken + 1
            local ok = false
            pcall(function()
                if makefolder and isfolder and not isfolder(ConfigSys.Folder) then
                    makefolder(ConfigSys.Folder)
                end
                if writefile then
                    local prof = (name and name ~= "" and name) or ConfigSys.CurrentProfile or "Default"
                    local data = HttpService:JSONEncode(ConfigSys.Serialize(Config))
                    writefile(ConfigSys.Folder .. "/" .. prof .. ".json", data)
                    ok = true
                end
            end)
            return ok
        end
        local function CloneDefaultVal(v)
            if type(v) ~= "table" then return v end
            local out = {}
            for k, item in pairs(v) do
                out[k] = CloneDefaultVal(item)
            end
            return out
        end
        function ConfigSys.CaptureDefaults(onlyNew)
            if type(Config) ~= "table" then return end
            if not ConfigSys.Defaults then ConfigSys.Defaults = {} end
            for k, v in pairs(Config) do
                if not onlyNew or ConfigSys.Defaults[k] == nil then
                    ConfigSys.Defaults[k] = CloneDefaultVal(v)
                end
            end
        end
        function ConfigSys.FlushAutoSave()
            ConfigSys.SaveToken = ConfigSys.SaveToken + 1
            if not ConfigSys.PendingSave then return end
            ConfigSys.PendingSave = false
            if ConfigSys.Restoring or Config.ConfigAutoSaveEnabled == false then return end
            ConfigSys.SaveProfile(ConfigSys.CurrentProfile or "Default")
        end
        function ConfigSys.ScheduleAutoSave()
            if ConfigSys.Restoring or Config.ConfigAutoSaveEnabled == false then return end
            ConfigSys.PendingSave = true
            ConfigSys.SaveToken = ConfigSys.SaveToken + 1
            local tok = ConfigSys.SaveToken
            task.delay(0.15, function()
                if tok ~= ConfigSys.SaveToken or ConfigSys.Restoring or Config.ConfigAutoSaveEnabled == false then return end
                ConfigSys.PendingSave = false
                ConfigSys.SaveProfile(ConfigSys.CurrentProfile or "Default")
            end)
        end
        if type(Config) == "table" and Config.LockGUI == nil then Config.LockGUI = false end
        ConfigSys.CaptureDefaults()
        _G.Nexara_CaptureDefaults = ConfigSys.CaptureDefaults
        _G.Nexara_ScheduleAutoSave = ConfigSys.ScheduleAutoSave
        _G.Nexara_FlushAutoSave = ConfigSys.FlushAutoSave
        _G.Nexara_SafeCfgV2 = true
        function ConfigSys.LoadProfile(name, isStartup)
            local loaded = false
            local prof = (name and name ~= "" and name) or "Default"
            local path = ConfigSys.Folder .. "/" .. prof .. ".json"
            if not (readfile and isfile and isfile(path)) then return false end
            ConfigSys.SaveToken = ConfigSys.SaveToken + 1
            ConfigSys.PendingSave = false
            ConfigSys.Restoring = true
            pcall(function()
                local data = HttpService:JSONDecode(readfile(path))
                if type(data) == "table" then
                    if ConfigSys.Defaults then
                        for k, v in pairs(ConfigSys.Defaults) do
                            Config[k] = CloneDefaultVal(v)
                        end
                    end
                    if not isStartup then
                        Config.SelectedWorldPreset = nil
                    end
                    for k, v in pairs(data) do
                        Config[k] = ConfigSys.Deserialize(v)
                    end
                    ConfigSys.CurrentProfile = prof
                    loaded = true
                end
            end)
            ConfigSys.NormalizeConfig()
            if loaded and not isStartup then
                for _, fn in ipairs(ConfigSys.SyncHandlers) do
                    pcall(fn)
                end
                if ConfigSys.ApplySideEffects then pcall(ConfigSys.ApplySideEffects) end
                if ConfigSys.UpdateStatusLabel then pcall(ConfigSys.UpdateStatusLabel) end
            end
            ConfigSys.Restoring = false
            return loaded
        end
        do
            local B64_CHARS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
            local B64_INV = {}
            for i = 1, 64 do B64_INV[B64_CHARS:byte(i)] = i - 1 end
            local function b64Encode(s)
                local out = {}
                local n = #s
                local i = 1
                while i <= n do
                    local a = s:byte(i) or 0
                    local b = (i + 1 <= n) and s:byte(i + 1) or nil
                    local c = (i + 2 <= n) and s:byte(i + 2) or nil
                    local triple = bit32.lshift(a, 16) + bit32.lshift(b or 0, 8) + (c or 0)
                    out[#out + 1] = B64_CHARS:sub(bit32.band(bit32.rshift(triple, 18), 63) + 1, bit32.band(bit32.rshift(triple, 18), 63) + 1)
                    out[#out + 1] = B64_CHARS:sub(bit32.band(bit32.rshift(triple, 12), 63) + 1, bit32.band(bit32.rshift(triple, 12), 63) + 1)
                    out[#out + 1] = b and B64_CHARS:sub(bit32.band(bit32.rshift(triple, 6), 63) + 1, bit32.band(bit32.rshift(triple, 6), 63) + 1) or "="
                    out[#out + 1] = c and B64_CHARS:sub(bit32.band(triple, 63) + 1, bit32.band(triple, 63) + 1) or "="
                    i = i + 3
                end
                return table.concat(out)
            end
            local function b64Decode(s)
                local out = {}
                local n = #s
                local i = 1
                while i <= n do
                    local c1 = B64_INV[s:byte(i)]
                    local c2 = B64_INV[s:byte(i + 1)]
                    if not c1 or not c2 then return nil end
                    local b3 = s:byte(i + 2)
                    local b4 = s:byte(i + 3)
                    local c3 = (b3 and b3 ~= 61) and B64_INV[b3] or nil
                    local c4 = (b4 and b4 ~= 61) and B64_INV[b4] or nil
                    local triple = bit32.lshift(c1, 18) + bit32.lshift(c2, 12) + bit32.lshift(c3 or 0, 6) + (c4 or 0)
                    out[#out + 1] = string.char(bit32.band(bit32.rshift(triple, 16), 255))
                    if c3 then out[#out + 1] = string.char(bit32.band(bit32.rshift(triple, 8), 255)) end
                    if c4 then out[#out + 1] = string.char(bit32.band(triple, 255)) end
                    i = i + 4
                end
                return table.concat(out)
            end
            local function checksum4(s)
                local h = 21661
                for i = 1, #s do
                    h = (h * 33 + s:byte(i)) % 65536
                end
                return string.format("%04X", h)
            end
            local SHARE_PRIVATE_KEYS = {
                AvatarCopy_Enabled = true, AvatarCopy_Username = true, AvatarCopy_BlurName = true, AvatarCopy_SavedNames = true,
                StreamerMode = true, PlatformMode = true, LockGUI = true, MinimizeUIOnStart = true,
                ConfigAutoSaveEnabled = true, AutoloadMode = true, UI_Language = true,
            }
            local function shareValEqual(a, b)
                local ta, tb = typeof(a), typeof(b)
                if ta ~= tb then return false end
                if ta == "Color3" then
                    return math.abs(a.R - b.R) < 0.004 and math.abs(a.G - b.G) < 0.004 and math.abs(a.B - b.B) < 0.004
                elseif ta == "EnumItem" then
                    return a == b
                elseif ta == "table" then
                    local ca, cb = 0, 0
                    for k, v in pairs(a) do ca = ca + 1; if not shareValEqual(v, b[k]) then return false end end
                    for _ in pairs(b) do cb = cb + 1 end
                    return ca == cb
                end
                return a == b
            end
            local function compactVal(v)
                local tv = typeof(v)
                if tv == "Color3" then
                    return string.format("#%02X%02X%02X", math.clamp(math.floor(v.R * 255 + 0.5), 0, 255), math.clamp(math.floor(v.G * 255 + 0.5), 0, 255), math.clamp(math.floor(v.B * 255 + 0.5), 0, 255))
                elseif tv == "EnumItem" then
                    return "@" .. tostring(v.EnumType):gsub("^Enum%.", "") .. "." .. v.Name
                elseif tv == "table" then
                    local out = {}
                    for k, item in pairs(v) do out[k] = compactVal(item) end
                    return out
                elseif tv == "boolean" or tv == "number" or tv == "string" then
                    return v
                end
                return nil
            end
            local function expandVal(v, defVal)
                local tv = type(v)
                if tv == "string" then
                    local r, g, b = v:match("^#([0-9A-Fa-f][0-9A-Fa-f])([0-9A-Fa-f][0-9A-Fa-f])([0-9A-Fa-f][0-9A-Fa-f])$")
                    if r and g and b then
                        return Color3.fromRGB(tonumber(r, 16), tonumber(g, 16), tonumber(b, 16))
                    end
                    local eType, eName = v:match("^@([%w_]+)%.([%w_]+)$")
                    if eType and eName then
                        local okE, resE = pcall(function() return Enum[eType][eName] end)
                        if okE and resE then return resE end
                        return defVal
                    end
                    return v
                elseif tv == "table" then
                    local out = {}
                    for k, item in pairs(v) do out[k] = expandVal(item, type(defVal) == "table" and defVal[k] or nil) end
                    return out
                end
                return v
            end
            function ConfigSys.GetProfileList()
                local list = { "Default" }
                pcall(function()
                    if listfiles and isfolder and isfolder(ConfigSys.Folder) then
                        for _, path in ipairs(listfiles(ConfigSys.Folder)) do
                            local name = path:match("([^/\\]+)%.json$")
                            if name and not table.find(list, name) then
                                table.insert(list, name)
                            end
                        end
                    end
                end)
                table.sort(list, function(a, b)
                    if a == "Default" then return true end
                    if b == "Default" then return false end
                    return a:lower() < b:lower()
                end)
                return list
            end
            local B62 = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"
            local function keyHash3(k)
                local h = 5381
                for i = 1, #k do h = (h * 33 + k:byte(i)) % 238328 end
                local c1 = (h % 62) + 1; h = math.floor(h / 62)
                local c2 = (h % 62) + 1; h = math.floor(h / 62)
                local c3 = (h % 62) + 1
                return B62:sub(c3, c3) .. B62:sub(c2, c2) .. B62:sub(c1, c1)
            end
            local function buildKeyMaps(defs)
                local k2h, h2k, sorted = {}, {}, {}
                for k in pairs(defs) do
                    if type(k) == "string" and not SHARE_PRIVATE_KEYS[k] then sorted[#sorted + 1] = k end
                end
                table.sort(sorted)
                for _, k in ipairs(sorted) do
                    local tag = keyHash3(k)
                    if h2k[tag] then
                        k2h[k] = k
                        h2k[k] = k
                    else
                        k2h[k] = tag
                        h2k[tag] = k
                    end
                end
                return k2h, h2k
            end
            local function encodeCompactVal(v)
                local tv = typeof(v)
                if tv == "boolean" then return v and "T" or "F"
                elseif tv == "number" then
                    local s = string.format("%.3f", v):gsub("0+$", ""):gsub("%.$", "")
                    return "n" .. s
                elseif tv == "Color3" then
                    return string.format("c%02X%02X%02X", math.clamp(math.floor(v.R * 255 + 0.5), 0, 255), math.clamp(math.floor(v.G * 255 + 0.5), 0, 255), math.clamp(math.floor(v.B * 255 + 0.5), 0, 255))
                elseif tv == "EnumItem" then
                    return "e" .. tostring(v.EnumType):gsub("^Enum%.", "") .. "." .. v.Name
                elseif tv == "string" then
                    return "s" .. tostring(#v) .. ":" .. v
                elseif tv == "table" then
                    local okJ, js = pcall(HttpService.JSONEncode, HttpService, compactVal(v))
                    if okJ and type(js) == "string" then return "j" .. tostring(#js) .. ":" .. js end
                end
                return nil
            end
            function ConfigSys.ExportShareCode(profileName)
                local srcCfg = Config
                local prof = (profileName and profileName ~= "" and profileName) or ConfigSys.CurrentProfile or "Default"
                if prof ~= (ConfigSys.CurrentProfile or "Default") then
                    local pth = ConfigSys.Folder .. "/" .. prof .. ".json"
                    if readfile and isfile and isfile(pth) then
                        local okR, raw = pcall(function() return HttpService:JSONDecode(readfile(pth)) end)
                        if okR and type(raw) == "table" then
                            local tmp = {}
                            if ConfigSys.Defaults then
                                for k, v in pairs(ConfigSys.Defaults) do tmp[k] = CloneDefaultVal(v) end
                            end
                            for k, v in pairs(raw) do tmp[k] = ConfigSys.Deserialize(v) end
                            srcCfg = tmp
                        end
                    end
                end
                local defs = ConfigSys.Defaults or {}
                local k2h = buildKeyMaps(defs)
                local parts = {}
                for k, v in pairs(srcCfg) do
                    if type(k) == "string" and not SHARE_PRIVATE_KEYS[k] and defs[k] ~= nil then
                        if not shareValEqual(v, defs[k]) then
                            local ev = encodeCompactVal(v)
                            if ev then parts[#parts + 1] = (k2h[k] or k) .. "=" .. ev end
                        end
                    end
                end
                local rawStream = table.concat(parts, ";")
                local b64 = b64Encode(rawStream)
                return "NX2:" .. checksum4(b64) .. ":" .. b64, nil
            end
            function ConfigSys.ImportShareCode(rawStr, targetName)
                if type(rawStr) ~= "string" then return false, "Empty share code" end
                local cleaned = rawStr:gsub("%s+", "")
                local ver, chk, b64 = cleaned:match("^(NX[12]):([0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f]):([A-Za-z0-9+/=]+)$")
                if not ver or not chk or not b64 then
                    return false, "Invalid code format (expect NX2:...)"
                end
                if chk:upper() ~= checksum4(b64) then
                    return false, "Incomplete or corrupted code"
                end
                local decoded = b64Decode(b64)
                if not decoded then return false, "Corrupted base64 payload" end
                local defs = ConfigSys.Defaults or {}
                local merged = {}
                for k, v in pairs(defs) do
                    if SHARE_PRIVATE_KEYS[k] and Config[k] ~= nil then
                        merged[k] = CloneDefaultVal(Config[k])
                    else
                        merged[k] = CloneDefaultVal(v)
                    end
                end
                if ver == "NX1" then
                    local okD, delta = pcall(HttpService.JSONDecode, HttpService, decoded)
                    if not okD or type(delta) ~= "table" then return false, "Invalid config payload" end
                    for k, v in pairs(delta) do
                        if type(k) == "string" and not SHARE_PRIVATE_KEYS[k] and defs[k] ~= nil then
                            local expVal = expandVal(v, defs[k])
                            if typeof(expVal) == typeof(defs[k]) then merged[k] = expVal end
                        end
                    end
                else
                    local _, h2k = buildKeyMaps(defs)
                    local pos, len = 1, #decoded
                    while pos <= len do
                        local eq = decoded:find("=", pos, true)
                        if not eq then break end
                        local tag = decoded:sub(pos, eq - 1)
                        local realK = h2k[tag] or (defs[tag] ~= nil and tag or nil)
                        local kind = decoded:sub(eq + 1, eq + 1)
                        local val, nextPos = nil, nil
                        if kind == "T" or kind == "F" then
                            val = (kind == "T")
                            nextPos = eq + 3
                        elseif kind == "s" or kind == "j" then
                            local col = decoded:find(":", eq + 2, true)
                            if not col then break end
                            local slen = tonumber(decoded:sub(eq + 2, col - 1)) or 0
                            local body = decoded:sub(col + 1, col + slen)
                            nextPos = col + slen + 2
                            if kind == "s" then
                                val = body
                            else
                                local okJ, jt = pcall(HttpService.JSONDecode, HttpService, body)
                                if okJ and type(jt) == "table" then val = expandVal(jt, realK and defs[realK] or nil) end
                            end
                        else
                            local semi = decoded:find(";", eq + 2, true)
                            local body = decoded:sub(eq + 2, semi and (semi - 1) or len)
                            nextPos = semi and (semi + 1) or (len + 1)
                            if kind == "n" then
                                val = tonumber(body)
                            elseif kind == "c" then
                                local r, g, b = body:match("^([0-9A-Fa-f][0-9A-Fa-f])([0-9A-Fa-f][0-9A-Fa-f])([0-9A-Fa-f][0-9A-Fa-f])$")
                                if r and g and b then val = Color3.fromRGB(tonumber(r, 16), tonumber(g, 16), tonumber(b, 16)) end
                            elseif kind == "e" then
                                local eType, eName = body:match("^([%w_]+)%.([%w_]+)$")
                                if eType and eName then
                                    local okE, resE = pcall(function() return Enum[eType][eName] end)
                                    if okE and resE then val = resE end
                                end
                            end
                        end
                        if realK and not SHARE_PRIVATE_KEYS[realK] and defs[realK] ~= nil and val ~= nil and typeof(val) == typeof(defs[realK]) then
                            merged[realK] = val
                        end
                        pos = nextPos or (len + 1)
                    end
                end
                local prof = tostring(targetName or ""):gsub("[^%w%-%_%s]", ""):gsub("^%s+", ""):gsub("%s+$", "")
                if prof == "" then
                    local existing = ConfigSys.GetProfileList()
                    local idx = 1
                    while table.find(existing, "Shared_" .. tostring(idx)) do idx = idx + 1 end
                    prof = "Shared_" .. tostring(idx)
                end
                local okW = false
                pcall(function()
                    if makefolder and isfolder and not isfolder(ConfigSys.Folder) then
                        makefolder(ConfigSys.Folder)
                    end
                    if writefile then
                        writefile(ConfigSys.Folder .. "/" .. prof .. ".json", HttpService:JSONEncode(ConfigSys.Serialize(merged)))
                        okW = true
                    end
                end)
                if not okW then return false, "Could not save imported file" end
                ConfigSys.LoadProfile(prof, false)
                if ConfigSys.OnProfilesChanged then pcall(ConfigSys.OnProfilesChanged) end
                if Theme and Theme.RefreshTopConfigUI then pcall(Theme.RefreshTopConfigUI) end
                return true, prof
            end
            _G.Nexara_ExportShareCode = ConfigSys.ExportShareCode
            _G.Nexara_ImportShareCode = ConfigSys.ImportShareCode
            _G.Nexara_ShareCfgV1 = true
        end
        pcall(function()
            if makefolder and isfolder and not isfolder(ConfigSys.Folder) then
                makefolder(ConfigSys.Folder)
            end
            local accPath, globalPath = ConfigSys.GetAutoloadPaths()
            local autoName, autoMode
            if isfile and isfile(accPath) then
                autoName = readfile(accPath)
                autoMode = "Current account only"
            elseif isfile and isfile(globalPath) then
                autoName = readfile(globalPath)
                autoMode = "All accounts"
            end
            local explicitNone = false
            if autoName then
                autoName = autoName:gsub("^%s+", ""):gsub("%s+$", "")
                if autoName == "none" then
                    explicitNone = true
                elseif autoName ~= "" then
                    ConfigSys.AutoloadProfile = autoName
                    if autoMode then Config.AutoloadMode = autoMode end
                    ConfigSys.LoadProfile(autoName, true)
                    if autoMode then Config.AutoloadMode = autoMode end
                    return
                end
            end
            if not explicitNone and isfile and readfile and isfile(ConfigSys.Folder .. "/Default.json") then
                local okDef, defData = pcall(function()
                    return HttpService:JSONDecode(readfile(ConfigSys.Folder .. "/Default.json"))
                end)
                if okDef and type(defData) == "table" and defData.ConfigAutoSaveEnabled ~= false then
                    ConfigSys.LoadProfile("Default", true)
                end
            end
        end)
    end

    local function ApplyNexaraNameBlur(guiObj, enabled)
        if not guiObj then return end
        local isTextObj = false
        pcall(function()
            isTextObj = guiObj:IsA("TextLabel") or guiObj:IsA("TextBox") or guiObj:IsA("TextButton")
        end)
        if not isTextObj then return end
        local txt = tostring(guiObj.Text or "")
        local shouldBlur = (enabled == true) and (txt ~= "") and (txt ~= "None")
        if shouldBlur then
            if guiObj:GetAttribute("Nexara_OrigTextTrans") == nil then
                guiObj:SetAttribute("Nexara_OrigTextTrans", guiObj.TextTransparency)
            end
            if guiObj:GetAttribute("Nexara_OrigStrokeTrans") == nil then
                guiObj:SetAttribute("Nexara_OrigStrokeTrans", guiObj.TextStrokeTransparency)
            end
            guiObj.TextTransparency = 1
            guiObj.TextStrokeTransparency = 1
            local blurFrame = guiObj:FindFirstChild("Nexara_NameBlur")
            local tSize = tonumber(guiObj.TextSize) or 12
            local charCount = math.clamp(#txt, 4, 20)
            local tbW = 0
            pcall(function()
                if guiObj.TextBounds and guiObj.TextBounds.X > 4 then
                    tbW = guiObj.TextBounds.X
                end
            end)
            local estW = math.floor(charCount * math.max(6.2, tSize * 0.54))
            local w = math.clamp((tbW > 0 and math.ceil(tbW) or estW), 44, 160)
            local h = math.clamp(math.floor(tSize + 4), 12, 20)
            if not blurFrame then
                blurFrame = Instance.new("Frame")
                blurFrame.Name = "Nexara_NameBlur"
                blurFrame.BackgroundTransparency = 1
                blurFrame.BorderSizePixel = 0
                local blurCol = Color3.fromRGB(220, 225, 235)
                local outerHalo = Instance.new("Frame")
                outerHalo.Name = "OuterHalo"
                outerHalo.Size = UDim2.new(1, 16, 1, 10)
                outerHalo.Position = UDim2.fromOffset(-8, -5)
                outerHalo.BackgroundColor3 = blurCol
                outerHalo.BackgroundTransparency = 0.85
                outerHalo.BorderSizePixel = 0
                outerHalo.Parent = blurFrame
                local ohCorner = Instance.new("UICorner")
                ohCorner.CornerRadius = UDim.new(1, 0)
                ohCorner.Parent = outerHalo
                local ohGrad = Instance.new("UIGradient")
                ohGrad.Transparency = NumberSequence.new({
                    NumberSequenceKeypoint.new(0, 1),
                    NumberSequenceKeypoint.new(0.14, 0.2),
                    NumberSequenceKeypoint.new(0.86, 0.2),
                    NumberSequenceKeypoint.new(1, 1),
                })
                ohGrad.Parent = outerHalo
                local midHalo = Instance.new("Frame")
                midHalo.Name = "MidHalo"
                midHalo.Size = UDim2.new(1, 8, 1, 6)
                midHalo.Position = UDim2.fromOffset(-4, -3)
                midHalo.BackgroundColor3 = blurCol
                midHalo.BackgroundTransparency = 0.70
                midHalo.BorderSizePixel = 0
                midHalo.Parent = blurFrame
                local mhCorner = Instance.new("UICorner")
                mhCorner.CornerRadius = UDim.new(1, 0)
                mhCorner.Parent = midHalo
                local mhGrad = Instance.new("UIGradient")
                mhGrad.Transparency = NumberSequence.new({
                    NumberSequenceKeypoint.new(0, 1),
                    NumberSequenceKeypoint.new(0.10, 0.1),
                    NumberSequenceKeypoint.new(0.90, 0.1),
                    NumberSequenceKeypoint.new(1, 1),
                })
                mhGrad.Parent = midHalo
                local coreBar = Instance.new("Frame")
                coreBar.Name = "CoreBar"
                coreBar.Size = UDim2.new(1, 0, 0.76, 0)
                coreBar.Position = UDim2.new(0, 0, 0.12, 0)
                coreBar.BackgroundColor3 = blurCol
                coreBar.BackgroundTransparency = 0.48
                coreBar.BorderSizePixel = 0
                coreBar.Parent = blurFrame
                local cbCorner = Instance.new("UICorner")
                cbCorner.CornerRadius = UDim.new(1, 0)
                cbCorner.Parent = coreBar
                local cbGrad = Instance.new("UIGradient")
                cbGrad.Transparency = NumberSequence.new({
                    NumberSequenceKeypoint.new(0, 0.9),
                    NumberSequenceKeypoint.new(0.08, 0),
                    NumberSequenceKeypoint.new(0.48, 0.18),
                    NumberSequenceKeypoint.new(0.76, 0),
                    NumberSequenceKeypoint.new(0.92, 0.12),
                    NumberSequenceKeypoint.new(1, 0.9),
                })
                cbGrad.Parent = coreBar
                for idx, spec in ipairs({
                    { Name = "Blob1", Pos = UDim2.new(0.05, 0, 0.2, 0), Size = UDim2.new(0.32, 0, 0.6, 0) },
                    { Name = "Blob2", Pos = UDim2.new(0.36, 0, 0.18, 0), Size = UDim2.new(0.34, 0, 0.64, 0) },
                    { Name = "Blob3", Pos = UDim2.new(0.69, 0, 0.22, 0), Size = UDim2.new(0.25, 0, 0.56, 0) },
                }) do
                    local blob = Instance.new("Frame")
                    blob.Name = spec.Name
                    blob.Position = spec.Pos
                    blob.Size = spec.Size
                    blob.BackgroundColor3 = blurCol
                    blob.BackgroundTransparency = 0.36
                    blob.BorderSizePixel = 0
                    blob.Parent = blurFrame
                    local bCorner = Instance.new("UICorner")
                    bCorner.CornerRadius = UDim.new(1, 0)
                    bCorner.Parent = blob
                end
                blurFrame.Parent = guiObj
            end
            if guiObj.TextXAlignment == Enum.TextXAlignment.Left then
                blurFrame.AnchorPoint = Vector2.new(0, 0.5)
                blurFrame.Position = UDim2.new(0, 2, 0.5, 0)
            elseif guiObj.TextXAlignment == Enum.TextXAlignment.Right then
                blurFrame.AnchorPoint = Vector2.new(1, 0.5)
                blurFrame.Position = UDim2.new(1, -2, 0.5, 0)
            else
                blurFrame.AnchorPoint = Vector2.new(0.5, 0.5)
                blurFrame.Position = UDim2.new(0.5, 0, 0.5, 0)
            end
            blurFrame.Size = UDim2.fromOffset(w, h)
            blurFrame.ZIndex = (guiObj.ZIndex or 1) + 2
            blurFrame.Visible = true
        else
            local blurFrame = guiObj:FindFirstChild("Nexara_NameBlur")
            if blurFrame then
                blurFrame.Visible = false
            end
            local origT = guiObj:GetAttribute("Nexara_OrigTextTrans")
            if origT ~= nil then
                guiObj.TextTransparency = origT
                guiObj:SetAttribute("Nexara_OrigTextTrans", nil)
            end
            local origS = guiObj:GetAttribute("Nexara_OrigStrokeTrans")
            if origS ~= nil then
                guiObj.TextStrokeTransparency = origS
                guiObj:SetAttribute("Nexara_OrigStrokeTrans", nil)
            end
        end
    end
    _G.Nexara_ApplyNameBlur = ApplyNexaraNameBlur

    local UserInputService = game:GetService("UserInputService")
    local TweenService = game:GetService("TweenService")
    local RunService = game:GetService("RunService")
    local CoreGui = game:GetService("CoreGui")

    local function EnsureCap()
        if _G.Nexara_SafeExecMode then return end
        pcall(function()
            local g = (type(getgenv) == "function" and getgenv()) or _G
            if setthreadidentity then
                setthreadidentity(8)
            elseif g and g.syn and g.syn.set_thread_identity then
                g.syn.set_thread_identity(8)
            elseif setidentity then
                setidentity(8)
            end
        end)
    end
    EnsureCap()

    _G._Nexara_UI_InputConns = _G._Nexara_UI_InputConns or {}
    local UI_Connections = {}
    local function ConnectUI(event, fn)
        local conn = event:Connect(function(...)
            EnsureCap()
            return fn(...)
        end)
        table.insert(UI_Connections, conn)
        table.insert(_G._Nexara_UI_InputConns, conn)
        return conn
    end

    pcall(function()
        if _G.Nexara_CustomUI_Cleanup then
            local oldClean = _G.Nexara_CustomUI_Cleanup
            _G.Nexara_CustomUI_Cleanup = nil
            oldClean()
        elseif _G._Nexara_UI_InputConns then
            for _, c in ipairs(_G._Nexara_UI_InputConns) do
                pcall(function() c:Disconnect() end)
            end
            table.clear(_G._Nexara_UI_InputConns)
        end
        local parent = (gethui and gethui()) or CoreGui or (LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui"))
        if parent then
            local old = parent:FindFirstChild("Nexara_CustomUI_Screen")
            if old then old:Destroy() end
        end
    end)

    local ScreenGui = Instance.new("ScreenGui")
    ScreenGui.Name = "Nexara_CustomUI_Screen"
    ScreenGui.AutoLocalize = false
    ScreenGui.ResetOnSpawn = false
    ScreenGui.DisplayOrder = 999999
    ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    pcall(function() ScreenGui.ScreenInsets = Enum.ScreenInsets.None end)
    pcall(function()
        if gethui then ScreenGui.Parent = gethui()
        elseif syn and syn.protect_gui then syn.protect_gui(ScreenGui); ScreenGui.Parent = CoreGui
        elseif CoreGui then ScreenGui.Parent = CoreGui
        else ScreenGui.Parent = LocalPlayer:WaitForChild("PlayerGui") end
    end)

    local Theme = {
        Background = Color3.fromRGB(18, 18, 22),
        Sidebar = Color3.fromRGB(13, 13, 17),
        Card = Color3.fromRGB(24, 24, 30),
        CardStroke = Color3.fromRGB(36, 36, 44),
        FlyoutBg = Color3.fromRGB(22, 22, 28),
        FlyoutStroke = Color3.fromRGB(48, 48, 60),
        Accent = Color3.fromRGB(124, 92, 252),
        AccentHover = Color3.fromRGB(145, 115, 255),
        Text = Color3.fromRGB(245, 245, 250),
        TextDim = Color3.fromRGB(160, 160, 175),
        TextMuted = Color3.fromRGB(95, 95, 110),
        Input = Color3.fromRGB(28, 28, 36),
        Track = Color3.fromRGB(36, 36, 46),
        Success = Color3.fromRGB(75, 220, 130),
        Font = "Gotham",
        _fontOptions = {
            "Gotham",
            "BuilderSans",
            "Ubuntu",
            "Nunito",
            "Jura",
            "Roboto",
            "RobotoMono",
            "Code",
            "SourceSans",
            "Arimo",
            "TitilliumWeb",
            "Sarpanch",
            "Michroma",
            "Oswald",
            "FredokaOne",
        },
        _fontCache = {},
        _dropdownPopups = {},
        _accentTargets = {},
        _accentHooks = {},
    }
    do
        local function getFontFaces(fontName)
            local key = tostring(fontName or "Gotham")
            if Theme._fontCache[key] then
                return Theme._fontCache[key], key
            end
            local okEnum, enumItem = pcall(function() return Enum.Font[key] end)
            if not okEnum or typeof(enumItem) ~= "EnumItem" then
                key = "Gotham"
                enumItem = Enum.Font.Gotham
                if Theme._fontCache[key] then
                    return Theme._fontCache[key], key
                end
            end
            local okFam, baseFont = pcall(function() return Font.fromEnum(enumItem) end)
            local family = (okFam and baseFont and baseFont.Family) or Font.fromEnum(Enum.Font.Gotham).Family
            local pack = {
                Regular = Font.new(family, Enum.FontWeight.Regular),
                Medium = Font.new(family, Enum.FontWeight.Medium),
                Bold = Font.new(family, Enum.FontWeight.Bold),
            }
            Theme._fontCache[key] = pack
            return pack, key
        end

        local function readWeightName(inst)
            local attr = inst:GetAttribute("NexaraFontWeight")
            if attr == "Regular" or attr == "Medium" or attr == "Bold" then
                return attr
            end
            local wName = "Regular"
            pcall(function()
                local w = inst.FontFace.Weight
                if w == Enum.FontWeight.Bold or w == Enum.FontWeight.ExtraBold or w == Enum.FontWeight.Heavy then
                    wName = "Bold"
                elseif w == Enum.FontWeight.Medium or w == Enum.FontWeight.SemiBold then
                    wName = "Medium"
                end
            end)
            inst:SetAttribute("NexaraFontWeight", wName)
            return wName
        end

        function Theme.ApplyFontToObject(inst)
            if typeof(inst) ~= "Instance" then return end
            if not (inst:IsA("TextLabel") or inst:IsA("TextButton") or inst:IsA("TextBox")) then return end
            if inst:GetAttribute("NexaraFontIgnore") then return end
            local wName = readWeightName(inst)
            local faces = getFontFaces(Theme.Font)
            pcall(function()
                inst.FontFace = faces[wName] or faces.Regular
            end)
        end

        function Theme.SetTextWeight(inst, weightName)
            if typeof(inst) ~= "Instance" then return end
            local wName = (weightName == "Bold" or weightName == "Medium") and weightName or "Regular"
            inst:SetAttribute("NexaraFontWeight", wName)
            local faces = getFontFaces(Theme.Font)
            pcall(function()
                inst.FontFace = faces[wName] or faces.Regular
            end)
        end

        local fontContainers = {}
        local hookedFontContainers = {}
        local externalFontTargets = {
            Nexara_ChamsContainer = true,
            Nexara_TopKillerSkillGui = true,
            Nexara_MaskAlertGui = true,
            Nexara_BlindProgressGui = true,
        }

        local function hookFontContainer(container)
            if typeof(container) ~= "Instance" or hookedFontContainers[container] then return end
            hookedFontContainers[container] = true
            table.insert(fontContainers, container)
            for _, d in ipairs(container:GetDescendants()) do
                Theme.ApplyFontToObject(d)
            end
            ConnectUI(container.DescendantAdded, function(inst)
                if not (inst:IsA("TextLabel") or inst:IsA("TextButton") or inst:IsA("TextBox")) then return end
                if inst:GetAttribute("NexaraFontIgnore") then return end
                Theme.ApplyFontToObject(inst)
                task.defer(function()
                    if not inst or not inst.Parent or inst:GetAttribute("NexaraFontIgnore") then return end
                    local faces = getFontFaces(Theme.Font)
                    local curFam = ""
                    pcall(function() curFam = inst.FontFace.Family end)
                    if curFam ~= faces.Regular.Family then
                        inst:SetAttribute("NexaraFontWeight", nil)
                        Theme.ApplyFontToObject(inst)
                    end
                end)
            end)
        end
        Theme.SyncFontContainer = hookFontContainer

        function Theme.ApplyFont(fontName)
            local _, validName = getFontFaces(fontName)
            Theme.Font = validName
            for i = #fontContainers, 1, -1 do
                local c = fontContainers[i]
                if c and c.Parent then
                    for _, d in ipairs(c:GetDescendants()) do
                        Theme.ApplyFontToObject(d)
                    end
                else
                    hookedFontContainers[c] = nil
                    table.remove(fontContainers, i)
                end
            end
        end

        hookFontContainer(ScreenGui)
        if ScreenGui.Parent then
            for _, ch in ipairs(ScreenGui.Parent:GetChildren()) do
                if ch ~= ScreenGui and externalFontTargets[ch.Name] then
                    hookFontContainer(ch)
                end
            end
            ConnectUI(ScreenGui.Parent.ChildAdded, function(ch)
                if ch ~= ScreenGui and externalFontTargets[ch.Name] then
                    hookFontContainer(ch)
                end
            end)
        end

        function Theme.CloseAllDropdownPopups(exceptPopup)
            for i = #Theme._dropdownPopups, 1, -1 do
                local entry = Theme._dropdownPopups[i]
                if not entry or not entry.popup or not entry.popup.Parent then
                    table.remove(Theme._dropdownPopups, i)
                elseif entry.popup ~= exceptPopup and entry.isOpen() then
                    pcall(entry.close)
                end
            end
        end

        function Theme.HasOpenDropdownPopup()
            for _, entry in ipairs(Theme._dropdownPopups) do
                if entry.popup and entry.popup.Parent and entry.isOpen() then
                    return true
                end
            end
            return false
        end

        function Theme.IsPosInsideOpenDropdownPopup(pos)
            local function hit(gui)
                if typeof(gui) ~= "Instance" or not gui.Parent or not gui.Visible then return false end
                local ap, as = gui.AbsolutePosition, gui.AbsoluteSize
                return pos.X >= ap.X and pos.X <= ap.X + as.X and pos.Y >= ap.Y and pos.Y <= ap.Y + as.Y
            end
            for _, entry in ipairs(Theme._dropdownPopups) do
                if entry.popup and entry.popup.Parent and entry.isOpen() then
                    if hit(entry.popup) or hit(entry.button) then
                        return true
                    end
                end
            end
            return false
        end

        function Theme.RegisterAccent(obj, prop)
            if typeof(obj) ~= "Instance" or type(prop) ~= "string" then return end
            pcall(function() obj[prop] = Theme.Accent end)
            table.insert(Theme._accentTargets, { obj = obj, prop = prop })
        end
        function Theme.HookAccent(fn)
            if type(fn) ~= "function" then return end
            table.insert(Theme._accentHooks, fn)
        end
        function Theme.ApplyAccent(col)
            if typeof(col) ~= "Color3" then return end
            Theme.Accent = col
            Theme.AccentHover = col:Lerp(Color3.new(1, 1, 1), 0.18)
            for i = #Theme._accentTargets, 1, -1 do
                local t = Theme._accentTargets[i]
                if t.obj and t.obj.Parent then
                    pcall(function() t.obj[t.prop] = col end)
                else
                    table.remove(Theme._accentTargets, i)
                end
            end
            for _, fn in ipairs(Theme._accentHooks) do
                pcall(fn, col)
            end
            if ctx.UpdateKeybindsHUD then pcall(ctx.UpdateKeybindsHUD) end
        end
    end
    if type(Config.UI_Font) == "string" and Config.UI_Font ~= "" then
        Theme.ApplyFont(Config.UI_Font)
    end
    if typeof(Config.UI_AccentColor) == "Color3" then
        Theme.Accent = Config.UI_AccentColor
        Theme.AccentHover = Config.UI_AccentColor:Lerp(Color3.new(1, 1, 1), 0.18)
    end

    -- Use plain Frame on Mobile to avoid expensive offscreen CanvasGroup re-rasterization hitches over 3,000+ UI descendants.
    local MainFrame = Instance.new(((_G.Nexara_IsMobileDevice and _G.Nexara_IsMobileDevice() == true)
        or (UserInputService.TouchEnabled and (not UserInputService.KeyboardEnabled or not UserInputService.MouseEnabled))) and "Frame" or "CanvasGroup")
    Theme._mainIsCanvas = MainFrame:IsA("CanvasGroup")
    MainFrame.Name = "MainFrame"
    MainFrame.Size = UDim2.fromOffset(900, 560)
    MainFrame.AnchorPoint = Vector2.new(0.5, 0.5)
    MainFrame.Position = UDim2.new(0.5, 0, 0.5, 0)
    MainFrame.BackgroundColor3 = Theme.Background
    MainFrame.BorderSizePixel = 0
    MainFrame.Active = true
    if Theme._mainIsCanvas then
        MainFrame.GroupTransparency = 0
    else
        MainFrame.ClipsDescendants = true
    end
    MainFrame.Parent = ScreenGui

    local MainCorner = Instance.new("UICorner")
    MainCorner.CornerRadius = UDim.new(0, 10)
    MainCorner.Parent = MainFrame

    local MainStroke = Instance.new("UIStroke")
    MainStroke.Color = Theme.CardStroke
    MainStroke.Thickness = 1
    MainStroke.Parent = MainFrame

    local MainScale = Instance.new("UIScale")
    MainScale.Name = "MainScale"
    MainScale.Scale = 1.0
    MainScale.Parent = MainFrame

    Theme._layoutRefreshers = {}
    function Theme._getGuiBounds()
        if ScreenGui and ScreenGui.AbsoluteSize and ScreenGui.AbsoluteSize.X > 0 and ScreenGui.AbsoluteSize.Y > 0 then
            return ScreenGui.AbsoluteSize
        end
        local cam = workspace.CurrentCamera
        return cam and cam.ViewportSize or Vector2.new(1280, 720)
    end
    -- Convert AbsolutePosition (inset-adjusted) to ScreenGui-local offset (needed when ScreenInsets = None).
    function Theme._toGuiLocal(absX, absY)
        local origin = (ScreenGui and ScreenGui.AbsolutePosition) or Vector2.zero
        return absX - origin.X, absY - origin.Y
    end
    function Theme._getMainScale()
        return math.max((MainScale and MainScale.Scale) or 1, 0.25)
    end
    function Theme._refreshScaledLayouts()
        for _, fn in ipairs(Theme._layoutRefreshers) do
            pcall(fn)
        end
    end
    function Theme._clampMainPos(pos, targetScale)
        local vp = Theme._getGuiBounds()
        local s = math.max(targetScale or (MainScale and MainScale.Scale) or 1, 0.25)
        local fw = (UIState and UIState.FrameW) or 900
        local fh = (UIState and UIState.FrameH) or 560
        local halfW = math.floor((fw * 0.5) * s + 0.5)
        local halfH = math.floor((fh * 0.5) * s + 0.5)
        local minX = math.min(halfW + 6, math.floor(vp.X * 0.5))
        local maxX = math.max(minX, math.floor(vp.X - halfW - 6))
        local minY = math.min(halfH + 6, math.floor(vp.Y * 0.5))
        local maxY = math.max(minY, math.floor(vp.Y - halfH - 6))
        local ax = pos.X.Scale * vp.X + pos.X.Offset
        local ay = pos.Y.Scale * vp.Y + pos.Y.Offset
        local cx = math.clamp(ax, minX, maxX)
        local cy = math.clamp(ay, minY, maxY)
        return UDim2.new(0.5, math.floor(cx - vp.X * 0.5 + 0.5), 0.5, math.floor(cy - vp.Y * 0.5 + 0.5))
    end
    function Theme._clampMobBtnPos(pos)
        local vp = Theme._getGuiBounds()
        local ax = pos.X.Scale * vp.X + pos.X.Offset
        local ay = pos.Y.Scale * vp.Y + pos.Y.Offset
        local cx = math.clamp(math.floor(ax + 0.5), 8, math.max(8, math.floor(vp.X - 54)))
        local cy = math.clamp(math.floor(ay + 0.5), 8, math.max(8, math.floor(vp.Y - 54)))
        return UDim2.fromOffset(cx, cy)
    end

    local function IsTouchMobileDevice()
        local okP, plat = pcall(function()
            return UserInputService:GetPlatform()
        end)
        if okP and plat ~= nil then
            local pName = tostring(plat)
            if plat == Enum.Platform.Android or plat == Enum.Platform.IOS or pName:find("Android", 1, true) or pName:find("IOS", 1, true) then
                return true
            end
            if plat == Enum.Platform.Windows or plat == Enum.Platform.OSX or pName:find("Windows", 1, true) or pName:find("OSX", 1, true) or pName:find("Linux", 1, true) or pName:find("UWP", 1, true) then
                return UserInputService.TouchEnabled and (not UserInputService.MouseEnabled) and (not UserInputService.KeyboardEnabled)
            end
        end
        if not UserInputService.TouchEnabled then
            return false
        end
        if not UserInputService.MouseEnabled or not UserInputService.KeyboardEnabled then
            return true
        end
        local okLast, lastType = pcall(function()
            return UserInputService:GetLastInputType()
        end)
        if okLast and lastType == Enum.UserInputType.Touch then
            return true
        end
        local cam = workspace.CurrentCamera
        if cam and cam.ViewportSize.Y > 0 and cam.ViewportSize.Y < 620 then
            return true
        end
        return UserInputService.AccelerometerEnabled == true
    end

    local UIState = {
        _adaptiveMobileV4 = true,
        Animating = false,
        Capturing = false,
        Token = 0,
        Tweens = {},
        Visible = not (Config.MinimizeUIOnStart == true),
        SavedPos = UDim2.new(0.5, 0, 0.5, 0),
        Touch = IsTouchMobileDevice(),
        UserSetPlatform = false,
        BaseScale = 1.0,
        FrameW = 900,
        FrameH = 560,
        SidebarW = 205,
        StackCols = false,
        LayoutTargets = {},
    }

    function Theme._applyResponsiveGeometry()
        local fw = UIState.FrameW or 900
        local fh = UIState.FrameH or 560
        local sw = UIState.SidebarW or 205
        MainFrame.Size = UDim2.fromOffset(fw, fh)
        local t = UIState.LayoutTargets
        if t.Sidebar then t.Sidebar.Size = UDim2.new(0, sw, 1, 0) end
        if t.TopBar then
            t.TopBar.Size = UDim2.new(1, -sw, 0, 52)
            t.TopBar.Position = UDim2.new(0, sw, 0, 0)
        end
        if t.SearchFrame then
            local availMid = (fw - sw) - 62 - 134
            if t.ConfigPill then
                if availMid < 164 then
                    t.SearchFrame.Visible = false
                    local pillW = math.clamp(availMid, 82, 160)
                    t.ConfigPill.Position = UDim2.new(0, 62, 0.5, -16)
                    t.ConfigPill.Size = UDim2.new(0, pillW, 0, 32)
                else
                    t.SearchFrame.Visible = true
                    local pillW = math.clamp(math.floor(availMid * 0.36), 88, 168)
                    local searchW = math.clamp(availMid - pillW - 10, 68, 250)
                    t.SearchFrame.Size = UDim2.new(0, searchW, 0, 32)
                    t.ConfigPill.Position = UDim2.new(0, 62 + searchW + 10, 0.5, -16)
                    t.ConfigPill.Size = UDim2.new(0, pillW, 0, 32)
                end
            else
                t.SearchFrame.Visible = true
                t.SearchFrame.Size = UDim2.new(0, math.clamp((fw - sw) - 150, 80, 260), 0, 32)
            end
        end
        if t.Breadcrumb then
            t.Breadcrumb.Size = UDim2.new(1, -(sw + 35), 0, 24)
            t.Breadcrumb.Position = UDim2.new(0, sw + 15, 0, 52)
        end
        if t.Content then
            t.Content.Size = UDim2.new(1, -(sw + 30), 1, -82)
            t.Content.Position = UDim2.new(0, sw + 15, 0, 78)
        end
    end

    local function SafeMainAccess()
        EnsureCap()
        if pcall(function() return MainFrame.Position end) then return true end
        -- Re-parent ScreenGui to PlayerGui if this callback thread lacks CoreGui/gethui Plugin capability.
        pcall(function()
            local pg = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
            if pg and ScreenGui then ScreenGui.Parent = pg end
        end)
        return pcall(function() return MainFrame.Position end)
    end

    local function UpdateResponsiveScale()
        local vp = Theme._getGuiBounds()
        local isMobile = (Config.PlatformMode == "Mobile") or (UIState.Touch and Config.PlatformMode ~= "PC") or (UIState.Touch and not UIState.UserSetPlatform)

        if isMobile then
            -- Keep compact ~65-74% phone footprint while preserving readable 0.58-0.74 UIScale text/tap sizes.
            local isPhone = (vp.Y < 600) or (vp.X < 920)
            local availW = isPhone and math.max(260, math.min(vp.X - 28, vp.X * 0.68)) or math.max(420, math.min(vp.X - 48, vp.X * 0.72))
            local availH = isPhone and math.max(200, math.min(vp.Y - 20, vp.Y * 0.74)) or math.max(300, math.min(vp.Y - 48, vp.Y * 0.70))
            local s = isPhone
                and math.clamp(math.min(availW / 780, availH / 390), 0.58, 0.74)
                or math.clamp(math.min(availW / 900, availH / 560), 0.62, 0.85)
            local fw = math.min(900, math.max(360, math.floor(availW / s)))
            local fh = math.min(560, math.max(240, math.floor(availH / s)))
            local sw = (fw >= 840) and 205 or ((fw >= 660) and 178 or 155)
            UIState.BaseScale = s
            UIState.FrameW = fw
            UIState.FrameH = fh
            UIState.SidebarW = sw
            UIState.StackCols = ((fw - (sw + 30)) < 460)
        elseif vp.X < 940 or vp.Y < 600 then
            local availW = math.max(300, vp.X - 40)
            local availH = math.max(260, vp.Y - 40)
            UIState.BaseScale = math.clamp(math.min(availW / 900, availH / 560), 0.45, 1.0)
            UIState.FrameW = 900
            UIState.FrameH = 560
            UIState.SidebarW = 205
            UIState.StackCols = false
        else
            UIState.BaseScale = 1.0
            UIState.FrameW = 900
            UIState.FrameH = 560
            UIState.SidebarW = 205
            UIState.StackCols = false
        end
        SafeMainAccess()
        Theme._applyResponsiveGeometry()
        if not UIState.Animating then
            pcall(function()
                MainScale.Scale = UIState.BaseScale
                MainFrame.Position = Theme._clampMainPos(MainFrame.Position, UIState.BaseScale)
                UIState.SavedPos = MainFrame.Position
            end)
        end
        if MobileToggleBtn then
            pcall(function()
                MobileToggleBtn.Position = Theme._clampMobBtnPos(MobileToggleBtn.Position)
            end)
        end
        task.defer(Theme._refreshScaledLayouts)
        if Theme and Theme._syncMobileButtons then
            Theme._syncMobileButtons()
        end
    end

    if workspace.CurrentCamera then
        ConnectUI(workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"), UpdateResponsiveScale)
    end
    ConnectUI(ScreenGui:GetPropertyChangedSignal("AbsoluteSize"), UpdateResponsiveScale)
    task.defer(UpdateResponsiveScale)

    local WindowObjRef
    local MobileToggleBtn

    local function ToggleUI(forceState)
        EnsureCap()
        SafeMainAccess()
        local okVis, realVis = pcall(function() return MainFrame.Visible and (not Theme._mainIsCanvas or MainFrame.GroupTransparency < 0.95) end)
        local effVisible = okVis and realVis or UIState.Visible
        local targetState = (forceState ~= nil) and forceState or (not effVisible)
        if targetState == effVisible and targetState == UIState.Visible and not UIState.Animating then return end

        UIState.Token = UIState.Token + 1
        local myToken = UIState.Token
        for _, tw in ipairs(UIState.Tweens) do
            pcall(function() tw:Cancel() end)
        end
        table.clear(UIState.Tweens)

        UIState.Animating = true
        UIState.Visible = targetState
        if WindowObjRef then
            WindowObjRef.Visible = targetState
        end
        if ctx.UpdateMouseUnlock then
            pcall(ctx.UpdateMouseUnlock)
        elseif _G.Nexara_UpdateMouseUnlock then
            pcall(_G.Nexara_UpdateMouseUnlock)
        end

        local curBaseScale = UIState.BaseScale or 1.0

        if targetState then
            if Theme._closeAllFlyouts then pcall(Theme._closeAllFlyouts) end

            local openTargetPos = Theme._clampMainPos(UIState.SavedPos or UDim2.new(0.5, 0, 0.5, 0), curBaseScale)
            UIState.SavedPos = openTargetPos
            local openStartPos = UDim2.new(openTargetPos.X.Scale, openTargetPos.X.Offset, openTargetPos.Y.Scale, openTargetPos.Y.Offset + 18)

            pcall(function()
                MainFrame.Position = openStartPos
                MainScale.Scale = curBaseScale * 0.90
                if Theme._mainIsCanvas then MainFrame.GroupTransparency = 1 end
                MainFrame.Visible = true
            end)

            local openProps = Theme._mainIsCanvas and { Position = openTargetPos, GroupTransparency = 0 } or { Position = openTargetPos }
            local okTw, tOpen, sOpen = pcall(function()
                return TweenService:Create(MainFrame, TweenInfo.new(0.24, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), openProps),
                    TweenService:Create(MainScale, TweenInfo.new(0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
                        Scale = curBaseScale
                    })
            end)
            if okTw and tOpen and sOpen then
                table.insert(UIState.Tweens, tOpen)
                table.insert(UIState.Tweens, sOpen)
                tOpen:Play()
                sOpen:Play()
                task.delay(0.24, function()
                    SafeMainAccess()
                    if myToken ~= UIState.Token then return end
                    UIState.Animating = false
                    pcall(function()
                        MainFrame.Position = openTargetPos
                        MainScale.Scale = UIState.BaseScale or curBaseScale
                        if Theme._mainIsCanvas then MainFrame.GroupTransparency = 0 end
                    end)
                    Theme._refreshScaledLayouts()
                end)
            else
                UIState.Animating = false
                pcall(function()
                    MainFrame.Position = openTargetPos
                    MainScale.Scale = UIState.BaseScale or curBaseScale
                    if Theme._mainIsCanvas then MainFrame.GroupTransparency = 0 end
                    MainFrame.Visible = true
                end)
                Theme._refreshScaledLayouts()
            end
        else
            if Theme._closeAllFlyouts then pcall(Theme._closeAllFlyouts) end

            local okPos, curPos = pcall(function() return MainFrame.Position end)
            UIState.SavedPos = (okPos and curPos) or UIState.SavedPos or UDim2.new(0.5, 0, 0.5, 0)
            local closeTargetPos = UDim2.new(UIState.SavedPos.X.Scale, UIState.SavedPos.X.Offset, UIState.SavedPos.Y.Scale, UIState.SavedPos.Y.Offset + 18)

            local function finishClose()
                SafeMainAccess()
                if myToken ~= UIState.Token then return end
                if not UIState.Visible then
                    pcall(function() MainFrame.Visible = false end)
                end
                UIState.Animating = false
                -- Never trap touch users without an on-screen reopen button.
                if MobileToggleBtn and (Config.PlatformMode == "Mobile" or UIState.Touch or UIState.SawTouch or (UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled)) then
                    pcall(function()
                        MobileToggleBtn.Position = Theme._clampMobBtnPos(MobileToggleBtn.Position)
                        MobileToggleBtn.Visible = true
                    end)
                end
            end

            local closeProps = Theme._mainIsCanvas and { Position = closeTargetPos, GroupTransparency = 1 } or { Position = closeTargetPos }
            local okTw, tClose, sClose = pcall(function()
                return TweenService:Create(MainFrame, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In), closeProps),
                    TweenService:Create(MainScale, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
                        Scale = curBaseScale * 0.90
                    })
            end)
            if okTw and tClose and sClose then
                table.insert(UIState.Tweens, tClose)
                table.insert(UIState.Tweens, sClose)
                tClose:Play()
                sClose:Play()
                task.delay(0.18, finishClose)
            else
                finishClose()
            end
        end
    end

    -- Detect touch at runtime even if executor spoofed GetPlatform/MouseEnabled at startup.
    ConnectUI(UserInputService.InputBegan, function(input)
        if input.UserInputType == Enum.UserInputType.Touch and not UIState.SawTouch then
            UIState.SawTouch = true
            if not UIState.Touch and not UIState.UserSetPlatform then
                UIState.Touch = true
                if Config.PlatformMode ~= "Mobile" then
                    Config.PlatformMode = "Mobile"
                    if UIState.SyncPlatformBtn then pcall(UIState.SyncPlatformBtn, "Mobile") end
                end
                if MobileToggleBtn then
                    pcall(function()
                        MobileToggleBtn.Position = Theme._clampMobBtnPos(MobileToggleBtn.Position)
                        MobileToggleBtn.Visible = true
                    end)
                end
                UpdateResponsiveScale()
            end
        end
    end)

    local InnerContainer = Instance.new("Frame")
    InnerContainer.Name = "InnerContainer"
    InnerContainer.Size = UDim2.new(1, 0, 1, 0)
    InnerContainer.BackgroundTransparency = 1
    InnerContainer.ClipsDescendants = true
    InnerContainer.Parent = MainFrame

    local InnerCorner = Instance.new("UICorner")
    InnerCorner.CornerRadius = UDim.new(0, 10)
    InnerCorner.Parent = InnerContainer

    local dragging, dragInput, dragStart, startPos
    MainFrame.InputBegan:Connect(function(input)
        if Config.LockGUI then return end
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            local mPos = input.Position
            local curScale = MainScale and MainScale.Scale or 1
            if (mPos.Y - MainFrame.AbsolutePosition.Y) <= (52 * curScale) then
                dragging = true
                dragInput = input
                dragStart = input.Position
                startPos = MainFrame.Position
                if Theme._closeAllFlyouts then pcall(Theme._closeAllFlyouts) end
                input.Changed:Connect(function()
                    if input.UserInputState == Enum.UserInputState.End then
                        dragging = false
                        UIState.SavedPos = MainFrame.Position
                    end
                end)
            end
        end
    end)
    MainFrame.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
            dragInput = input
        end
    end)
    ConnectUI(UserInputService.InputChanged, function(input)
        if input == dragInput and dragging then
            local curScale = MainScale and MainScale.Scale or 1
            local delta = (input.Position - dragStart) / curScale
            MainFrame.Position = Theme._clampMainPos(UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y), curScale)
        end
    end)

    MobileToggleBtn = Instance.new("ImageButton")
    MobileToggleBtn.Name = "MobileToggleBtn"
    MobileToggleBtn.Size = UDim2.fromOffset(46, 46)
    MobileToggleBtn.Position = Theme._clampMobBtnPos(UDim2.new(0, 16, 0.5, -23))
    MobileToggleBtn.BackgroundColor3 = Theme.Sidebar
    MobileToggleBtn.BorderSizePixel = 0
    MobileToggleBtn.AutoButtonColor = false
    MobileToggleBtn.ClipsDescendants = true
    MobileToggleBtn.Visible = (Config.PlatformMode == "Mobile") or (UIState.Touch and Config.PlatformMode ~= "PC")
    MobileToggleBtn.Parent = ScreenGui
    MobileToggleBtn.ZIndex = 1000

    local MobCorner = Instance.new("UICorner")
    MobCorner.CornerRadius = UDim.new(1, 0)
    MobCorner.Parent = MobileToggleBtn

    local MobStroke = Instance.new("UIStroke")
    MobStroke.Color = Theme.Accent
    MobStroke.Thickness = 1.5
    MobStroke.Parent = MobileToggleBtn
    Theme.RegisterAccent(MobStroke, "Color")

    local MobIcon = Instance.new("ImageLabel")
    MobIcon.Name = "Icon"
    MobIcon.Active = false
    MobIcon.Size = UDim2.fromScale(1, 1)
    MobIcon.Position = UDim2.fromScale(0, 0)
    MobIcon.BackgroundTransparency = 1
    MobIcon.Image = "rbxassetid://90559595473272"
    MobIcon.ScaleType = Enum.ScaleType.Fit
    MobIcon.ZIndex = 1001
    MobIcon.Parent = MobileToggleBtn

    local MobIconCorner = Instance.new("UICorner")
    MobIconCorner.CornerRadius = UDim.new(1, 0)
    MobIconCorner.Parent = MobIcon

    do
        local _mobToggleV2 = true
        local mobDragging = false
        local mobMoved = false
        local mobDragInput, mobDragStart, mobStartPos
        local mobLastToggle = 0
        local function fireMobToggle()
            local now = os.clock()
            if (now - mobLastToggle) < 0.25 then return end
            mobLastToggle = now
            pcall(ToggleUI)
        end
        local function finishMobInput(wasCancel)
            if not mobDragging then return end
            local moved = mobMoved
            mobDragging = false
            mobDragInput = nil
            if not moved and not wasCancel then
                fireMobToggle()
            end
        end
        ConnectUI(MobileToggleBtn.InputBegan, function(input)
            if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
                mobDragging = true
                mobMoved = false
                mobDragInput = input
                mobDragStart = input.Position
                mobStartPos = MobileToggleBtn.Position
                input.Changed:Connect(function()
                    if input ~= mobDragInput then return end
                    if input.UserInputState == Enum.UserInputState.End then
                        finishMobInput(false)
                    elseif input.UserInputState == Enum.UserInputState.Cancel then
                        finishMobInput(true)
                    end
                end)
            end
        end)
        ConnectUI(UserInputService.InputChanged, function(input)
            if not mobDragging or not mobDragStart or Config.LockGUI then return end
            local isTouch = (input.UserInputType == Enum.UserInputType.Touch)
            if isTouch then
                if mobDragInput and mobDragInput.UserInputType == Enum.UserInputType.Touch and input ~= mobDragInput then return end
            elseif input.UserInputType ~= Enum.UserInputType.MouseMovement then
                return
            end
            local delta = input.Position - mobDragStart
            local thresh = isTouch and 14 or 6
            if not mobMoved and delta.Magnitude >= thresh then mobMoved = true end
            if mobMoved then
                MobileToggleBtn.Position = Theme._clampMobBtnPos(UDim2.new(mobStartPos.X.Scale, mobStartPos.X.Offset + delta.X, mobStartPos.Y.Scale, mobStartPos.Y.Offset + delta.Y))
            end
        end)
        ConnectUI(UserInputService.InputEnded, function(input)
            if not mobDragging then return end
            if input.UserInputType == Enum.UserInputType.Touch then
                if mobDragInput and mobDragInput.UserInputType == Enum.UserInputType.Touch and input ~= mobDragInput then return end
            elseif input.UserInputType ~= Enum.UserInputType.MouseButton1 then
                return
            end
            finishMobInput(input.UserInputState == Enum.UserInputState.Cancel)
        end)
        ConnectUI(MobileToggleBtn.Activated, function()
            if not mobMoved then
                fireMobToggle()
            end
        end)
    end

    local Sidebar = Instance.new("Frame")
    Sidebar.Name = "Sidebar"
    Sidebar.Size = UDim2.new(0, 205, 1, 0)
    Sidebar.BackgroundColor3 = Theme.Sidebar
    Sidebar.BorderSizePixel = 0
    Sidebar.Parent = InnerContainer

    local SidebarCorner = Instance.new("UICorner")
    SidebarCorner.CornerRadius = UDim.new(0, 10)
    SidebarCorner.Parent = Sidebar

    local SidebarRightCover = Instance.new("Frame")
    SidebarRightCover.Size = UDim2.new(0, 10, 1, 0)
    SidebarRightCover.Position = UDim2.new(1, -10, 0, 0)
    SidebarRightCover.BackgroundColor3 = Theme.Sidebar
    SidebarRightCover.BorderSizePixel = 0
    SidebarRightCover.Parent = Sidebar

    local SidebarDivider = Instance.new("Frame")
    SidebarDivider.Size = UDim2.new(0, 1, 1, 0)
    SidebarDivider.Position = UDim2.new(1, -1, 0, 0)
    SidebarDivider.BackgroundColor3 = Theme.CardStroke
    SidebarDivider.BorderSizePixel = 0
    SidebarDivider.Parent = Sidebar

    local LogoContainer = Instance.new("Frame")
    LogoContainer.Size = UDim2.new(1, 0, 0, 52)
    LogoContainer.BackgroundTransparency = 1
    LogoContainer.Parent = Sidebar

    local LogoTitle = Instance.new("TextLabel")
    LogoTitle.Text = "NEXARA"
    LogoTitle.Font = Enum.Font.GothamBold
    LogoTitle.TextSize = 15
    LogoTitle.TextColor3 = Theme.Text
    LogoTitle.TextXAlignment = Enum.TextXAlignment.Left
    LogoTitle.Size = UDim2.new(1, -50, 1, 0)
    LogoTitle.Position = UDim2.new(0, 20, 0, 0)
    LogoTitle.BackgroundTransparency = 1
    LogoTitle.Parent = LogoContainer

    local LogoBadge = Instance.new("TextLabel")
    LogoBadge.Text = "VD"
    LogoBadge.Font = Enum.Font.GothamBold
    LogoBadge.TextSize = 10
    LogoBadge.TextColor3 = Theme.Accent
    LogoBadge.BackgroundColor3 = Theme.Input
    LogoBadge.Size = UDim2.fromOffset(26, 18)
    LogoBadge.Position = UDim2.new(1, -40, 0.5, -9)
    LogoBadge.Parent = LogoContainer
    Theme.RegisterAccent(LogoBadge, "TextColor3")
    local LogoBadgeCorner = Instance.new("UICorner")
    LogoBadgeCorner.CornerRadius = UDim.new(0, 4)
    LogoBadgeCorner.Parent = LogoBadge

    local TabScroll = Instance.new("ScrollingFrame")
    TabScroll.Name = "TabScroll"
    TabScroll.Size = UDim2.new(1, 0, 1, -56)
    TabScroll.Position = UDim2.new(0, 0, 0, 52)
    TabScroll.BackgroundTransparency = 1
    TabScroll.BorderSizePixel = 0
    TabScroll.ScrollBarThickness = 2
    TabScroll.ScrollBarImageColor3 = Theme.CardStroke
    TabScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
    TabScroll.Parent = Sidebar

    local TabListLayout = Instance.new("UIListLayout")
    TabListLayout.SortOrder = Enum.SortOrder.LayoutOrder
    TabListLayout.Padding = UDim.new(0, 4)
    TabListLayout.Parent = TabScroll

    local TabPadding = Instance.new("UIPadding")
    TabPadding.PaddingLeft = UDim.new(0, 10)
    TabPadding.PaddingRight = UDim.new(0, 10)
    TabPadding.PaddingTop = UDim.new(0, 6)
    TabPadding.Parent = TabScroll

    table.insert(Theme._layoutRefreshers, function()
        TabScroll.CanvasSize = UDim2.new(0, 0, 0, math.ceil(TabListLayout.AbsoluteContentSize.Y / Theme._getMainScale()) + 16)
    end)
    TabListLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(Theme._layoutRefreshers[#Theme._layoutRefreshers])

    local TopBar = Instance.new("Frame")
    TopBar.Name = "TopBar"
    TopBar.Size = UDim2.new(1, -205, 0, 52)
    TopBar.Position = UDim2.new(0, 205, 0, 0)
    TopBar.BackgroundTransparency = 1
    TopBar.ZIndex = 15
    TopBar.Parent = InnerContainer

    local MenuToggleBtn = Instance.new("TextButton")
    MenuToggleBtn.Text = ""
    MenuToggleBtn.BackgroundColor3 = Theme.Input
    MenuToggleBtn.Size = UDim2.fromOffset(32, 32)
    MenuToggleBtn.Position = UDim2.new(0, 20, 0.5, -16)
    MenuToggleBtn.BorderSizePixel = 0
    MenuToggleBtn.AutoButtonColor = false
    MenuToggleBtn.Parent = TopBar
    local MenuCorner = Instance.new("UICorner")
    MenuCorner.CornerRadius = UDim.new(0, 6)
    MenuCorner.Parent = MenuToggleBtn

    local MenuIcon = Instance.new("ImageLabel")
    MenuIcon.Name = "MenuIcon"
    MenuIcon.Size = UDim2.fromOffset(16, 16)
    MenuIcon.Position = UDim2.new(0.5, -8, 0.5, -8)
    MenuIcon.BackgroundTransparency = 1
    MenuIcon.Image = "rbxassetid://10734887784"
    MenuIcon.ImageColor3 = Theme.TextDim
    MenuIcon.Parent = MenuToggleBtn

    local SearchFrame = Instance.new("Frame")
    SearchFrame.Name = "SearchFrame"
    SearchFrame.Size = UDim2.new(0, 260, 0, 32)
    SearchFrame.Position = UDim2.new(0, 62, 0.5, -16)
    SearchFrame.BackgroundColor3 = Theme.Input
    SearchFrame.BorderSizePixel = 0
    SearchFrame.Parent = TopBar

    local SearchCorner = Instance.new("UICorner")
    SearchCorner.CornerRadius = UDim.new(0, 6)
    SearchCorner.Parent = SearchFrame

    local SearchStroke = Instance.new("UIStroke")
    SearchStroke.Color = Theme.CardStroke
    SearchStroke.Thickness = 1
    SearchStroke.Parent = SearchFrame

    local SearchIcon = Instance.new("ImageLabel")
    SearchIcon.Name = "SearchIcon"
    SearchIcon.Size = UDim2.fromOffset(15, 15)
    SearchIcon.Position = UDim2.new(0, 10, 0.5, -7.5)
    SearchIcon.BackgroundTransparency = 1
    SearchIcon.Image = "rbxassetid://10723366550"
    SearchIcon.ImageColor3 = Theme.TextMuted
    SearchIcon.Parent = SearchFrame

    local SearchInput = Instance.new("TextBox")
    SearchInput.Name = "SearchInput"
    SearchInput.Size = UDim2.new(1, -38, 1, 0)
    SearchInput.Position = UDim2.new(0, 32, 0, 0)
    SearchInput.BackgroundTransparency = 1
    SearchInput.Font = Enum.Font.Gotham
    SearchInput.TextSize = 12
    SearchInput.TextColor3 = Theme.Text
    SearchInput.PlaceholderText = "Search features..."
    SearchInput.PlaceholderColor3 = Theme.TextMuted
    SearchInput.Text = ""
    SearchInput.TextXAlignment = Enum.TextXAlignment.Left
    SearchInput.ClearTextOnFocus = false
    SearchInput.Parent = SearchFrame

    -- Neverlose-style TopBar Config Pill & Share/Import Popover (100% Lucide icons, zero emojis)
    local ConfigPill = Instance.new("Frame")
    do
    ConfigPill.Name = "Nexara_ConfigPill"
    ConfigPill.Size = UDim2.fromOffset(162, 32)
    ConfigPill.Position = UDim2.new(0, 332, 0.5, -16)
    ConfigPill.BackgroundColor3 = Theme.Input
    ConfigPill.BorderSizePixel = 0
    ConfigPill.ZIndex = 16
    ConfigPill.Parent = TopBar
    local CfgPillCorner = Instance.new("UICorner")
    CfgPillCorner.CornerRadius = UDim.new(0, 6)
    CfgPillCorner.Parent = ConfigPill
    local CfgPillStroke = Instance.new("UIStroke")
    CfgPillStroke.Color = Theme.CardStroke
    CfgPillStroke.Thickness = 1
    CfgPillStroke.Parent = ConfigPill

    local QuickSaveBtn = Instance.new("TextButton")
    QuickSaveBtn.Name = "QuickSaveBtn"
    QuickSaveBtn.Text = ""
    QuickSaveBtn.Size = UDim2.new(0, 30, 1, 0)
    QuickSaveBtn.Position = UDim2.new(0, 0, 0, 0)
    QuickSaveBtn.BackgroundTransparency = 1
    QuickSaveBtn.AutoButtonColor = false
    QuickSaveBtn.ZIndex = 17
    QuickSaveBtn.Parent = ConfigPill
    local QuickSaveIcon = Instance.new("ImageLabel")
    QuickSaveIcon.Size = UDim2.fromOffset(14, 14)
    QuickSaveIcon.Position = UDim2.new(0.5, -7, 0.5, -7)
    QuickSaveIcon.BackgroundTransparency = 1
    QuickSaveIcon.Image = "rbxassetid://10734941499"
    QuickSaveIcon.ImageColor3 = Theme.TextDim
    QuickSaveIcon.ZIndex = 18
    QuickSaveIcon.Parent = QuickSaveBtn

    local CfgPillDiv = Instance.new("Frame")
    CfgPillDiv.Size = UDim2.new(0, 1, 0, 16)
    CfgPillDiv.Position = UDim2.new(0, 30, 0.5, -8)
    CfgPillDiv.BackgroundColor3 = Theme.CardStroke
    CfgPillDiv.BorderSizePixel = 0
    CfgPillDiv.ZIndex = 17
    CfgPillDiv.Parent = ConfigPill

    local CfgDropTrigger = Instance.new("TextButton")
    CfgDropTrigger.Name = "ConfigDropTrigger"
    CfgDropTrigger.Text = ""
    CfgDropTrigger.Size = UDim2.new(1, -31, 1, 0)
    CfgDropTrigger.Position = UDim2.new(0, 31, 0, 0)
    CfgDropTrigger.BackgroundTransparency = 1
    CfgDropTrigger.AutoButtonColor = false
    CfgDropTrigger.ZIndex = 17
    CfgDropTrigger.Parent = ConfigPill

    local CfgPillLabel = Instance.new("TextLabel")
    CfgPillLabel.Name = "ProfileName"
    CfgPillLabel.Size = UDim2.new(1, -26, 1, 0)
    CfgPillLabel.Position = UDim2.new(0, 8, 0, 0)
    CfgPillLabel.BackgroundTransparency = 1
    CfgPillLabel.Font = Enum.Font.GothamMedium
    CfgPillLabel.TextSize = 11.5
    CfgPillLabel.TextColor3 = Theme.Text
    CfgPillLabel.TextXAlignment = Enum.TextXAlignment.Left
    CfgPillLabel.TextTruncate = Enum.TextTruncate.AtEnd
    CfgPillLabel.Text = ConfigSys.CurrentProfile or "Default"
    CfgPillLabel.ZIndex = 18
    CfgPillLabel.Parent = CfgDropTrigger

    local CfgChevIcon = Instance.new("ImageLabel")
    CfgChevIcon.Size = UDim2.fromOffset(13, 13)
    CfgChevIcon.Position = UDim2.new(1, -19, 0.5, -6.5)
    CfgChevIcon.BackgroundTransparency = 1
    CfgChevIcon.Image = "rbxassetid://10709790948"
    CfgChevIcon.ImageColor3 = Theme.TextMuted
    CfgChevIcon.ZIndex = 18
    CfgChevIcon.Parent = CfgDropTrigger

    local CfgFlyout = Instance.new("CanvasGroup")
    CfgFlyout.Name = "Nexara_ConfigFlyout"
    CfgFlyout.Size = UDim2.fromOffset(290, 294)
    CfgFlyout.Position = UDim2.fromOffset(200, 120)
    CfgFlyout.BackgroundTransparency = 1
    CfgFlyout.BorderSizePixel = 0
    CfgFlyout.GroupTransparency = 1
    CfgFlyout.Visible = false
    CfgFlyout.ZIndex = 130
    CfgFlyout.Parent = ScreenGui
    local CfgFlyScale = Instance.new("UIScale")
    CfgFlyScale.Scale = 1
    CfgFlyScale.Parent = CfgFlyout
    local CfgFlyCard = Instance.new("Frame")
    CfgFlyCard.Name = "Card"
    CfgFlyCard.Size = UDim2.new(1, -4, 1, -4)
    CfgFlyCard.Position = UDim2.fromOffset(2, 2)
    CfgFlyCard.BackgroundColor3 = Theme.Card
    CfgFlyCard.BorderSizePixel = 0
    CfgFlyCard.ClipsDescendants = true
    CfgFlyCard.ZIndex = 130
    CfgFlyCard.Parent = CfgFlyout
    local CfgFlyCorner = Instance.new("UICorner")
    CfgFlyCorner.CornerRadius = UDim.new(0, 10)
    CfgFlyCorner.Parent = CfgFlyCard
    local CfgFlyStroke = Instance.new("UIStroke")
    CfgFlyStroke.Color = Theme.CardStroke
    CfgFlyStroke.Thickness = 1
    CfgFlyStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    CfgFlyStroke.Parent = CfgFlyCard
    local CfgFlyPad = Instance.new("UIPadding")
    CfgFlyPad.PaddingTop = UDim.new(0, 8)
    CfgFlyPad.PaddingBottom = UDim.new(0, 8)
    CfgFlyPad.PaddingLeft = UDim.new(0, 10)
    CfgFlyPad.PaddingRight = UDim.new(0, 10)
    CfgFlyPad.Parent = CfgFlyCard
    local CfgFlyLayout = Instance.new("UIListLayout")
    CfgFlyLayout.SortOrder = Enum.SortOrder.LayoutOrder
    CfgFlyLayout.Padding = UDim.new(0, 6)
    CfgFlyLayout.Parent = CfgFlyCard

    local function flashIconCheck(imgObj, origId, origCol)
        if not imgObj then return end
        imgObj.Image = "rbxassetid://10709790644"
        imgObj.ImageColor3 = Color3.fromRGB(80, 235, 130)
        task.delay(0.9, function()
            if imgObj and imgObj.Parent then
                imgObj.Image = origId
                imgObj.ImageColor3 = origCol or Theme.TextDim
            end
        end)
    end
    local function makeMiniIconBtn(parent, imgId, xOff, zIdx, baseCol)
        local b = Instance.new("TextButton")
        b.Text = ""
        b.Size = UDim2.fromOffset(24, 24)
        b.Position = UDim2.new(1, xOff, 0.5, -12)
        b.BackgroundColor3 = Theme.Input
        b.BackgroundTransparency = 0.25
        b.BorderSizePixel = 0
        b.AutoButtonColor = false
        b.ZIndex = zIdx
        b.Parent = parent
        local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 6); c.Parent = b
        local ic = Instance.new("ImageLabel")
        ic.Size = UDim2.fromOffset(13, 13)
        ic.Position = UDim2.new(0.5, -6.5, 0.5, -6.5)
        ic.BackgroundTransparency = 1
        ic.Image = imgId
        ic.ImageColor3 = baseCol or Theme.TextDim
        ic.ZIndex = zIdx + 1
        ic.Parent = b
        b.MouseEnter:Connect(function()
            TweenService:Create(b, TweenInfo.new(0.14), { BackgroundTransparency = 0 }):Play()
            TweenService:Create(ic, TweenInfo.new(0.14), { ImageColor3 = baseCol or Theme.Text }):Play()
        end)
        b.MouseLeave:Connect(function()
            TweenService:Create(b, TweenInfo.new(0.14), { BackgroundTransparency = 0.25 }):Play()
            TweenService:Create(ic, TweenInfo.new(0.14), { ImageColor3 = baseCol or Theme.TextDim }):Play()
        end)
        return b, ic
    end

    local CfgHead = Instance.new("Frame")
    CfgHead.Size = UDim2.new(1, 0, 0, 28)
    CfgHead.BackgroundTransparency = 1
    CfgHead.LayoutOrder = 1
    CfgHead.ZIndex = 131
    CfgHead.Parent = CfgFlyCard
    local CfgCloudIc = Instance.new("ImageLabel")
    CfgCloudIc.Size = UDim2.fromOffset(15, 15)
    CfgCloudIc.Position = UDim2.new(0, 2, 0.5, -7.5)
    CfgCloudIc.BackgroundTransparency = 1
    CfgCloudIc.Image = "rbxassetid://10709806740"
    CfgCloudIc.ImageColor3 = Theme.Accent
    CfgCloudIc.ZIndex = 132
    CfgCloudIc.Parent = CfgHead
    Theme.RegisterAccent(CfgCloudIc, "ImageColor3")
    local CfgHeadTitle = Instance.new("TextLabel")
    CfgHeadTitle.Size = UDim2.new(1, -106, 1, 0)
    CfgHeadTitle.Position = UDim2.new(0, 22, 0, 0)
    CfgHeadTitle.BackgroundTransparency = 1
    CfgHeadTitle.Font = Enum.Font.GothamBold
    CfgHeadTitle.TextSize = 12.5
    CfgHeadTitle.TextColor3 = Theme.Text
    CfgHeadTitle.TextXAlignment = Enum.TextXAlignment.Left
    CfgHeadTitle.Text = "Configs"
    CfgHeadTitle.ZIndex = 132
    CfgHeadTitle.Parent = CfgHead
    local CfgImportToggleBtn, CfgImportToggleIc = makeMiniIconBtn(CfgHead, "rbxassetid://10723344270", -78, 132)
    local CfgShareCurBtn, CfgShareCurIc = makeMiniIconBtn(CfgHead, "rbxassetid://10747366434", -51, 132)
    local CfgNewToggleBtn, CfgNewToggleIc = makeMiniIconBtn(CfgHead, "rbxassetid://10734924532", -24, 132)

    local CfgToast = Instance.new("TextLabel")
    CfgToast.Size = UDim2.new(1, 0, 0, 14)
    CfgToast.BackgroundTransparency = 1
    CfgToast.Font = Enum.Font.GothamMedium
    CfgToast.TextSize = 10.5
    CfgToast.TextColor3 = Color3.fromRGB(95, 235, 145)
    CfgToast.TextXAlignment = Enum.TextXAlignment.Left
    CfgToast.Text = ""
    CfgToast.Visible = false
    CfgToast.LayoutOrder = 2
    CfgToast.ZIndex = 132
    CfgToast.Parent = CfgFlyCard
    local cfgToastTok = 0
    local function showCfgToast(msg, isErr)
        cfgToastTok = cfgToastTok + 1
        local tok = cfgToastTok
        CfgToast.Text = tostring(msg or "")
        CfgToast.TextColor3 = isErr and Color3.fromRGB(255, 105, 105) or Color3.fromRGB(95, 235, 145)
        CfgToast.Visible = (msg and msg ~= "")
        task.delay(2.2, function()
            if tok == cfgToastTok and CfgToast and CfgToast.Parent then
                CfgToast.Visible = false
            end
        end)
    end

    -- Inline Import Drawer
    local CfgImportDrawer = Instance.new("Frame")
    CfgImportDrawer.Size = UDim2.new(1, 0, 0, 68)
    CfgImportDrawer.BackgroundColor3 = Theme.Input
    CfgImportDrawer.BorderSizePixel = 0
    CfgImportDrawer.Visible = false
    CfgImportDrawer.LayoutOrder = 3
    CfgImportDrawer.ZIndex = 131
    CfgImportDrawer.Parent = CfgFlyCard
    local cidCor = Instance.new("UICorner"); cidCor.CornerRadius = UDim.new(0, 7); cidCor.Parent = CfgImportDrawer
    local cidStr = Instance.new("UIStroke"); cidStr.Color = Theme.CardStroke; cidStr.Thickness = 1; cidStr.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; cidStr.Parent = CfgImportDrawer
    local hasGetClip = (type(getclipboard) == "function")
    local CfgImportBox = Instance.new("TextBox")
    CfgImportBox.Size = UDim2.new(1, hasGetClip and -34 or -12, 0, 26)
    CfgImportBox.Position = UDim2.new(0, 6, 0, 5)
    CfgImportBox.BackgroundColor3 = Theme.Card
    CfgImportBox.BorderSizePixel = 0
    CfgImportBox.Font = Enum.Font.Gotham
    CfgImportBox.TextSize = 11
    CfgImportBox.TextColor3 = Theme.Text
    CfgImportBox.PlaceholderText = "Paste NX2:... code"
    CfgImportBox.PlaceholderColor3 = Theme.TextMuted
    CfgImportBox.Text = ""
    CfgImportBox.TextXAlignment = Enum.TextXAlignment.Left
    CfgImportBox.ClearTextOnFocus = false
    CfgImportBox.ClipsDescendants = true
    CfgImportBox.ZIndex = 132
    CfgImportBox.Parent = CfgImportDrawer
    local cibCor = Instance.new("UICorner"); cibCor.CornerRadius = UDim.new(0, 5); cibCor.Parent = CfgImportBox
    local cibPad = Instance.new("UIPadding"); cibPad.PaddingLeft = UDim.new(0, 6); cibPad.PaddingRight = UDim.new(0, 6); cibPad.Parent = CfgImportBox
    if hasGetClip then
        local pasteBtn = Instance.new("TextButton")
        pasteBtn.Text = ""
        pasteBtn.Size = UDim2.fromOffset(24, 24)
        pasteBtn.Position = UDim2.new(1, -28, 0, 6)
        pasteBtn.BackgroundColor3 = Theme.Card
        pasteBtn.BorderSizePixel = 0
        pasteBtn.AutoButtonColor = false
        pasteBtn.ZIndex = 132
        pasteBtn.Parent = CfgImportDrawer
        local pCor = Instance.new("UICorner"); pCor.CornerRadius = UDim.new(0, 5); pCor.Parent = pasteBtn
        local pIc = Instance.new("ImageLabel")
        pIc.Size = UDim2.fromOffset(13, 13); pIc.Position = UDim2.new(0.5, -6.5, 0.5, -6.5)
        pIc.BackgroundTransparency = 1; pIc.Image = "rbxassetid://10709812159"; pIc.ImageColor3 = Theme.TextDim; pIc.ZIndex = 133; pIc.Parent = pasteBtn
        pasteBtn.MouseButton1Click:Connect(function()
            local okP, clip = pcall(getclipboard)
            if okP and type(clip) == "string" then
                CfgImportBox.Text = clip
                flashIconCheck(pIc, "rbxassetid://10709812159", Theme.TextDim)
            end
        end)
    end
    local CfgImportName = Instance.new("TextBox")
    CfgImportName.Size = UDim2.new(1, -76, 0, 26)
    CfgImportName.Position = UDim2.new(0, 6, 0, 36)
    CfgImportName.BackgroundColor3 = Theme.Card
    CfgImportName.BorderSizePixel = 0
    CfgImportName.Font = Enum.Font.Gotham
    CfgImportName.TextSize = 11
    CfgImportName.TextColor3 = Theme.Text
    CfgImportName.PlaceholderText = "Config name (optional)"
    CfgImportName.PlaceholderColor3 = Theme.TextMuted
    CfgImportName.Text = ""
    CfgImportName.TextXAlignment = Enum.TextXAlignment.Left
    CfgImportName.ClearTextOnFocus = false
    CfgImportName.ZIndex = 132
    CfgImportName.Parent = CfgImportDrawer
    local cinCor = Instance.new("UICorner"); cinCor.CornerRadius = UDim.new(0, 5); cinCor.Parent = CfgImportName
    local cinPad = Instance.new("UIPadding"); cinPad.PaddingLeft = UDim.new(0, 6); cinPad.PaddingRight = UDim.new(0, 6); cinPad.Parent = CfgImportName
    local CfgImportConfirm = Instance.new("TextButton")
    CfgImportConfirm.Text = "Import"
    CfgImportConfirm.Size = UDim2.new(0, 60, 0, 26)
    CfgImportConfirm.Position = UDim2.new(1, -66, 0, 36)
    CfgImportConfirm.BackgroundColor3 = Theme.Accent
    CfgImportConfirm.BorderSizePixel = 0
    CfgImportConfirm.Font = Enum.Font.GothamBold
    CfgImportConfirm.TextSize = 11
    CfgImportConfirm.TextColor3 = Color3.fromRGB(255, 255, 255)
    CfgImportConfirm.AutoButtonColor = false
    CfgImportConfirm.ZIndex = 132
    CfgImportConfirm.Parent = CfgImportDrawer
    local cicCor = Instance.new("UICorner"); cicCor.CornerRadius = UDim.new(0, 5); cicCor.Parent = CfgImportConfirm
    Theme.RegisterAccent(CfgImportConfirm, "BackgroundColor3")

    -- Inline Create Drawer
    local CfgCreateDrawer = Instance.new("Frame")
    CfgCreateDrawer.Size = UDim2.new(1, 0, 0, 36)
    CfgCreateDrawer.BackgroundColor3 = Theme.Input
    CfgCreateDrawer.BorderSizePixel = 0
    CfgCreateDrawer.Visible = false
    CfgCreateDrawer.LayoutOrder = 4
    CfgCreateDrawer.ZIndex = 131
    CfgCreateDrawer.Parent = CfgFlyCard
    local ccdCor = Instance.new("UICorner"); ccdCor.CornerRadius = UDim.new(0, 7); ccdCor.Parent = CfgCreateDrawer
    local ccdStr = Instance.new("UIStroke"); ccdStr.Color = Theme.CardStroke; ccdStr.Thickness = 1; ccdStr.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; ccdStr.Parent = CfgCreateDrawer
    local CfgCreateName = Instance.new("TextBox")
    CfgCreateName.Size = UDim2.new(1, -74, 0, 26)
    CfgCreateName.Position = UDim2.new(0, 6, 0, 5)
    CfgCreateName.BackgroundColor3 = Theme.Card
    CfgCreateName.BorderSizePixel = 0
    CfgCreateName.Font = Enum.Font.Gotham
    CfgCreateName.TextSize = 11
    CfgCreateName.TextColor3 = Theme.Text
    CfgCreateName.PlaceholderText = "New config name..."
    CfgCreateName.PlaceholderColor3 = Theme.TextMuted
    CfgCreateName.Text = ""
    CfgCreateName.TextXAlignment = Enum.TextXAlignment.Left
    CfgCreateName.ClearTextOnFocus = false
    CfgCreateName.ZIndex = 132
    CfgCreateName.Parent = CfgCreateDrawer
    local ccnCor = Instance.new("UICorner"); ccnCor.CornerRadius = UDim.new(0, 5); ccnCor.Parent = CfgCreateName
    local ccnPad = Instance.new("UIPadding"); ccnPad.PaddingLeft = UDim.new(0, 6); ccnPad.PaddingRight = UDim.new(0, 6); ccnPad.Parent = CfgCreateName
    local CfgCreateConfirm = Instance.new("TextButton")
    CfgCreateConfirm.Text = "Create"
    CfgCreateConfirm.Size = UDim2.new(0, 58, 0, 26)
    CfgCreateConfirm.Position = UDim2.new(1, -64, 0, 5)
    CfgCreateConfirm.BackgroundColor3 = Theme.Accent
    CfgCreateConfirm.BorderSizePixel = 0
    CfgCreateConfirm.Font = Enum.Font.GothamBold
    CfgCreateConfirm.TextSize = 11
    CfgCreateConfirm.TextColor3 = Color3.fromRGB(255, 255, 255)
    CfgCreateConfirm.AutoButtonColor = false
    CfgCreateConfirm.ZIndex = 132
    CfgCreateConfirm.Parent = CfgCreateDrawer
    local cccCor = Instance.new("UICorner"); cccCor.CornerRadius = UDim.new(0, 5); cccCor.Parent = CfgCreateConfirm
    Theme.RegisterAccent(CfgCreateConfirm, "BackgroundColor3")

    -- Search box inside Config Flyout
    local CfgSearchWrap = Instance.new("Frame")
    CfgSearchWrap.Size = UDim2.new(1, 0, 0, 28)
    CfgSearchWrap.BackgroundColor3 = Theme.Input
    CfgSearchWrap.BorderSizePixel = 0
    CfgSearchWrap.LayoutOrder = 5
    CfgSearchWrap.ZIndex = 131
    CfgSearchWrap.Parent = CfgFlyCard
    local cswCor = Instance.new("UICorner"); cswCor.CornerRadius = UDim.new(0, 6); cswCor.Parent = CfgSearchWrap
    local cswStr = Instance.new("UIStroke"); cswStr.Color = Theme.CardStroke; cswStr.Thickness = 1; cswStr.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; cswStr.Parent = CfgSearchWrap
    local cswIc = Instance.new("ImageLabel")
    cswIc.Size = UDim2.fromOffset(13, 13); cswIc.Position = UDim2.new(0, 8, 0.5, -6.5)
    cswIc.BackgroundTransparency = 1; cswIc.Image = "rbxassetid://10723366550"; cswIc.ImageColor3 = Theme.TextMuted; cswIc.ZIndex = 132; cswIc.Parent = CfgSearchWrap
    local CfgSearchBox = Instance.new("TextBox")
    CfgSearchBox.Size = UDim2.new(1, -30, 1, 0)
    CfgSearchBox.Position = UDim2.new(0, 26, 0, 0)
    CfgSearchBox.BackgroundTransparency = 1
    CfgSearchBox.Font = Enum.Font.Gotham
    CfgSearchBox.TextSize = 11.5
    CfgSearchBox.TextColor3 = Theme.Text
    CfgSearchBox.PlaceholderText = "Search configs..."
    CfgSearchBox.PlaceholderColor3 = Theme.TextMuted
    CfgSearchBox.Text = ""
    CfgSearchBox.TextXAlignment = Enum.TextXAlignment.Left
    CfgSearchBox.ClearTextOnFocus = false
    CfgSearchBox.ZIndex = 132
    CfgSearchBox.Parent = CfgSearchWrap

    local CfgScroll = Instance.new("ScrollingFrame")
    CfgScroll.Size = UDim2.new(1, 0, 0, 140)
    CfgScroll.BackgroundTransparency = 1
    CfgScroll.BorderSizePixel = 0
    CfgScroll.ScrollBarThickness = 3
    CfgScroll.ScrollBarImageColor3 = Theme.Accent
    CfgScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
    CfgScroll.LayoutOrder = 6
    CfgScroll.ZIndex = 131
    CfgScroll.Parent = CfgFlyCard
    local CfgScrollPad = Instance.new("UIPadding")
    CfgScrollPad.PaddingTop = UDim.new(0, 2)
    CfgScrollPad.PaddingBottom = UDim.new(0, 2)
    CfgScrollPad.PaddingLeft = UDim.new(0, 2)
    CfgScrollPad.PaddingRight = UDim.new(0, 4)
    CfgScrollPad.Parent = CfgScroll
    local CfgListLayout = Instance.new("UIListLayout")
    CfgListLayout.SortOrder = Enum.SortOrder.LayoutOrder
    CfgListLayout.Padding = UDim.new(0, 4)
    CfgListLayout.Parent = CfgScroll

    -- Footer: Auto Save toggle + Autoload scope toggle
    local CfgFooter = Instance.new("Frame")
    CfgFooter.Name = "Footer"
    CfgFooter.Size = UDim2.new(1, 0, 0, 28)
    CfgFooter.BackgroundTransparency = 1
    CfgFooter.LayoutOrder = 7
    CfgFooter.ZIndex = 131
    CfgFooter.Parent = CfgFlyCard
    local CfgFootDiv = Instance.new("Frame")
    CfgFootDiv.Size = UDim2.new(1, 0, 0, 1)
    CfgFootDiv.BackgroundColor3 = Theme.CardStroke
    CfgFootDiv.BackgroundTransparency = 0.45
    CfgFootDiv.BorderSizePixel = 0
    CfgFootDiv.ZIndex = 132
    CfgFootDiv.Parent = CfgFooter

    local CfgAutoSaveBtn = Instance.new("TextButton")
    CfgAutoSaveBtn.Name = "AutoSaveToggle"
    CfgAutoSaveBtn.Text = ""
    CfgAutoSaveBtn.Size = UDim2.new(0.54, -3, 0, 22)
    CfgAutoSaveBtn.Position = UDim2.new(0, 0, 0, 6)
    CfgAutoSaveBtn.BackgroundColor3 = Theme.Input
    CfgAutoSaveBtn.BackgroundTransparency = 0.35
    CfgAutoSaveBtn.BorderSizePixel = 0
    CfgAutoSaveBtn.AutoButtonColor = false
    CfgAutoSaveBtn.ZIndex = 132
    CfgAutoSaveBtn.Parent = CfgFooter
    local casCor = Instance.new("UICorner"); casCor.CornerRadius = UDim.new(0, 5); casCor.Parent = CfgAutoSaveBtn
    local CfgAutoSaveBox = Instance.new("Frame")
    CfgAutoSaveBox.Size = UDim2.fromOffset(13, 13)
    CfgAutoSaveBox.Position = UDim2.new(0, 6, 0.5, -6.5)
    CfgAutoSaveBox.BackgroundColor3 = Theme.Accent
    CfgAutoSaveBox.BorderSizePixel = 0
    CfgAutoSaveBox.ZIndex = 133
    CfgAutoSaveBox.Parent = CfgAutoSaveBtn
    local casbCor = Instance.new("UICorner"); casbCor.CornerRadius = UDim.new(0, 3); casbCor.Parent = CfgAutoSaveBox
    local casbStr = Instance.new("UIStroke"); casbStr.Color = Theme.CardStroke; casbStr.Thickness = 1; casbStr.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; casbStr.Parent = CfgAutoSaveBox
    local CfgAutoSaveTick = Instance.new("ImageLabel")
    CfgAutoSaveTick.Size = UDim2.fromOffset(9, 9)
    CfgAutoSaveTick.Position = UDim2.new(0.5, -4.5, 0.5, -4.5)
    CfgAutoSaveTick.BackgroundTransparency = 1
    CfgAutoSaveTick.Image = "rbxassetid://10709790644"
    CfgAutoSaveTick.ImageColor3 = Color3.fromRGB(255, 255, 255)
    CfgAutoSaveTick.ZIndex = 134
    CfgAutoSaveTick.Parent = CfgAutoSaveBox
    local CfgAutoSaveLbl = Instance.new("TextLabel")
    CfgAutoSaveLbl.Size = UDim2.new(1, -24, 1, 0)
    CfgAutoSaveLbl.Position = UDim2.new(0, 24, 0, 0)
    CfgAutoSaveLbl.BackgroundTransparency = 1
    CfgAutoSaveLbl.Font = Enum.Font.GothamMedium
    CfgAutoSaveLbl.TextSize = 10.5
    CfgAutoSaveLbl.TextColor3 = Theme.Text
    CfgAutoSaveLbl.TextXAlignment = Enum.TextXAlignment.Left
    CfgAutoSaveLbl.Text = "Auto Save"
    CfgAutoSaveLbl.ZIndex = 133
    CfgAutoSaveLbl.Parent = CfgAutoSaveBtn

    local CfgModeBtn = Instance.new("TextButton")
    CfgModeBtn.Name = "AutoloadModeToggle"
    CfgModeBtn.Size = UDim2.new(0.46, -3, 0, 22)
    CfgModeBtn.Position = UDim2.new(0.54, 3, 0, 6)
    CfgModeBtn.BackgroundColor3 = Theme.Input
    CfgModeBtn.BackgroundTransparency = 0.2
    CfgModeBtn.BorderSizePixel = 0
    CfgModeBtn.Font = Enum.Font.GothamMedium
    CfgModeBtn.TextSize = 10.5
    CfgModeBtn.TextColor3 = Theme.TextDim
    CfgModeBtn.Text = "All Acc"
    CfgModeBtn.AutoButtonColor = false
    CfgModeBtn.ZIndex = 132
    CfgModeBtn.Parent = CfgFooter
    local cmCor = Instance.new("UICorner"); cmCor.CornerRadius = UDim.new(0, 5); cmCor.Parent = CfgModeBtn
    local cmStr = Instance.new("UIStroke"); cmStr.Color = Theme.CardStroke; cmStr.Thickness = 1; cmStr.Transparency = 0.45; cmStr.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; cmStr.Parent = CfgModeBtn

    local function syncCfgFooter()
        local isAuto = (Config.ConfigAutoSaveEnabled ~= false)
        CfgAutoSaveBox.BackgroundColor3 = isAuto and Theme.Accent or Theme.Input
        CfgAutoSaveTick.Visible = isAuto
        CfgAutoSaveLbl.TextColor3 = isAuto and Theme.Text or Theme.TextDim
        CfgModeBtn.Text = (Config.AutoloadMode == "Current account only") and "This Acc" or "All Acc"
    end
    local function writeAutoloadFile(val)
        local accPath, globalPath = ConfigSys.GetAutoloadPaths()
        pcall(function()
            if makefolder and isfolder and not isfolder(ConfigSys.Folder) then makefolder(ConfigSys.Folder) end
            if writefile then
                if Config.AutoloadMode == "Current account only" then
                    writefile(accPath, val)
                    if delfile and isfile and isfile(globalPath) then delfile(globalPath) end
                else
                    writefile(globalPath, val)
                    if delfile and isfile and isfile(accPath) then delfile(accPath) end
                end
            end
        end)
    end
    syncCfgFooter()

    local cfgFlyoutOpen = false
    local cfgAnimTok = 0
    local cfgRowCount = 0
    local cfgTargetH = 294
    local function getFlyoutTargetPos()
        local okP, absPos, absSz = pcall(function() return ConfigPill.AbsolutePosition, ConfigPill.AbsoluteSize end)
        if not okP or not absPos then return nil, nil end
        local lx, ly = Theme._toGuiLocal(absPos.X, absPos.Y)
        local bounds = Theme._getGuiBounds()
        local fw = math.min(290, math.max(220, bounds.X - 16))
        local tx = math.clamp(lx - 2, 8, math.max(8, bounds.X - fw - 8))
        local ty = math.clamp(ly + absSz.Y + 4, 8, math.max(8, bounds.Y - cfgTargetH - 8))
        return tx, ty, fw
    end
    local function resizeCfgFlyout(animate)
        local rawH = math.max(CfgListLayout.AbsoluteContentSize.Y, cfgRowCount > 0 and (cfgRowCount * 36 - 4) or 0)
        local listH = math.clamp(rawH + 6, 38, 182)
        CfgScroll.Size = UDim2.new(1, 0, 0, listH)
        CfgScroll.CanvasSize = UDim2.new(0, 0, 0, rawH + 6)
        local cardH = 16 + 28 + 6 + 28 + 6 + listH + 6 + 28
        if CfgToast.Visible then cardH = cardH + 20 end
        if CfgImportDrawer.Visible then cardH = cardH + 74 end
        if CfgCreateDrawer.Visible then cardH = cardH + 42 end
        cfgTargetH = cardH + 4
        local bounds = Theme._getGuiBounds()
        local fw = math.min(290, math.max(220, bounds.X - 16))
        local targetSz = UDim2.fromOffset(fw, cfgTargetH)
        if animate and CfgFlyout.Visible then
            TweenService:Create(CfgFlyout, TweenInfo.new(0.16, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Size = targetSz }):Play()
        else
            CfgFlyout.Size = targetSz
        end
    end
    local function positionCfgFlyout(animate)
        local tx, ty = getFlyoutTargetPos()
        if not tx then return end
        local targetPos = UDim2.fromOffset(tx, ty)
        if animate and CfgFlyout.Visible then
            TweenService:Create(CfgFlyout, TweenInfo.new(0.16, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Position = targetPos }):Play()
        else
            CfgFlyout.Position = targetPos
        end
    end

    local function rebuildCfgFlyoutList(animate)
        for _, ch in ipairs(CfgScroll:GetChildren()) do
            if ch:IsA("Frame") or ch:IsA("TextButton") then ch:Destroy() end
        end
        local q = CfgSearchBox.Text:lower():gsub("^%s+", ""):gsub("%s+$", "")
        local active = ConfigSys.CurrentProfile or "Default"
        local autoProf = ConfigSys.AutoloadProfile
        local names = ConfigSys.GetProfileList()
        local order = 0
        for _, name in ipairs(names) do
            if q == "" or name:lower():find(q, 1, true) then
                order = order + 1
                local isActive = (name == active)
                local isAuto = (autoProf == name)
                local hasDel = (name ~= "Default")
                local row = Instance.new("Frame")
                row.Size = UDim2.new(1, -2, 0, 32)
                row.BackgroundColor3 = isActive and Color3.fromRGB(34, 36, 50) or Theme.Input
                row.BorderSizePixel = 0
                row.LayoutOrder = isAuto and 0 or order
                row.ZIndex = 132
                row.Parent = CfgScroll
                local rCor = Instance.new("UICorner"); rCor.CornerRadius = UDim.new(0, 7); rCor.Parent = row
                local rStr = Instance.new("UIStroke")
                rStr.Color = isActive and Theme.Accent or Theme.CardStroke
                rStr.Thickness = isActive and 1.2 or 1
                rStr.Transparency = isActive and 0.2 or 0.55
                rStr.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
                rStr.Parent = row

                local loadHit = Instance.new("TextButton")
                loadHit.Text = ""
                loadHit.Size = UDim2.new(1, hasDel and -106 or -80, 1, 0)
                loadHit.BackgroundTransparency = 1
                loadHit.AutoButtonColor = false
                loadHit.ZIndex = 133
                loadHit.Parent = row
                local rLbl = Instance.new("TextLabel")
                rLbl.Size = UDim2.new(1, -12, 1, 0)
                rLbl.Position = UDim2.new(0, 10, 0, 0)
                rLbl.BackgroundTransparency = 1
                rLbl.Font = isActive and Enum.Font.GothamBold or Enum.Font.GothamMedium
                rLbl.TextSize = 11.5
                rLbl.TextColor3 = isActive and Theme.Text or Theme.TextDim
                rLbl.TextXAlignment = Enum.TextXAlignment.Left
                rLbl.TextTruncate = Enum.TextTruncate.AtEnd
                rLbl.Text = name
                rLbl.ZIndex = 134
                rLbl.Parent = loadHit
                loadHit.MouseButton1Click:Connect(function()
                    if ConfigSys.FlushAutoSave then ConfigSys.FlushAutoSave() end
                    ConfigSys.LoadProfile(name, false)
                    if ConfigSys.OnProfilesChanged then pcall(ConfigSys.OnProfilesChanged) end
                    if Theme.RefreshTopConfigUI then Theme.RefreshTopConfigUI() end
                    showCfgToast("Loaded: " .. name, false)
                end)

                local starB, _ = makeMiniIconBtn(row, "rbxassetid://10734966248", hasDel and -104 or -78, 133, isAuto and Color3.fromRGB(250, 200, 75) or nil)
                if isAuto then starB.BackgroundColor3 = Color3.fromRGB(58, 48, 22) end
                starB.MouseButton1Click:Connect(function()
                    if ConfigSys.AutoloadProfile == name then
                        ConfigSys.AutoloadProfile = "none"
                        writeAutoloadFile("none")
                        showCfgToast("Unfollowed: " .. name, false)
                    else
                        ConfigSys.AutoloadProfile = name
                        writeAutoloadFile(name)
                        if ConfigSys.CurrentProfile ~= name then
                            if ConfigSys.FlushAutoSave then ConfigSys.FlushAutoSave() end
                            ConfigSys.LoadProfile(name, false)
                        end
                        showCfgToast("Followed & Auto-load: " .. name, false)
                    end
                    if ConfigSys.OnProfilesChanged then pcall(ConfigSys.OnProfilesChanged) end
                    if Theme.RefreshTopConfigUI then Theme.RefreshTopConfigUI() end
                end)
                local shareB, shareIc = makeMiniIconBtn(row, "rbxassetid://10709812159", hasDel and -78 or -52, 133)
                shareB.MouseButton1Click:Connect(function()
                    local code, err = ConfigSys.ExportShareCode(name)
                    if code then
                        local clipFn = setclipboard or toclipboard or set_clipboard
                        if clipFn then pcall(clipFn, code) end
                        flashIconCheck(shareIc, "rbxassetid://10709812159", Theme.TextDim)
                        showCfgToast(clipFn and ("Copied code (" .. tostring(#code) .. " chars)") or "Clipboard unsupported", not clipFn)
                    else
                        showCfgToast(err or "Export failed", true)
                    end
                end)
                local saveB, saveIc = makeMiniIconBtn(row, "rbxassetid://10734941499", hasDel and -52 or -26, 133)
                saveB.MouseButton1Click:Connect(function()
                    ConfigSys.CurrentProfile = name
                    ConfigSys.SaveProfile(name)
                    flashIconCheck(saveIc, "rbxassetid://10734941499", Theme.TextDim)
                    if ConfigSys.OnProfilesChanged then pcall(ConfigSys.OnProfilesChanged) end
                    if Theme.RefreshTopConfigUI then Theme.RefreshTopConfigUI() end
                    showCfgToast("Saved: " .. name, false)
                end)
                if hasDel then
                    local delB, _ = makeMiniIconBtn(row, "rbxassetid://10747362393", -26, 133)
                    delB.MouseButton1Click:Connect(function()
                        pcall(function()
                            local pth = ConfigSys.Folder .. "/" .. name .. ".json"
                            if delfile and isfile and isfile(pth) then delfile(pth) end
                        end)
                        if ConfigSys.AutoloadProfile == name then
                            ConfigSys.AutoloadProfile = "none"
                            local accP, globP = ConfigSys.GetAutoloadPaths()
                            pcall(function()
                                if delfile and isfile and isfile(accP) then delfile(accP) end
                                if delfile and isfile and isfile(globP) then delfile(globP) end
                            end)
                        end
                        if ConfigSys.CurrentProfile == name then
                            ConfigSys.CurrentProfile = "Default"
                        end
                        if ConfigSys.OnProfilesChanged then pcall(ConfigSys.OnProfilesChanged) end
                        if Theme.RefreshTopConfigUI then Theme.RefreshTopConfigUI() end
                        showCfgToast("Deleted: " .. name, false)
                    end)
                end
            end
        end
        cfgRowCount = order
        syncCfgFooter()
        resizeCfgFlyout(animate)
        if cfgFlyoutOpen then positionCfgFlyout(animate) end
    end

    CfgAutoSaveBtn.MouseButton1Click:Connect(function()
        local newVal = not (Config.ConfigAutoSaveEnabled ~= false)
        Config.ConfigAutoSaveEnabled = newVal
        ConfigSys.SaveProfile(ConfigSys.CurrentProfile or "Default")
        syncCfgFooter()
        showCfgToast("Auto Save: " .. (newVal and "ON" or "OFF"), false)
    end)
    CfgModeBtn.MouseButton1Click:Connect(function()
        local newMode = (Config.AutoloadMode == "Current account only") and "All accounts" or "Current account only"
        Config.AutoloadMode = newMode
        if ConfigSys.AutoloadProfile and ConfigSys.AutoloadProfile ~= "none" then
            writeAutoloadFile(ConfigSys.AutoloadProfile)
        end
        syncCfgFooter()
        showCfgToast("Autoload: " .. newMode, false)
    end)

    Theme.CloseConfigFlyout = function()
        if not cfgFlyoutOpen then return end
        cfgFlyoutOpen = false
        cfgAnimTok = cfgAnimTok + 1
        local tok = cfgAnimTok
        TweenService:Create(CfgChevIcon, TweenInfo.new(0.16), { Rotation = 0 }):Play()
        TweenService:Create(CfgPillStroke, TweenInfo.new(0.16), { Color = Theme.CardStroke }):Play()
        local tOut = TweenService:Create(CfgFlyout, TweenInfo.new(0.13, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
            GroupTransparency = 1,
            Position = UDim2.fromOffset(CfgFlyout.Position.X.Offset, CfgFlyout.Position.Y.Offset - 6),
        })
        TweenService:Create(CfgFlyScale, TweenInfo.new(0.13, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.95 }):Play()
        tOut.Completed:Connect(function()
            if tok == cfgAnimTok and not cfgFlyoutOpen then
                CfgFlyout.Visible = false
                CfgImportDrawer.Visible = false
                CfgCreateDrawer.Visible = false
            end
        end)
        tOut:Play()
    end
    Theme.RefreshTopConfigUI = function()
        CfgPillLabel.Text = ConfigSys.CurrentProfile or "Default"
        syncCfgFooter()
        if cfgFlyoutOpen then
            rebuildCfgFlyoutList(true)
        end
    end

    QuickSaveBtn.MouseEnter:Connect(function()
        TweenService:Create(QuickSaveIcon, TweenInfo.new(0.14), { ImageColor3 = Theme.Text }):Play()
    end)
    QuickSaveBtn.MouseLeave:Connect(function()
        TweenService:Create(QuickSaveIcon, TweenInfo.new(0.14), { ImageColor3 = Theme.TextDim }):Play()
    end)
    QuickSaveBtn.MouseButton1Click:Connect(function()
        local prof = ConfigSys.CurrentProfile or "Default"
        ConfigSys.SaveProfile(prof)
        flashIconCheck(QuickSaveIcon, "rbxassetid://10734941499", Theme.TextDim)
        if ConfigSys.OnProfilesChanged then pcall(ConfigSys.OnProfilesChanged) end
    end)

    CfgDropTrigger.MouseButton1Click:Connect(function()
        if cfgFlyoutOpen then
            Theme.CloseConfigFlyout()
        else
            if Theme._closeAllFlyouts then pcall(Theme._closeAllFlyouts) end
            cfgAnimTok = cfgAnimTok + 1
            cfgFlyoutOpen = true
            CfgImportDrawer.Visible = false
            CfgCreateDrawer.Visible = false
            rebuildCfgFlyoutList(false)
            local tx, ty = getFlyoutTargetPos()
            if tx then
                CfgFlyout.Position = UDim2.fromOffset(tx, ty - 8)
            end
            CfgFlyout.GroupTransparency = 1
            CfgFlyScale.Scale = 0.94
            CfgFlyout.Visible = true
            local openInfo = TweenInfo.new(0.18, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
            TweenService:Create(CfgFlyout, openInfo, {
                GroupTransparency = 0,
                Position = tx and UDim2.fromOffset(tx, ty) or CfgFlyout.Position,
            }):Play()
            TweenService:Create(CfgFlyScale, openInfo, { Scale = 1 }):Play()
            TweenService:Create(CfgChevIcon, TweenInfo.new(0.18, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Rotation = 180 }):Play()
            TweenService:Create(CfgPillStroke, TweenInfo.new(0.16), { Color = Theme.Accent }):Play()
        end
    end)

    CfgImportToggleBtn.MouseButton1Click:Connect(function()
        CfgCreateDrawer.Visible = false
        CfgImportDrawer.Visible = not CfgImportDrawer.Visible
        resizeCfgFlyout(true)
        positionCfgFlyout(true)
    end)
    CfgNewToggleBtn.MouseButton1Click:Connect(function()
        CfgImportDrawer.Visible = false
        CfgCreateDrawer.Visible = not CfgCreateDrawer.Visible
        resizeCfgFlyout(true)
        positionCfgFlyout(true)
    end)
    CfgShareCurBtn.MouseButton1Click:Connect(function()
        local prof = ConfigSys.CurrentProfile or "Default"
        local code, err = ConfigSys.ExportShareCode(prof)
        if code then
            local clipFn = setclipboard or toclipboard or set_clipboard
            if clipFn then pcall(clipFn, code) end
            flashIconCheck(CfgShareCurIc, "rbxassetid://10747366434", Theme.TextDim)
            showCfgToast(clipFn and ("Copied " .. prof .. " (" .. tostring(#code) .. " chars)") or "Clipboard unsupported", not clipFn)
        else
            showCfgToast(err or "Export failed", true)
        end
    end)
    CfgImportConfirm.MouseButton1Click:Connect(function()
        local okI, res = ConfigSys.ImportShareCode(CfgImportBox.Text, CfgImportName.Text)
        if okI then
            CfgImportBox.Text = ""
            CfgImportName.Text = ""
            CfgImportDrawer.Visible = false
            rebuildCfgFlyoutList(true)
            showCfgToast("Imported: " .. tostring(res), false)
        else
            showCfgToast(tostring(res or "Invalid code"), true)
        end
    end)
    CfgCreateConfirm.MouseButton1Click:Connect(function()
        local nm = CfgCreateName.Text:gsub("[^%w%-%_%s]", ""):gsub("^%s+", ""):gsub("%s+$", "")
        if nm == "" then nm = "Profile_" .. tostring(#ConfigSys.GetProfileList()) end
        ConfigSys.CurrentProfile = nm
        ConfigSys.SaveProfile(nm)
        CfgCreateName.Text = ""
        CfgCreateDrawer.Visible = false
        if ConfigSys.OnProfilesChanged then pcall(ConfigSys.OnProfilesChanged) end
        Theme.RefreshTopConfigUI()
        showCfgToast("Created: " .. nm, false)
    end)
    CfgSearchBox:GetPropertyChangedSignal("Text"):Connect(function()
        if cfgFlyoutOpen then rebuildCfgFlyoutList(true) end
    end)
    CfgToast:GetPropertyChangedSignal("Visible"):Connect(function()
        if cfgFlyoutOpen then resizeCfgFlyout(true); positionCfgFlyout(true) end
    end)
    ConnectUI(UserInputService.InputBegan, function(input)
        if not cfgFlyoutOpen then return end
        local ftb = UserInputService:GetFocusedTextBox()
        if ftb and ftb:IsDescendantOf(CfgFlyout) then return end
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            local p = input.Position
            local function inBox(gui)
                if not gui or not gui.Visible then return false end
                local ap, as = gui.AbsolutePosition, gui.AbsoluteSize
                return p.X >= ap.X and p.X <= ap.X + as.X and p.Y >= ap.Y and p.Y <= ap.Y + as.Y
            end
            if not inBox(CfgFlyout) and not inBox(ConfigPill) then
                Theme.CloseConfigFlyout()
            end
        end
    end)
    end

    do
    local LangBtn = Instance.new("TextButton")
    LangBtn.Name = "Nexara_LangBtn"
    LangBtn.Text = (Config.UI_Language == "TH") and "TH" or "EN"
    LangBtn.Font = Enum.Font.GothamBold
    LangBtn.TextSize = 11.5
    LangBtn.TextColor3 = Theme.TextDim
    LangBtn.BackgroundColor3 = Theme.Input
    LangBtn.Size = UDim2.fromOffset(38, 32)
    LangBtn.Position = UDim2.new(1, -122, 0.5, -16)
    LangBtn.BorderSizePixel = 0
    LangBtn.AutoButtonColor = false
    LangBtn.ZIndex = 16
    LangBtn.Parent = TopBar
    local LangCorner = Instance.new("UICorner")
    LangCorner.CornerRadius = UDim.new(0, 6)
    LangCorner.Parent = LangBtn
    local LangStroke = Instance.new("UIStroke")
    LangStroke.Color = Theme.CardStroke
    LangStroke.Thickness = 1
    LangStroke.Parent = LangBtn

    local TH_MAP = {
        ["Search features..."] = "ค้นหาฟีเจอร์...",
        ["Player ESP"] = "มองผู้เล่น",
        ["Survivor"] = "ผู้รอดชีวิต",
        ["Killer"] = "ฆาตกร",
        ["Objects ESP"] = "มองของในแมพ",
        ["Miscellaneous"] = "ทั่วไป",
        ["General"] = "ทั่วไป",
        ["Players"] = "ผู้เล่น",
        ["Lightings"] = "แสงและภาพ",
        ["World Custom"] = "แต่งแมพ",
        ["Cosmetics"] = "คอสเมติก",
        ["Legit"] = "ช่วยเล่น",
        ["Parry"] = "แพรี่",
        ["Player list"] = "คนในห้อง",
        ["Settings"] = "ตั้งค่า",
        ["Survivor ESP"] = "มองผู้รอดชีวิต",
        ["Killer ESP"] = "มองฆาตกร",
        ["Skeleton"] = "เส้นกระดูก",
        ["Chams"] = "ออร่า",
        ["Cooldowns"] = "คูลดาวน์",
        ["Item Icon"] = "ไอคอนไอเทมใต้เท้า",
        ["Skills & Alerts"] = "สกิลและแจ้งเตือน",
        ["Effects"] = "เอฟเฟกต์",
        ["Generators"] = "เครื่องปั่นไฟ",
        ["Exit Gates"] = "ประตูทางออก",
        ["Pumpkins (Event)"] = "ฟักทอง (อีเวนต์)",
        ["Pallets & Vaults"] = "ไม้และหน้าต่าง",
        ["Traps & Hazards"] = "กับดักและซอมบี้",
        ["Camera"] = "กล้อง",
        ["Custom Camera"] = "ปรับมุมกล้อง",
        ["Camera Preset"] = "พรีเซ็ตมุมกล้อง",
        ["Position & Angle"] = "ตำแหน่งและระยะ",
        ["Lock Distance"] = "ล็อคระยะกล้อง",
        ["Wall Collision"] = "กันกล้องทะลุกำแพง",
        ["Shoulder Offset (X)"] = "เยื้องซ้าย-ขวา (X)",
        ["Height Offset (Y)"] = "ความสูงกล้อง (Y)",
        ["Depth Offset (Z)"] = "ระยะหน้า-หลัง (Z)",
        ["Reset Custom Camera"] = "รีเซ็ตมุมกล้อง",
        ["Movement Lag"] = "แรงหน่วงกล้อง (DBD)",
        ["Fast Vault"] = "ข้ามหน้าต่างไว",
        ["Vault Speed"] = "ความเร็วข้ามหน้าต่าง",
        ["Fake Perk"] = "เปิร์กจำลอง (Fake Perk)",
        ["Quick Recovery"] = "วิ่งพุ่งหลังข้ามหน้าต่าง",
        ["Perfect Landing"] = "ตกที่สูงวิ่งพุ่ง (Perfect Landing)",
        ["Boost"] = "บูสต์",
        ["Speed Boost"] = "วิ่งไวถาวร (Speed Boost)",
        ["No Turn Slow"] = "เลี้ยวไม่สโลว์ (No Turn Slow)",
        ["Flowstate"] = "ข้ามไว (Flowstate)",
        ["Cooldown"] = "คูลดาวน์",
        ["Auto Dodge"] = "หลบสกิลออโต้",
        ["Avatar Copier"] = "ก๊อปปี้ชุด",
        ["Auto Skill Check"] = "เช็คสกิลออโต้",
        ["Flashlight"] = "ไฟฉาย",
        ["Fake Look"] = "หันหลังหลอก",
        ["Auto Pallet"] = "พับไม้ออโต้",
        ["Warp to Pallet"] = "วาร์ปพับไม้",
        ["Combat"] = "ต่อสู้",
        ["Visuals"] = "การแสดงผล",
        ["Auto Parry"] = "ออโต้แพรี่",
        ["Killer Skills"] = "สกิลฆาตกร",
        ["Menu"] = "เมนู",
        ["Hit Logs"] = "ประวัติการตี",
        ["Configs"] = "คอนฟิก",
        ["Enabled"] = "เปิดใช้งาน",
        ["Boxes"] = "กรอบ",
        ["Name"] = "ชื่อ",
        ["Distance"] = "ระยะ",
        ["Status"] = "สถานะ",
        ["Thickness"] = "ความหนา",
        ["Max Distance"] = "ระยะสูงสุด",
        ["Fill Opacity"] = "ความทึบสีด้านใน",
        ["Name Killer"] = "ชื่อฆาตกร",
        ["Mask Alert"] = "เตือนสลับหน้ากาก",
        ["Lobby"] = "ล็อบบี้",
        ["Killer Reveal Popup"] = "แจ้งเตือนฆาตกรหน้าล็อบบี้",
        ["Collision"] = "การชนตัว",
        ["No Killer Collision"] = "เดินทะลุฆาตกร (กันติด 720)",
        ["Skill Cooldowns"] = "คูลดาวน์สกิล",
        ["Icon Size"] = "ขนาดไอคอน",
        ["Custom Red Stain"] = "แต่งแสงแดงฆาตกร",
        ["Progress"] = "เปอร์เซ็นต์",
        ["Tracers"] = "เส้นชี้เป้า",
        ["Pallet Chams"] = "ออร่าไม้",
        ["Pallet Name"] = "ชื่อไม้",
        ["Pallet Distance"] = "ระยะไม้",
        ["Pallet Max Distance"] = "ระยะมองไม้",
        ["Window Chams"] = "ออร่าหน้าต่าง",
        ["Window Name"] = "ชื่อหน้าต่าง",
        ["Window Distance"] = "ระยะหน้าต่าง",
        ["Window Max Distance"] = "ระยะมองหน้าต่าง",
        ["Bear Trap Chams"] = "ออร่ากับดักหมี",
        ["Bear Trap Name"] = "ชื่อกับดักหมี",
        ["Bear Trap Distance"] = "ระยะกับดักหมี",
        ["Bear Trap Max Distance"] = "ระยะมองกับดักหมี",
        ["Zombie Chams"] = "ออร่าซอมบี้",
        ["Zombie Name"] = "ชื่อซอมบี้",
        ["Zombie Distance"] = "ระยะซอมบี้",
        ["Zombie Max Distance"] = "ระยะมองซอมบี้",
        ["Field of View"] = "มุมกล้อง (FOV)",
        ["Stretched Screen"] = "ยืดหน้าจอ",
        ["Always Fast Vault"] = "ข้ามหน้าต่างไวตลอด",
        ["Auto Crouch (Abyss Slash)"] = "ก้มหลบคลื่นดาบ (Abyss)",
        ["Auto Dodge (Veil Spear)"] = "หลบหอกออโต้ (Veil)",
        ["Enable Copy Avatar"] = "เปิดก๊อปปี้ชุด",
        ["Blur Name"] = "เบลอชื่อ",
        ["Saved Usernames"] = "ชื่อที่บันทึกไว้",
        ["Copy Avatar"] = "ก๊อปปี้ชุด",
        ["Reset Avatar"] = "คืนค่าชุดเดิม",
        ["Generator Skill Check"] = "เช็คสกิลเครื่องปั่นไฟ",
        ["Bear Trap Skill Check"] = "เช็คสกิลกับดักหมี",
        ["Flashlight Blind Progress"] = "แถบส่องไฟฉาย",
        ["Flashlight Lock"] = "ล็อคไฟฉาย (หน้าฆาตกร)",
        ["Backwards Look"] = "หันหลังหลอก",
        ["Movement"] = "การเคลื่อนไหว",
        ["Moonwalk"] = "มูนวอล์ค",
        ["Anti Fall Slow"] = "กันสโลว์ตกที่สูง",
        ["Killer Distance"] = "ระยะฆาตกร",
        ["Dead Hard"] = "พุ่งตัวสั้น (Dead Hard)",
        ["Riot Shield"] = "โล่พุ่งชน (Riot Shield)",
        ["Rotation Changer"] = "ปรับความเร็วเลี้ยวโล่",
        ["Turn Speed"] = "ความเร็ว",
        ["Speed"] = "ความเร็ว",
        ["Riot Shield Aim"] = "ล็อคเป้าพุ่งโล่ (หลบสิ่งกีดขวาง)",
        ["Dash Distance"] = "ระยะพุ่ง",
        ["Dash Cooldown"] = "คูลดาวน์พุ่ง",
        ["Floating Button"] = "ปุ่มลอยบนหน้าจอ",
        ["Hook Butcher"] = "ล็อคตะขอ (Butcher)",
        ["Dash Lock"] = "ล็อคเป้าพุ่ง M2",
        ["Lunge Lock"] = "ล็อคเป้าพุ่งตี",
        ["Lighting"] = "แสงสว่าง",
        ["Fullbright"] = "แมพสว่างทั้งฉาก",
        ["No Fog"] = "ปิดหมอก",
        ["Time & Lighting"] = "เวลาและแสง",
        ["Fog & Atmosphere"] = "หมอกและบรรยากาศ",
        ["Sky & Clouds"] = "ท้องฟ้าและเมฆ",
        ["Post-Processing"] = "ปรับสีภาพ",
        ["World Surfaces & Terrain"] = "พื้นผิวและน้ำ",
        ["Map Effects"] = "เอฟเฟกต์แมพ",
        ["Enable Time & Lighting"] = "เปิดปรับเวลาและแสง",
        ["Clock Time"] = "เวลาในแมพ",
        ["Brightness"] = "ความสว่าง",
        ["Exposure"] = "ค่าแสง",
        ["Diffuse Scale"] = "แสงสะท้อนพื้นผิว",
        ["Specular Scale"] = "ความเงาวัตถุ",
        ["Disable Shadows"] = "ปิดเงา",
        ["Enable Fog & Atmosphere"] = "เปิดแต่งหมอก",
        ["Fog Distance"] = "ระยะหมอก",
        ["Fog Density"] = "ความหนาหมอก",
        ["Atmo Haze"] = "หมอกบรรยากาศ",
        ["Atmo Glare"] = "แสงสะท้อนบรรยากาศ",
        ["Enable Custom Skybox"] = "เปลี่ยนท้องฟ้า",
        ["Skybox Preset"] = "แบบท้องฟ้า",
        ["Star Count"] = "จำนวนดาว",
        ["Show Sun & Moon"] = "โชว์ดวงอาทิตย์/จันทร์",
        ["Enable Clouds"] = "เปิดเมฆ",
        ["Cloud Cover"] = "ปริมาณเมฆ",
        ["Cloud Density"] = "ความหนาเมฆ",
        ["Enable Color Grading"] = "เปิดแต่งสีภาพ",
        ["Contrast"] = "คอนทราสต์",
        ["Saturation"] = "ความสดสี",
        ["Tint Brightness"] = "ความสว่างโทนสี",
        ["Disable Blur & DoF"] = "ปิดเบลอฉากหลัง",
        ["Disable Bloom"] = "ปิดแสงฟุ้ง",
        ["Disable SunRays"] = "ปิดลำแสงอาทิตย์",
        ["Smooth World (FPS Boost)"] = "ลดพื้นผิว (เพิ่ม FPS)",
        ["Hide Scene Particles"] = "ซ่อนเอฟเฟกต์ฉาก",
        ["Custom Water"] = "แต่งน้ำ",
        ["Water Transparency"] = "ความใสน้ำ",
        ["Water Wave Size"] = "ขนาดคลื่น",
        ["Water Wave Speed"] = "ความเร็วคลื่น",
        ["Reset World Custom"] = "รีเซ็ตแต่งแมพ",
        ["Weather Mode"] = "สภาพอากาศ",
        ["Weather Intensity"] = "ความแรงอากาศ",
        ["Lightning Flash"] = "ฟ้าแลบ",
        ["Screen Vignette"] = "ขอบจอมืด",
        ["Custom Bloom"] = "แสงฟุ้ง",
        ["Bloom Intensity"] = "ความแรงแสงฟุ้ง",
        ["SunRays Boost"] = "เร่งลำแสงอาทิตย์",
        ["SunRays Intensity"] = "ความแรงลำแสง",
        ["Personal Lantern"] = "ตะเกียงส่วนตัว",
        ["Lantern Range"] = "ระยะตะเกียง",
        ["Headwear & Halo"] = "หมวกและวงแหวน",
        ["Wings"] = "ปีก",
        ["Magic Circle"] = "วงเวทย์ใต้เท้า",
        ["Body & Motion FX"] = "เอฟเฟกต์ตัวละคร",
        ["China Hat"] = "หมวกงอบ",
        ["Floating Halo"] = "วงแหวนบนหัว",
        ["Halo Style"] = "แบบวงแหวน",
        ["Enable Wings"] = "เปิดปีก",
        ["Wing Style"] = "แบบปีก",
        ["Wing Size"] = "ขนาดปีก",
        ["Underfoot Sigil"] = "วงเวทย์ใต้เท้า",
        ["Sigil Style"] = "แบบวงเวทย์",
        ["Circle Radius"] = "ขนาดวง",
        ["Rotate Speed"] = "ความเร็วหมุน",
        ["Orbiting Orbs"] = "ลูกแก้ววนรอบตัว",
        ["Jump Shockwave"] = "คลื่นตอนกระโดด",
        ["Rainbow Chroma"] = "สีรุ้ง",
        ["Silent Aim"] = "ล็อคเป้า (Silent)",
        ["Aimbot"] = "ช่วยเล็ง",
        ["FOV Circle"] = "วง FOV",
        ["FOV Radius"] = "ขนาดวง FOV",
        ["Smoothness"] = "ความเนียน",
        ["Laser Tracer"] = "เส้นเลเซอร์",
        ["Laser Size"] = "ขนาดเส้นเลเซอร์",
        ["Laser Duration"] = "เวลาเส้นเลเซอร์",
        ["Hitmarker"] = "เป้าแจ้งเตือนยิงโดน",
        ["Hitmarker Position"] = "ตำแหน่ง Hitmarker",
        ["Hitmarker Sound"] = "เสียงยิงโดน",
        ["Hit Sound Volume"] = "ความดังเสียงยิงโดน",
        ["Throw Lineup"] = "เส้นเล็งปาหอก",
        ["Auto Target"] = "สลับเป้าโล่งอัตโนมัติ",
        ["Wall Check"] = "เช็คกำแพง",
        ["Crosshair"] = "เป้าเล็ง",
        ["Crosshair Size"] = "ขนาดเป้าเล็ง",
        ["Target Name"] = "ชื่อเป้าหมาย",
        ["Parry Radius"] = "ระยะแพรี่",
        ["Radius Circle"] = "วงระยะแพรี่",
        ["Legit Mode"] = "โหมดเนียน (ยกบล็อกสมจริง)",
        ["Anti-Fake (Beta)"] = "กันหลอกสบัดหนี (Beta)",
        ["Frenzy Slash"] = "แพรี่ Frenzy Slash",
        ["Shadow Leap"] = "แพรี่ Shadow Leap",
        ["Dark Severance"] = "แพรี่ Dark Severance",
        ["Chainsaw Dash"] = "แพรี่ Chainsaw Dash",
        ["Menu Keybind"] = "ปุ่มเปิด/ปิดเมนู",
        ["Anti-AFK"] = "กันเด้ง AFK",
        ["Minimize UI on Start"] = "ย่อเมนูตอนเริ่ม",
        ["Lock GUI"] = "ล็อคเมนู (กันลากหลุด)",
        ["UI Font"] = "ฟอนต์เมนู",
        ["Unload"] = "ปิดสคริปต์",
        ["Show Keybinds List"] = "โชว์รายการคีย์ลัด",
        ["Streamer Mode"] = "โหมดสตรีมเมอร์",
        ["Spectator List"] = "รายชื่อคนดูจอ",
        ["Hit Log"] = "แจ้งเตือนการตี",
        ["Auto Save Config"] = "เซฟคอนฟิกอัตโนมัติ",
        ["Autoload mode"] = "โหลดคอนฟิกอัตโนมัติ",
        ["Refresh list"] = "รีเฟรชรายการ",
        ["Save"] = "บันทึก",
        ["Load"] = "โหลด",
        ["Delete"] = "ลบ",
        ["Create"] = "สร้างใหม่",
        ["Auto Farm"] = "ฟาร์มอัตโนมัติ",
        ["Pumpkin Farm"] = "ฟาร์มฟักทอง",
        ["Auto Farm Pumpkins"] = "เดินฟาร์มฟักทอง (Pathfinding)",
        ["Auto Crush Near Pumpkin"] = "เหยียบฟักทองใกล้อัตโนมัติ",
        ["Vault & Pallet Loop"] = "ข้ามหน้าต่าง / วนไม้ & พับไม้",
        ["Avoid Killer Radius"] = "ระยะหลบฆาตกร",
        ["Server Hop"] = "ย้ายเซิร์ฟเวอร์",
        ["Same Region First"] = "หาโซนเดียวกันก่อน",
        ["Hop Server (Starting Soon)"] = "ย้ายเซิร์ฟ (หาห้องใกล้เริ่ม)",
    }

    local function trText(s, lang)
        if lang ~= "TH" then return s end
        if TH_MAP[s] then return TH_MAP[s] end
        local a, b = s:match("^(.-)%s+>%s+(.-)$")
        if a and b then
            return (TH_MAP[a] or a) .. "  >  " .. (TH_MAP[b] or b)
        end
        return s
    end

    local function ApplyLanguage(lang)
        lang = (lang == "TH") and "TH" or "EN"
        Config.UI_Language = lang
        LangBtn.Text = lang
        LangBtn.TextColor3 = (lang == "TH") and Color3.fromRGB(255, 255, 255) or Theme.TextDim
        LangStroke.Color = (lang == "TH") and Theme.Accent or Theme.CardStroke
        if SearchInput then
            local origPh = SearchInput:GetAttribute("Nexara_OrigPh")
            if not origPh then
                origPh = SearchInput.PlaceholderText
                SearchInput:SetAttribute("Nexara_OrigPh", origPh)
            end
            SearchInput.PlaceholderText = trText(origPh, lang)
        end
        for _, inst in ipairs(MainFrame:GetDescendants()) do
            if inst ~= LangBtn and (inst:IsA("TextLabel") or inst:IsA("TextButton")) then
                local orig = inst:GetAttribute("Nexara_OrigEN")
                if not orig then
                    local cur = inst.Text
                    if type(cur) == "string" and (TH_MAP[cur] or cur:find("  >  ", 1, true)) then
                        orig = cur
                        inst:SetAttribute("Nexara_OrigEN", orig)
                    end
                end
                if orig then
                    inst.Text = trText(orig, lang)
                end
            end
        end
    end

    LangBtn.MouseEnter:Connect(function()
        TweenService:Create(LangBtn, TweenInfo.new(0.18), { BackgroundColor3 = Color3.fromRGB(40, 40, 52), TextColor3 = Color3.fromRGB(255, 255, 255) }):Play()
        TweenService:Create(LangStroke, TweenInfo.new(0.18), { Color = Theme.Accent }):Play()
    end)
    LangBtn.MouseLeave:Connect(function()
        local isTh = (Config.UI_Language == "TH")
        TweenService:Create(LangBtn, TweenInfo.new(0.18), { BackgroundColor3 = Theme.Input, TextColor3 = isTh and Color3.fromRGB(255, 255, 255) or Theme.TextDim }):Play()
        TweenService:Create(LangStroke, TweenInfo.new(0.18), { Color = isTh and Theme.Accent or Theme.CardStroke }):Play()
    end)
    Theme.TrText = trText
    Theme.ApplyLanguage = ApplyLanguage
    LangBtn.MouseButton1Click:Connect(function()
        ApplyLanguage((Config.UI_Language == "TH") and "EN" or "TH")
    end)
    end

    local SettingsBtn = Instance.new("TextButton")
    SettingsBtn.Text = ""
    SettingsBtn.BackgroundColor3 = Theme.Input
    SettingsBtn.Size = UDim2.fromOffset(32, 32)
    SettingsBtn.Position = UDim2.new(1, -78, 0.5, -16)
    SettingsBtn.BorderSizePixel = 0
    SettingsBtn.AutoButtonColor = false
    SettingsBtn.ZIndex = 16
    SettingsBtn.Parent = TopBar
    local SettingsCorner = Instance.new("UICorner")
    SettingsCorner.CornerRadius = UDim.new(0, 6)
    SettingsCorner.Parent = SettingsBtn

    local SettingsIcon = Instance.new("ImageLabel")
    SettingsIcon.Name = "SettingsIcon"
    SettingsIcon.Size = UDim2.fromOffset(16, 16)
    SettingsIcon.Position = UDim2.new(0.5, -8, 0.5, -8)
    SettingsIcon.BackgroundTransparency = 1
    SettingsIcon.Image = "rbxassetid://10734950309"
    SettingsIcon.ImageColor3 = Theme.TextDim
    SettingsIcon.Parent = SettingsBtn

    local CloseBtn = Instance.new("TextButton")
    CloseBtn.Text = ""
    CloseBtn.BackgroundColor3 = Theme.Input
    CloseBtn.Size = UDim2.fromOffset(32, 32)
    CloseBtn.Position = UDim2.new(1, -40, 0.5, -16)
    CloseBtn.BorderSizePixel = 0
    CloseBtn.AutoButtonColor = false
    CloseBtn.ZIndex = 16
    CloseBtn.Parent = TopBar
    local CloseCorner = Instance.new("UICorner")
    CloseCorner.CornerRadius = UDim.new(0, 6)
    CloseCorner.Parent = CloseBtn

    local CloseIcon = Instance.new("ImageLabel")
    CloseIcon.Name = "CloseIcon"
    CloseIcon.Size = UDim2.fromOffset(14, 14)
    CloseIcon.Position = UDim2.new(0.5, -7, 0.5, -7)
    CloseIcon.BackgroundTransparency = 1
    CloseIcon.Image = "rbxassetid://10747384394"
    CloseIcon.ImageColor3 = Theme.TextDim
    CloseIcon.Parent = CloseBtn

    SearchInput.Focused:Connect(function()
        TweenService:Create(SearchStroke, TweenInfo.new(0.2), { Color = Theme.Accent }):Play()
    end)
    SearchInput.FocusLost:Connect(function()
        TweenService:Create(SearchStroke, TweenInfo.new(0.2), { Color = Theme.CardStroke }):Play()
    end)

    local function AddTopBtnHover(btn, icon, isClose)
        btn.MouseEnter:Connect(function()
            if isClose then
                TweenService:Create(btn, TweenInfo.new(0.18), { BackgroundColor3 = Color3.fromRGB(180, 45, 55) }):Play()
                TweenService:Create(icon, TweenInfo.new(0.18), { ImageColor3 = Color3.fromRGB(255, 255, 255) }):Play()
            else
                TweenService:Create(btn, TweenInfo.new(0.18), { BackgroundColor3 = Color3.fromRGB(42, 42, 56) }):Play()
                TweenService:Create(icon, TweenInfo.new(0.18), { ImageColor3 = Color3.fromRGB(255, 255, 255) }):Play()
            end
        end)
        btn.MouseLeave:Connect(function()
            TweenService:Create(btn, TweenInfo.new(0.18), { BackgroundColor3 = Theme.Input }):Play()
            TweenService:Create(icon, TweenInfo.new(0.18), { ImageColor3 = Theme.TextDim }):Play()
        end)
    end
    AddTopBtnHover(MenuToggleBtn, MenuIcon, false)
    AddTopBtnHover(SettingsBtn, SettingsIcon, false)
    AddTopBtnHover(CloseBtn, CloseIcon, true)

    local BreadcrumbLabel = Instance.new("TextLabel")
    BreadcrumbLabel.Name = "Breadcrumb"
    BreadcrumbLabel.Text = "Player ESP  >  Survivor"
    BreadcrumbLabel.Font = Enum.Font.GothamBold
    BreadcrumbLabel.TextSize = 13
    BreadcrumbLabel.TextColor3 = Theme.TextDim
    BreadcrumbLabel.TextXAlignment = Enum.TextXAlignment.Left
    BreadcrumbLabel.Size = UDim2.new(1, -240, 0, 24)
    BreadcrumbLabel.Position = UDim2.new(0, 220, 0, 52)
    BreadcrumbLabel.BackgroundTransparency = 1
    BreadcrumbLabel.Parent = InnerContainer

    local ContentContainer = Instance.new("Frame")
    ContentContainer.Name = "ContentContainer"
    ContentContainer.Size = UDim2.new(1, -235, 1, -82)
    ContentContainer.Position = UDim2.new(0, 220, 0, 78)
    ContentContainer.BackgroundTransparency = 1
    ContentContainer.ClipsDescendants = true
    ContentContainer.Parent = InnerContainer

    UIState.LayoutTargets.Sidebar = Sidebar
    UIState.LayoutTargets.TopBar = TopBar
    UIState.LayoutTargets.SearchFrame = SearchFrame
    UIState.LayoutTargets.ConfigPill = ConfigPill
    UIState.LayoutTargets.Breadcrumb = BreadcrumbLabel
    UIState.LayoutTargets.Content = ContentContainer
    UpdateResponsiveScale()

    local VideoFadeOverlay = Instance.new("Frame")
    VideoFadeOverlay.Name = "VideoFadeOverlay"
    VideoFadeOverlay.Size = UDim2.new(1, 0, 1, 0)
    VideoFadeOverlay.Position = UDim2.new(0, 0, 0, 0)
    VideoFadeOverlay.BackgroundColor3 = Theme.Background
    VideoFadeOverlay.BackgroundTransparency = 1
    VideoFadeOverlay.BorderSizePixel = 0
    VideoFadeOverlay.ZIndex = 999
    VideoFadeOverlay.Active = false
    pcall(function() VideoFadeOverlay.Interactable = false end)
    VideoFadeOverlay.Visible = false
    VideoFadeOverlay.Parent = ContentContainer

    local OpenColorFlyout, CloseAllColorFlyouts, OpenBigPickerDirectly
    local OpenSliderFlyout, CloseAllSliderFlyouts
    local OpenKeybindFlyout, CloseAllKeybindFlyouts
    local OpenDropdownFlyout, CloseAllDropdownFlyouts
    Theme._mobileButtons = Theme._mobileButtons or {}
    Theme._openUIPill = {}

    do
    local ColorFlyout
    local BigPicker
    local SliderFlyout
    local KeybindFlyout
    local DropdownFlyout
    local DD = {}

    local DimOverlay = Instance.new("TextButton")
    DimOverlay.Name = "DimOverlay"
    DimOverlay.Size = UDim2.new(1, 0, 1, 0)
    DimOverlay.Position = UDim2.new(0, 0, 0, 0)
    DimOverlay.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
    DimOverlay.BackgroundTransparency = 1
    DimOverlay.BorderSizePixel = 0
    DimOverlay.AutoButtonColor = false
    DimOverlay.Text = ""
    DimOverlay.ZIndex = 890
    DimOverlay.Visible = false
    DimOverlay.Active = true
    DimOverlay.Selectable = false
    DimOverlay.Parent = MainFrame

    local DimCorner = Instance.new("UICorner")
    DimCorner.CornerRadius = UDim.new(0, 10)
    DimCorner.Parent = DimOverlay

    ColorFlyout = Instance.new("TextButton")
    ColorFlyout.Name = "ColorFlyout"
    ColorFlyout.Size = UDim2.fromOffset(150, 32)
    ColorFlyout.BackgroundColor3 = Theme.FlyoutBg
    ColorFlyout.BorderSizePixel = 0
    ColorFlyout.Text = ""
    ColorFlyout.AutoButtonColor = false
    ColorFlyout.Active = true
    ColorFlyout.Selectable = false
    ColorFlyout.ZIndex = 950
    ColorFlyout.ClipsDescendants = true
    ColorFlyout.Visible = false
    ColorFlyout.Parent = ScreenGui
    ColorFlyout.MouseButton1Click:Connect(function() end)

    local FlyoutCorner = Instance.new("UICorner")
    FlyoutCorner.CornerRadius = UDim.new(0, 6)
    FlyoutCorner.Parent = ColorFlyout

    local FlyoutStroke = Instance.new("UIStroke")
    FlyoutStroke.Color = Theme.FlyoutStroke
    FlyoutStroke.Thickness = 1
    FlyoutStroke.Parent = ColorFlyout

    local FlyoutLabel = Instance.new("TextLabel")
    FlyoutLabel.Name = "FlyoutLabel"
    FlyoutLabel.Text = "Color"
    FlyoutLabel.Font = Enum.Font.Gotham
    FlyoutLabel.TextSize = 12
    FlyoutLabel.TextColor3 = Theme.TextDim
    FlyoutLabel.TextXAlignment = Enum.TextXAlignment.Left
    FlyoutLabel.Size = UDim2.new(0, 55, 1, 0)
    FlyoutLabel.Position = UDim2.new(0, 12, 0, 0)
    FlyoutLabel.BackgroundTransparency = 1
    FlyoutLabel.ZIndex = 951
    FlyoutLabel.Parent = ColorFlyout

    local SunBtn = Instance.new("TextButton")
    SunBtn.Name = "SunBtn"
    SunBtn.Size = UDim2.fromOffset(24, 24)
    SunBtn.Position = UDim2.new(1, -62, 0.5, -12)
    SunBtn.BackgroundTransparency = 1
    SunBtn.AutoButtonColor = false
    SunBtn.Text = ""
    SunBtn.ZIndex = 952
    SunBtn.Parent = ColorFlyout

    local SunIcon = Instance.new("ImageLabel")
    SunIcon.Name = "SunIcon"
    SunIcon.Size = UDim2.fromOffset(15, 15)
    SunIcon.Position = UDim2.new(0.5, -7.5, 0.5, -7.5)
    SunIcon.BackgroundTransparency = 1
    SunIcon.Image = "rbxassetid://10709791174"
    SunIcon.ImageColor3 = Theme.TextDim
    SunIcon.ZIndex = 953
    SunIcon.Parent = SunBtn

    local ColorDotBtn = Instance.new("TextButton")
    ColorDotBtn.Name = "ColorDotBtn"
    ColorDotBtn.Size = UDim2.fromOffset(18, 18)
    ColorDotBtn.Position = UDim2.new(1, -30, 0.5, -9)
    ColorDotBtn.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    ColorDotBtn.BorderSizePixel = 0
    ColorDotBtn.AutoButtonColor = false
    ColorDotBtn.Text = ""
    ColorDotBtn.ZIndex = 952
    ColorDotBtn.Parent = ColorFlyout

    local DotCorner = Instance.new("UICorner")
    DotCorner.CornerRadius = UDim.new(1, 0)
    DotCorner.Parent = ColorDotBtn

    local DotStroke = Instance.new("UIStroke")
    DotStroke.Color = Color3.fromRGB(255, 255, 255)
    DotStroke.Transparency = 0.8
    DotStroke.Thickness = 1
    DotStroke.Parent = ColorDotBtn

    BigPicker = Instance.new("TextButton")
    BigPicker.Name = "BigPicker"
    BigPicker.Size = UDim2.fromOffset(195, 245)
    BigPicker.BackgroundColor3 = Theme.FlyoutBg
    BigPicker.BorderSizePixel = 0
    BigPicker.Text = ""
    BigPicker.AutoButtonColor = false
    BigPicker.Active = true
    BigPicker.Selectable = false
    BigPicker.ZIndex = 980
    BigPicker.ClipsDescendants = true
    BigPicker.Visible = false
    BigPicker.Parent = ScreenGui
    BigPicker.MouseButton1Click:Connect(function() end)

    local BigCorner = Instance.new("UICorner")
    BigCorner.CornerRadius = UDim.new(0, 8)
    BigCorner.Parent = BigPicker

    local BigStroke = Instance.new("UIStroke")
    BigStroke.Color = Theme.FlyoutStroke
    BigStroke.Thickness = 1
    BigStroke.Parent = BigPicker

    local BigPadding = Instance.new("UIPadding")
    BigPadding.PaddingTop = UDim.new(0, 8)
    BigPadding.PaddingBottom = UDim.new(0, 8)
    BigPadding.PaddingLeft = UDim.new(0, 10)
    BigPadding.PaddingRight = UDim.new(0, 10)
    BigPadding.Parent = BigPicker

    local BigHeader = Instance.new("Frame")
    BigHeader.Name = "BigHeader"
    BigHeader.Size = UDim2.new(1, 0, 0, 18)
    BigHeader.BackgroundTransparency = 1
    BigHeader.ZIndex = 981
    BigHeader.Parent = BigPicker

    local BigTitle = Instance.new("TextLabel")
    BigTitle.Name = "BigTitle"
    BigTitle.Text = "Color"
    BigTitle.Font = Enum.Font.GothamMedium
    BigTitle.TextSize = 12
    BigTitle.TextColor3 = Theme.Text
    BigTitle.TextXAlignment = Enum.TextXAlignment.Left
    BigTitle.Size = UDim2.new(0.6, 0, 1, 0)
    BigTitle.BackgroundTransparency = 1
    BigTitle.ZIndex = 981
    BigTitle.Parent = BigHeader

    local BigLiveSwatch = Instance.new("Frame")
    BigLiveSwatch.Name = "BigLiveSwatch"
    BigLiveSwatch.Size = UDim2.fromOffset(24, 14)
    BigLiveSwatch.Position = UDim2.new(1, -24, 0.5, -7)
    BigLiveSwatch.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    BigLiveSwatch.BorderSizePixel = 0
    BigLiveSwatch.ZIndex = 981
    BigLiveSwatch.Parent = BigHeader

    local BigLiveCorner = Instance.new("UICorner")
    BigLiveCorner.CornerRadius = UDim.new(0, 3)
    BigLiveCorner.Parent = BigLiveSwatch

    local SvBox = Instance.new("Frame")
    SvBox.Name = "SvBox"
    SvBox.Size = UDim2.new(1, 0, 0, 120)
    SvBox.Position = UDim2.new(0, 0, 0, 24)
    SvBox.BackgroundColor3 = Color3.fromHSV(0, 1, 1)
    SvBox.BorderSizePixel = 0
    SvBox.ClipsDescendants = true
    SvBox.ZIndex = 981
    SvBox.Parent = BigPicker

    local SvCorner = Instance.new("UICorner")
    SvCorner.CornerRadius = UDim.new(0, 6)
    SvCorner.Parent = SvBox

    local WhiteGradFrame = Instance.new("Frame")
    WhiteGradFrame.Size = UDim2.new(1, 0, 1, 0)
    WhiteGradFrame.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    WhiteGradFrame.BorderSizePixel = 0
    WhiteGradFrame.ZIndex = 982
    WhiteGradFrame.Parent = SvBox

    local WhiteGrad = Instance.new("UIGradient")
    WhiteGrad.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0),
        NumberSequenceKeypoint.new(1, 1)
    })
    WhiteGrad.Parent = WhiteGradFrame

    local BlackGradFrame = Instance.new("Frame")
    BlackGradFrame.Size = UDim2.new(1, 0, 1, 0)
    BlackGradFrame.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
    BlackGradFrame.BorderSizePixel = 0
    BlackGradFrame.ZIndex = 983
    BlackGradFrame.Parent = SvBox

    local BlackGrad = Instance.new("UIGradient")
    BlackGrad.Rotation = 90
    BlackGrad.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 1),
        NumberSequenceKeypoint.new(1, 0)
    })
    BlackGrad.Parent = BlackGradFrame

    local SvKnob = Instance.new("Frame")
    SvKnob.Name = "SvKnob"
    SvKnob.Size = UDim2.fromOffset(11, 11)
    SvKnob.AnchorPoint = Vector2.new(0.5, 0.5)
    SvKnob.Position = UDim2.new(1, 0, 0, 0)
    SvKnob.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    SvKnob.BorderSizePixel = 0
    SvKnob.ZIndex = 985
    SvKnob.Parent = SvBox

    local SvKnobCorner = Instance.new("UICorner")
    SvKnobCorner.CornerRadius = UDim.new(1, 0)
    SvKnobCorner.Parent = SvKnob

    local SvKnobStroke = Instance.new("UIStroke")
    SvKnobStroke.Color = Color3.fromRGB(0, 0, 0)
    SvKnobStroke.Thickness = 1.5
    SvKnobStroke.Parent = SvKnob

    local HueBar = Instance.new("Frame")
    HueBar.Name = "HueBar"
    HueBar.Size = UDim2.new(1, 0, 0, 11)
    HueBar.Position = UDim2.new(0, 0, 0, 150)
    HueBar.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    HueBar.BorderSizePixel = 0
    HueBar.ZIndex = 981
    HueBar.Parent = BigPicker

    local HueCorner = Instance.new("UICorner")
    HueCorner.CornerRadius = UDim.new(0, 4)
    HueCorner.Parent = HueBar

    local HueGrad = Instance.new("UIGradient")
    HueGrad.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0.00, Color3.fromRGB(255, 0, 0)),
        ColorSequenceKeypoint.new(0.17, Color3.fromRGB(255, 255, 0)),
        ColorSequenceKeypoint.new(0.33, Color3.fromRGB(0, 255, 0)),
        ColorSequenceKeypoint.new(0.50, Color3.fromRGB(0, 255, 255)),
        ColorSequenceKeypoint.new(0.67, Color3.fromRGB(0, 0, 255)),
        ColorSequenceKeypoint.new(0.83, Color3.fromRGB(255, 0, 255)),
        ColorSequenceKeypoint.new(1.00, Color3.fromRGB(255, 0, 0)),
    })
    HueGrad.Parent = HueBar

    local HueKnob = Instance.new("Frame")
    HueKnob.Name = "HueKnob"
    HueKnob.Size = UDim2.fromOffset(6, 15)
    HueKnob.AnchorPoint = Vector2.new(0.5, 0.5)
    HueKnob.Position = UDim2.new(0, 0, 0.5, 0)
    HueKnob.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    HueKnob.BorderSizePixel = 0
    HueKnob.ZIndex = 985
    HueKnob.Parent = HueBar

    local HueKnobCorner = Instance.new("UICorner")
    HueKnobCorner.CornerRadius = UDim.new(0, 2)
    HueKnobCorner.Parent = HueKnob

    local HueKnobStroke = Instance.new("UIStroke")
    HueKnobStroke.Color = Color3.fromRGB(0, 0, 0)
    HueKnobStroke.Thickness = 1
    HueKnobStroke.Parent = HueKnob

    local AlphaBar = Instance.new("Frame")
    AlphaBar.Name = "AlphaBar"
    AlphaBar.Size = UDim2.new(1, 0, 0, 11)
    AlphaBar.Position = UDim2.new(0, 0, 0, 168)
    AlphaBar.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    AlphaBar.BorderSizePixel = 0
    AlphaBar.ZIndex = 981
    AlphaBar.Parent = BigPicker

    local AlphaCorner = Instance.new("UICorner")
    AlphaCorner.CornerRadius = UDim.new(0, 4)
    AlphaCorner.Parent = AlphaBar

    local AlphaGrad = Instance.new("UIGradient")
    AlphaGrad.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(0, 0, 0)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 255, 255))
    })
    AlphaGrad.Parent = AlphaBar

    local AlphaKnob = Instance.new("Frame")
    AlphaKnob.Name = "AlphaKnob"
    AlphaKnob.Size = UDim2.fromOffset(6, 15)
    AlphaKnob.AnchorPoint = Vector2.new(0.5, 0.5)
    AlphaKnob.Position = UDim2.new(1, 0, 0.5, 0)
    AlphaKnob.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    AlphaKnob.BorderSizePixel = 0
    AlphaKnob.ZIndex = 985
    AlphaKnob.Parent = AlphaBar

    local AlphaKnobCorner = Instance.new("UICorner")
    AlphaKnobCorner.CornerRadius = UDim.new(0, 2)
    AlphaKnobCorner.Parent = AlphaKnob

    local HexContainer = Instance.new("Frame")
    HexContainer.Name = "HexContainer"
    HexContainer.Size = UDim2.new(1, 0, 0, 26)
    HexContainer.Position = UDim2.new(0, 0, 0, 186)
    HexContainer.BackgroundColor3 = Theme.Input
    HexContainer.BorderSizePixel = 0
    HexContainer.ZIndex = 981
    HexContainer.Parent = BigPicker

    local HexCorner = Instance.new("UICorner")
    HexCorner.CornerRadius = UDim.new(0, 4)
    HexCorner.Parent = HexContainer

    local HexStroke = Instance.new("UIStroke")
    HexStroke.Color = Theme.CardStroke
    HexStroke.Thickness = 1
    HexStroke.Parent = HexContainer

    local HexBox = Instance.new("TextBox")
    HexBox.Name = "HexBox"
    HexBox.Text = "#FFFFFF"
    HexBox.Font = Enum.Font.Code
    HexBox.TextSize = 11
    HexBox.TextColor3 = Theme.Text
    HexBox.Size = UDim2.new(1, -30, 1, 0)
    HexBox.Position = UDim2.new(0, 8, 0, 0)
    HexBox.BackgroundTransparency = 1
    HexBox.ClearTextOnFocus = false
    HexBox.TextXAlignment = Enum.TextXAlignment.Left
    HexBox.ZIndex = 982
    HexBox.Parent = HexContainer

    local CopyHexBtn = Instance.new("TextButton")
    CopyHexBtn.Name = "CopyHexBtn"
    CopyHexBtn.Size = UDim2.fromOffset(24, 24)
    CopyHexBtn.Position = UDim2.new(1, -26, 0.5, -12)
    CopyHexBtn.BackgroundTransparency = 1
    CopyHexBtn.Text = ""
    CopyHexBtn.AutoButtonColor = false
    CopyHexBtn.ZIndex = 982
    CopyHexBtn.Parent = HexContainer

    local CopyIcon = Instance.new("ImageLabel")
    CopyIcon.Name = "CopyIcon"
    CopyIcon.Size = UDim2.fromOffset(13, 13)
    CopyIcon.Position = UDim2.new(0.5, -6.5, 0.5, -6.5)
    CopyIcon.BackgroundTransparency = 1
    CopyIcon.Image = "rbxassetid://10709791437"
    CopyIcon.ImageColor3 = Theme.TextDim
    CopyIcon.ZIndex = 983
    CopyIcon.Parent = CopyHexBtn

    SliderFlyout = Instance.new("TextButton")
    SliderFlyout.Name = "SliderFlyout"
    SliderFlyout.Size = UDim2.fromOffset(185, 32)
    SliderFlyout.BackgroundColor3 = Theme.FlyoutBg
    SliderFlyout.BorderSizePixel = 0
    SliderFlyout.Text = ""
    SliderFlyout.AutoButtonColor = false
    SliderFlyout.Active = true
    SliderFlyout.Selectable = false
    SliderFlyout.ZIndex = 950
    SliderFlyout.ClipsDescendants = false
    SliderFlyout.Visible = false
    SliderFlyout.Parent = ScreenGui
    SliderFlyout.MouseButton1Click:Connect(function() end)

    local SFCorner = Instance.new("UICorner")
    SFCorner.CornerRadius = UDim.new(0, 6)
    SFCorner.Parent = SliderFlyout

    local SFStroke = Instance.new("UIStroke")
    SFStroke.Color = Theme.FlyoutStroke
    SFStroke.Thickness = 1
    SFStroke.Parent = SliderFlyout

    local SliderFlyoutTitle = Instance.new("TextLabel")
    SliderFlyoutTitle.Name = "SliderFlyoutTitle"
    SliderFlyoutTitle.Text = "Amount"
    SliderFlyoutTitle.Font = Enum.Font.Gotham
    SliderFlyoutTitle.TextSize = 12
    SliderFlyoutTitle.TextColor3 = Theme.TextDim
    SliderFlyoutTitle.TextXAlignment = Enum.TextXAlignment.Left
    SliderFlyoutTitle.Size = UDim2.new(0, 52, 1, 0)
    SliderFlyoutTitle.Position = UDim2.new(0, 12, 0, 0)
    SliderFlyoutTitle.BackgroundTransparency = 1
    SliderFlyoutTitle.ZIndex = 951
    SliderFlyoutTitle.Parent = SliderFlyout

    local SFTrack = Instance.new("Frame")
    SFTrack.Name = "SFTrack"
    SFTrack.Size = UDim2.new(1, -74, 0, 3)
    SFTrack.Position = UDim2.new(0, 64, 0.5, -1.5)
    SFTrack.BackgroundColor3 = Theme.Input
    SFTrack.BorderSizePixel = 0
    SFTrack.ZIndex = 951
    SFTrack.Parent = SliderFlyout

    local SFTrackCorner = Instance.new("UICorner")
    SFTrackCorner.CornerRadius = UDim.new(1, 0)
    SFTrackCorner.Parent = SFTrack

    local SFFill = Instance.new("Frame")
    SFFill.Name = "SFFill"
    SFFill.Size = UDim2.new(0.5, 0, 1, 0)
    SFFill.BackgroundColor3 = Theme.Accent
    SFFill.BorderSizePixel = 0
    SFFill.ZIndex = 952
    SFFill.Parent = SFTrack
    Theme.RegisterAccent(SFFill, "BackgroundColor3")

    local SFFillCorner = Instance.new("UICorner")
    SFFillCorner.CornerRadius = UDim.new(1, 0)
    SFFillCorner.Parent = SFFill

    local SFKnob = Instance.new("Frame")
    SFKnob.Name = "SFKnob"
    SFKnob.Size = UDim2.fromOffset(12, 12)
    SFKnob.AnchorPoint = Vector2.new(0.5, 0.5)
    SFKnob.Position = UDim2.new(0.5, 0, 0.5, 0)
    SFKnob.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    SFKnob.BorderSizePixel = 0
    SFKnob.ZIndex = 955
    SFKnob.Parent = SFTrack

    local SFKnobCorner = Instance.new("UICorner")
    SFKnobCorner.CornerRadius = UDim.new(1, 0)
    SFKnobCorner.Parent = SFKnob

    local ValueBadge = Instance.new("Frame")
    ValueBadge.Name = "ValueBadge"
    ValueBadge.Size = UDim2.fromOffset(30, 18)
    ValueBadge.AnchorPoint = Vector2.new(0.5, 1)
    ValueBadge.Position = UDim2.new(0.5, 0, 0, -5)
    ValueBadge.BackgroundColor3 = Theme.FlyoutBg
    ValueBadge.BorderSizePixel = 0
    ValueBadge.Visible = true
    ValueBadge.ZIndex = 955
    ValueBadge.Parent = SFKnob

    local BadgeCorner = Instance.new("UICorner")
    BadgeCorner.CornerRadius = UDim.new(0, 4)
    BadgeCorner.Parent = ValueBadge

    local BadgeStroke = Instance.new("UIStroke")
    BadgeStroke.Color = Theme.FlyoutStroke
    BadgeStroke.Thickness = 1
    BadgeStroke.Parent = ValueBadge

    local BadgeText = Instance.new("TextLabel")
    BadgeText.Name = "BadgeText"
    BadgeText.Text = "50"
    BadgeText.Font = Enum.Font.GothamMedium
    BadgeText.TextSize = 10
    BadgeText.TextColor3 = Theme.Text
    BadgeText.Size = UDim2.new(1, 0, 1, 0)
    BadgeText.BackgroundTransparency = 1
    BadgeText.ZIndex = 956
    BadgeText.Parent = ValueBadge

    local SFHitBox = Instance.new("TextButton")
    SFHitBox.Name = "SFHitBox"
    SFHitBox.Size = UDim2.new(1, -60, 1, 0)
    SFHitBox.Position = UDim2.new(0, 60, 0, 0)
    SFHitBox.BackgroundTransparency = 1
    SFHitBox.Text = ""
    SFHitBox.AutoButtonColor = false
    SFHitBox.ZIndex = 960
    SFHitBox.Parent = SliderFlyout

    KeybindFlyout = Instance.new("TextButton")
    KeybindFlyout.Name = "KeybindFlyout"
    KeybindFlyout.Size = UDim2.fromOffset(180, 32)
    KeybindFlyout.BackgroundColor3 = Theme.FlyoutBg
    KeybindFlyout.BorderSizePixel = 0
    KeybindFlyout.Text = ""
    KeybindFlyout.AutoButtonColor = false
    KeybindFlyout.Active = true
    KeybindFlyout.Selectable = false
    KeybindFlyout.ZIndex = 950
    KeybindFlyout.ClipsDescendants = true
    KeybindFlyout.Visible = false
    KeybindFlyout.Parent = ScreenGui
    KeybindFlyout.MouseButton1Click:Connect(function() end)

    local KFCorner = Instance.new("UICorner")
    KFCorner.CornerRadius = UDim.new(0, 6)
    KFCorner.Parent = KeybindFlyout

    local KFStroke = Instance.new("UIStroke")
    KFStroke.Color = Theme.FlyoutStroke
    KFStroke.Thickness = 1
    KFStroke.Parent = KeybindFlyout

    local KeybindFlyoutTitle = Instance.new("TextLabel")
    KeybindFlyoutTitle.Name = "KeybindFlyoutTitle"
    KeybindFlyoutTitle.Text = "Keybind"
    KeybindFlyoutTitle.Font = Enum.Font.Gotham
    KeybindFlyoutTitle.TextSize = 12
    KeybindFlyoutTitle.TextColor3 = Theme.TextDim
    KeybindFlyoutTitle.TextXAlignment = Enum.TextXAlignment.Left
    KeybindFlyoutTitle.Size = UDim2.new(0, 60, 1, 0)
    KeybindFlyoutTitle.Position = UDim2.new(0, 12, 0, 0)
    KeybindFlyoutTitle.BackgroundTransparency = 1
    KeybindFlyoutTitle.ZIndex = 951
    KeybindFlyoutTitle.Parent = KeybindFlyout

    local KeybindBtn = Instance.new("TextButton")
    KeybindBtn.Name = "KeybindBtn"
    KeybindBtn.Size = UDim2.fromOffset(92, 22)
    KeybindBtn.Position = UDim2.new(1, -98, 0.5, -11)
    KeybindBtn.BackgroundColor3 = Theme.Input
    KeybindBtn.BorderSizePixel = 0
    KeybindBtn.Font = Enum.Font.GothamMedium
    KeybindBtn.Text = "[None]"
    KeybindBtn.TextColor3 = Theme.Text
    KeybindBtn.TextSize = 11.5
    KeybindBtn.AutoButtonColor = false
    KeybindBtn.ZIndex = 952
    KeybindBtn.Parent = KeybindFlyout

    local KBCorner = Instance.new("UICorner")
    KBCorner.CornerRadius = UDim.new(0, 4)
    KBCorner.Parent = KeybindBtn

    local KBStroke = Instance.new("UIStroke")
    KBStroke.Color = Theme.CardStroke
    KBStroke.Thickness = 1
    KBStroke.Parent = KeybindBtn

    DropdownFlyout = Instance.new("TextButton")
    DropdownFlyout.Name = "DropdownFlyout"
    DropdownFlyout.Size = UDim2.fromOffset(196, 38)
    DropdownFlyout.BackgroundColor3 = Theme.FlyoutBg
    DropdownFlyout.BorderSizePixel = 0
    DropdownFlyout.Text = ""
    DropdownFlyout.AutoButtonColor = false
    DropdownFlyout.Active = true
    DropdownFlyout.Selectable = false
    DropdownFlyout.ZIndex = 950
    DropdownFlyout.ClipsDescendants = true
    DropdownFlyout.Visible = false
    DropdownFlyout.Parent = ScreenGui

    local DropdownFlyoutTitle = Instance.new("TextLabel")
    local DropdownBtn = Instance.new("TextButton")
    local DBtnStroke = Instance.new("UIStroke")
    do
        local DFCorner = Instance.new("UICorner")
        DFCorner.CornerRadius = UDim.new(0, 6)
        DFCorner.Parent = DropdownFlyout

        local DFStroke = Instance.new("UIStroke")
        DFStroke.Color = Theme.FlyoutStroke
        DFStroke.Thickness = 1
        DFStroke.Parent = DropdownFlyout

        DropdownFlyoutTitle.Name = "DropdownFlyoutTitle"
        DropdownFlyoutTitle.Text = "Mode"
        DropdownFlyoutTitle.Font = Enum.Font.Gotham
        DropdownFlyoutTitle.TextSize = 12
        DropdownFlyoutTitle.TextColor3 = Theme.TextDim
        DropdownFlyoutTitle.TextXAlignment = Enum.TextXAlignment.Left
        DropdownFlyoutTitle.Size = UDim2.new(0, 55, 1, 0)
        DropdownFlyoutTitle.Position = UDim2.new(0, 12, 0, 0)
        DropdownFlyoutTitle.BackgroundTransparency = 1
        DropdownFlyoutTitle.ZIndex = 951
        DropdownFlyoutTitle.Parent = DropdownFlyout

        DropdownBtn.Name = "DropdownBtn"
        DropdownBtn.Size = UDim2.fromOffset(116, 28)
        DropdownBtn.Position = UDim2.new(1, -124, 0.5, -14)
        DropdownBtn.BackgroundColor3 = Theme.Input
        DropdownBtn.BorderSizePixel = 0
        DropdownBtn.Font = Enum.Font.GothamMedium
        DropdownBtn.Text = "Instant"
        DropdownBtn.TextColor3 = Theme.Text
        DropdownBtn.TextSize = 12
        DropdownBtn.TextXAlignment = Enum.TextXAlignment.Left
        DropdownBtn.TextTruncate = Enum.TextTruncate.AtEnd
        DropdownBtn.AutoButtonColor = false
        DropdownBtn.ZIndex = 952
        DropdownBtn.Parent = DropdownFlyout

        local DBtnPadding = Instance.new("UIPadding")
        DBtnPadding.PaddingLeft = UDim.new(0, 10)
        DBtnPadding.PaddingRight = UDim.new(0, 22)
        DBtnPadding.Parent = DropdownBtn

        local DropdownBtnArrow = Instance.new("TextLabel")
        DropdownBtnArrow.Name = "DropdownBtnArrow"
        DropdownBtnArrow.Size = UDim2.fromOffset(16, 16)
        DropdownBtnArrow.AnchorPoint = Vector2.new(0.5, 0.5)
        DropdownBtnArrow.Position = UDim2.new(1, 10, 0.5, 0)
        DropdownBtnArrow.BackgroundTransparency = 1
        DropdownBtnArrow.Font = Enum.Font.GothamBold
        DropdownBtnArrow:SetAttribute("NexaraFontIgnore", true)
        DropdownBtnArrow.Text = "▼"
        DropdownBtnArrow.TextSize = 10
        DropdownBtnArrow.TextColor3 = Theme.TextMuted
        DropdownBtnArrow.ZIndex = 953
        DropdownBtnArrow.Parent = DropdownBtn
        DD.Arrow = DropdownBtnArrow

        local DBtnCorner = Instance.new("UICorner")
        DBtnCorner.CornerRadius = UDim.new(0, 4)
        DBtnCorner.Parent = DropdownBtn

        DBtnStroke.Color = Theme.CardStroke
        DBtnStroke.Thickness = 1
        DBtnStroke.Parent = DropdownBtn

        local DropdownOptionList = Instance.new("TextButton")
        DropdownOptionList.Name = "DropdownOptionList"
        DropdownOptionList.Size = UDim2.fromOffset(196, 0)
        DropdownOptionList.BackgroundColor3 = Theme.FlyoutBg
        DropdownOptionList.BorderSizePixel = 0
        DropdownOptionList.Text = ""
        DropdownOptionList.AutoButtonColor = false
        DropdownOptionList.Active = true
        DropdownOptionList.Selectable = false
        DropdownOptionList.ZIndex = 980
        DropdownOptionList.ClipsDescendants = true
        DropdownOptionList.Visible = false
        DropdownOptionList.Parent = ScreenGui
        DropdownOptionList.MouseButton1Click:Connect(function() end)
        DD.List = DropdownOptionList

        local DOLCorner = Instance.new("UICorner")
        DOLCorner.CornerRadius = UDim.new(0, 6)
        DOLCorner.Parent = DropdownOptionList

        local DOLStroke = Instance.new("UIStroke")
        DOLStroke.Color = Theme.FlyoutStroke
        DOLStroke.Thickness = 1
        DOLStroke.Parent = DropdownOptionList

        local DropdownListHolder = Instance.new("ScrollingFrame")
        DropdownListHolder.Name = "DropdownListHolder"
        DropdownListHolder.Size = UDim2.new(1, 0, 1, 0)
        DropdownListHolder.BackgroundTransparency = 1
        DropdownListHolder.BorderSizePixel = 0
        DropdownListHolder.ScrollBarThickness = 2
        DropdownListHolder.ScrollBarImageColor3 = Theme.Accent
        DropdownListHolder.CanvasSize = UDim2.new(0, 0, 0, 0)
        DropdownListHolder.ScrollingEnabled = false
        DropdownListHolder.ZIndex = 981
        DropdownListHolder.Parent = DropdownOptionList
        DD.Holder = DropdownListHolder

        local DOLPadding = Instance.new("UIPadding")
        DOLPadding.PaddingTop = UDim.new(0, 5)
        DOLPadding.PaddingBottom = UDim.new(0, 5)
        DOLPadding.PaddingLeft = UDim.new(0, 6)
        DOLPadding.PaddingRight = UDim.new(0, 6)
        DOLPadding.Parent = DropdownListHolder

        local DOLLayout = Instance.new("UIListLayout")
        DOLLayout.SortOrder = Enum.SortOrder.LayoutOrder
        DOLLayout.Padding = UDim.new(0, 4)
        DOLLayout.Parent = DropdownListHolder
    end

    local activeRowAnchor = nil
    local activeChevronLabel = nil
    local activeCallback = nil
    local activeVisualSync = nil
    local curH, curS, curV = 0, 1, 1
    local isRainbowActive = false
    local RainbowRows = {}
    local rainbowStepConn = nil
    local draggingSv = false
    local draggingHue = false

    local activeSliderRow = nil
    local activeSliderChevron = nil
    local sfCallback = nil
    local sfMin, sfMax, sfUnit = 0, 100, ""
    local sfCur = 50
    local sfDragging = false

    local activeKeybindRow = nil
    local activeKeybindChevron = nil
    local activeKeybindCallback = nil
    local activeCurrentKey = nil
    local isKeybindListening = false
    local keybindInputConn = nil
    local keybindMenuConn = nil

    local activeDropdownRow = nil
    local activeDropdownChevron = nil
    local activeDropdownCallback = nil
    local activeDropdownOptions = {}
    local activeDropdownCurrent = nil
    DD.IsOpen = false
    DD.Token = 0
    DD.LastToggle = 0

    local function SafeVis(inst)
        return typeof(inst) == "Instance" and inst.Parent ~= nil and inst.Visible == true
    end

    local function FormatKeyName(key)
        if not key then return "None" end
        if typeof(key) == "EnumItem" then return key.Name end
        return tostring(key)
    end

    local function SetRowRainbow(rowKey, enable, initCol, cb, visSync, sunSync)
        if not rowKey then return end
        if enable then
            local h, s, v = (initCol or Color3.fromRGB(255, 0, 0)):ToHSV()
            if s < 0.15 then s = 1 end
            if v < 0.15 then v = 1 end
            RainbowRows[rowKey] = {
                h = h,
                s = s,
                v = v,
                cb = cb,
                vis = visSync,
                sun = sunSync,
            }
            if sunSync then pcall(sunSync, true) end
            if not rainbowStepConn then
                rainbowStepConn = ConnectUI(RunService.RenderStepped, function(dt)
                    if not next(RainbowRows) then
                        if rainbowStepConn then rainbowStepConn:Disconnect(); rainbowStepConn = nil end
                        return
                    end
                    local step = math.min(dt or 0.016, 0.05) * 0.5
                    for rKey, entry in pairs(RainbowRows) do
                        if not (typeof(rKey) == "Instance" and rKey.Parent) then
                            RainbowRows[rKey] = nil
                        else
                            entry.h = (entry.h + step) % 1
                            local col = Color3.fromHSV(entry.h, entry.s, entry.v)
                            if entry.vis then pcall(entry.vis, col) end
                            if entry.cb then pcall(entry.cb, col) end
                            if activeRowAnchor == rKey then
                                curH, curS, curV = entry.h, entry.s, entry.v
                                SvBox.BackgroundColor3 = Color3.fromHSV(curH, 1, 1)
                                BigLiveSwatch.BackgroundColor3 = col
                                ColorDotBtn.BackgroundColor3 = col
                                HueKnob.Position = UDim2.new(curH, 0, 0.5, 0)
                                HexBox.Text = string.format("#%02X%02X%02X", math.floor(col.R * 255 + 0.5), math.floor(col.G * 255 + 0.5), math.floor(col.B * 255 + 0.5))
                            end
                        end
                    end
                end)
            end
        else
            local existing = RainbowRows[rowKey]
            RainbowRows[rowKey] = nil
            if sunSync then
                pcall(sunSync, false)
            elseif existing and existing.sun then
                pcall(existing.sun, false)
            end
            if not next(RainbowRows) and rainbowStepConn then
                rainbowStepConn:Disconnect()
                rainbowStepConn = nil
            end
        end
    end
    Theme._toggleRainbow = function(rowKey, initCol, cb, visSync, sunSync)
        local nowOn = not (RainbowRows[rowKey] ~= nil)
        SetRowRainbow(rowKey, nowOn, initCol, cb, visSync, sunSync)
        if activeRowAnchor == rowKey then
            isRainbowActive = nowOn
            SunIcon.ImageColor3 = nowOn and Theme.Accent or Theme.TextDim
        end
        return nowOn
    end

    local function RecalculateColor(fire)
        local col = Color3.fromHSV(curH, curS, curV)
        SvBox.BackgroundColor3 = Color3.fromHSV(curH, 1, 1)
        BigLiveSwatch.BackgroundColor3 = col
        ColorDotBtn.BackgroundColor3 = col
        HexBox.Text = string.format("#%02X%02X%02X", math.floor(col.R * 255 + 0.5), math.floor(col.G * 255 + 0.5), math.floor(col.B * 255 + 0.5))
        if activeVisualSync then
            pcall(activeVisualSync, col)
        end
        if fire and activeCallback then
            pcall(activeCallback, col)
        end
    end

    local function UpdateSliderFlyoutValue(relFrac, fire)
        relFrac = math.clamp(relFrac, 0, 1)
        local rawVal = sfMin + (sfMax - sfMin) * relFrac
        local intVal = math.floor(rawVal + 0.5)
        sfCur = intVal

        local visualFrac = (sfMax > sfMin) and ((intVal - sfMin) / (sfMax - sfMin)) or 0
        SFKnob.Position = UDim2.new(visualFrac, 0, 0.5, 0)
        SFFill.Size = UDim2.new(visualFrac, 0, 1, 0)
        BadgeText.Text = tostring(intVal)

        if fire and sfCallback then
            pcall(sfCallback, intVal)
        end
    end

    CloseAllSliderFlyouts = function()
        if SafeVis(ValueBadge) then ValueBadge.Visible = false end
        if SafeVis(SliderFlyout) then
            TweenService:Create(SliderFlyout, TweenInfo.new(0.14, Enum.EasingStyle.Quart, Enum.EasingDirection.In), {
                Size = UDim2.fromOffset(0, 32)
            }):Play()
            task.delay(0.14, function()
                if SafeVis(SliderFlyout) and activeSliderRow == nil then SliderFlyout.Visible = false end
            end)
        end
        if activeSliderChevron then
            pcall(function()
                TweenService:Create(activeSliderChevron, TweenInfo.new(0.18, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
                    Rotation = 0,
                    ImageColor3 = Theme.TextMuted
                }):Play()
            end)
            activeSliderChevron = nil
        end
        if SafeVis(DimOverlay) and not SafeVis(ColorFlyout) and not SafeVis(KeybindFlyout) and not SafeVis(DropdownFlyout) then
            TweenService:Create(DimOverlay, TweenInfo.new(0.18, Enum.EasingStyle.Quart, Enum.EasingDirection.In), {
                BackgroundTransparency = 1
            }):Play()
            task.delay(0.18, function()
                if not SafeVis(ColorFlyout) and not SafeVis(BigPicker) and not SafeVis(SliderFlyout) and not SafeVis(KeybindFlyout) and not SafeVis(DropdownFlyout) and typeof(DimOverlay) == "Instance" then
                    DimOverlay.Visible = false
                end
            end)
        end
        sfDragging = false
        activeSliderRow = nil
        sfCallback = nil
    end

    CloseAllColorFlyouts = function()
        if SafeVis(BigPicker) then
            TweenService:Create(BigPicker, TweenInfo.new(0.14, Enum.EasingStyle.Quart, Enum.EasingDirection.In), {
                Size = UDim2.fromOffset(195, 0)
            }):Play()
            task.delay(0.14, function()
                if SafeVis(BigPicker) and activeRowAnchor == nil then BigPicker.Visible = false end
            end)
        end
        if SafeVis(ColorFlyout) then
            TweenService:Create(ColorFlyout, TweenInfo.new(0.14, Enum.EasingStyle.Quart, Enum.EasingDirection.In), {
                Size = UDim2.fromOffset(0, 32)
            }):Play()
            task.delay(0.14, function()
                if SafeVis(ColorFlyout) and activeRowAnchor == nil then ColorFlyout.Visible = false end
            end)
        end
        if SafeVis(DimOverlay) and not SafeVis(SliderFlyout) and not SafeVis(KeybindFlyout) and not SafeVis(DropdownFlyout) then
            TweenService:Create(DimOverlay, TweenInfo.new(0.18, Enum.EasingStyle.Quart, Enum.EasingDirection.In), {
                BackgroundTransparency = 1
            }):Play()
            task.delay(0.18, function()
                if not SafeVis(ColorFlyout) and not SafeVis(BigPicker) and not SafeVis(SliderFlyout) and not SafeVis(KeybindFlyout) and not SafeVis(DropdownFlyout) and typeof(DimOverlay) == "Instance" then
                    DimOverlay.Visible = false
                end
            end)
        end
        if activeChevronLabel then
            pcall(function()
                TweenService:Create(activeChevronLabel, TweenInfo.new(0.18, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
                    Rotation = 0,
                    ImageColor3 = Theme.TextMuted
                }):Play()
            end)
            activeChevronLabel = nil
        end
        isRainbowActive = false
        if SunIcon and typeof(SunIcon) == "Instance" then SunIcon.ImageColor3 = Theme.TextDim end
        activeCallback = nil
        activeVisualSync = nil
        activeRowAnchor = nil
    end

    CloseAllKeybindFlyouts = function()
        if keybindInputConn then keybindInputConn:Disconnect(); keybindInputConn = nil end
        if keybindMenuConn then keybindMenuConn:Disconnect(); keybindMenuConn = nil end
        if isKeybindListening then
            isKeybindListening = false
            UIState.Capturing = false
            _G.Nexara_IsCapturingKeybind = false
        end
        if SafeVis(KeybindFlyout) then
            TweenService:Create(KeybindFlyout, TweenInfo.new(0.14, Enum.EasingStyle.Quart, Enum.EasingDirection.In), {
                Size = UDim2.fromOffset(0, 32)
            }):Play()
            task.delay(0.14, function()
                if SafeVis(KeybindFlyout) and activeKeybindRow == nil then KeybindFlyout.Visible = false end
            end)
        end
        if SafeVis(DimOverlay) and not SafeVis(ColorFlyout) and not SafeVis(SliderFlyout) and not SafeVis(DropdownFlyout) then
            TweenService:Create(DimOverlay, TweenInfo.new(0.18, Enum.EasingStyle.Quart, Enum.EasingDirection.In), {
                BackgroundTransparency = 1
            }):Play()
            task.delay(0.18, function()
                if not SafeVis(ColorFlyout) and not SafeVis(BigPicker) and not SafeVis(SliderFlyout) and not SafeVis(KeybindFlyout) and not SafeVis(DropdownFlyout) and typeof(DimOverlay) == "Instance" then
                    DimOverlay.Visible = false
                end
            end)
        end
        if activeKeybindChevron then
            pcall(function()
                TweenService:Create(activeKeybindChevron, TweenInfo.new(0.18, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
                    Rotation = 0,
                    ImageColor3 = Theme.TextMuted
                }):Play()
            end)
            activeKeybindChevron = nil
        end
        activeKeybindCallback = nil
        activeKeybindRow = nil
        Theme._activeKeybindMobEntry = nil
        if KBStroke and typeof(KBStroke) == "Instance" then KBStroke.Color = Theme.CardStroke end
    end

    DD.CloseList = function()
        DD.IsOpen = false
        DD.Token = DD.Token + 1
        local myTok = DD.Token
        if DD.Arrow then
            TweenService:Create(DD.Arrow, TweenInfo.new(0.18, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
                Rotation = 0,
                TextColor3 = Theme.TextMuted
            }):Play()
        end
        if DBtnStroke and typeof(DBtnStroke) == "Instance" then
            DBtnStroke.Color = Theme.CardStroke
        end
        if SafeVis(DD.List) then
            TweenService:Create(DD.List, TweenInfo.new(0.14, Enum.EasingStyle.Quart, Enum.EasingDirection.In), {
                Size = UDim2.fromOffset(196, 0)
            }):Play()
            task.delay(0.14, function()
                if not DD.IsOpen and DD.Token == myTok and typeof(DD.List) == "Instance" then
                    DD.List.Visible = false
                end
            end)
        end
    end

    CloseAllDropdownFlyouts = function()
        if DD.CloseList then DD.CloseList() end
        if SafeVis(DropdownFlyout) then
            TweenService:Create(DropdownFlyout, TweenInfo.new(0.14, Enum.EasingStyle.Quart, Enum.EasingDirection.In), {
                Size = UDim2.fromOffset(0, 38)
            }):Play()
            task.delay(0.14, function()
                if SafeVis(DropdownFlyout) and activeDropdownRow == nil then DropdownFlyout.Visible = false end
            end)
        end
        if SafeVis(DimOverlay) and not SafeVis(ColorFlyout) and not SafeVis(SliderFlyout) and not SafeVis(KeybindFlyout) then
            TweenService:Create(DimOverlay, TweenInfo.new(0.18, Enum.EasingStyle.Quart, Enum.EasingDirection.In), {
                BackgroundTransparency = 1
            }):Play()
            task.delay(0.18, function()
                if not SafeVis(ColorFlyout) and not SafeVis(BigPicker) and not SafeVis(SliderFlyout) and not SafeVis(KeybindFlyout) and not SafeVis(DropdownFlyout) and typeof(DimOverlay) == "Instance" then
                    DimOverlay.Visible = false
                end
            end)
        end
        if activeDropdownChevron then
            pcall(function()
                TweenService:Create(activeDropdownChevron, TweenInfo.new(0.18, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
                    Rotation = 0,
                    ImageColor3 = Theme.TextMuted
                }):Play()
            end)
            activeDropdownChevron = nil
        end
        activeDropdownCallback = nil
        activeDropdownRow = nil
        if DBtnStroke and typeof(DBtnStroke) == "Instance" then DBtnStroke.Color = Theme.CardStroke end
    end

    Theme._closeAllFlyouts = function(keepPopups)
        if CloseAllColorFlyouts then CloseAllColorFlyouts() end
        if CloseAllSliderFlyouts then CloseAllSliderFlyouts() end
        if CloseAllKeybindFlyouts then CloseAllKeybindFlyouts() end
        if CloseAllDropdownFlyouts then CloseAllDropdownFlyouts() end
        if not keepPopups and Theme.CloseAllDropdownPopups then Theme.CloseAllDropdownPopups() end
        if Theme.CloseConfigFlyout then pcall(Theme.CloseConfigFlyout) end
    end

    local function IsPosInsideGui(pos, gui)
        if not SafeVis(gui) then return false end
        local absPos = gui.AbsolutePosition
        local absSize = gui.AbsoluteSize
        return pos.X >= absPos.X and pos.X <= (absPos.X + absSize.X)
           and pos.Y >= absPos.Y and pos.Y <= (absPos.Y + absSize.Y)
    end

    local function UpdateFlyoutPosition()
        if activeRowAnchor and activeRowAnchor.Parent then
            local rowX, rowY = Theme._toGuiLocal(activeRowAnchor.AbsolutePosition.X, activeRowAnchor.AbsolutePosition.Y)
            local rowW = activeRowAnchor.AbsoluteSize.X
            local bounds = Theme._getGuiBounds()
            local screenW = bounds.X
            local screenH = bounds.Y

            local flyoutW = 150
            local targetX = math.clamp(rowX + rowW + 10, 8, math.max(8, screenW - flyoutW - 8))
            local targetY = math.clamp(rowY - 2, 15, math.max(15, screenH - 45))
            ColorFlyout.Position = UDim2.fromOffset(targetX, targetY)

            local bigW = 195
            local bigH = 245
            local bigX = math.clamp(targetX, 8, math.max(8, screenW - bigW - 8))
            local bigY = targetY + 36
            if bigY + bigH > screenH - 12 then
                bigY = math.clamp(targetY - bigH - 6, 12, math.max(12, screenH - bigH - 12))
            end

            BigPicker.Position = UDim2.fromOffset(bigX, bigY)
        end
    end

    local function UpdateSliderFlyoutPosition()
        if activeSliderRow and activeSliderRow.Parent then
            local rowX, rowY = Theme._toGuiLocal(activeSliderRow.AbsolutePosition.X, activeSliderRow.AbsolutePosition.Y)
            local rowW = activeSliderRow.AbsoluteSize.X
            local rowH = activeSliderRow.AbsoluteSize.Y
            local bounds = Theme._getGuiBounds()
            local screenW = bounds.X
            local screenH = bounds.Y

            local flyoutW = 185
            local targetX = math.clamp(rowX + rowW + 10, 8, math.max(8, screenW - flyoutW - 8))
            local targetY = math.clamp(rowY + math.floor((rowH - 32) * 0.5), 28, math.max(28, screenH - 45))
            SliderFlyout.Position = UDim2.fromOffset(targetX, targetY)
        end
    end

    local function UpdateKeybindFlyoutPosition()
        if activeKeybindRow and activeKeybindRow.Parent then
            local rowX, rowY = Theme._toGuiLocal(activeKeybindRow.AbsolutePosition.X, activeKeybindRow.AbsolutePosition.Y)
            local rowW = activeKeybindRow.AbsoluteSize.X
            local bounds = Theme._getGuiBounds()
            local screenW = bounds.X
            local screenH = bounds.Y

            local flyoutW = 180
            local targetX = math.clamp(rowX + rowW + 10, 8, math.max(8, screenW - flyoutW - 8))
            local targetY = math.clamp(rowY - 2, 15, math.max(15, screenH - 45))
            KeybindFlyout.Position = UDim2.fromOffset(targetX, targetY)
        end
    end

    function DD.GetMetrics()
        local total = #(activeDropdownOptions or {})
        if total <= 0 then return 0, 0 end
        local visibleCount = math.min(total, 6)
        local contentH = (total * 32) + ((total - 1) * 4) + 10
        local listH = (visibleCount * 32) + ((visibleCount - 1) * 4) + 10
        return listH, contentH
    end

    local function UpdateDropdownFlyoutPosition()
        if activeDropdownRow and activeDropdownRow.Parent then
            local rowX, rowY = Theme._toGuiLocal(activeDropdownRow.AbsolutePosition.X, activeDropdownRow.AbsolutePosition.Y)
            local rowW = activeDropdownRow.AbsoluteSize.X
            local bounds = Theme._getGuiBounds()
            local screenW = bounds.X
            local screenH = bounds.Y

            local flyoutW = 196
            local flyoutH = 38
            local targetX = math.clamp(rowX + rowW + 10, 8, math.max(8, screenW - flyoutW - 8))
            local targetY = math.clamp(rowY - 4, 15, math.max(15, screenH - flyoutH - 12))
            DropdownFlyout.Position = UDim2.fromOffset(targetX, targetY)

            if DD.List then
                local listH = DD.GetMetrics()
                local listY = targetY + flyoutH + 4
                if listH > 0 and (listY + listH > screenH - 12) then
                    if targetY - listH - 4 >= 12 then
                        listY = targetY - listH - 4
                    else
                        listY = math.max(12, screenH - listH - 12)
                    end
                end
                DD.List.Position = UDim2.fromOffset(targetX, listY)
            end
        end
    end

    OpenSliderFlyout = function(anchorRow, chevronLbl, minVal, maxVal, initVal, unit, sliderTitle, callback)
        if SliderFlyout and SliderFlyout.Visible and activeSliderChevron == chevronLbl then
            CloseAllSliderFlyouts()
            return
        end

        if Theme._closeAllFlyouts then Theme._closeAllFlyouts() end

        activeSliderRow = anchorRow
        activeSliderChevron = chevronLbl
        sfCallback = callback
        sfMin = minVal or 0
        sfMax = maxVal or 100
        sfUnit = unit or ""
        SliderFlyoutTitle.Text = sliderTitle or "Amount"

        if chevronLbl then
            TweenService:Create(chevronLbl, TweenInfo.new(0.2, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
                Rotation = 90,
                ImageColor3 = Theme.Accent
            }):Play()
        end

        local initial = math.clamp(initVal or sfMin, sfMin, sfMax)
        local initialFrac = (sfMax > sfMin) and ((initial - sfMin) / (sfMax - sfMin)) or 0
        UpdateSliderFlyoutValue(initialFrac, false)

        UpdateSliderFlyoutPosition()

        DimOverlay.Visible = true
        TweenService:Create(DimOverlay, TweenInfo.new(0.2, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
            BackgroundTransparency = 0.55
        }):Play()

        ValueBadge.Visible = true
        SliderFlyout.Size = UDim2.fromOffset(0, 32)
        SliderFlyout.Visible = true
        TweenService:Create(SliderFlyout, TweenInfo.new(0.2, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
            Size = UDim2.fromOffset(185, 32)
        }):Play()
    end

    OpenColorFlyout = function(anchorRow, chevronLbl, initColor, callback, visualSync, sunSync)
        if ColorFlyout and ColorFlyout.Visible and activeRowAnchor == anchorRow then
            CloseAllColorFlyouts()
            return
        end

        if Theme._closeAllFlyouts then Theme._closeAllFlyouts() end

        activeRowAnchor = anchorRow
        activeChevronLabel = chevronLbl
        activeCallback = callback
        activeVisualSync = visualSync

        if chevronLbl then
            TweenService:Create(chevronLbl, TweenInfo.new(0.2, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
                Rotation = 90,
                ImageColor3 = Theme.Accent
            }):Play()
        end

        local rb = RainbowRows[anchorRow]
        isRainbowActive = (rb ~= nil)
        SunIcon.ImageColor3 = isRainbowActive and Theme.Accent or Theme.TextDim
        if rb then
            rb.sun = sunSync or rb.sun
            curH, curS, curV = rb.h, rb.s, rb.v
        elseif initColor then
            curH, curS, curV = initColor:ToHSV()
        end
        SvKnob.Position = UDim2.new(curS, 0, 1 - curV, 0)
        HueKnob.Position = UDim2.new(curH, 0, 0.5, 0)
        RecalculateColor(false)

        UpdateFlyoutPosition()

        DimOverlay.Visible = true
        TweenService:Create(DimOverlay, TweenInfo.new(0.2, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
            BackgroundTransparency = 0.55
        }):Play()

        ColorFlyout.Size = UDim2.fromOffset(0, 32)
        ColorFlyout.Visible = true
        TweenService:Create(ColorFlyout, TweenInfo.new(0.2, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
            Size = UDim2.fromOffset(150, 32)
        }):Play()
    end

    Theme._isMobilePlatform = function()
        return Config.PlatformMode == "Mobile"
    end

    Theme._syncMobileButtons = function()
        for _, entry in ipairs(Theme._mobileButtons or {}) do
            if entry.SyncVisibility then pcall(entry.SyncVisibility) end
            if entry.SyncState then pcall(entry.SyncState) end
        end
    end

    local function getContrastText(col)
        local lum = 0.299 * col.R + 0.587 * col.G + 0.114 * col.B
        return (lum > 0.62) and Color3.fromRGB(15, 17, 24) or Color3.fromRGB(255, 255, 255)
    end

    Theme._updateOpenUIPillVisual = function(isOn, instant)
        local p = Theme._openUIPill
        if not (p and p.Button) then return end
        local targetPos = isOn and UDim2.new(0.5, 2, 0, 2) or UDim2.new(0, 2, 0, 2)
        local indCol = isOn and Theme.Accent or Theme.Track
        local offCol = isOn and Theme.TextDim or Theme.Text
        local onCol = isOn and getContrastText(Theme.Accent) or Theme.TextDim
        local strokeCol = isOn and Theme.Accent or Theme.CardStroke
        if instant then
            p.Indicator.Position = targetPos
            p.Indicator.BackgroundColor3 = indCol
            p.OffLbl.TextColor3 = offCol
            p.OnLbl.TextColor3 = onCol
            p.Stroke.Color = strokeCol
        else
            TweenService:Create(p.Indicator, TweenInfo.new(0.18, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
                Position = targetPos,
                BackgroundColor3 = indCol
            }):Play()
            TweenService:Create(p.OffLbl, TweenInfo.new(0.15), { TextColor3 = offCol }):Play()
            TweenService:Create(p.OnLbl, TweenInfo.new(0.15), { TextColor3 = onCol }):Play()
            TweenService:Create(p.Stroke, TweenInfo.new(0.15), { Color = strokeCol }):Play()
        end
    end

    Theme._ensureOpenUIPill = function()
        local p = Theme._openUIPill
        if p and p.Button then return p end
        p = {}
        Theme._openUIPill = p

        local pill = Instance.new("TextButton")
        pill.Name = "OpenUIPill"
        pill.Size = UDim2.fromOffset(92, 22)
        pill.Position = UDim2.new(1, -98, 0.5, -11)
        pill.BackgroundColor3 = Theme.Input
        pill.BorderSizePixel = 0
        pill.Text = ""
        pill.AutoButtonColor = false
        pill.ZIndex = 952
        pill.Visible = false
        pill.Parent = KeybindFlyout
        p.Button = pill

        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(0, 4)
        corner.Parent = pill

        local stroke = Instance.new("UIStroke")
        stroke.Color = Theme.CardStroke
        stroke.Thickness = 1
        stroke.Parent = pill
        p.Stroke = stroke

        local indicator = Instance.new("Frame")
        indicator.Name = "Indicator"
        indicator.Size = UDim2.new(0.5, -4, 1, -4)
        indicator.Position = UDim2.new(0, 2, 0, 2)
        indicator.BackgroundColor3 = Theme.Track
        indicator.BorderSizePixel = 0
        indicator.ZIndex = 953
        indicator.Parent = pill
        p.Indicator = indicator

        local indCorner = Instance.new("UICorner")
        indCorner.CornerRadius = UDim.new(0, 3)
        indCorner.Parent = indicator

        local offLbl = Instance.new("TextLabel")
        offLbl.Name = "OffLabel"
        offLbl.Size = UDim2.new(0.5, 0, 1, 0)
        offLbl.Position = UDim2.new(0, 0, 0, 0)
        offLbl.BackgroundTransparency = 1
        offLbl.Text = "Off"
        offLbl.Font = Enum.Font.GothamMedium
        offLbl.TextSize = 11
        offLbl.TextColor3 = Theme.Text
        offLbl.ZIndex = 954
        offLbl.Parent = pill
        p.OffLbl = offLbl

        local onLbl = Instance.new("TextLabel")
        onLbl.Name = "OnLabel"
        onLbl.Size = UDim2.new(0.5, 0, 1, 0)
        onLbl.Position = UDim2.new(0.5, 0, 0, 0)
        onLbl.BackgroundTransparency = 1
        onLbl.Text = "On"
        onLbl.Font = Enum.Font.GothamMedium
        onLbl.TextSize = 11
        onLbl.TextColor3 = Theme.TextDim
        onLbl.ZIndex = 954
        onLbl.Parent = pill
        p.OnLbl = onLbl

        Theme.HookAccent(function()
            local curP = Theme._openUIPill
            if Theme._activeKeybindMobEntry and curP and SafeVis(curP.Button) then
                Theme._updateOpenUIPillVisual(Theme._activeKeybindMobEntry.isOpen(), true)
            end
        end)

        pill.MouseButton1Click:Connect(function()
            local entry = Theme._activeKeybindMobEntry
            if not entry then return end
            local nextOpen = not entry.isOpen()
            entry.setOpen(nextOpen)
            Theme._updateOpenUIPillVisual(nextOpen, false)
            ConfigSys.ScheduleAutoSave()
        end)
        return p
    end

    Theme._registerMobileBtn = function(mobCfg, getStateFn, setStateFn)
        if not mobCfg or not mobCfg.key then return nil end
        local openKey = mobCfg.key .. "UI"
        local xKey = mobCfg.key .. "X"
        local yKey = mobCfg.key .. "Y"
        local titleText = mobCfg.title or mobCfg.key
        local orderIdx = tonumber(mobCfg.order) or (#(Theme._mobileButtons or {}) + 1)

        local Btn = Instance.new("TextButton")
        Btn.Name = "MobileBtn_" .. mobCfg.key
        Btn.Size = UDim2.fromOffset(132, 34)
        Btn.BackgroundColor3 = Theme.Sidebar
        Btn.BackgroundTransparency = 0.08
        Btn.BorderSizePixel = 0
        Btn.Text = ""
        Btn.AutoButtonColor = false
        Btn.Active = true
        Btn.Visible = false
        Btn.ZIndex = 995
        Btn.Parent = ScreenGui

        local Corner = Instance.new("UICorner")
        Corner.CornerRadius = UDim.new(0, 10)
        Corner.Parent = Btn

        local Stroke = Instance.new("UIStroke")
        Stroke.Color = Theme.FlyoutStroke
        Stroke.Thickness = 1.4
        Stroke.Transparency = 0.2
        Stroke.Parent = Btn

        local Dot = Instance.new("Frame")
        Dot.Name = "StatusDot"
        Dot.Size = UDim2.fromOffset(8, 8)
        Dot.Position = UDim2.new(0, 11, 0.5, -4)
        Dot.BackgroundColor3 = Theme.TextMuted
        Dot.BorderSizePixel = 0
        Dot.ZIndex = 996
        Dot.Parent = Btn
        local DotCorner = Instance.new("UICorner")
        DotCorner.CornerRadius = UDim.new(1, 0)
        DotCorner.Parent = Dot

        local TitleLbl = Instance.new("TextLabel")
        TitleLbl.Name = "Title"
        TitleLbl.Size = UDim2.new(1, -58, 1, 0)
        TitleLbl.Position = UDim2.new(0, 24, 0, 0)
        TitleLbl.BackgroundTransparency = 1
        TitleLbl.Text = titleText
        TitleLbl.Font = Enum.Font.GothamMedium
        TitleLbl.TextSize = 11.5
        TitleLbl.TextColor3 = Theme.TextDim
        TitleLbl.TextXAlignment = Enum.TextXAlignment.Left
        TitleLbl.TextTruncate = Enum.TextTruncate.AtEnd
        TitleLbl.ZIndex = 996
        TitleLbl.Parent = Btn

        local StateLbl = Instance.new("TextLabel")
        StateLbl.Name = "State"
        StateLbl.Size = UDim2.fromOffset(28, 16)
        StateLbl.Position = UDim2.new(1, -35, 0.5, -8)
        StateLbl.BackgroundColor3 = Theme.Input
        StateLbl.BackgroundTransparency = 0.25
        StateLbl.BorderSizePixel = 0
        StateLbl.Text = "OFF"
        StateLbl.Font = Enum.Font.GothamBold
        StateLbl.TextSize = 9.5
        StateLbl.TextColor3 = Theme.TextMuted
        StateLbl.ZIndex = 996
        StateLbl.Parent = Btn
        local StateCorner = Instance.new("UICorner")
        StateCorner.CornerRadius = UDim.new(0, 4)
        StateCorner.Parent = StateLbl

        local function getBoundsSize()
            if ScreenGui and ScreenGui.AbsoluteSize.X > 0 and ScreenGui.AbsoluteSize.Y > 0 then
                return ScreenGui.AbsoluteSize
            end
            local cam = workspace.CurrentCamera
            return cam and cam.ViewportSize or Vector2.new(1280, 720)
        end

        local function applyClampPos()
            local bounds = getBoundsSize()
            local bw, bh = 132, 34
            local sx = tonumber(Config[xKey])
            local sy = tonumber(Config[yKey])
            local defX = math.max(8, bounds.X - bw - 16)
            local defY = math.clamp(96 + (orderIdx - 1) * 42, 48, math.max(48, bounds.Y - bh - 12))
            local px = math.clamp(sx or defX, 4, math.max(4, bounds.X - bw - 4))
            local py = math.clamp(sy or defY, 4, math.max(4, bounds.Y - bh - 4))
            Btn.Position = UDim2.fromOffset(math.floor(px + 0.5), math.floor(py + 0.5))
        end

        local function syncState()
            if not (Btn and Btn.Parent) then return end
            local active = (getStateFn() == true)
            Btn.BackgroundColor3 = active and Theme.Sidebar:Lerp(Theme.Accent, 0.14) or Theme.Sidebar
            Stroke.Color = active and Theme.Accent or Theme.FlyoutStroke
            Stroke.Transparency = active and 0.08 or 0.25
            Dot.BackgroundColor3 = active and Theme.Accent or Theme.TextMuted
            TitleLbl.TextColor3 = active and Theme.Text or Theme.TextDim
            StateLbl.Text = active and "ON" or "OFF"
            StateLbl.BackgroundColor3 = active and Theme.Accent or Theme.Input
            StateLbl.BackgroundTransparency = active and 0.12 or 0.25
            StateLbl.TextColor3 = active and getContrastText(Theme.Accent) or Theme.TextMuted
        end

        local function syncVisibility()
            if not (Btn and Btn.Parent) then return end
            local show = Theme._isMobilePlatform() and (Config[openKey] == true)
            if show then
                applyClampPos()
                syncState()
            end
            Btn.Visible = show
        end

        Theme.HookAccent(function()
            syncState()
        end)

        local dragging = false
        local dragMoved = false
        local dragInput = nil
        local dragStart = nil
        local startX, startY = 0, 0
        local lastTapClock = 0

        local function finishQuickInput(wasCancel)
            if not dragging then return end
            local moved = dragMoved
            dragging = false
            dragInput = nil
            if moved then
                local pos = Btn.AbsolutePosition
                Config[xKey] = math.floor(pos.X + 0.5)
                Config[yKey] = math.floor(pos.Y + 0.5)
                ConfigSys.ScheduleAutoSave()
            elseif not wasCancel then
                local now = os.clock()
                if (now - lastTapClock) >= 0.2 then
                    lastTapClock = now
                    setStateFn(not (getStateFn() == true))
                    syncState()
                end
            end
        end

        Btn.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                dragging = true
                dragMoved = false
                dragInput = input
                dragStart = input.Position
                local abs = Btn.AbsolutePosition
                startX, startY = abs.X, abs.Y
                input.Changed:Connect(function()
                    if input ~= dragInput then return end
                    if input.UserInputState == Enum.UserInputState.End then
                        finishQuickInput(false)
                    elseif input.UserInputState == Enum.UserInputState.Cancel then
                        finishQuickInput(true)
                    end
                end)
            end
        end)

        ConnectUI(UserInputService.InputChanged, function(input)
            if not dragging or Config.LockGUI then return end
            local isTouch = (input.UserInputType == Enum.UserInputType.Touch)
            if isTouch then
                if input ~= dragInput then return end
            elseif input.UserInputType ~= Enum.UserInputType.MouseMovement then
                return
            end
            local delta = input.Position - dragStart
            local thresh = isTouch and 14 or 6
            if not dragMoved and delta.Magnitude >= thresh then
                dragMoved = true
            end
            if dragMoved then
                local bounds = getBoundsSize()
                local bw, bh = Btn.AbsoluteSize.X, Btn.AbsoluteSize.Y
                local nx = math.clamp(math.floor(startX + delta.X + 0.5), 4, math.max(4, math.floor(bounds.X - bw - 4)))
                local ny = math.clamp(math.floor(startY + delta.Y + 0.5), 4, math.max(4, math.floor(bounds.Y - bh - 4)))
                Btn.Position = UDim2.fromOffset(nx, ny)
            end
        end)

        ConnectUI(UserInputService.InputEnded, function(input)
            if not dragging then return end
            if input.UserInputType == Enum.UserInputType.Touch then
                if dragInput and dragInput.UserInputType == Enum.UserInputType.Touch and input ~= dragInput then return end
            elseif input.UserInputType ~= Enum.UserInputType.MouseButton1 then
                return
            end
            finishQuickInput(input.UserInputState == Enum.UserInputState.Cancel)
        end)

        local entry = {
            Button = Btn,
            SyncState = syncState,
            SyncVisibility = syncVisibility,
            isOpen = function() return Config[openKey] == true end,
            setOpen = function(v)
                Config[openKey] = (v == true)
                syncVisibility()
            end,
        }
        table.insert(Theme._mobileButtons, entry)
        syncVisibility()
        return entry
    end

    OpenKeybindFlyout = function(anchorRow, chevronLbl, currentKey, callback, mobEntry)
        if KeybindFlyout and KeybindFlyout.Visible and activeKeybindChevron == chevronLbl then
            CloseAllKeybindFlyouts()
            return
        end

        if Theme._closeAllFlyouts then Theme._closeAllFlyouts() end

        activeKeybindRow = anchorRow
        activeKeybindChevron = chevronLbl
        activeKeybindCallback = callback
        activeCurrentKey = currentKey
        Theme._activeKeybindMobEntry = mobEntry

        local showMobileOpenUI = Theme._isMobilePlatform() and mobEntry ~= nil
        if showMobileOpenUI then
            local p = Theme._ensureOpenUIPill()
            KeybindFlyoutTitle.Text = "Open UI"
            KeybindBtn.Visible = false
            p.Button.Visible = true
            Theme._updateOpenUIPillVisual(mobEntry.isOpen(), true)
        else
            KeybindFlyoutTitle.Text = "Keybind"
            KeybindBtn.Visible = true
            if Theme._openUIPill and Theme._openUIPill.Button then
                Theme._openUIPill.Button.Visible = false
            end
            KeybindBtn.Text = "[" .. FormatKeyName(currentKey) .. "]"
            KeybindBtn.TextColor3 = Theme.Text
        end
        KBStroke.Color = Theme.CardStroke

        if chevronLbl then
            TweenService:Create(chevronLbl, TweenInfo.new(0.2, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
                Rotation = 90,
                ImageColor3 = Theme.Accent
            }):Play()
        end

        UpdateKeybindFlyoutPosition()

        DimOverlay.Visible = true
        TweenService:Create(DimOverlay, TweenInfo.new(0.2, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
            BackgroundTransparency = 0.55
        }):Play()

        KeybindFlyout.Size = UDim2.fromOffset(0, 32)
        KeybindFlyout.Visible = true
        TweenService:Create(KeybindFlyout, TweenInfo.new(0.2, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
            Size = UDim2.fromOffset(180, 32)
        }):Play()
    end

    KeybindBtn.MouseButton1Click:Connect(function()
        if Theme._isMobilePlatform() and Theme._activeKeybindMobEntry then return end
        if isKeybindListening then return end
        isKeybindListening = true
        UIState.Capturing = true
        _G.Nexara_IsCapturingKeybind = true
        KeybindBtn.Text = "[...]"
        KeybindBtn.TextColor3 = Color3.fromRGB(255, 210, 80)
        TweenService:Create(KBStroke, TweenInfo.new(0.18), { Color = Theme.Accent }):Play()

        if keybindInputConn then keybindInputConn:Disconnect(); keybindInputConn = nil end
        if keybindMenuConn then keybindMenuConn:Disconnect(); keybindMenuConn = nil end

        local function finishListen()
            if keybindInputConn then keybindInputConn:Disconnect(); keybindInputConn = nil end
            if keybindMenuConn then keybindMenuConn:Disconnect(); keybindMenuConn = nil end
            -- Defer clearing capture flags so UserInputService handlers on this same Escape press do not immediately close the flyout or trigger binds
            task.defer(function()
                isKeybindListening = false
                UIState.Capturing = false
                _G.Nexara_IsCapturingKeybind = false
            end)
        end

        local function clearToNone()
            if not isKeybindListening then return end
            activeCurrentKey = nil
            KeybindBtn.Text = "[None]"
            KeybindBtn.TextColor3 = Theme.Text
            TweenService:Create(KBStroke, TweenInfo.new(0.18), { Color = Theme.CardStroke }):Play()
            finishListen()
            if activeKeybindCallback then pcall(activeKeybindCallback, nil) end
            ConfigSys.ScheduleAutoSave()
        end

        keybindMenuConn = ConnectUI(game:GetService("GuiService").MenuOpened, clearToNone)

        keybindInputConn = ConnectUI(UserInputService.InputBegan, function(input, gpe)
            if input.UserInputType == Enum.UserInputType.Keyboard then
                local keyCode = input.KeyCode
                if keyCode == Enum.KeyCode.Escape or keyCode == Enum.KeyCode.Backspace or keyCode == Enum.KeyCode.Delete then
                    clearToNone()
                    return
                elseif keyCode ~= Enum.KeyCode.Unknown then
                    activeCurrentKey = keyCode
                    KeybindBtn.Text = "[" .. keyCode.Name .. "]"
                    KeybindBtn.TextColor3 = Theme.Text
                    TweenService:Create(KBStroke, TweenInfo.new(0.18), { Color = Theme.CardStroke }):Play()
                    finishListen()
                    if activeKeybindCallback then pcall(activeKeybindCallback, keyCode) end
                    ConfigSys.ScheduleAutoSave()
                    return
                end
            elseif input.UserInputType == Enum.UserInputType.MouseButton3 then
                activeCurrentKey = Enum.UserInputType.MouseButton3
                KeybindBtn.Text = "[MB3]"
                KeybindBtn.TextColor3 = Theme.Text
                TweenService:Create(KBStroke, TweenInfo.new(0.18), { Color = Theme.CardStroke }):Play()
                finishListen()
                if activeKeybindCallback then pcall(activeKeybindCallback, Enum.UserInputType.MouseButton3) end
                ConfigSys.ScheduleAutoSave()
                return
            end
        end)
    end)

    DD.Rebuild = function()
        for _, ch in ipairs(DD.Holder:GetChildren()) do
            if ch:IsA("TextButton") then
                ch:Destroy()
            end
        end
        local _, contentH = DD.GetMetrics()
        DD.Holder.CanvasSize = UDim2.new(0, 0, 0, contentH)
        DD.Holder.ScrollingEnabled = (#(activeDropdownOptions or {}) > 6)

        for i, opt in ipairs(activeDropdownOptions or {}) do
            local optStr = tostring(opt)
            local isSel = (optStr == tostring(activeDropdownCurrent))

            local OptBtn = Instance.new("TextButton")
            OptBtn.Name = "Option_" .. optStr
            OptBtn.Size = UDim2.new(1, 0, 0, 32)
            OptBtn.BackgroundColor3 = isSel and Theme.Accent or Theme.Input
            OptBtn.BackgroundTransparency = isSel and 0.82 or 0.35
            OptBtn.BorderSizePixel = 0
            OptBtn.AutoButtonColor = false
            OptBtn.LayoutOrder = i
            OptBtn.Font = isSel and Enum.Font.GothamBold or Enum.Font.Gotham
            OptBtn.Text = optStr
            OptBtn.TextSize = 12.5
            OptBtn.TextColor3 = isSel and Theme.Text or Theme.TextDim
            OptBtn.TextXAlignment = Enum.TextXAlignment.Left
            OptBtn.ZIndex = 982
            OptBtn.Parent = DD.Holder
            if Theme.SetTextWeight then
                Theme.SetTextWeight(OptBtn, isSel and "Bold" or "Regular")
            end

            local OptCorner = Instance.new("UICorner")
            OptCorner.CornerRadius = UDim.new(0, 5)
            OptCorner.Parent = OptBtn

            local OptPad = Instance.new("UIPadding")
            OptPad.PaddingLeft = UDim.new(0, 14)
            OptPad.PaddingRight = UDim.new(0, 10)
            OptPad.Parent = OptBtn

            local OptStroke = Instance.new("UIStroke")
            OptStroke.Color = isSel and Theme.Accent or Theme.CardStroke
            OptStroke.Thickness = 1
            OptStroke.Transparency = isSel and 0.25 or 0.65
            OptStroke.Parent = OptBtn

            local SelPill = Instance.new("Frame")
            SelPill.Name = "SelPill"
            SelPill.Size = UDim2.fromOffset(3, 16)
            SelPill.Position = UDim2.new(0, -9, 0.5, -8)
            SelPill.BackgroundColor3 = Theme.Accent
            SelPill.BorderSizePixel = 0
            SelPill.Visible = isSel
            SelPill.ZIndex = 983
            SelPill.Parent = OptBtn

            local PillCorner = Instance.new("UICorner")
            PillCorner.CornerRadius = UDim.new(1, 0)
            PillCorner.Parent = SelPill

            OptBtn.MouseEnter:Connect(function()
                if tostring(activeDropdownCurrent) ~= optStr then
                    TweenService:Create(OptBtn, TweenInfo.new(0.12), {
                        BackgroundTransparency = 0.15
                    }):Play()
                end
            end)
            OptBtn.MouseLeave:Connect(function()
                if tostring(activeDropdownCurrent) ~= optStr then
                    TweenService:Create(OptBtn, TweenInfo.new(0.12), {
                        BackgroundTransparency = 0.35
                    }):Play()
                end
            end)

            OptBtn.MouseButton1Click:Connect(function()
                activeDropdownCurrent = opt
                DropdownBtn.Text = optStr
                DropdownBtn.BackgroundColor3 = Theme.Accent:Lerp(Theme.Input, 0.6)
                TweenService:Create(DropdownBtn, TweenInfo.new(0.2, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
                    BackgroundColor3 = Theme.Input
                }):Play()

                DD.Rebuild()
                if activeDropdownCallback then
                    pcall(activeDropdownCallback, opt)
                end
                if DD.CloseList then DD.CloseList() end
            end)
        end
    end

    DD.ToggleList = function(forceState)
        if not activeDropdownOptions or #activeDropdownOptions == 0 then return end
        local wantOpen = (forceState ~= nil) and forceState or (not DD.IsOpen)
        if not wantOpen then
            DD.CloseList()
            return
        end

        DD.IsOpen = true
        DD.Token = DD.Token + 1
        DD.Rebuild()
        UpdateDropdownFlyoutPosition()

        local listH = DD.GetMetrics()
        DD.List.Size = UDim2.fromOffset(196, 0)
        DD.List.Visible = true
        TweenService:Create(DD.List, TweenInfo.new(0.2, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
            Size = UDim2.fromOffset(196, listH)
        }):Play()

        if DD.Arrow then
            TweenService:Create(DD.Arrow, TweenInfo.new(0.2, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
                Rotation = 180,
                TextColor3 = Theme.Accent
            }):Play()
        end
        if DBtnStroke and typeof(DBtnStroke) == "Instance" then
            TweenService:Create(DBtnStroke, TweenInfo.new(0.15), { Color = Theme.Accent }):Play()
        end
    end

    OpenDropdownFlyout = function(anchorRow, chevronLbl, options, currentOption, titleText, callback)
        if DropdownFlyout and DropdownFlyout.Visible and activeDropdownChevron == chevronLbl then
            CloseAllDropdownFlyouts()
            return
        end

        if Theme._closeAllFlyouts then Theme._closeAllFlyouts() end

        activeDropdownRow = anchorRow
        activeDropdownChevron = chevronLbl
        activeDropdownCallback = callback
        activeDropdownOptions = options or {}
        activeDropdownCurrent = currentOption or (options and options[1]) or "None"

        DropdownFlyoutTitle.Text = titleText or "Mode"
        DropdownBtn.Text = tostring(activeDropdownCurrent)
        DBtnStroke.Color = Theme.CardStroke
        if DD.Arrow then
            DD.Arrow.Rotation = 0
            DD.Arrow.TextColor3 = Theme.TextMuted
        end
        DD.Rebuild()

        if chevronLbl then
            TweenService:Create(chevronLbl, TweenInfo.new(0.2, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
                Rotation = 90,
                ImageColor3 = Theme.Accent
            }):Play()
        end

        UpdateDropdownFlyoutPosition()

        DimOverlay.Visible = true
        TweenService:Create(DimOverlay, TweenInfo.new(0.2, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
            BackgroundTransparency = 0.55
        }):Play()

        DropdownFlyout.Size = UDim2.fromOffset(0, 38)
        DropdownFlyout.Visible = true
        TweenService:Create(DropdownFlyout, TweenInfo.new(0.2, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
            Size = UDim2.fromOffset(196, 38)
        }):Play()
    end

    DropdownBtn.MouseEnter:Connect(function()
        TweenService:Create(DBtnStroke, TweenInfo.new(0.15), { Color = Theme.Accent }):Play()
    end)
    DropdownBtn.MouseLeave:Connect(function()
        if not DD.IsOpen then
            TweenService:Create(DBtnStroke, TweenInfo.new(0.15), { Color = Theme.CardStroke }):Play()
        end
    end)

    do
        local function handleDropdownBtnToggle()
            local now = os.clock()
            if now - DD.LastToggle < 0.04 then return end
            DD.LastToggle = now
            DD.ToggleList()
        end
        DropdownBtn.MouseButton1Click:Connect(handleDropdownBtnToggle)
        DropdownFlyout.MouseButton1Click:Connect(handleDropdownBtnToggle)
    end

    local function HandleSliderFlyoutInput(input)
        local trackX = SFTrack.AbsolutePosition.X
        local trackW = SFTrack.AbsoluteSize.X
        if trackW > 0 then
            local frac = (input.Position.X - trackX) / trackW
            UpdateSliderFlyoutValue(frac, true)
        end
    end

    SFHitBox.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            sfDragging = true
            HandleSliderFlyoutInput(input)
            TweenService:Create(SFKnob, TweenInfo.new(0.12, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
                Size = UDim2.fromOffset(15, 15)
            }):Play()
        end
    end)

    SFHitBox.MouseEnter:Connect(function()
        ValueBadge.Visible = true
        TweenService:Create(SFKnob, TweenInfo.new(0.15, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
            Size = UDim2.fromOffset(14, 14)
        }):Play()
    end)

    SFHitBox.MouseLeave:Connect(function()
        if not sfDragging then
            TweenService:Create(SFKnob, TweenInfo.new(0.15, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
                Size = UDim2.fromOffset(12, 12)
            }):Play()
        end
    end)

    OpenBigPickerDirectly = function()
        if BigPicker and not BigPicker.Visible then
            SvKnob.Position = UDim2.new(curS, 0, 1 - curV, 0)
            HueKnob.Position = UDim2.new(curH, 0, 0.5, 0)
            RecalculateColor(false)

            UpdateFlyoutPosition()
            BigPicker.Size = UDim2.fromOffset(195, 0)
            BigPicker.Visible = true
            TweenService:Create(BigPicker, TweenInfo.new(0.24, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
                Size = UDim2.fromOffset(195, 245)
            }):Play()
        end
    end

    ColorDotBtn.MouseButton1Click:Connect(function()
        if BigPicker.Visible then
            TweenService:Create(BigPicker, TweenInfo.new(0.14, Enum.EasingStyle.Quart, Enum.EasingDirection.In), {
                Size = UDim2.fromOffset(195, 0)
            }):Play()
            task.delay(0.14, function() BigPicker.Visible = false end)
            return
        end

        SvKnob.Position = UDim2.new(curS, 0, 1 - curV, 0)
        HueKnob.Position = UDim2.new(curH, 0, 0.5, 0)
        RecalculateColor(false)

        UpdateFlyoutPosition()
        BigPicker.Size = UDim2.fromOffset(195, 0)
        BigPicker.Visible = true
        TweenService:Create(BigPicker, TweenInfo.new(0.24, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
            Size = UDim2.fromOffset(195, 245)
        }):Play()
    end)

    CopyHexBtn.MouseButton1Click:Connect(function()
        if setclipboard then
            setclipboard(HexBox.Text)
        end
        CopyIcon.ImageColor3 = Theme.Success
        task.delay(0.5, function()
            CopyIcon.ImageColor3 = Theme.TextDim
        end)
    end)

    SunBtn.MouseButton1Click:Connect(function()
        local nowOn = not (activeRowAnchor and RainbowRows[activeRowAnchor] ~= nil)
        isRainbowActive = nowOn
        SunIcon.ImageColor3 = isRainbowActive and Theme.Accent or Theme.TextDim
        if activeRowAnchor then
            SetRowRainbow(activeRowAnchor, nowOn, Color3.fromHSV(curH, curS, curV), activeCallback, activeVisualSync, nil)
        end
        if not nowOn then ConfigSys.ScheduleAutoSave() end
    end)

    local function UpdateSv(x, y)
        local absPos = SvBox.AbsolutePosition
        local absSize = SvBox.AbsoluteSize
        if absSize.X <= 0 or absSize.Y <= 0 then return end
        local s = math.clamp((x - absPos.X) / absSize.X, 0, 1)
        local v = 1 - math.clamp((y - absPos.Y) / absSize.Y, 0, 1)
        curS = s
        curV = v
        if activeRowAnchor and RainbowRows[activeRowAnchor] then
            RainbowRows[activeRowAnchor].s = s
            RainbowRows[activeRowAnchor].v = v
        end
        SvKnob.Position = UDim2.new(s, 0, 1 - v, 0)
        RecalculateColor(true)
    end

    SvBox.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            draggingSv = true
            UpdateSv(input.Position.X, input.Position.Y)
        end
    end)

    local function UpdateHue(x)
        local absPos = HueBar.AbsolutePosition
        local absSize = HueBar.AbsoluteSize
        if absSize.X <= 0 then return end
        local h = math.clamp((x - absPos.X) / absSize.X, 0, 1)
        curH = h
        if activeRowAnchor and RainbowRows[activeRowAnchor] then
            SetRowRainbow(activeRowAnchor, false, nil, nil, nil, nil)
            isRainbowActive = false
            SunIcon.ImageColor3 = Theme.TextDim
        end
        HueKnob.Position = UDim2.new(h, 0, 0.5, 0)
        RecalculateColor(true)
    end

    HueBar.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            draggingHue = true
            UpdateHue(input.Position.X)
        end
    end)

    DimOverlay.MouseButton1Click:Connect(function()
        if Theme._closeAllFlyouts then Theme._closeAllFlyouts() end
    end)

    ConnectUI(UserInputService.InputBegan, function(input, gpe)
        if input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode == Enum.KeyCode.Escape then
            if not isKeybindListening then
                if Theme._closeAllFlyouts then Theme._closeAllFlyouts() end
            end
            return
        end

        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            local hasPopups = Theme.HasOpenDropdownPopup and Theme.HasOpenDropdownPopup()
            local anyOpen = SafeVis(ColorFlyout)
                         or SafeVis(BigPicker)
                         or SafeVis(SliderFlyout)
                         or SafeVis(KeybindFlyout)
                         or SafeVis(DropdownFlyout)
                         or SafeVis(DD.List)
                         or hasPopups

            if anyOpen then
                local pos = input.Position
                local inBig = SafeVis(BigPicker) and IsPosInsideGui(pos, BigPicker)
                local inColor = SafeVis(ColorFlyout) and IsPosInsideGui(pos, ColorFlyout)
                local inSlider = SafeVis(SliderFlyout) and IsPosInsideGui(pos, SliderFlyout)
                local inKeybind = SafeVis(KeybindFlyout) and IsPosInsideGui(pos, KeybindFlyout)
                local inDropdown = (SafeVis(DropdownFlyout) and IsPosInsideGui(pos, DropdownFlyout))
                                or (SafeVis(DD.List) and IsPosInsideGui(pos, DD.List))
                local inPopup = hasPopups and Theme.IsPosInsideOpenDropdownPopup(pos)

                local inChevron = false
                if activeChevronLabel and activeChevronLabel.Parent and IsPosInsideGui(pos, activeChevronLabel.Parent) then
                    inChevron = true
                elseif activeSliderChevron and activeSliderChevron.Parent and IsPosInsideGui(pos, activeSliderChevron.Parent) then
                    inChevron = true
                elseif activeKeybindChevron and activeKeybindChevron.Parent and IsPosInsideGui(pos, activeKeybindChevron.Parent) then
                    inChevron = true
                elseif activeDropdownChevron and activeDropdownChevron.Parent and IsPosInsideGui(pos, activeDropdownChevron.Parent) then
                    inChevron = true
                end

                if not inBig and not inColor and not inSlider and not inKeybind and not inDropdown and not inPopup and not inChevron then
                    if Theme._closeAllFlyouts then Theme._closeAllFlyouts() end
                end
            end
        end
    end)

    ConnectUI(UserInputService.InputChanged, function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
            if sfDragging then
                HandleSliderFlyoutInput(input)
            elseif draggingSv then
                UpdateSv(input.Position.X, input.Position.Y)
            elseif draggingHue then
                UpdateHue(input.Position.X)
            end
        end
    end)

    ConnectUI(UserInputService.InputEnded, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            if sfDragging then
                sfDragging = false
                TweenService:Create(SFKnob, TweenInfo.new(0.12, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
                    Size = UDim2.fromOffset(12, 12)
                }):Play()
            end
            draggingSv = false
            draggingHue = false
        end
    end)

    HexBox.FocusLost:Connect(function(enterPressed)
        local txt = HexBox.Text:gsub("#", "")
        if #txt == 6 then
            local r = tonumber(txt:sub(1, 2), 16)
            local g = tonumber(txt:sub(3, 4), 16)
            local b = tonumber(txt:sub(5, 6), 16)
            if r and g and b then
                local col = Color3.fromRGB(r, g, b)
                curH, curS, curV = col:ToHSV()
                if activeRowAnchor and RainbowRows[activeRowAnchor] then
                    SetRowRainbow(activeRowAnchor, false, nil, nil, nil, nil)
                    isRainbowActive = false
                    SunIcon.ImageColor3 = Theme.TextDim
                end
                SvKnob.Position = UDim2.new(curS, 0, 1 - curV, 0)
                HueKnob.Position = UDim2.new(curH, 0, 0.5, 0)
                RecalculateColor(true)
            end
        end
    end)
    end

    local AccordionTabs = {}
    local Pages = {}
    local CurrentActivePage = nil

    local activeTweens = {}
    local currentTransitionId = 0

    local function SwitchToPage(pageName, parentName, subName)
        if Theme._closeAllFlyouts then pcall(Theme._closeAllFlyouts) end

        local targetGroup = Pages[pageName]
        if not targetGroup then return end
        if targetGroup == CurrentActivePage and targetGroup.Visible then
            return
        end

        currentTransitionId = currentTransitionId + 1
        local myTransitionId = currentTransitionId
        CurrentActivePage = targetGroup

        for _, tw in ipairs(activeTweens) do
            pcall(function() tw:Cancel() end)
        end
        activeTweens = {}

        for name, p in pairs(Pages) do
            if p ~= targetGroup then
                p.Visible = false
            end
        end

        local pageScroll = targetGroup:FindFirstChild("PageScroll")
        if pageScroll then
            pageScroll.CanvasPosition = Vector2.new(0, 0)
        end
        task.defer(Theme._refreshScaledLayouts)

        BreadcrumbLabel.TextTransparency = 0.75
        local rawBc = subName and (parentName .. "  >  " .. subName) or parentName
        BreadcrumbLabel:SetAttribute("Nexara_OrigEN", rawBc)
        BreadcrumbLabel.Text = Theme.TrText and Theme.TrText(rawBc, Config.UI_Language) or rawBc
        local bcTween = TweenService:Create(BreadcrumbLabel, TweenInfo.new(0.38, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
            TextTransparency = 0
        })
        table.insert(activeTweens, bcTween)
        bcTween:Play()

        targetGroup.Position = UDim2.new(0, 0, 0, 10)
        targetGroup.Visible = true

        VideoFadeOverlay.BackgroundTransparency = 0
        VideoFadeOverlay.Visible = true

        local fadeTween = TweenService:Create(VideoFadeOverlay, TweenInfo.new(0.42, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
            BackgroundTransparency = 1
        })
        local slideTween = TweenService:Create(targetGroup, TweenInfo.new(0.36, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
            Position = UDim2.new(0, 0, 0, 0)
        })
        table.insert(activeTweens, fadeTween)
        table.insert(activeTweens, slideTween)
        fadeTween:Play()
        slideTween:Play()

        task.delay(0.42, function()
            if myTransitionId == currentTransitionId then
                VideoFadeOverlay.Visible = false
            end
        end)
    end

    -- VOIDGUI migration bridge: the original callbacks are kept, while all controls
    -- are rendered by the user's VOIDGUI library.
    local BitUI = _G.BitUI
    if not BitUI and type(getgenv) == "function" then
        local g = getgenv()
        BitUI = g and g.BitUI
    end
    if not BitUI then
        local voidSource = nil
        if type(isfile) == "function" and type(readfile) == "function" then
            for _, p in ipairs({"VOIDGUI_Library.lua", "Nexara Studio/Ui/VOIDGUI_Library.lua", "Nexara/Ui/VOIDGUI_Library.lua"}) do
                local ok, exists = pcall(isfile, p)
                if ok and exists then
                    local rok, data = pcall(readfile, p)
                    if rok and type(data) == "string" and #data > 1000 then voidSource = data break end
                end
            end
        end
        if voidSource and type(loadstring) == "function" then
            local fn = loadstring(voidSource)
            if type(fn) == "function" then BitUI = fn() end
        end
    end
    if not BitUI and type(game) == "userdata" then
        local ok, remoteSource = pcall(function()
            return game:HttpGet("https://raw.githubusercontent.com/ZeroHUBXD/VOID-HUB/main/Nexara-VOIDGUI/VOIDGUI_Library.lua")
        end)
        if ok and type(remoteSource) == "string" and #remoteSource > 1000 and type(loadstring) == "function" then
            local fn = loadstring(remoteSource)
            if type(fn) == "function" then BitUI = fn() end
        end
    end
    if not BitUI or type(BitUI.CreateWindow) ~= "function" then
        error("VOIDGUI_Library.lua was not found or could not be loaded", 0)
    end
    local voidWin = BitUI:CreateWindow({
        Title = "NEXARA",
        SubTitle = "VOID EDITION",
        Size = UDim2.new(0, 720, 0, 485),
        ToggleKey = Config.MenuToggleKey or Enum.KeyCode.RightControl,
        Logo = (BitUI.Settings and BitUI.Settings.CustomLogoUrl) or nil
    })
    local WindowObj = { VoidWindow = voidWin, Tabs = {}, Modules = {} }
    local currentTab = nil
    local function safeName(s) return tostring(s or "Tab"):gsub("[^%w_]+", "_") end
    local function ensureTab(pageKey, title, icon)
        local t = WindowObj.Tabs[pageKey]
        if t then return t end
        local page = voidWin:CreateTab({Title = title or pageKey, IconId = icon})
        t = { Page = page, Title = title or pageKey }
        WindowObj.Tabs[pageKey] = t
        return t
    end
    local unpackArgs = table.unpack or unpack
    local function makeControl(box, method, ...)
        local args = { ... }
        local ok, result = pcall(function()
            return box[method](box, unpackArgs(args))
        end)
        return ok and result or { Set=function() end, Get=function() return nil end }
    end
    local function bridgeModule(box, module)
        local M = {}
        function M:AddCheckbox(label, initial, color, onToggle, onColor)
            local c = makeControl(box, "AddToggle", label, nil, initial == true, onToggle)
            if onColor and color then pcall(onColor, color) end
            return c
        end
        function M:AddSlider(label, minv, maxv, initial, suffix, cb)
            return makeControl(box, "AddSlider", label, minv, maxv, initial, suffix, cb)
        end
        function M:AddDropdown(label, opts, initial, cb)
            return makeControl(box, "AddDropdown", label, opts, initial, cb)
        end
        function M:AddColorRow(label, color, cb)
            return makeControl(box, "AddColorPickerRow", label, color, cb)
        end
        function M:AddLabel(text)
            return makeControl(box, "AddActionRow", text, "", nil, function() end)
        end
        function M:AddInput(label, placeholder, initial, cb)
            return makeControl(box, "AddInput", label, placeholder, initial, cb)
        end
        function M:AddButton(label, cb)
            return makeControl(box, "AddActionRow", label, "", nil, cb)
        end
        function M:AddButtonRow(a, b)
            if type(a) == "table" then self:AddButton(a.Text or a.Title or "Action", a.Callback or a.OnClick) end
            if type(b) == "table" then self:AddButton(b.Text or b.Title or "Action", b.Callback or b.OnClick) end
        end
        function M:AddSegmented(label, options, defaultIdx, cb)
            local def = type(defaultIdx) == "number" and options[defaultIdx] or defaultIdx
            return makeControl(box, "AddModeSelector", label, options, def, cb)
        end
        function M:AddKeybind(label, key, cb)
            return makeControl(box, "AddInput", label, "Key", tostring(key or "None"), cb)
        end
        function M:AddPresetGrid(...) return makeControl(box, "AddLabel", "Presets") end
        function M:AddCheckboxWithSlider(label, enabled, minv, maxv, value, suffix, sliderName, cb)
            local tog = self:AddCheckbox(label, enabled, nil, cb)
            local sl = self:AddSlider(sliderName or "Value", minv, maxv, value, suffix, function(v) if cb then cb(v) end end)
            return { Set=function(v,silent) if tog and tog.Set then tog.Set(v, silent) end end, SetSlider=function(v,silent) if sl and sl.Set then sl.Set(v, silent) end end, Get=function() return tog and tog.Get and tog.Get() end }
        end
        function M:AddCheckboxWithDropdown(label, enabled, options, selected, cb, dropcb, dropName)
            local tog = self:AddCheckbox(label, enabled, nil, cb)
            local dd = self:AddDropdown(dropName or "Mode", options, selected, dropcb)
            return { Set=function(v,silent) if tog and tog.Set then tog.Set(v, silent) end end, SetOption=function(v,silent) if dd and dd.Set then dd.Set(v, silent) end end, Get=function() return tog and tog.Get and tog.Get() end }
        end
        function M:AddCheckboxWithKeybind(label, enabled, key, cb)
            local tog = self:AddCheckbox(label, enabled, nil, cb)
            local kb = self:AddKeybind("Keybind", key, function(v) if cb then cb(v) end end)
            return { Set=function(v,silent) if tog and tog.Set then tog.Set(v, silent) end end, SetKey=function(v,silent) if kb and kb.Set then kb.Set(v, silent) end end, Get=function() return tog and tog.Get and tog.Get() end }
        end
        return M
    end
    function WindowObj:CreateAccordionTab(title, icon, subtabs)
        local first = title
        if subtabs and #subtabs > 0 then first = title .. " - " .. subtabs[1] end
        local t = ensureTab(first, first, icon)
        if subtabs then for i=2,#subtabs do ensureTab(title .. " - " .. subtabs[i], title .. " - " .. subtabs[i], icon) end end
        currentTab = t
        local tabButton = t.Page.Button
        local tabIcon = tabButton and (tabButton:FindFirstChild("TabIcon", true) or tabButton:FindFirstChildOfClass("ImageLabel")) or {}
        local tabTitle = tabButton and (tabButton:FindFirstChild("TabName", true) or tabButton:FindFirstChildOfClass("TextLabel")) or {Text=title}
        return { Title=tabTitle, Icon=tabIcon, Indicator={Visible=false}, Btn=tabButton or Instance.new("TextButton"), SubButtons={}, ToggleAccordion=function() end }
    end
    function WindowObj:CreateModule(pageKey, side, title, desc)
        local t = ensureTab(pageKey, pageKey)
        local key = pageKey .. "|" .. tostring(side) .. "|" .. tostring(title)
        if self.Modules[key] then return self.Modules[key] end
        local box = t.Page:CreateGroupBox((tostring(side):lower()=="right" and "Right" or "Left"), title, nil, nil)
        local m = bridgeModule(box, self)
        self.Modules[key] = m
        return m
    end
    local PlayerESPTab = WindowObj:CreateAccordionTab("Player ESP", "rbxassetid://10723346959", { "Survivor", "Killer" })
    local W = {}

    local SurvESP = WindowObj:CreateModule("Player ESP_Survivor", "Left", "Survivor ESP", "")
    W.sEn = SurvESP:AddCheckbox("Enabled", Config.ESP_SurvivorEnabled, nil, function(v)
        Config.ESP_SurvivorEnabled = v
    end)
    W.sBox = SurvESP:AddCheckbox("Boxes", Config.ESP_SurvivorBoxes, Config.Color_SurvivorBox or Color3.fromRGB(80, 255, 120),
        function(v) Config.ESP_SurvivorBoxes = v end,
        function(c) Config.Color_SurvivorBox = c end
    )
    W.sNames = SurvESP:AddCheckbox("Name", Config.ESP_SurvivorNames, Config.Color_SurvivorNames or Color3.fromRGB(80, 255, 120),
        function(v)
            Config.ESP_SurvivorNames = v
        end,
        function(c)
            Config.Color_SurvivorNames = c
        end
    )
    W.sDist = SurvESP:AddCheckbox("Distance", Config.ESP_SurvivorDistance, Config.Color_SurvivorDistance or Config.Color_SurvivorNames or Color3.fromRGB(80, 255, 120),
        function(v)
            Config.ESP_SurvivorDistance = v
        end,
        function(c)
            Config.Color_SurvivorDistance = c
        end
    )
    W.sStatus = SurvESP:AddCheckbox("Status", Config.ESP_SurvivorStatus, nil, function(v)
        Config.ESP_SurvivorStatus = v
    end)

    local SurvSkel = WindowObj:CreateModule("Player ESP_Survivor", "Left", "Skeleton", "")
    W.sSkel = SurvSkel:AddCheckbox("Enabled", Config.ESP_SurvivorSkeleton, nil, function(v)
        Config.ESP_SurvivorSkeleton = v
    end)
    W.sSkelTh = SurvSkel:AddSlider("Thickness", 1, 4, math.floor(Config.SurvivorSkeletonThickness or 1), "", function(v)
        Config.SurvivorSkeletonThickness = v
    end)
    W.sSkelDist = SurvSkel:AddSlider("Max Distance", 50, 500, math.floor(Config.SkeletonMaxDistance or 180), " studs", function(v)
        Config.SkeletonMaxDistance = v
    end)
    W.sSkelCol = SurvSkel:AddColorRow("Color", Config.Color_SurvivorSkeleton or Color3.fromRGB(255, 255, 255), function(c)
        Config.Color_SurvivorSkeleton = c
    end)

    local SurvAura = WindowObj:CreateModule("Player ESP_Survivor", "Right", "Chams", "")
    W.sChams = SurvAura:AddCheckbox("Enabled", Config.ESP_SurvivorChams, nil, function(v) Config.ESP_SurvivorChams = v end)
    W.sChamsCol = SurvAura:AddColorRow("Color", Config.Color_SurvivorChams or Color3.fromRGB(255, 255, 255), function(c) Config.Color_SurvivorChams = c end)
    W.sChamsFill = SurvAura:AddSlider("Fill Opacity", 0, 100, math.floor(Config.SurvivorChamsFill or 0), "%", function(v) Config.SurvivorChamsFill = v end)

    local SurvCooldown = WindowObj:CreateModule("Player ESP_Survivor", "Right", "Cooldowns", "")
    W.sSkills = SurvCooldown:AddCheckbox("Cooldowns", Config.ESP_SurvivorSkills or Config.ESP_SurvivorCooldown, nil, function(v)
        Config.ESP_SurvivorSkills = v
        Config.ESP_SurvivorCooldown = v
    end)
    W.sItemIcon = SurvCooldown:AddCheckbox("Item Icon", Config.ESP_SurvivorItemIcon == true, nil, function(v)
        Config.ESP_SurvivorItemIcon = (v == true)
    end)
    ConfigSys.KeyedWidgets.ESP_SurvivorItemIcon = W.sItemIcon

    local KillerESP = WindowObj:CreateModule("Player ESP_Killer", "Left", "Killer ESP", "")
    W.kEn = KillerESP:AddCheckbox("Enabled", Config.ESP_KillerEnabled, nil, function(v) Config.ESP_KillerEnabled = v end)
    W.kNames = KillerESP:AddCheckbox("Name", Config.ESP_KillerNames, Config.Color_KillerNames or Color3.fromRGB(255, 60, 60),
        function(v) Config.ESP_KillerNames = v end,
        function(c) Config.Color_KillerNames = c end
    )
    W.kKillerName = KillerESP:AddCheckbox("Name Killer", Config.ESP_NameKiller, Config.Color_NameKiller or Config.Color_KillerNames or Color3.fromRGB(255, 60, 60),
        function(v) Config.ESP_NameKiller = v end,
        function(c) Config.Color_NameKiller = c end
    )
    W.kDist = KillerESP:AddCheckbox("Distance", Config.ESP_KillerDistance, Config.Color_KillerDistance or Config.Color_KillerNames or Color3.fromRGB(255, 60, 60),
        function(v) Config.ESP_KillerDistance = v end,
        function(c) Config.Color_KillerDistance = c end
    )
    W.kStatus = KillerESP:AddCheckbox("Status", Config.ESP_KillerStatus, Config.Color_KillerStatus or Color3.fromRGB(255, 60, 60),
        function(v) Config.ESP_KillerStatus = v end,
        function(c) Config.Color_KillerStatus = c end
    )

    local KillerSkel = WindowObj:CreateModule("Player ESP_Killer", "Left", "Skeleton", "")
    W.kSkel = KillerSkel:AddCheckbox("Enabled", Config.ESP_KillerSkeleton, nil, function(v) Config.ESP_KillerSkeleton = v end)
    W.kSkelTh = KillerSkel:AddSlider("Thickness", 1, 4, math.floor(Config.KillerSkeletonThickness or 1), "", function(v) Config.KillerSkeletonThickness = v end)
    W.kSkelDist = KillerSkel:AddSlider("Max Distance", 50, 500, math.floor(Config.SkeletonMaxDistance or 180), " studs", function(v) Config.SkeletonMaxDistance = v end)
    W.kSkelCol = KillerSkel:AddColorRow("Color", Config.Color_KillerSkeleton or Color3.fromRGB(255, 60, 140), function(c) Config.Color_KillerSkeleton = c end)

    local KillerAura = WindowObj:CreateModule("Player ESP_Killer", "Right", "Chams", "")
    W.kChams = KillerAura:AddCheckbox("Enabled", Config.ESP_KillerChams, nil, function(v) Config.ESP_KillerChams = v end)
    W.kChamsCol = KillerAura:AddColorRow("Color", Config.Color_KillerChams or Color3.fromRGB(255, 60, 60), function(c) Config.Color_KillerChams = c end)
    W.kChamsFill = KillerAura:AddSlider("Fill Opacity", 0, 100, math.floor(Config.KillerChamsFill or 0), "%", function(v) Config.KillerChamsFill = v end)

    local KillerSkills = WindowObj:CreateModule("Player ESP_Killer", "Right", "Skills & Alerts", "")
    W.kMask = KillerSkills:AddCheckbox("Mask Alert", Config.Alert_MaskChange, nil, function(v)
        Config.Alert_MaskChange = v
    end)
    W.kSkills = KillerSkills:AddCheckbox("Skill Cooldowns", Config.ESP_KillerSkills, Config.Color_KillerSkills or Color3.fromRGB(80, 220, 255),
        function(v) Config.ESP_KillerSkills = v end,
        function(c) Config.Color_KillerSkills = c end
    )
    W.kIconSz = KillerSkills:AddSlider("Icon Size", 12, 32, Config.TopKillerSkillSize or 16, "", function(v) Config.TopKillerSkillSize = v end)

    local KillerEffects = WindowObj:CreateModule("Player ESP_Killer", "Right", "Effects", "")
    W.kRedStain = KillerEffects:AddCheckbox("Custom Red Stain", Config.CustomRedStain, Config.Color_CustomRedStain or Color3.fromRGB(130, 120, 255),
        function(v)
            Config.CustomRedStain = v
            if ApplyCustomRedStainNow then pcall(ApplyCustomRedStainNow) end
        end,
        function(c)
            Config.Color_CustomRedStain = c
            if ApplyCustomRedStainNow then pcall(ApplyCustomRedStainNow) end
        end
    )

    table.insert(ConfigSys.SyncHandlers, function()
        W.sEn.Set(Config.ESP_SurvivorEnabled == true, true)
        W.sBox.Set(Config.ESP_SurvivorBoxes == true, true); W.sBox.SetColor(Config.Color_SurvivorBox)
        W.sChams.Set(Config.ESP_SurvivorChams == true, true)
        W.sChamsCol.Set(Config.Color_SurvivorChams)
        W.sChamsFill.Set(math.floor(Config.SurvivorChamsFill or 0), true)
        W.sNames.Set(Config.ESP_SurvivorNames == true, true); W.sNames.SetColor(Config.Color_SurvivorNames)
        W.sDist.Set(Config.ESP_SurvivorDistance == true, true); W.sDist.SetColor(Config.Color_SurvivorDistance)
        W.sStatus.Set(Config.ESP_SurvivorStatus == true, true)
        W.sSkel.Set(Config.ESP_SurvivorSkeleton == true, true)
        W.sSkelTh.Set(Config.SurvivorSkeletonThickness or 1, true)
        W.sSkelDist.Set(Config.SkeletonMaxDistance or 180, true)
        W.sSkelCol.Set(Config.Color_SurvivorSkeleton)
        W.sSkills.Set((Config.ESP_SurvivorSkills == true or Config.ESP_SurvivorCooldown == true), true)
        if W.sItemIcon then W.sItemIcon.Set(Config.ESP_SurvivorItemIcon == true, true) end
        Config.ESP_SurvivorPerks = false
        W.kEn.Set(Config.ESP_KillerEnabled == true, true)
        W.kNames.Set(Config.ESP_KillerNames == true, true); W.kNames.SetColor(Config.Color_KillerNames)
        W.kKillerName.Set(Config.ESP_NameKiller == true, true); W.kKillerName.SetColor(Config.Color_NameKiller or Config.Color_KillerNames)
        W.kDist.Set(Config.ESP_KillerDistance == true, true); W.kDist.SetColor(Config.Color_KillerDistance)
        W.kStatus.Set(Config.ESP_KillerStatus == true, true); W.kStatus.SetColor(Config.Color_KillerStatus)
        Config.ESP_KillerBoxes = false
        W.kSkel.Set(Config.ESP_KillerSkeleton == true, true)
        W.kSkelTh.Set(Config.KillerSkeletonThickness or 1, true)
        W.kSkelDist.Set(Config.SkeletonMaxDistance or 180, true)
        W.kSkelCol.Set(Config.Color_KillerSkeleton)
        W.kChams.Set(Config.ESP_KillerChams == true, true)
        W.kChamsCol.Set(Config.Color_KillerChams)
        W.kChamsFill.Set(math.floor(Config.KillerChamsFill or 0), true)
        W.kMask.Set(Config.Alert_MaskChange == true, true)
        W.kSkills.Set(Config.ESP_KillerSkills == true, true); W.kSkills.SetColor(Config.Color_KillerSkills)
        Config.ESP_KillerPerks = false
        W.kIconSz.Set(Config.TopKillerSkillSize or 16, true)
        W.kRedStain.Set(Config.CustomRedStain == true, true); W.kRedStain.SetColor(Config.Color_CustomRedStain or Color3.fromRGB(130, 120, 255))
    end)

    end

    do
    local ObjectsESPTab = WindowObj:CreateAccordionTab("Objects ESP", "rbxassetid://10709782497")
    local W = {}
    local GenModule = WindowObj:CreateModule("Objects ESP", "Left", "Generators", "")
    W.genEn = GenModule:AddCheckbox("Enabled", Config.ESP_Generators, Config.Color_Generators or Color3.fromRGB(0, 240, 255),
        function(v) Config.ESP_Generators = v end,
        function(c) Config.Color_Generators = c end
    )
    W.genName = GenModule:AddCheckbox("Name", Config.ESP_GenName, nil, function(v)
        Config.ESP_GenName = v
        Config.ESP_GenDetails = Config.ESP_GenName or Config.ESP_GenDistance or Config.ESP_GenProgress
    end)
    W.genDist = GenModule:AddCheckbox("Distance", Config.ESP_GenDistance, nil, function(v)
        Config.ESP_GenDistance = v
        Config.ESP_GenDetails = Config.ESP_GenName or Config.ESP_GenDistance or Config.ESP_GenProgress
    end)
    W.genProg = GenModule:AddCheckbox("Progress", Config.ESP_GenProgress, nil, function(v)
        Config.ESP_GenProgress = v
        Config.ESP_GenDetails = Config.ESP_GenName or Config.ESP_GenDistance or Config.ESP_GenProgress
    end)
    W.genChams = GenModule:AddCheckbox("Chams", Config.ESP_GenChams, Config.Color_GenChams or Config.Color_GenAura or Color3.fromRGB(0, 240, 255),
        function(v) Config.ESP_GenChams = v end,
        function(c)
            Config.Color_GenChams = c
            Config.Color_GenAura = c
        end
    )

    local GateModule = WindowObj:CreateModule("Objects ESP", "Left", "Exit Gates", "")
    W.gateName = GateModule:AddCheckbox("Name", Config.ESP_ExitGateNames ~= nil and Config.ESP_ExitGateNames or Config.ESP_ExitGates, Config.Color_ExitGates or Color3.fromRGB(50, 255, 120),
        function(v)
            Config.ESP_ExitGateNames = v
            Config.ESP_ExitGates = (Config.ESP_ExitGateNames == true or Config.ESP_ExitGateDistance == true)
        end,
        function(c) Config.Color_ExitGates = c end
    )
    W.gateDist = GateModule:AddCheckbox("Distance", Config.ESP_ExitGateDistance, Config.Color_ExitGates or Color3.fromRGB(50, 255, 120),
        function(v)
            Config.ESP_ExitGateDistance = v
            Config.ESP_ExitGates = (Config.ESP_ExitGateNames == true or Config.ESP_ExitGateDistance == true)
        end,
        function(c) Config.Color_ExitGates = c end
    )

    local PumpkinModule = WindowObj:CreateModule("Objects ESP", "Left", "Pumpkins (Event)", "")
    W.pmpChams = PumpkinModule:AddCheckbox("Chams", Config.ESP_PumpkinAura, Config.Color_PumpkinAura or Color3.fromRGB(255, 130, 20),
        function(v) Config.ESP_PumpkinAura = v end,
        function(c)
            Config.Color_PumpkinAura = c
            if PumpkinAuras then
                for _, hl in pairs(PumpkinAuras) do
                    pcall(function()
                        hl.FillColor = c
                        hl.OutlineColor = c
                    end)
                end
            end
        end
    )
    W.pmpName = PumpkinModule:AddCheckbox("Name", Config.ESP_PumpkinNames ~= nil and Config.ESP_PumpkinNames or Config.ESP_Pumpkins, Config.Color_PumpkinNames or Color3.fromRGB(255, 130, 20),
        function(v)
            Config.ESP_PumpkinNames = v
            Config.ESP_Pumpkins = (Config.ESP_PumpkinNames == true or Config.ESP_PumpkinDistance == true)
        end,
        function(c) Config.Color_PumpkinNames = c end
    )
    W.pmpDist = PumpkinModule:AddCheckbox("Distance", Config.ESP_PumpkinDistance, Config.Color_PumpkinDistance or Config.Color_PumpkinNames or Color3.fromRGB(255, 130, 20),
        function(v)
            Config.ESP_PumpkinDistance = v
            Config.ESP_Pumpkins = (Config.ESP_PumpkinNames == true or Config.ESP_PumpkinDistance == true)
        end,
        function(c) Config.Color_PumpkinDistance = c end
    )
    W.pmpTr = PumpkinModule:AddCheckbox("Tracers", Config.ESP_PumpkinTracer, Config.Color_PumpkinTracer or Color3.fromRGB(255, 130, 20),
        function(v) Config.ESP_PumpkinTracer = v end,
        function(c) Config.Color_PumpkinTracer = c end
    )
    W.pmpMax = PumpkinModule:AddSlider("Max Distance", 50, 3000, Config.PumpkinMaxDist or 3000, " studs", function(v)
        Config.PumpkinMaxDist = v
    end)

    local PalletModule = WindowObj:CreateModule("Objects ESP", "Right", "Pallets & Vaults", "")
    W.palAura = PalletModule:AddCheckbox("Pallet Chams", Config.ESP_PalletAura, Config.Color_PalletAura or Color3.fromRGB(255, 205, 90),
        function(v) Config.ESP_PalletAura = v end,
        function(c) Config.Color_PalletAura = c end
    )
    W.palName = PalletModule:AddCheckbox("Pallet Name", Config.ESP_PalletNames ~= nil and Config.ESP_PalletNames or Config.ESP_Pallets, Config.Color_PalletNames or Color3.fromRGB(255, 180, 50),
        function(v)
            Config.ESP_PalletNames = v
            Config.ESP_Pallets = (Config.ESP_PalletNames == true or Config.ESP_PalletDistance == true)
        end,
        function(c) Config.Color_PalletNames = c end
    )
    W.palDist = PalletModule:AddCheckbox("Pallet Distance", Config.ESP_PalletDistance, Config.Color_PalletNames or Color3.fromRGB(255, 180, 50),
        function(v)
            Config.ESP_PalletDistance = v
            Config.ESP_Pallets = (Config.ESP_PalletNames == true or Config.ESP_PalletDistance == true)
        end,
        function(c) Config.Color_PalletNames = c end
    )
    W.palMax = PalletModule:AddSlider("Pallet Max Distance", 20, 600, math.clamp(Config.PalletMaxDist or 250, 20, 600), " studs", function(v)
        Config.PalletMaxDist = v
    end)
    W.winAura = PalletModule:AddCheckbox("Window Chams", Config.ESP_WindowAura or Config.ESP_WindowChams, Config.Color_WindowAura or Color3.fromRGB(60, 200, 240),
        function(v)
            Config.ESP_WindowAura = v
            Config.ESP_WindowChams = v
        end,
        function(c) Config.Color_WindowAura = c end
    )
    W.winName = PalletModule:AddCheckbox("Window Name", Config.ESP_WindowNames ~= nil and Config.ESP_WindowNames or Config.ESP_Windows, Config.Color_WindowNames or Config.Color_Windows or Color3.fromRGB(80, 210, 255),
        function(v)
            Config.ESP_WindowNames = v
            Config.ESP_Windows = (Config.ESP_WindowNames == true or Config.ESP_WindowDistance == true)
        end,
        function(c)
            Config.Color_WindowNames = c
            Config.Color_Windows = c
        end
    )
    W.winDist = PalletModule:AddCheckbox("Window Distance", Config.ESP_WindowDistance, Config.Color_WindowNames or Config.Color_Windows or Color3.fromRGB(80, 210, 255),
        function(v)
            Config.ESP_WindowDistance = v
            Config.ESP_Windows = (Config.ESP_WindowNames == true or Config.ESP_WindowDistance == true)
        end,
        function(c)
            Config.Color_WindowNames = c
            Config.Color_Windows = c
        end
    )
    W.winMax = PalletModule:AddSlider("Window Max Distance", 20, 600, math.clamp(Config.WindowMaxDist or 250, 20, 600), " studs", function(v)
        Config.WindowMaxDist = v
    end)

    local TrapModule = WindowObj:CreateModule("Objects ESP", "Right", "Traps & Hazards", "")
    local function syncBearTrapState()
        Config.ESP_BearTraps = (Config.ESP_BearTrapChams == true or Config.ESP_BearTrapNames == true or Config.ESP_BearTrapDistance == true)
        Config.ESP_Traps = Config.ESP_BearTraps
    end
    W.btChams = TrapModule:AddCheckbox("Bear Trap Chams", Config.ESP_BearTrapChams ~= nil and Config.ESP_BearTrapChams or Config.ESP_BearTraps, Config.Color_BearTraps or Config.Color_Traps or Color3.fromRGB(255, 65, 65),
        function(v)
            Config.ESP_BearTrapChams = v
            syncBearTrapState()
        end,
        function(c)
            Config.Color_BearTraps = c
            Config.Color_Traps = c
        end
    )
    W.btName = TrapModule:AddCheckbox("Bear Trap Name", Config.ESP_BearTrapNames ~= nil and Config.ESP_BearTrapNames or Config.ESP_BearTraps, Config.Color_BearTraps or Config.Color_Traps or Color3.fromRGB(255, 65, 65),
        function(v)
            Config.ESP_BearTrapNames = v
            syncBearTrapState()
        end,
        function(c)
            Config.Color_BearTraps = c
            Config.Color_Traps = c
        end
    )
    W.btDist = TrapModule:AddCheckbox("Bear Trap Distance", Config.ESP_BearTrapDistance, Config.Color_BearTraps or Config.Color_Traps or Color3.fromRGB(255, 65, 65),
        function(v)
            Config.ESP_BearTrapDistance = v
            syncBearTrapState()
        end,
        function(c)
            Config.Color_BearTraps = c
            Config.Color_Traps = c
        end
    )
    W.btMax = TrapModule:AddSlider("Bear Trap Max Distance", 50, 2500, Config.BearTrapMaxDist or 1000, " studs", function(v)
        Config.BearTrapMaxDist = v
    end)
    local function syncZombieState()
        Config.ESP_Zombies = (Config.ESP_ZombieChams == true or Config.ESP_ZombieNames == true or Config.ESP_ZombieDistance == true)
    end
    W.zmChams = TrapModule:AddCheckbox("Zombie Chams", Config.ESP_ZombieChams ~= nil and Config.ESP_ZombieChams or Config.ESP_Zombies, Config.Color_Zombies or Color3.fromRGB(165, 90, 255),
        function(v)
            Config.ESP_ZombieChams = v
            syncZombieState()
        end,
        function(c) Config.Color_Zombies = c end
    )
    W.zmName = TrapModule:AddCheckbox("Zombie Name", Config.ESP_ZombieNames ~= nil and Config.ESP_ZombieNames or Config.ESP_Zombies, Config.Color_Zombies or Color3.fromRGB(165, 90, 255),
        function(v)
            Config.ESP_ZombieNames = v
            syncZombieState()
        end,
        function(c) Config.Color_Zombies = c end
    )
    W.zmDist = TrapModule:AddCheckbox("Zombie Distance", Config.ESP_ZombieDistance, Config.Color_Zombies or Color3.fromRGB(165, 90, 255),
        function(v)
            Config.ESP_ZombieDistance = v
            syncZombieState()
        end,
        function(c) Config.Color_Zombies = c end
    )
    W.zmMax = TrapModule:AddSlider("Zombie Max Distance", 50, 2500, Config.ZombieMaxDist or 1000, " studs", function(v)
        Config.ZombieMaxDist = v
    end)

    table.insert(ConfigSys.SyncHandlers, function()
        W.genEn.Set(Config.ESP_Generators == true, true); W.genEn.SetColor(Config.Color_Generators)
        W.genName.Set(Config.ESP_GenName == true, true)
        W.genDist.Set(Config.ESP_GenDistance == true, true)
        W.genProg.Set(Config.ESP_GenProgress == true, true)
        W.genChams.Set(Config.ESP_GenChams == true, true); W.genChams.SetColor(Config.Color_GenChams or Config.Color_GenAura)
        W.gateName.Set((Config.ESP_ExitGateNames == true or (Config.ESP_ExitGateNames == nil and Config.ESP_ExitGates == true)), true); W.gateName.SetColor(Config.Color_ExitGates)
        W.gateDist.Set(Config.ESP_ExitGateDistance == true, true); W.gateDist.SetColor(Config.Color_ExitGates)
        W.pmpChams.Set(Config.ESP_PumpkinAura == true, true); W.pmpChams.SetColor(Config.Color_PumpkinAura)
        W.pmpName.Set((Config.ESP_PumpkinNames == true or (Config.ESP_PumpkinNames == nil and Config.ESP_Pumpkins == true)), true); W.pmpName.SetColor(Config.Color_PumpkinNames)
        W.pmpDist.Set(Config.ESP_PumpkinDistance == true, true); W.pmpDist.SetColor(Config.Color_PumpkinDistance)
        W.pmpTr.Set(Config.ESP_PumpkinTracer == true, true); W.pmpTr.SetColor(Config.Color_PumpkinTracer)
        W.pmpMax.Set(Config.PumpkinMaxDist or 3000, true)
        W.palAura.Set(Config.ESP_PalletAura == true, true); W.palAura.SetColor(Config.Color_PalletAura)
        W.palName.Set((Config.ESP_PalletNames == true or (Config.ESP_PalletNames == nil and Config.ESP_Pallets == true)), true); W.palName.SetColor(Config.Color_PalletNames)
        W.palDist.Set(Config.ESP_PalletDistance == true, true); W.palDist.SetColor(Config.Color_PalletNames)
        W.palMax.Set(math.clamp(Config.PalletMaxDist or 250, 20, 600), true)
        W.winAura.Set((Config.ESP_WindowAura == true or Config.ESP_WindowChams == true), true); W.winAura.SetColor(Config.Color_WindowAura)
        W.winName.Set((Config.ESP_WindowNames == true or (Config.ESP_WindowNames == nil and Config.ESP_Windows == true)), true); W.winName.SetColor(Config.Color_WindowNames)
        W.winDist.Set(Config.ESP_WindowDistance == true, true); W.winDist.SetColor(Config.Color_WindowNames)
        W.winMax.Set(math.clamp(Config.WindowMaxDist or 250, 20, 600), true)
        W.btChams.Set((Config.ESP_BearTrapChams == true or (Config.ESP_BearTrapChams == nil and Config.ESP_BearTraps == true)), true); W.btChams.SetColor(Config.Color_BearTraps)
        W.btName.Set((Config.ESP_BearTrapNames == true or (Config.ESP_BearTrapNames == nil and Config.ESP_BearTraps == true)), true); W.btName.SetColor(Config.Color_BearTraps)
        W.btDist.Set(Config.ESP_BearTrapDistance == true, true); W.btDist.SetColor(Config.Color_BearTraps)
        W.btMax.Set(Config.BearTrapMaxDist or 1000, true)
        W.zmChams.Set((Config.ESP_ZombieChams == true or (Config.ESP_ZombieChams == nil and Config.ESP_Zombies == true)), true); W.zmChams.SetColor(Config.Color_Zombies)
        W.zmName.Set((Config.ESP_ZombieNames == true or (Config.ESP_ZombieNames == nil and Config.ESP_Zombies == true)), true); W.zmName.SetColor(Config.Color_Zombies)
        W.zmDist.Set(Config.ESP_ZombieDistance == true, true); W.zmDist.SetColor(Config.Color_Zombies)
        W.zmMax.Set(Config.ZombieMaxDist or 1000, true)
    end)

    end

    do
    local MiscTab = WindowObj:CreateAccordionTab("Miscellaneous", "rbxassetid://7743872758", { "General", "Custom Camera", "Players", "Killer", "Lightings", "World Custom", "Cosmetics" })
    local W = {}

    local PlayerCam = WindowObj:CreateModule("Miscellaneous_General", "Left", "Camera", "")
    W.fov = PlayerCam:AddCheckboxWithSlider("Field of View", Config.CustomFOVEnabled or Config.CustomFOV, 70, 120, math.floor(Config.FOVValue or Config.FOV or 90), "°", "Amount",
        function(v)
            Config.CustomFOV = v
            Config.CustomFOVEnabled = v
            if not v then
                pcall(function() workspace.CurrentCamera.FieldOfView = 70 end)
            else
                pcall(function() workspace.CurrentCamera.FieldOfView = Config.FOVValue or Config.FOV or 90 end)
            end
        end,
        function(v)
            Config.FOVValue = v
            Config.FOV = v
            if Config.CustomFOV or Config.CustomFOVEnabled then
                pcall(function() workspace.CurrentCamera.FieldOfView = v end)
            end
        end
    )
    W.stretched = PlayerCam:AddCheckboxWithSlider("Stretched Screen", Config.StretchedEnabled, 100, 200, math.floor(Config.StretchedAmount or 133), "%", "Stretch",
        function(v)
            Config.StretchedEnabled = v
            if ctx and ctx.SyncCameraStretch then
                pcall(ctx.SyncCameraStretch)
            elseif not v and ctx and ctx.RestoreCameraStretch then
                pcall(ctx.RestoreCameraStretch)
            end
        end,
        function(v)
            Config.StretchedAmount = v
            if ctx and ctx.SyncCameraStretch then
                pcall(ctx.SyncCameraStretch)
            elseif Config.StretchedEnabled and ctx and ctx.ApplyCameraStretch then
                pcall(ctx.ApplyCameraStretch)
            end
        end
    )

    local LobbyMod = WindowObj:CreateModule("Miscellaneous_General", "Right", "Lobby", "")
    W.kReveal = LobbyMod:AddCheckbox("Killer Reveal Popup", Config.Alert_KillerReveal ~= false, nil, function(v)
        Config.Alert_KillerReveal = (v == true)
        if v and _G.Nexara_SyncKillerReveal then
            pcall(_G.Nexara_SyncKillerReveal, true)
        elseif not v and _G.Nexara_HideKillerReveal then
            pcall(_G.Nexara_HideKillerReveal)
        end
    end)

    local GeneralColMod = WindowObj:CreateModule("Miscellaneous_General", "Right", "Collision", "")
    W.noKCol = GeneralColMod:AddCheckbox("No Killer Collision", Config.NoKillerCollision == true, nil, function(v)
        Config.NoKillerCollision = (v == true)
        if _G.Nexara_SyncNoKillerCollision then
            pcall(_G.Nexara_SyncNoKillerCollision, not v)
        end
    end)


    do
        local CC_PRESETS = {
            ["DBD Movement"] = { dist = 10, x = 0,  y = 24, z = 0, lag = 78, lockDist = true, wallClip = true },
            ["DBD Classic"]  = { dist = 11, x = 14, y = 16, z = 0, lag = 60, lockDist = true, wallClip = true },
            ["DBD Wide"]     = { dist = 14, x = 0,  y = 26, z = 0, lag = 70, lockDist = true, wallClip = true },
            ["DBD Close"]    = { dist = 8,  x = 10, y = 18, z = 0, lag = 85, lockDist = true, wallClip = true },
        }
        local function syncCustomCamSliders()
            if W.ccDist then W.ccDist.Set(math.floor(Config.CustomCam_Distance or 10), true) end
            if W.ccLag then W.ccLag.Set(math.floor(Config.CustomCam_Lag or 78), true) end
            if W.ccX then W.ccX.Set(math.floor(Config.CustomCam_OffsetX or 0), true) end
            if W.ccY then W.ccY.Set(math.floor(Config.CustomCam_OffsetY or 24), true) end
            if W.ccZ then W.ccZ.Set(math.floor(Config.CustomCam_OffsetZ or 0), true) end
            if W.ccLockDist then W.ccLockDist.Set(Config.CustomCam_LockDist ~= false, true) end
            if W.ccWallClip then W.ccWallClip.Set(Config.CustomCam_WallClip ~= false, true) end
        end
        local function markCustomPreset()
            if Config.CustomCam_Preset ~= "Custom" then
                Config.CustomCam_Preset = "Custom"
                if W.ccPreset then W.ccPreset.Set("Custom", true) end
            end
        end
        local function applyCustomCamPreset(name, silentDrop)
            local p = CC_PRESETS[name]
            Config.CustomCam_Preset = name
            if p then
                Config.CustomCam_Distance = p.dist
                Config.CustomCam_Lag = p.lag
                Config.CustomCam_OffsetX = p.x
                Config.CustomCam_OffsetY = p.y
                Config.CustomCam_OffsetZ = p.z
                Config.CustomCam_LockDist = p.lockDist
                Config.CustomCam_WallClip = p.wallClip
                syncCustomCamSliders()
            end
            if not silentDrop and W.ccPreset then W.ccPreset.Set(name, true) end
        end

        local CCMainMod = WindowObj:CreateModule("Miscellaneous_Custom Camera", "Left", "Custom Camera", "")
        W.ccEn = CCMainMod:AddCheckbox("Enabled", Config.CustomCam_Enabled, nil, function(v)
            Config.CustomCam_Enabled = (v == true)
            if not v and ctx and ctx.ResetCustomCamera then pcall(ctx.ResetCustomCamera) end
        end)
        W.ccPreset = CCMainMod:AddDropdown("Camera Preset", { "DBD Movement", "DBD Classic", "DBD Wide", "DBD Close", "Custom" }, Config.CustomCam_Preset or "DBD Movement", function(opt)
            applyCustomCamPreset(opt, true)
        end)
        W.ccLockDist = CCMainMod:AddCheckbox("Lock Distance", Config.CustomCam_LockDist ~= false, nil, function(v)
            Config.CustomCam_LockDist = (v == true)
            if not v and ctx and ctx.RestoreCustomCameraZoom then pcall(ctx.RestoreCustomCameraZoom) end
            markCustomPreset()
        end)
        W.ccWallClip = CCMainMod:AddCheckbox("Wall Collision", Config.CustomCam_WallClip ~= false, nil, function(v)
            Config.CustomCam_WallClip = (v == true)
            markCustomPreset()
        end)
        CCMainMod:AddButton("Reset Custom Camera", function()
            applyCustomCamPreset("DBD Movement", false)
            if ConfigSys and ConfigSys.ScheduleAutoSave then ConfigSys.ScheduleAutoSave() end
        end)

        local CCPosMod = WindowObj:CreateModule("Miscellaneous_Custom Camera", "Right", "Position & Angle", "")
        W.ccDist = CCPosMod:AddSlider("Distance", 5, 25, math.floor(Config.CustomCam_Distance or 10), " studs", function(v)
            Config.CustomCam_Distance = v
            markCustomPreset()
        end)
        W.ccLag = CCPosMod:AddSlider("Movement Lag", 0, 100, math.floor(Config.CustomCam_Lag or 78), "%", function(v)
            Config.CustomCam_Lag = v
            markCustomPreset()
        end)
        W.ccX = CCPosMod:AddSlider("Shoulder Offset (X)", -40, 40, math.floor(Config.CustomCam_OffsetX or 0), "", function(v)
            Config.CustomCam_OffsetX = v
            markCustomPreset()
        end)
        W.ccY = CCPosMod:AddSlider("Height Offset (Y)", -10, 45, math.floor(Config.CustomCam_OffsetY or 24), "", function(v)
            Config.CustomCam_OffsetY = v
            markCustomPreset()
        end)
        W.ccZ = CCPosMod:AddSlider("Depth Offset (Z)", -40, 40, math.floor(Config.CustomCam_OffsetZ or 0), "", function(v)
            Config.CustomCam_OffsetZ = v
            markCustomPreset()
        end)
    end

    local FastVaultMod = WindowObj:CreateModule("Miscellaneous_Players", "Left", "Fast Vault", "")
    W.fv = FastVaultMod:AddCheckboxWithKeybind("Always Fast Vault", Config.AlwaysFastVault, Config.AlwaysFastVaultKeyCode, function(v)
        Config.AlwaysFastVault = (v == true)
        _G.__Nexara_AlwaysFastVault = (v == true)
        if ctx.UpdateKeybindsHUD then pcall(ctx.UpdateKeybindsHUD) end
    end, function(key)
        Config.AlwaysFastVaultKeyCode = key
        Config.AlwaysFastVaultKeyName = ConfigSys.FormatKey(key)
        Config.AlwaysFastVaultKeyType = key and ((key.EnumType == Enum.UserInputType) and "Mouse" or "Keyboard") or "None"
        if ctx.UpdateKeybindsHUD then pcall(ctx.UpdateKeybindsHUD) end
    end, { key = "FastVault_Mob", title = "Fast Vault", order = 5 })
    ConfigSys.KeyedWidgets.AlwaysFastVault = W.fv
    W.survVaultSpeed = FastVaultMod:AddCheckboxWithSlider("Vault Speed", Config.Surv_VaultSpeedEnabled, 100, 200, math.clamp(math.floor(tonumber(Config.Surv_VaultSpeed) or 130), 100, 200), "%", "Speed", function(v)
        Config.Surv_VaultSpeedEnabled = (v == true)
        if ctx and ctx.SyncSurvVaultSpeed then pcall(ctx.SyncSurvVaultSpeed) end
    end, function(s)
        Config.Surv_VaultSpeed = s
        if Config.Surv_VaultSpeedEnabled and ctx and ctx.SyncSurvVaultSpeed then pcall(ctx.SyncSurvVaultSpeed) end
    end)

    local FakePerkMod = WindowObj:CreateModule("Miscellaneous_Players", "Right", "Fake Perk", "")
    W.survQuickRecovery = FakePerkMod:AddCheckboxWithSlider("Quick Recovery", Config.Surv_QuickRecovery, 10, 80, math.clamp(math.floor(tonumber(Config.Surv_QuickRecoveryBoost) or 30), 10, 80), "%", "Boost", function(v)
        Config.Surv_QuickRecovery = (v == true)
        if not v and not Config.Surv_PerfectLanding and ctx and ctx.StopQuickRecovery then pcall(ctx.StopQuickRecovery) end
    end, function(s)
        Config.Surv_QuickRecoveryBoost = s
    end)
    W.survPerfectLanding = FakePerkMod:AddCheckboxWithSlider("Perfect Landing", Config.Surv_PerfectLanding, 10, 70, math.clamp(math.floor(tonumber(Config.Surv_PerfectLandingBoost) or 40), 10, 70), "%", "Boost", function(v)
        Config.Surv_PerfectLanding = (v == true)
        if ctx and ctx.SyncPerfectLanding then pcall(ctx.SyncPerfectLanding) end
        if not v and not Config.Surv_QuickRecovery and ctx and ctx.StopQuickRecovery then pcall(ctx.StopQuickRecovery) end
    end, function(s)
        Config.Surv_PerfectLandingBoost = s
    end)
    W.survFlowstate = FakePerkMod:AddCheckboxWithSlider("Flowstate", Config.Surv_Flowstate, 0, 60, math.clamp(math.floor(tonumber(Config.Surv_FlowstateCd) or 30), 0, 60), "s", "Cooldown", function(v)
        Config.Surv_Flowstate = (v == true)
        if ctx and ctx.SyncFlowstate then pcall(ctx.SyncFlowstate) end
    end, function(s)
        Config.Surv_FlowstateCd = s
        if Config.Surv_Flowstate and ctx and ctx.SyncFlowstate then pcall(ctx.SyncFlowstate) end
    end)

    local AutoDodgeMod = WindowObj:CreateModule("Miscellaneous_Players", "Left", "Auto Dodge", "")
    W.abyssCrouch = AutoDodgeMod:AddCheckbox("Auto Crouch (Abyss Slash)", Config.AutoCrouch_Abyss, nil, function(v)
        Config.AutoCrouch_Abyss = v
        if not v and _G.Nexara_StopAbyssAutoCrouch then
            pcall(_G.Nexara_StopAbyssAutoCrouch)
        end
    end)
    W.veilDodge = AutoDodgeMod:AddCheckbox("Auto Dodge (Veil Spear)", Config.AutoDodge_Veil, nil, function(v)
        Config.AutoDodge_Veil = v
        if not v and _G.Nexara_StopVeilAutoDodge then
            pcall(_G.Nexara_StopVeilAutoDodge)
        end
    end)

    local AvatarCopyMod = WindowObj:CreateModule("Miscellaneous_General", "Left", "Avatar Copier", "")
    local AVATAR_SAVE_DIR = "Nexara/ViolenceDistrict"
    local AVATAR_SAVE_PATH = AVATAR_SAVE_DIR .. "/SavedAvatars.json"
    local _avHttp = game:GetService("HttpService")

    local function CleanSavedAvatarList(rawList)
        local out, seen = {}, {}
        if type(rawList) == "table" then
            for _, entry in ipairs(rawList) do
                if type(entry) == "string" then
                    local trimmed = entry:gsub("^%s+", ""):gsub("%s+$", "")
                    local key = trimmed:lower()
                    if trimmed ~= "" and trimmed ~= "None" and not seen[key] then
                        seen[key] = true
                        table.insert(out, trimmed)
                    end
                end
            end
        end
        return out
    end

    local function LoadSavedAvatarNames()
        local merged = {}
        local seen = {}
        local function addList(lst)
            for _, item in ipairs(CleanSavedAvatarList(lst)) do
                local key = item:lower()
                if not seen[key] then
                    seen[key] = true
                    table.insert(merged, item)
                end
            end
        end
        pcall(function()
            if readfile and isfile and isfile(AVATAR_SAVE_PATH) then
                local okDec, dec = pcall(function() return _avHttp:JSONDecode(readfile(AVATAR_SAVE_PATH)) end)
                if okDec and type(dec) == "table" then
                    addList(dec)
                end
            end
        end)
        addList(Config.AvatarCopy_SavedNames)
        Config.AvatarCopy_SavedNames = merged
        return merged
    end

    local function SaveSavedAvatarNames(list)
        local clean = CleanSavedAvatarList(list)
        Config.AvatarCopy_SavedNames = clean
        pcall(function()
            if makefolder and isfolder then
                if not isfolder("Nexara") then makefolder("Nexara") end
                if not isfolder(AVATAR_SAVE_DIR) then makefolder(AVATAR_SAVE_DIR) end
            end
            if writefile then
                writefile(AVATAR_SAVE_PATH, _avHttp:JSONEncode(clean))
            end
        end)
        return clean
    end

    local function GetSavedAvatarOptions()
        local opts = { "None" }
        for _, name in ipairs(CleanSavedAvatarList(Config.AvatarCopy_SavedNames)) do
            table.insert(opts, name)
        end
        return opts
    end

    LoadSavedAvatarNames()

    local function refreshAvatarBlurControls()
        local blurOn = (Config.AvatarCopy_BlurName == true)
        if W.avInput and W.avInput.Box then
            local focused = false
            pcall(function() focused = W.avInput.Box:IsFocused() end)
            ApplyNexaraNameBlur(W.avInput.Box, blurOn and not focused)
        end
        if W.avSavedDrop then
            if W.avSavedDrop.ValLabel then
                ApplyNexaraNameBlur(W.avSavedDrop.ValLabel, blurOn)
            end
            if W.avSavedDrop.PopScroll then
                for _, ch in ipairs(W.avSavedDrop.PopScroll:GetChildren()) do
                    if ch:IsA("TextButton") then
                        ApplyNexaraNameBlur(ch, blurOn)
                    end
                end
            end
        end
    end

    local function triggerCopyAvatar(name)
        local target = tostring(name or ""):gsub("^%s+", ""):gsub("%s+$", "")
        if target == "" or target == "None" then return end
        if ctx.CopyAvatarByName then
            pcall(ctx.CopyAvatarByName, target)
        elseif _G.Nexara_AvatarManager and _G.Nexara_AvatarManager.CopyByName then
            pcall(_G.Nexara_AvatarManager.CopyByName, target)
        end
        if Theme._refreshPlayerList then pcall(Theme._refreshPlayerList) end
    end

    local function triggerResetAvatar()
        if ctx.ResetAvatar then
            pcall(ctx.ResetAvatar)
        elseif _G.Nexara_AvatarManager and _G.Nexara_AvatarManager.Reset then
            pcall(_G.Nexara_AvatarManager.Reset)
        end
        if Theme._refreshPlayerList then pcall(Theme._refreshPlayerList) end
    end

    W.avCopyEn = AvatarCopyMod:AddCheckbox("Enable Copy Avatar", Config.AvatarCopy_Enabled == true, nil, function(v)
        Config.AvatarCopy_Enabled = (v == true)
        if Config.AvatarCopy_Enabled then
            triggerCopyAvatar((W.avInput and W.avInput.Get()) or Config.AvatarCopy_Username)
        else
            triggerResetAvatar()
        end
    end)

    W.avBlurName = AvatarCopyMod:AddCheckbox("Blur Name", Config.AvatarCopy_BlurName == true, nil, function(v)
        Config.AvatarCopy_BlurName = (v == true)
        refreshAvatarBlurControls()
        if ctx.SetBlurName then
            pcall(ctx.SetBlurName, Config.AvatarCopy_BlurName)
        elseif _G.Nexara_SetBlurName then
            pcall(_G.Nexara_SetBlurName, Config.AvatarCopy_BlurName)
        end
        if Theme._refreshPlayerList then pcall(Theme._refreshPlayerList) end
    end)

    W.avInput = AvatarCopyMod:AddInput("Enter Username...", Config.AvatarCopy_Username or "", function(txt)
        local trimmed = tostring(txt or ""):gsub("^%s+", ""):gsub("%s+$", "")
        Config.AvatarCopy_Username = trimmed
        refreshAvatarBlurControls()
        ConfigSys.ScheduleAutoSave()
    end)
    if W.avInput and W.avInput.Box then
        W.avInput.Box.Focused:Connect(function()
            ApplyNexaraNameBlur(W.avInput.Box, false)
        end)
        W.avInput.Box.FocusLost:Connect(function()
            refreshAvatarBlurControls()
        end)
        W.avInput.Box:GetPropertyChangedSignal("Text"):Connect(function()
            local focused = false
            pcall(function() focused = W.avInput.Box:IsFocused() end)
            if not focused then
                refreshAvatarBlurControls()
            end
        end)
    end

    local initOpts = GetSavedAvatarOptions()
    local initDropVal = "None"
    local initUser = tostring(Config.AvatarCopy_Username or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if initUser ~= "" then
        for _, opt in ipairs(initOpts) do
            if opt ~= "None" and opt:lower() == initUser:lower() then
                initDropVal = opt
                break
            end
        end
    end

    W.avSavedDrop = AvatarCopyMod:AddDropdown("Saved Usernames", initOpts, initDropVal, function(selected)
        if selected and selected ~= "None" then
            Config.AvatarCopy_Username = selected
            if W.avInput then W.avInput.Set(selected) end
            refreshAvatarBlurControls()
            if Config.AvatarCopy_Enabled then
                triggerCopyAvatar(selected)
            end
        else
            refreshAvatarBlurControls()
        end
    end)
    if W.avSavedDrop and W.avSavedDrop.SetOnRebuild then
        W.avSavedDrop.SetOnRebuild(refreshAvatarBlurControls)
    end
    refreshAvatarBlurControls()

    AvatarCopyMod:AddButtonRow(
        {
            Name = "Copy Avatar",
            Callback = function()
                local raw = (W.avInput and W.avInput.Get()) or Config.AvatarCopy_Username or ""
                local name = tostring(raw):gsub("^%s+", ""):gsub("%s+$", "")
                if name == "" or name == "None" then return end
                Config.AvatarCopy_Username = name
                Config.AvatarCopy_Enabled = true
                if W.avCopyEn then W.avCopyEn.Set(true, true) end
                ConfigSys.ScheduleAutoSave()
                triggerCopyAvatar(name)
            end,
        },
        {
            Name = "Reset Avatar",
            Callback = function()
                Config.AvatarCopy_Enabled = false
                if W.avCopyEn then W.avCopyEn.Set(false, true) end
                ConfigSys.ScheduleAutoSave()
                triggerResetAvatar()
            end,
        }
    )

    AvatarCopyMod:AddButtonRow(
        {
            Name = "Save Name",
            Callback = function()
                local raw = (W.avInput and W.avInput.Get()) or Config.AvatarCopy_Username or ""
                local name = tostring(raw):gsub("^%s+", ""):gsub("%s+$", "")
                if name == "" or name == "None" then return end
                Config.AvatarCopy_Username = name
                local list = LoadSavedAvatarNames()
                local found = false
                for _, item in ipairs(list) do
                    if item:lower() == name:lower() then
                        found = true
                        name = item
                        break
                    end
                end
                if not found then
                    table.insert(list, name)
                end
                SaveSavedAvatarNames(list)
                if W.avSavedDrop then W.avSavedDrop.Refresh(GetSavedAvatarOptions(), name) end
                refreshAvatarBlurControls()
                ConfigSys.ScheduleAutoSave()
            end,
        },
        {
            Name = "Delete Name",
            TextColor3 = Color3.fromRGB(240, 80, 80),
            Callback = function()
                local sel = W.avSavedDrop and W.avSavedDrop.Get()
                local raw = (sel and sel ~= "None") and sel or ((W.avInput and W.avInput.Get()) or Config.AvatarCopy_Username or "")
                local target = tostring(raw):gsub("^%s+", ""):gsub("%s+$", "")
                if target == "" or target == "None" then return end
                local list = LoadSavedAvatarNames()
                local nextList = {}
                for _, item in ipairs(list) do
                    if item:lower() ~= target:lower() then
                        table.insert(nextList, item)
                    end
                end
                SaveSavedAvatarNames(nextList)
                if W.avSavedDrop then W.avSavedDrop.Refresh(GetSavedAvatarOptions(), "None") end
                refreshAvatarBlurControls()
            end,
        }
    )

    local AutoSkillMod = WindowObj:CreateModule("Miscellaneous_General", "Right", "Auto Skill Check", "")
    W.scGen = AutoSkillMod:AddCheckboxWithDropdown("Generator Skill Check", Config.AutoSkillCheck, { "Random", "Perfect", "Normal" }, Config.AutoSkillCheckMode or "Perfect", function(v)
        Config.AutoSkillCheck = v
    end, function(mode)
        Config.AutoSkillCheckMode = mode
    end, "Mode")
    W.scTrap = AutoSkillMod:AddCheckbox("Bear Trap Skill Check", Config.AutoSkillCheck_Trap, nil, function(v)
        Config.AutoSkillCheck_Trap = v
    end)

    local FlashlightMod = WindowObj:CreateModule("Miscellaneous_General", "Right", "Flashlight", "")
    W.blind = FlashlightMod:AddCheckbox("Flashlight Blind Progress", Config.BlindProgressEnabled, nil, function(v)
        Config.BlindProgressEnabled = v
    end)
    W.flLock = FlashlightMod:AddCheckboxWithSlider("Flashlight Lock", Config.Surv_FlashlightLock, 5, 30, math.floor(Config.Surv_FlashlightLockSmooth or 18), "", "Smooth", function(v)
        Config.Surv_FlashlightLock = v
    end, function(v)
        Config.Surv_FlashlightLockSmooth = v
    end)

    local SurvMoveMod = WindowObj:CreateModule("Miscellaneous_Players", "Left", "Movement", "")
    W.survMoonwalk = SurvMoveMod:AddCheckboxWithKeybind("Moonwalk", Config.Surv_Moonwalk, Config.Surv_MoonwalkKeyCode, function(v)
        Config.Surv_Moonwalk = (v == true)
        if not v and AutoParry and AutoParry.StopSurvMoonwalk then
            pcall(AutoParry.StopSurvMoonwalk)
        end
        if _G.Nexara_VD_RefreshNamecall then pcall(_G.Nexara_VD_RefreshNamecall) end
        if ctx.UpdateKeybindsHUD then pcall(ctx.UpdateKeybindsHUD) end
    end, function(key)
        Config.Surv_MoonwalkKeyCode = key
        Config.Surv_MoonwalkKeyName = ConfigSys.FormatKey(key)
        Config.Surv_MoonwalkKeyType = key and ((key.EnumType == Enum.UserInputType) and "Mouse" or "Keyboard") or "None"
        if ctx.UpdateKeybindsHUD then pcall(ctx.UpdateKeybindsHUD) end
    end, { key = "Surv_MoonwalkMob", title = "Moonwalk", order = 4 })
    ConfigSys.KeyedWidgets.Surv_Moonwalk = W.survMoonwalk
    W.survAntiFallSlow = SurvMoveMod:AddCheckbox("Anti Fall Slow", Config.Surv_AntiFallSlow == true, nil, function(v)
        Config.Surv_AntiFallSlow = (v == true)
        if AutoParry and AutoParry.SyncAntiFallSlow then pcall(AutoParry.SyncAntiFallSlow) end
        if _G.Nexara_VD_RefreshNamecall then pcall(_G.Nexara_VD_RefreshNamecall) end
    end)
    W.survFakeLook = SurvMoveMod:AddCheckboxWithKeybind("Backwards Look", Config.Surv_FakeBackLook, Config.Surv_FakeBackLookKeyCode, function(v)
        Config.Surv_FakeBackLook = v
        if not v and AutoParry and AutoParry.StopSurvFakeLook then
            pcall(AutoParry.StopSurvFakeLook)
        end
        if ctx.UpdateKeybindsHUD then pcall(ctx.UpdateKeybindsHUD) end
    end, function(key)
        Config.Surv_FakeBackLookKeyCode = key
        Config.Surv_FakeBackLookKeyName = ConfigSys.FormatKey(key)
        Config.Surv_FakeBackLookKeyType = key and ((key.EnumType == Enum.UserInputType) and "Mouse" or "Keyboard") or "None"
        if ctx.UpdateKeybindsHUD then pcall(ctx.UpdateKeybindsHUD) end
    end)
    ConfigSys.KeyedWidgets.Surv_FakeBackLook = W.survFakeLook
    W.survConstSpeed = SurvMoveMod:AddCheckboxWithSlider("Speed Boost", Config.Surv_ConstSpeedEnabled == true, 1, 2, math.clamp(math.floor(tonumber(Config.Surv_ConstSpeedPct) or 2), 1, 2), "%", "Boost", function(v)
        Config.Surv_ConstSpeedEnabled = (v == true)
        if ctx and ctx.SyncConstSpeed then pcall(ctx.SyncConstSpeed) end
    end, function(s)
        Config.Surv_ConstSpeedPct = s
        if Config.Surv_ConstSpeedEnabled and ctx and ctx.SyncConstSpeed then pcall(ctx.SyncConstSpeed) end
    end)
    W.survNoTurnSlow = SurvMoveMod:AddCheckbox("No Turn Slow", Config.Surv_NoTurnSlow == true, nil, function(v)
        Config.Surv_NoTurnSlow = (v == true)
        if ctx and ctx.SyncNoTurnSlow then pcall(ctx.SyncNoTurnSlow) end
    end)

    local RiotShieldMod = WindowObj:CreateModule("Miscellaneous_General", "Right", "Riot Shield", "")
    W.riotRot = RiotShieldMod:AddCheckboxWithSlider("Rotation Changer", Config.RiotShield_RotEnabled == true, 1, 12, math.clamp(math.floor(tonumber(Config.RiotShield_RotSpeed) or 4), 1, 12), "x", "Speed",
        function(v) Config.RiotShield_RotEnabled = (v == true) end,
        function(v) Config.RiotShield_RotSpeed = v end
    )
    W.riotAim = RiotShieldMod:AddCheckbox("Riot Shield Aim", Config.RiotShield_AimEnabled == true, nil, function(v)
        Config.RiotShield_AimEnabled = (v == true)
    end)

    local AutoPalletMod = WindowObj:CreateModule("Miscellaneous_Players", "Right", "Auto Pallet", "")
    W.autoPallet = AutoPalletMod:AddCheckbox("Auto Pallet", Config.AutoPallet_Enabled == true, nil, function(v)
        Config.AutoPallet_Enabled = (v == true)
    end)
    W.autoPalletWarp = AutoPalletMod:AddCheckboxWithSlider("Warp to Pallet", Config.AutoPallet_Warp == true, 5, 16, math.floor(Config.AutoPallet_WarpRange or 10), " studs", "Range",
        function(v) Config.AutoPallet_Warp = (v == true) end,
        function(v) Config.AutoPallet_WarpRange = v end
    )
    W.autoPalletKillerDist = AutoPalletMod:AddSlider("Killer Distance", 2, 10, math.floor(Config.AutoPallet_KillerDist or 5), " studs", function(v)
        Config.AutoPallet_KillerDist = v
    end)

    local DeadHardMod = WindowObj:CreateModule("Miscellaneous_Players", "Right", "Dead Hard", "")
    W.deadHard = DeadHardMod:AddCheckboxWithKeybind("Dead Hard", Config.Surv_DeadHard, Config.Surv_DeadHardKeyCode, function(v)
        Config.Surv_DeadHard = (v == true)
        local ap = _G.Nexara_VD_AutoParry or AutoParry
        if not v and ap and ap.StopDeadHard then
            pcall(ap.StopDeadHard)
        end
        if ap and ap.UpdateDeadHardButton then pcall(ap.UpdateDeadHardButton, v == true) end
        if ctx.UpdateKeybindsHUD then pcall(ctx.UpdateKeybindsHUD) end
    end, function(key)
        Config.Surv_DeadHardKeyCode = key
        Config.Surv_DeadHardKeyName = ConfigSys.FormatKey(key)
        Config.Surv_DeadHardKeyType = key and ((key.EnumType == Enum.UserInputType) and "Mouse" or "Keyboard") or "None"
        if ctx.UpdateKeybindsHUD then pcall(ctx.UpdateKeybindsHUD) end
    end)
    ConfigSys.KeyedWidgets.Surv_DeadHard = W.deadHard
    W.deadHardBtn = DeadHardMod:AddCheckbox("Floating Button", Config.Surv_DeadHardBtn ~= false, nil, function(v)
        Config.Surv_DeadHardBtn = (v == true)
        local ap = _G.Nexara_VD_AutoParry or AutoParry
        if ap and ap.UpdateDeadHardButton then pcall(ap.UpdateDeadHardButton, v == true) end
    end)
    W.deadHardDist = DeadHardMod:AddSlider("Dash Distance", 3, 16, math.floor(Config.Surv_DeadHardDist or 9), " studs", function(v)
        Config.Surv_DeadHardDist = v
    end)
    W.deadHardCd = DeadHardMod:AddSlider("Dash Cooldown", 1, 40, math.floor(Config.Surv_DeadHardCd or 3), "s", function(v)
        Config.Surv_DeadHardCd = v
    end)

    local KillerButcherMod = WindowObj:CreateModule("Miscellaneous_Killer", "Left", "Butcher", "")
    W.butcherHookSilent = KillerButcherMod:AddCheckbox("Hook Butcher", Config.Butcher_HookSilentAim, nil, function(v)
        Config.Butcher_HookSilentAim = v
        if v and TofCombat and TofCombat.EnsureButcherHooks then
            pcall(TofCombat.EnsureButcherHooks)
        elseif not v and TofCombat and TofCombat.HideButcherDrawings then
            pcall(TofCombat.HideButcherDrawings)
        end
    end)

    local KillerHiddenMod = WindowObj:CreateModule("Miscellaneous_Killer", "Left", "Hidden", "")
    W.hiddenDashLock = KillerHiddenMod:AddCheckboxWithSlider("Dash Lock", Config.Hidden_DashLock, 10, 30, math.floor(Config.Hidden_LockSmooth or 22), "", "Smooth", function(v)
        Config.Hidden_DashLock = v
        if v and TofCombat and TofCombat.EnsureHiddenHooks then
            pcall(TofCombat.EnsureHiddenHooks)
        elseif not v and TofCombat and TofCombat.ClearHiddenLock then
            pcall(TofCombat.ClearHiddenLock)
        end
    end, function(s)
        Config.Hidden_LockSmooth = s
    end)

    local KillerCombatMod = WindowObj:CreateModule("Miscellaneous_Killer", "Right", "Combat", "")
    W.killerLungeLock = KillerCombatMod:AddCheckboxWithSlider("Lunge Lock", Config.Killer_LungeLock, 5, 30, math.floor(Config.Killer_LungeLockSmooth or 18), "", "Smooth", function(v)
        Config.Killer_LungeLock = v
        if v and TofCombat and TofCombat.EnsureKillerLungeHooks then
            pcall(TofCombat.EnsureKillerLungeHooks)
        elseif not v and TofCombat and TofCombat.ClearKillerLungeLock then
            pcall(TofCombat.ClearKillerLungeLock)
        end
    end, function(s)
        Config.Killer_LungeLockSmooth = s
    end)
    W.killerFastVault = KillerCombatMod:AddCheckboxWithSlider("Fast Vault", Config.Killer_FastVault, 100, 300, math.clamp(math.floor(tonumber(Config.Killer_FastVaultSpeed) or 150), 100, 300), "%", "Speed", function(v)
        Config.Killer_FastVault = (v == true)
        if ctx and ctx.SyncKillerFastVault then pcall(ctx.SyncKillerFastVault) end
    end, function(s)
        Config.Killer_FastVaultSpeed = s
        if Config.Killer_FastVault and ctx and ctx.SyncKillerFastVault then pcall(ctx.SyncKillerFastVault) end
    end)

    local LightingMod = WindowObj:CreateModule("Miscellaneous_Lightings", "Full", "Lighting", "")

    W.fb = LightingMod:AddCheckbox("Fullbright", Config.Fullbright, nil, function(v)
        Config.Fullbright = v
        if v then
            if ApplyFullbrightNow then pcall(ApplyFullbrightNow) end
        else
            if Config.SelectedWorldPreset and ctx.ApplyWorldPreset then
                pcall(ctx.ApplyWorldPreset, Config.SelectedWorldPreset)
            elseif RestoreOriginalLighting then
                pcall(RestoreOriginalLighting)
            end
        end
    end)

    W.nf = LightingMod:AddCheckbox("No Fog", Config.NoFog or Config.RemoveFog, nil, function(v)
        Config.NoFog = v
        Config.RemoveFog = v
        if v then
            if ctx.ApplyNoFogNow then
                pcall(ctx.ApplyNoFogNow)
            else
                pcall(function()
                    local Lighting = game:GetService("Lighting")
                    if Lighting.FogEnd < 100000 then Lighting.FogEnd = 100000 end
                    local atmo = Lighting:FindFirstChildWhichIsA("Atmosphere")
                    if atmo then
                        atmo.Density = 0; atmo.Haze = 0; atmo.Glare = 0
                    end
                end)
            end
        else
            if Config.SelectedWorldPreset and ctx.ApplyWorldPreset then
                pcall(ctx.ApplyWorldPreset, Config.SelectedWorldPreset)
            elseif RestoreOriginalLighting then
                pcall(RestoreOriginalLighting)
            end
            if Config.Fullbright and ApplyFullbrightNow then
                pcall(ApplyFullbrightNow)
            end
        end
    end)

    local WorldPresets = {
        {
            Id = "Blood_Moon",
            Name = "Blood Moon",
            Tag = "BLOOD • ASH",
            Image = "rbxassetid://108294493401822",
            Colors = { Top = Color3.fromRGB(22, 8, 16), Mid = Color3.fromRGB(108, 18, 34), Bottom = Color3.fromRGB(225, 56, 78), Orb = Color3.fromRGB(255, 115, 130) }
        },
        {
            Id = "Golden_Sunset",
            Name = "Golden Sunset",
            Tag = "DUSK • EMBERS",
            Image = "rbxassetid://101265983783115",
            Colors = { Top = Color3.fromRGB(48, 24, 72), Mid = Color3.fromRGB(182, 68, 52), Bottom = Color3.fromRGB(248, 174, 58), Orb = Color3.fromRGB(255, 224, 125) }
        },
        {
            Id = "Sakura_Dawn",
            Name = "Sakura Dawn",
            Tag = "DAWN • SAKURA",
            Image = "rbxassetid://97583154222868",
            Colors = { Top = Color3.fromRGB(74, 28, 72), Mid = Color3.fromRGB(214, 72, 136), Bottom = Color3.fromRGB(252, 196, 224), Orb = Color3.fromRGB(255, 230, 242) }
        },
        {
            Id = "Cyber_Violet",
            Name = "Cyber Violet",
            Tag = "NEON • RAIN",
            Image = "rbxassetid://96585988801206",
            Colors = { Top = Color3.fromRGB(20, 12, 46), Mid = Color3.fromRGB(96, 36, 178), Bottom = Color3.fromRGB(208, 108, 250), Orb = Color3.fromRGB(236, 176, 255) }
        },
        {
            Id = "Midnight_Aurora",
            Name = "Midnight Aurora",
            Tag = "NIGHT • FIREFLY",
            Image = "rbxassetid://80327350892229",
            Colors = { Top = Color3.fromRGB(10, 18, 44), Mid = Color3.fromRGB(18, 78, 96), Bottom = Color3.fromRGB(45, 198, 224), Orb = Color3.fromRGB(165, 243, 252) }
        },
        {
            Id = "Crystal_Frost",
            Name = "Crystal Frost",
            Tag = "ICE • SNOW",
            Image = "rbxassetid://140381743024362",
            Colors = { Top = Color3.fromRGB(28, 62, 138), Mid = Color3.fromRGB(90, 165, 245), Bottom = Color3.fromRGB(212, 240, 255), Orb = Color3.fromRGB(240, 250, 255) }
        },
    }

    local syncWorldCustomUI
    LightingMod:AddPresetGrid(WorldPresets, Config.SelectedWorldPreset, function(selected)
        if selected then
            Config.SelectedWorldPreset = selected.Id
            Config.WorldCustom_Lighting = false
            Config.WorldCustom_Fog = false
            Config.WorldCustom_Sky = false
            Config.WorldCustom_PostFX = false
        else
            Config.SelectedWorldPreset = nil
        end
        if ctx.ApplyWorldPresetEffects then
            pcall(ctx.ApplyWorldPresetEffects, Config.SelectedWorldPreset)
        end
        if syncWorldCustomUI then syncWorldCustomUI() end
        if ctx.RefreshWorldCustomLighting then
            pcall(ctx.RefreshWorldCustomLighting)
        elseif ctx.ApplyWorldPreset then
            pcall(ctx.ApplyWorldPreset, Config.SelectedWorldPreset)
        end
    end)

    syncWorldCustomUI = function()
        if W.wcLight then W.wcLight.Set(Config.WorldCustom_Lighting == true, true) end
        if W.wcClock then W.wcClock.Set(math.floor(Config.WorldCustom_ClockTime or 14), true) end
        if W.wcBright then W.wcBright.Set(math.floor(Config.WorldCustom_Brightness or 200), true) end
        if W.wcExp then W.wcExp.Set(math.floor(Config.WorldCustom_Exposure or 0), true) end
        if W.wcDiff then W.wcDiff.Set(math.floor(Config.WorldCustom_Diffuse or 100), true) end
        if W.wcSpec then W.wcSpec.Set(math.floor(Config.WorldCustom_Specular or 100), true) end
        if W.wcNoShad then W.wcNoShad.Set(Config.WorldCustom_NoShadows == true, true) end
        if W.wcAmb then W.wcAmb.Set(Config.WorldCustom_Ambient or Color3.fromRGB(90, 95, 115)) end
        if W.wcOutAmb then W.wcOutAmb.Set(Config.WorldCustom_OutdoorAmbient or Color3.fromRGB(130, 138, 160)) end

        if W.wcFog then W.wcFog.Set(Config.WorldCustom_Fog == true, true) end
        if W.wcFogDist then W.wcFogDist.Set(math.floor(Config.WorldCustom_FogDist or 1200), true) end
        if W.wcAtmoDens then W.wcAtmoDens.Set(math.floor(Config.WorldCustom_AtmoDensity or 25), true) end
        if W.wcAtmoHaze then W.wcAtmoHaze.Set(math.floor(Config.WorldCustom_AtmoHaze or 10), true) end
        if W.wcAtmoGlare then W.wcAtmoGlare.Set(math.floor(Config.WorldCustom_AtmoGlare or 0), true) end
        if W.wcFogCol then W.wcFogCol.Set(Config.WorldCustom_FogColor or Color3.fromRGB(145, 155, 180)) end
        if W.wcAtmoCol then W.wcAtmoCol.Set(Config.WorldCustom_AtmoColor or Color3.fromRGB(165, 175, 200)) end
        if W.wcAtmoDec then W.wcAtmoDec.Set(Config.WorldCustom_AtmoDecay or Color3.fromRGB(95, 105, 130)) end

        if W.wcSky then W.wcSky.Set(Config.WorldCustom_Sky == true, true) end
        if W.wcSkyPreset then W.wcSkyPreset.Set(Config.WorldCustom_SkyPreset or "Night Stars", true) end
        if W.wcSkyId then W.wcSkyId.Set(tostring(Config.WorldCustom_SkyCustomId or "")) end
        if W.wcStars then W.wcStars.Set(math.floor(Config.WorldCustom_Stars or 3000), true) end
        if W.wcCel then W.wcCel.Set(Config.WorldCustom_Celestials ~= false, true) end
        if W.wcClouds then W.wcClouds.Set(Config.WorldCustom_Clouds == true, true) end
        if W.wcCloudCov then W.wcCloudCov.Set(math.floor(Config.WorldCustom_CloudCover or 60), true) end
        if W.wcCloudDen then W.wcCloudDen.Set(math.floor(Config.WorldCustom_CloudDensity or 70), true) end
        if W.wcCloudCol then W.wcCloudCol.Set(Config.WorldCustom_CloudColor or Color3.fromRGB(230, 235, 245)) end

        if W.wcPost then W.wcPost.Set(Config.WorldCustom_PostFX == true, true) end
        if W.wcTintCol then W.wcTintCol.Set(Config.WorldCustom_TintColor or Color3.fromRGB(255, 255, 255)) end
        if W.wcContrast then W.wcContrast.Set(math.floor(Config.WorldCustom_Contrast or 0), true) end
        if W.wcSat then W.wcSat.Set(math.floor(Config.WorldCustom_Saturation or 0), true) end
        if W.wcTintBr then W.wcTintBr.Set(math.floor(Config.WorldCustom_TintBrightness or 0), true) end
        if W.wcNoBlur then W.wcNoBlur.Set(Config.WorldCustom_NoBlur == true, true) end
        if W.wcNoBloom then W.wcNoBloom.Set(Config.WorldCustom_NoBloom == true, true) end
        if W.wcNoSun then W.wcNoSun.Set(Config.WorldCustom_NoSunRays == true, true) end

        if W.wcSmooth then W.wcSmooth.Set(Config.WorldCustom_SmoothWorld == true, true) end
        if W.wcNoPart then W.wcNoPart.Set(Config.WorldCustom_NoParticles == true, true) end
        if W.wcWater then W.wcWater.Set(Config.WorldCustom_Water == true, true) end
        if W.wcWaterCol then W.wcWaterCol.Set(Config.WorldCustom_WaterColor or Color3.fromRGB(25, 145, 195)) end
        if W.wcWaterTr then W.wcWaterTr.Set(math.floor(Config.WorldCustom_WaterTrans or 30), true) end
        if W.wcWaveSize then W.wcWaveSize.Set(math.floor(Config.WorldCustom_WaterWaveSize or 15), true) end
        if W.wcWaveSpeed then W.wcWaveSpeed.Set(math.floor(Config.WorldCustom_WaterWaveSpeed or 10), true) end

        if W.wcWeather then W.wcWeather.Set(Config.WorldCustom_Weather or "None", true) end
        if W.wcWeatherInt then W.wcWeatherInt.Set(math.floor(Config.WorldCustom_WeatherInt or 100), true) end
        if W.wcLightning then W.wcLightning.Set(Config.WorldCustom_Lightning == true, true) end
        if W.wcVig then
            W.wcVig.Set(Config.WorldCustom_Vignette == true, true)
            W.wcVig.SetColor(Config.WorldCustom_VignetteColor or Color3.fromRGB(10, 10, 18))
        end
        if W.wcBloom then W.wcBloom.Set(Config.WorldCustom_Bloom == true, true) end
        if W.wcBloomInt then W.wcBloomInt.Set(math.floor(Config.WorldCustom_BloomInt or 120), true) end
        if W.wcSunRays then W.wcSunRays.Set(Config.WorldCustom_SunRays == true, true) end
        if W.wcSunRaysInt then W.wcSunRaysInt.Set(math.floor(Config.WorldCustom_SunRaysInt or 40), true) end
        if W.wcLantern then
            W.wcLantern.Set(Config.WorldCustom_Lantern == true, true)
            W.wcLantern.SetColor(Config.WorldCustom_LanternColor or Color3.fromRGB(255, 220, 165))
        end
        if W.wcLanternRng then W.wcLanternRng.Set(math.floor(Config.WorldCustom_LanternRange or 35), true) end
    end

    do
        local function applyWC()
            if ctx.ApplyWorldCustomNow then pcall(ctx.ApplyWorldCustomNow) end
        end
        local function refreshWC()
            if ctx.RefreshWorldCustomLighting then
                pcall(ctx.RefreshWorldCustomLighting)
            else
                applyWC()
            end
        end

        local WCLightMod = WindowObj:CreateModule("Miscellaneous_World Custom", "Left", "Time & Lighting", "")
        W.wcLight = WCLightMod:AddCheckbox("Enable Time & Lighting", Config.WorldCustom_Lighting, nil, function(v)
            Config.WorldCustom_Lighting = v
            if not v then refreshWC() else applyWC() end
        end)
        W.wcClock = WCLightMod:AddSlider("Clock Time", 0, 24, math.floor(Config.WorldCustom_ClockTime or 14), " h", function(v)
            Config.WorldCustom_ClockTime = v
            applyWC()
        end)
        W.wcBright = WCLightMod:AddSlider("Brightness", 0, 500, math.floor(Config.WorldCustom_Brightness or 200), "%", function(v)
            Config.WorldCustom_Brightness = v
            applyWC()
        end)
        W.wcExp = WCLightMod:AddSlider("Exposure", -300, 300, math.floor(Config.WorldCustom_Exposure or 0), "%", function(v)
            Config.WorldCustom_Exposure = v
            applyWC()
        end)
        W.wcDiff = WCLightMod:AddSlider("Diffuse Scale", 0, 100, math.floor(Config.WorldCustom_Diffuse or 100), "%", function(v)
            Config.WorldCustom_Diffuse = v
            applyWC()
        end)
        W.wcSpec = WCLightMod:AddSlider("Specular Scale", 0, 100, math.floor(Config.WorldCustom_Specular or 100), "%", function(v)
            Config.WorldCustom_Specular = v
            applyWC()
        end)
        W.wcNoShad = WCLightMod:AddCheckbox("Disable Shadows", Config.WorldCustom_NoShadows, nil, function(v)
            Config.WorldCustom_NoShadows = v
            if not v then refreshWC() else applyWC() end
        end)
        W.wcAmb = WCLightMod:AddColorRow("Ambient", Config.WorldCustom_Ambient or Color3.fromRGB(90, 95, 115), function(c)
            Config.WorldCustom_Ambient = c
            applyWC()
        end)
        W.wcOutAmb = WCLightMod:AddColorRow("Outdoor Ambient", Config.WorldCustom_OutdoorAmbient or Color3.fromRGB(130, 138, 160), function(c)
            Config.WorldCustom_OutdoorAmbient = c
            applyWC()
        end)

        local WCFogMod = WindowObj:CreateModule("Miscellaneous_World Custom", "Left", "Fog & Atmosphere", "")
        W.wcFog = WCFogMod:AddCheckbox("Enable Fog & Atmosphere", Config.WorldCustom_Fog, nil, function(v)
            Config.WorldCustom_Fog = v
            if not v then refreshWC() else applyWC() end
        end)
        W.wcFogDist = WCFogMod:AddSlider("Fog Distance", 50, 5000, math.floor(Config.WorldCustom_FogDist or 1200), " studs", function(v)
            Config.WorldCustom_FogDist = v
            applyWC()
        end)
        W.wcAtmoDens = WCFogMod:AddSlider("Fog Density", 0, 100, math.floor(Config.WorldCustom_AtmoDensity or 25), "%", function(v)
            Config.WorldCustom_AtmoDensity = v
            applyWC()
        end)
        W.wcAtmoHaze = WCFogMod:AddSlider("Atmo Haze", 0, 100, math.floor(Config.WorldCustom_AtmoHaze or 10), "%", function(v)
            Config.WorldCustom_AtmoHaze = v
            applyWC()
        end)
        W.wcAtmoGlare = WCFogMod:AddSlider("Atmo Glare", 0, 100, math.floor(Config.WorldCustom_AtmoGlare or 0), "%", function(v)
            Config.WorldCustom_AtmoGlare = v
            applyWC()
        end)
        W.wcFogCol = WCFogMod:AddColorRow("Fog Color", Config.WorldCustom_FogColor or Color3.fromRGB(145, 155, 180), function(c)
            Config.WorldCustom_FogColor = c
            applyWC()
        end)
        W.wcAtmoCol = WCFogMod:AddColorRow("Atmosphere Color", Config.WorldCustom_AtmoColor or Color3.fromRGB(165, 175, 200), function(c)
            Config.WorldCustom_AtmoColor = c
            applyWC()
        end)
        W.wcAtmoDec = WCFogMod:AddColorRow("Atmosphere Decay", Config.WorldCustom_AtmoDecay or Color3.fromRGB(95, 105, 130), function(c)
            Config.WorldCustom_AtmoDecay = c
            applyWC()
        end)

        local WCSkyMod = WindowObj:CreateModule("Miscellaneous_World Custom", "Right", "Sky & Clouds", "")
        W.wcSky = WCSkyMod:AddCheckbox("Enable Custom Skybox", Config.WorldCustom_Sky, nil, function(v)
            Config.WorldCustom_Sky = v
            applyWC()
        end)
        W.wcSkyPreset = WCSkyMod:AddDropdown("Skybox Preset", { "Game Default", "Night Stars", "Butcher", "Crimson", "Masked", "Stalker", "Cure", "Halloween", "Christmas", "Custom ID" }, Config.WorldCustom_SkyPreset or "Night Stars", function(opt)
            Config.WorldCustom_SkyPreset = opt
            applyWC()
        end)
        W.wcSkyId = WCSkyMod:AddInput("Custom Sky Asset ID (e.g. 123456)", Config.WorldCustom_SkyCustomId or "", function(txt)
            Config.WorldCustom_SkyCustomId = txt
            applyWC()
        end)
        W.wcStars = WCSkyMod:AddSlider("Star Count", 0, 5000, math.floor(Config.WorldCustom_Stars or 3000), "", function(v)
            Config.WorldCustom_Stars = v
            applyWC()
        end)
        W.wcCel = WCSkyMod:AddCheckbox("Show Sun & Moon", Config.WorldCustom_Celestials ~= false, nil, function(v)
            Config.WorldCustom_Celestials = v
            applyWC()
        end)
        W.wcClouds = WCSkyMod:AddCheckbox("Enable Clouds", Config.WorldCustom_Clouds, nil, function(v)
            Config.WorldCustom_Clouds = v
            applyWC()
        end)
        W.wcCloudCov = WCSkyMod:AddSlider("Cloud Cover", 0, 100, math.floor(Config.WorldCustom_CloudCover or 60), "%", function(v)
            Config.WorldCustom_CloudCover = v
            applyWC()
        end)
        W.wcCloudDen = WCSkyMod:AddSlider("Cloud Density", 0, 100, math.floor(Config.WorldCustom_CloudDensity or 70), "%", function(v)
            Config.WorldCustom_CloudDensity = v
            applyWC()
        end)
        W.wcCloudCol = WCSkyMod:AddColorRow("Cloud Color", Config.WorldCustom_CloudColor or Color3.fromRGB(230, 235, 245), function(c)
            Config.WorldCustom_CloudColor = c
            applyWC()
        end)

        local WCPostMod = WindowObj:CreateModule("Miscellaneous_World Custom", "Right", "Post-Processing", "")
        W.wcPost = WCPostMod:AddCheckbox("Enable Color Grading", Config.WorldCustom_PostFX, nil, function(v)
            Config.WorldCustom_PostFX = v
            applyWC()
        end)
        W.wcTintCol = WCPostMod:AddColorRow("Tint Color", Config.WorldCustom_TintColor or Color3.fromRGB(255, 255, 255), function(c)
            Config.WorldCustom_TintColor = c
            applyWC()
        end)
        W.wcContrast = WCPostMod:AddSlider("Contrast", -100, 100, math.floor(Config.WorldCustom_Contrast or 0), "%", function(v)
            Config.WorldCustom_Contrast = v
            applyWC()
        end)
        W.wcSat = WCPostMod:AddSlider("Saturation", -100, 100, math.floor(Config.WorldCustom_Saturation or 0), "%", function(v)
            Config.WorldCustom_Saturation = v
            applyWC()
        end)
        W.wcTintBr = WCPostMod:AddSlider("Tint Brightness", -50, 50, math.floor(Config.WorldCustom_TintBrightness or 0), "%", function(v)
            Config.WorldCustom_TintBrightness = v
            applyWC()
        end)
        W.wcNoBlur = WCPostMod:AddCheckbox("Disable Blur & DoF", Config.WorldCustom_NoBlur, nil, function(v)
            Config.WorldCustom_NoBlur = v
            applyWC()
        end)
        W.wcNoBloom = WCPostMod:AddCheckbox("Disable Bloom", Config.WorldCustom_NoBloom, nil, function(v)
            Config.WorldCustom_NoBloom = v
            applyWC()
        end)
        W.wcNoSun = WCPostMod:AddCheckbox("Disable SunRays", Config.WorldCustom_NoSunRays, nil, function(v)
            Config.WorldCustom_NoSunRays = v
            applyWC()
        end)

        local WCWorldMod = WindowObj:CreateModule("Miscellaneous_World Custom", "Right", "World Surfaces & Terrain", "")
        W.wcSmooth = WCWorldMod:AddCheckbox("Smooth World (FPS Boost)", Config.WorldCustom_SmoothWorld, nil, function(v)
            Config.WorldCustom_SmoothWorld = v
            applyWC()
        end)
        W.wcNoPart = WCWorldMod:AddCheckbox("Hide Scene Particles", Config.WorldCustom_NoParticles, nil, function(v)
            Config.WorldCustom_NoParticles = v
            applyWC()
        end)
        W.wcWater = WCWorldMod:AddCheckbox("Custom Water", Config.WorldCustom_Water, nil, function(v)
            Config.WorldCustom_Water = v
            applyWC()
        end)
        W.wcWaterCol = WCWorldMod:AddColorRow("Water Color", Config.WorldCustom_WaterColor or Color3.fromRGB(25, 145, 195), function(c)
            Config.WorldCustom_WaterColor = c
            applyWC()
        end)
        W.wcWaterTr = WCWorldMod:AddSlider("Water Transparency", 0, 100, math.floor(Config.WorldCustom_WaterTrans or 30), "%", function(v)
            Config.WorldCustom_WaterTrans = v
            applyWC()
        end)
        W.wcWaveSize = WCWorldMod:AddSlider("Water Wave Size", 0, 100, math.floor(Config.WorldCustom_WaterWaveSize or 15), "%", function(v)
            Config.WorldCustom_WaterWaveSize = v
            applyWC()
        end)
        W.wcWaveSpeed = WCWorldMod:AddSlider("Water Wave Speed", 0, 50, math.floor(Config.WorldCustom_WaterWaveSpeed or 10), "", function(v)
            Config.WorldCustom_WaterWaveSpeed = v
            applyWC()
        end)
        WCWorldMod:AddButton("Reset World Custom", function()
            if ctx.ResetWorldCustomNow then
                pcall(ctx.ResetWorldCustomNow, false)
            end
            syncWorldCustomUI()
        end, Color3.fromRGB(255, 110, 110))

        local WCMapFxMod = WindowObj:CreateModule("Miscellaneous_World Custom", "Left", "Map Effects", "")
        W.wcWeather = WCMapFxMod:AddDropdown("Weather Mode", { "None", "Rain", "Snow", "Sakura", "Embers", "Fireflies", "Ash" }, Config.WorldCustom_Weather or "None", function(v)
            Config.WorldCustom_Weather = v
            applyWC()
        end)
        W.wcWeatherInt = WCMapFxMod:AddSlider("Weather Intensity", 10, 200, math.floor(Config.WorldCustom_WeatherInt or 100), "%", function(v)
            Config.WorldCustom_WeatherInt = v
            applyWC()
        end)
        W.wcLightning = WCMapFxMod:AddCheckbox("Lightning Flash", Config.WorldCustom_Lightning, nil, function(v)
            Config.WorldCustom_Lightning = v
            applyWC()
        end)
        W.wcVig = WCMapFxMod:AddCheckbox("Screen Vignette", Config.WorldCustom_Vignette, Config.WorldCustom_VignetteColor or Color3.fromRGB(10, 10, 18), function(v)
            Config.WorldCustom_Vignette = v
            applyWC()
        end, function(c)
            Config.WorldCustom_VignetteColor = c
            applyWC()
        end)
        W.wcBloom = WCMapFxMod:AddCheckbox("Custom Bloom", Config.WorldCustom_Bloom, nil, function(v)
            Config.WorldCustom_Bloom = v
            applyWC()
        end)
        W.wcBloomInt = WCMapFxMod:AddSlider("Bloom Intensity", 0, 300, math.floor(Config.WorldCustom_BloomInt or 120), "%", function(v)
            Config.WorldCustom_BloomInt = v
            applyWC()
        end)
        W.wcSunRays = WCMapFxMod:AddCheckbox("SunRays Boost", Config.WorldCustom_SunRays, nil, function(v)
            Config.WorldCustom_SunRays = v
            applyWC()
        end)
        W.wcSunRaysInt = WCMapFxMod:AddSlider("SunRays Intensity", 0, 100, math.floor(Config.WorldCustom_SunRaysInt or 40), "%", function(v)
            Config.WorldCustom_SunRaysInt = v
            applyWC()
        end)
        W.wcLantern = WCMapFxMod:AddCheckbox("Personal Lantern", Config.WorldCustom_Lantern, Config.WorldCustom_LanternColor or Color3.fromRGB(255, 220, 165), function(v)
            Config.WorldCustom_Lantern = v
            applyWC()
        end, function(c)
            Config.WorldCustom_LanternColor = c
            applyWC()
        end)
        W.wcLanternRng = WCMapFxMod:AddSlider("Lantern Range", 10, 80, math.floor(Config.WorldCustom_LanternRange or 35), " studs", function(v)
            Config.WorldCustom_LanternRange = v
            applyWC()
        end)
    end

    local function syncCosmeticsUI()
        if W.cosChinaHat then
            W.cosChinaHat.Set(Config.Cosmetic_ChinaHat == true, true)
            W.cosChinaHat.SetColor(Config.Color_Cosmetic_ChinaHat or Color3.fromRGB(140, 110, 255))
        end
        if W.cosHalo then
            W.cosHalo.Set(Config.Cosmetic_Halo == true, true)
            W.cosHalo.SetColor(Config.Color_Cosmetic_Halo or Color3.fromRGB(255, 225, 100))
        end
        if W.cosHaloStyle then W.cosHaloStyle.Set(Config.Cosmetic_HaloStyle or "Angel Ring", true) end
        if W.cosWings then
            W.cosWings.Set(Config.Cosmetic_Wings == true, true)
            W.cosWings.SetColor(Config.Color_Cosmetic_Wings or Color3.fromRGB(155, 105, 255))
        end
        if W.cosWingStyle then W.cosWingStyle.Set(Config.Cosmetic_WingStyle or "Cyber Neon", true) end
        if W.cosWingScale then W.cosWingScale.Set(math.floor(Config.Cosmetic_WingScale or 100), true) end
        if W.cosCircle then
            W.cosCircle.Set(Config.Cosmetic_MagicCircle == true, true)
            W.cosCircle.SetColor(Config.Color_Cosmetic_MagicCircle or Color3.fromRGB(140, 95, 255))
        end
        if W.cosCircleStyle then W.cosCircleStyle.Set(Config.Cosmetic_CircleStyle or "Hexagram Sigil", true) end
        if W.cosCircleRad then W.cosCircleRad.Set(math.floor(Config.Cosmetic_CircleRadius or 45), true) end
        if W.cosCircleSpd then W.cosCircleSpd.Set(math.floor(Config.Cosmetic_CircleSpeed or 100), true) end
        if W.cosOrbs then
            W.cosOrbs.Set(Config.Cosmetic_OrbitOrbs == true, true)
            W.cosOrbs.SetColor(Config.Color_Cosmetic_OrbitOrbs or Color3.fromRGB(90, 230, 255))
        end
        if W.cosJumpWave then
            W.cosJumpWave.Set(Config.Cosmetic_JumpWave == true, true)
            W.cosJumpWave.SetColor(Config.Color_Cosmetic_JumpWave or Color3.fromRGB(130, 200, 255))
        end
        if W.cosRainbow then W.cosRainbow.Set(Config.Cosmetic_Rainbow == true, true) end
    end

    do
        local CosHeadMod = WindowObj:CreateModule("Miscellaneous_Cosmetics", "Left", "Headwear & Halo", "")
        W.cosChinaHat = CosHeadMod:AddCheckbox("China Hat", Config.Cosmetic_ChinaHat, Config.Color_Cosmetic_ChinaHat or Color3.fromRGB(140, 110, 255), function(v)
            Config.Cosmetic_ChinaHat = v
        end, function(c)
            Config.Color_Cosmetic_ChinaHat = c
        end)
        W.cosHalo = CosHeadMod:AddCheckbox("Floating Halo", Config.Cosmetic_Halo, Config.Color_Cosmetic_Halo or Color3.fromRGB(255, 225, 100), function(v)
            Config.Cosmetic_Halo = v
        end, function(c)
            Config.Color_Cosmetic_Halo = c
        end)
        W.cosHaloStyle = CosHeadMod:AddDropdown("Halo Style", { "Angel Ring", "Star Crown", "Double Orbit" }, Config.Cosmetic_HaloStyle or "Angel Ring", function(v)
            Config.Cosmetic_HaloStyle = v
        end)

        local CosWingMod = WindowObj:CreateModule("Miscellaneous_Cosmetics", "Left", "Wings", "")
        W.cosWings = CosWingMod:AddCheckbox("Enable Wings", Config.Cosmetic_Wings, Config.Color_Cosmetic_Wings or Color3.fromRGB(155, 105, 255), function(v)
            Config.Cosmetic_Wings = v
        end, function(c)
            Config.Color_Cosmetic_Wings = c
        end)
        W.cosWingStyle = CosWingMod:AddDropdown("Wing Style", { "Cyber Neon", "Angel Feather", "Demon Bat" }, Config.Cosmetic_WingStyle or "Cyber Neon", function(v)
            Config.Cosmetic_WingStyle = v
        end)
        W.cosWingScale = CosWingMod:AddSlider("Wing Size", 50, 180, math.floor(Config.Cosmetic_WingScale or 100), "%", function(v)
            Config.Cosmetic_WingScale = v
        end)

        local CosCircleMod = WindowObj:CreateModule("Miscellaneous_Cosmetics", "Right", "Magic Circle", "")
        W.cosCircle = CosCircleMod:AddCheckbox("Underfoot Sigil", Config.Cosmetic_MagicCircle, Config.Color_Cosmetic_MagicCircle or Color3.fromRGB(140, 95, 255), function(v)
            Config.Cosmetic_MagicCircle = v
        end, function(c)
            Config.Color_Cosmetic_MagicCircle = c
        end)
        W.cosCircleStyle = CosCircleMod:AddDropdown("Sigil Style", { "Hexagram Sigil", "Pentagram", "Arcane Clock" }, Config.Cosmetic_CircleStyle or "Hexagram Sigil", function(v)
            Config.Cosmetic_CircleStyle = v
        end)
        W.cosCircleRad = CosCircleMod:AddSlider("Circle Radius", 20, 90, math.floor(Config.Cosmetic_CircleRadius or 45), "%", function(v)
            Config.Cosmetic_CircleRadius = v
        end)
        W.cosCircleSpd = CosCircleMod:AddSlider("Rotate Speed", 20, 300, math.floor(Config.Cosmetic_CircleSpeed or 100), "%", function(v)
            Config.Cosmetic_CircleSpeed = v
        end)

        local CosFxMod = WindowObj:CreateModule("Miscellaneous_Cosmetics", "Right", "Body & Motion FX", "")
        W.cosOrbs = CosFxMod:AddCheckbox("Orbiting Orbs", Config.Cosmetic_OrbitOrbs, Config.Color_Cosmetic_OrbitOrbs or Color3.fromRGB(90, 230, 255), function(v)
            Config.Cosmetic_OrbitOrbs = v
        end, function(c)
            Config.Color_Cosmetic_OrbitOrbs = c
        end)
        W.cosJumpWave = CosFxMod:AddCheckbox("Jump Shockwave", Config.Cosmetic_JumpWave, Config.Color_Cosmetic_JumpWave or Color3.fromRGB(130, 200, 255), function(v)
            Config.Cosmetic_JumpWave = v
        end, function(c)
            Config.Color_Cosmetic_JumpWave = c
        end)
        W.cosRainbow = CosFxMod:AddCheckbox("Rainbow Chroma", Config.Cosmetic_Rainbow, nil, function(v)
            Config.Cosmetic_Rainbow = v
        end)
    end

    table.insert(ConfigSys.SyncHandlers, function()
        W.fov.Set((Config.CustomFOVEnabled == true or Config.CustomFOV == true), true)
        W.fov.SetSlider(Config.FOV or Config.FOVValue or 80, true)
        if W.kReveal then W.kReveal.Set(Config.Alert_KillerReveal ~= false, true) end
        if W.noKCol then W.noKCol.Set(Config.NoKillerCollision == true, true) end
        if W.ccEn then W.ccEn.Set(Config.CustomCam_Enabled == true, true) end
        if W.ccPreset then W.ccPreset.Set(Config.CustomCam_Preset or "DBD Movement", true) end
        if W.ccLockDist then W.ccLockDist.Set(Config.CustomCam_LockDist ~= false, true) end
        if W.ccWallClip then W.ccWallClip.Set(Config.CustomCam_WallClip ~= false, true) end
        if W.ccDist then W.ccDist.Set(math.floor(Config.CustomCam_Distance or 10), true) end
        if W.ccLag then W.ccLag.Set(math.floor(Config.CustomCam_Lag or 78), true) end
        if W.ccX then W.ccX.Set(math.floor(Config.CustomCam_OffsetX or 0), true) end
        if W.ccY then W.ccY.Set(math.floor(Config.CustomCam_OffsetY or 24), true) end
        if W.ccZ then W.ccZ.Set(math.floor(Config.CustomCam_OffsetZ or 0), true) end
        if W.stretched then
            W.stretched.Set(Config.StretchedEnabled == true, true)
            W.stretched.SetSlider(Config.StretchedAmount or 133, true)
        end
        W.fv.Set(Config.AlwaysFastVault == true, true)
        if W.fv.SetKey then W.fv.SetKey(Config.AlwaysFastVaultKeyCode, true) end
        if W.survVaultSpeed then
            W.survVaultSpeed.Set(Config.Surv_VaultSpeedEnabled == true, true)
            W.survVaultSpeed.SetSlider(math.clamp(math.floor(tonumber(Config.Surv_VaultSpeed) or 130), 100, 200), true)
            if ctx and ctx.SyncSurvVaultSpeed then pcall(ctx.SyncSurvVaultSpeed) end
        end
        if W.survQuickRecovery then
            W.survQuickRecovery.Set(Config.Surv_QuickRecovery == true, true)
            W.survQuickRecovery.SetSlider(math.clamp(math.floor(tonumber(Config.Surv_QuickRecoveryBoost) or 30), 10, 80), true)
        end
        if W.survPerfectLanding then
            W.survPerfectLanding.Set(Config.Surv_PerfectLanding == true, true)
            W.survPerfectLanding.SetSlider(math.clamp(math.floor(tonumber(Config.Surv_PerfectLandingBoost) or 40), 10, 70), true)
            if ctx and ctx.SyncPerfectLanding then pcall(ctx.SyncPerfectLanding) end
        end
        if not Config.Surv_QuickRecovery and not Config.Surv_PerfectLanding and ctx and ctx.StopQuickRecovery then
            pcall(ctx.StopQuickRecovery)
        end
        if W.survFlowstate then
            W.survFlowstate.Set(Config.Surv_Flowstate == true, true)
            W.survFlowstate.SetSlider(math.clamp(math.floor(tonumber(Config.Surv_FlowstateCd) or 30), 0, 60), true)
            if ctx and ctx.SyncFlowstate then pcall(ctx.SyncFlowstate) end
        end
        if W.abyssCrouch then W.abyssCrouch.Set(Config.AutoCrouch_Abyss == true, true) end
        if W.veilDodge then W.veilDodge.Set(Config.AutoDodge_Veil == true, true) end
        if W.avCopyEn then W.avCopyEn.Set(Config.AvatarCopy_Enabled == true, true) end
        if W.avBlurName then W.avBlurName.Set(Config.AvatarCopy_BlurName == true, true) end
        if W.avInput then W.avInput.Set(Config.AvatarCopy_Username or "") end
        if W.avSavedDrop then
            local opts = GetSavedAvatarOptions()
            local matchOpt = "None"
            local curU = tostring(Config.AvatarCopy_Username or ""):gsub("^%s+", ""):gsub("%s+$", "")
            for _, o in ipairs(opts) do
                if o ~= "None" and o:lower() == curU:lower() then matchOpt = o; break end
            end
            W.avSavedDrop.Refresh(opts, matchOpt)
        end
        refreshAvatarBlurControls()
        W.scGen.Set(Config.AutoSkillCheck == true, true); if W.scGen.SetOption then W.scGen.SetOption(Config.AutoSkillCheckMode or "Perfect", true) end
        W.scTrap.Set(Config.AutoSkillCheck_Trap == true, true)
        W.blind.Set(Config.BlindProgressEnabled == true, true)
        if W.flLock then
            W.flLock.Set(Config.Surv_FlashlightLock == true, true)
            W.flLock.SetSlider(math.floor(Config.Surv_FlashlightLockSmooth or 18), true)
        end
        if W.survFakeLook then
            W.survFakeLook.Set(Config.Surv_FakeBackLook == true, true)
            W.survFakeLook.SetKey(Config.Surv_FakeBackLookKeyCode, true)
        end
        if W.survMoonwalk then
            W.survMoonwalk.Set(Config.Surv_Moonwalk == true, true)
            W.survMoonwalk.SetKey(Config.Surv_MoonwalkKeyCode, true)
        end
        if W.survAntiFallSlow then
            W.survAntiFallSlow.Set(Config.Surv_AntiFallSlow == true, true)
        end
        if W.survConstSpeed then
            W.survConstSpeed.Set(Config.Surv_ConstSpeedEnabled == true, true)
            W.survConstSpeed.SetSlider(math.clamp(math.floor(tonumber(Config.Surv_ConstSpeedPct) or 2), 1, 2), true)
            if ctx and ctx.SyncConstSpeed then pcall(ctx.SyncConstSpeed) end
        end
        if W.survNoTurnSlow then
            W.survNoTurnSlow.Set(Config.Surv_NoTurnSlow == true, true)
            if ctx and ctx.SyncNoTurnSlow then pcall(ctx.SyncNoTurnSlow) end
        end
        if W.autoPallet then
            W.autoPallet.Set(Config.AutoPallet_Enabled == true, true)
        end
        if W.autoPalletWarp then
            W.autoPalletWarp.Set(Config.AutoPallet_Warp == true, true)
            W.autoPalletWarp.SetSlider(math.floor(Config.AutoPallet_WarpRange or 10), true)
        end
        if W.autoPalletKillerDist then
            W.autoPalletKillerDist.Set(math.floor(Config.AutoPallet_KillerDist or 5), true)
        end
        if W.deadHard then
            W.deadHard.Set(Config.Surv_DeadHard == true, true)
            W.deadHard.SetKey(Config.Surv_DeadHardKeyCode, true)
        end
        if W.deadHardBtn then W.deadHardBtn.Set(Config.Surv_DeadHardBtn ~= false, true) end
        if W.deadHardDist then W.deadHardDist.Set(math.floor(Config.Surv_DeadHardDist or 9), true) end
        if W.deadHardCd then W.deadHardCd.Set(math.floor(Config.Surv_DeadHardCd or 3), true) end
        if W.riotRot then
            W.riotRot.Set(Config.RiotShield_RotEnabled == true, true)
            W.riotRot.SetSlider(math.clamp(math.floor(tonumber(Config.RiotShield_RotSpeed) or 4), 1, 12), true)
        end
        if W.riotAim then W.riotAim.Set(Config.RiotShield_AimEnabled == true, true) end
        if W.butcherHookSilent then W.butcherHookSilent.Set(Config.Butcher_HookSilentAim == true, true) end
        if W.hiddenDashLock then
            W.hiddenDashLock.Set(Config.Hidden_DashLock == true, true)
            W.hiddenDashLock.SetSlider(math.floor(Config.Hidden_LockSmooth or 22), true)
        end
        if W.killerLungeLock then
            W.killerLungeLock.Set(Config.Killer_LungeLock == true, true)
            W.killerLungeLock.SetSlider(math.floor(Config.Killer_LungeLockSmooth or 18), true)
        end
        if W.killerFastVault then
            W.killerFastVault.Set(Config.Killer_FastVault == true, true)
            W.killerFastVault.SetSlider(math.clamp(math.floor(tonumber(Config.Killer_FastVaultSpeed) or 150), 100, 300), true)
            if ctx and ctx.SyncKillerFastVault then pcall(ctx.SyncKillerFastVault) end
        end
        W.fb.Set(Config.Fullbright == true, true)
        W.nf.Set((Config.NoFog == true or Config.RemoveFog == true), true)
        if ConfigSys.SyncWorldPresetVisual then ConfigSys.SyncWorldPresetVisual(Config.SelectedWorldPreset) end
        syncWorldCustomUI()
        syncCosmeticsUI()
    end)

    end

    do
    local LegitTab = WindowObj:CreateAccordionTab("Legit", "rbxassetid://7733765307", { "Twist of Fate", "Veil", "Parry" })
    local W = {}

    do
        local TwistCombat = WindowObj:CreateModule("Legit_Twist of Fate", "Left", "Combat", "")
        W.tofSilent = TwistCombat:AddCheckboxWithDropdown("Silent Aim", Config.Tof_SilentAim, { "Legit", "Semi-Legit", "Instant" }, Config.Tof_ShootMode or "Legit", function(v)
            Config.Tof_SilentAim = v
            if v and TofCombat and TofCombat.EnsureHooksActive then
                TofCombat.EnsureHooksActive()
            end
            if TofCombat and TofCombat.SyncFovWithAimbot then
                TofCombat.SyncFovWithAimbot("SilentAim")
            end
        end, function(mode)
            Config.Tof_ShootMode = mode
            if TofCombat and TofCombat.EnsureHooksActive then TofCombat.EnsureHooksActive() end
            if TofCombat and TofCombat.ApplyShootMode then TofCombat.ApplyShootMode() end
        end, "Mode")
        W.tofAim = TwistCombat:AddCheckboxWithKeybind("Aimbot", Config.Tof_Aimbot, Config.Tof_AimKeyCode, function(v)
            Config.Tof_Aimbot = v
            if v and TofCombat and TofCombat.EnsureHooksActive then
                TofCombat.EnsureHooksActive()
            end
            if TofCombat and TofCombat.SyncFovWithAimbot then
                TofCombat.SyncFovWithAimbot("Aimbot")
            end
            if ctx.UpdateKeybindsHUD then pcall(ctx.UpdateKeybindsHUD) end
        end, function(key)
            Config.Tof_AimKeyCode = key
            Config.Tof_AimKeyName = ConfigSys.FormatKey(key)
            Config.Tof_AimKeyType = key and ((key.EnumType == Enum.UserInputType) and "Mouse" or "Keyboard") or "None"
            if ctx.UpdateKeybindsHUD then pcall(ctx.UpdateKeybindsHUD) end
        end, { key = "Tof_AimMob", title = "Twist Aimbot", order = 1 })
        ConfigSys.KeyedWidgets.Tof_Aimbot = W.tofAim
        W.tofWallCheck = TwistCombat:AddCheckbox("Wall Check", Config.Tof_WallCheck ~= false, nil, function(v)
            Config.Tof_WallCheck = v
        end)

        local TwistSettings = WindowObj:CreateModule("Legit_Twist of Fate", "Right", "Settings", "")
        W.tofFovEn = TwistSettings:AddCheckbox("FOV Circle", Config.Tof_ShowFOV, Config.Color_Tof_FOV or Color3.fromRGB(80, 220, 255),
            function(v)
                Config.Tof_ShowFOV = v
                if TofCombat and TofCombat.FovCircle then TofCombat.FovCircle.Visible = v end
            end,
            function(c)
                Config.Color_Tof_FOV = c
                if TofCombat and TofCombat.FovCircle then TofCombat.FovCircle.Color = c end
            end
        )
        W.tofFovRad = TwistSettings:AddSlider("FOV Radius", 30, 800, math.floor(Config.Tof_FOV or 220), "", function(v)
            Config.Tof_FOV = v
            if TofCombat and TofCombat.FovCircle then TofCombat.FovCircle.Radius = v end
        end)
        W.tofSmooth = TwistSettings:AddSlider("Smoothness", 1, 25, math.floor(Config.Tof_AimbotSmooth or 10), "", function(v)
            Config.Tof_AimbotSmooth = v
        end)
        W.tofLaser = TwistSettings:AddCheckbox("Laser Tracer", Config.Tof_Laser, Config.Color_Tof_Laser or Color3.fromRGB(255, 60, 60),
            function(v) Config.Tof_Laser = v end,
            function(c) Config.Color_Tof_Laser = c end
        )
        W.tofLaserSize = TwistSettings:AddSlider("Laser Size", 3, 80, math.floor(Config.Tof_LaserSize or 11), "", function(v)
            Config.Tof_LaserSize = v
        end)
        W.tofLaserDur = TwistSettings:AddSlider("Laser Duration", 200, 2000, math.floor((Config.Tof_LaserDuration or 0.6) * 1000), " ms", function(v)
            Config.Tof_LaserDuration = v / 1000
        end)
        W.tofHm = TwistSettings:AddCheckbox("Hitmarker", Config.Hitmarker, Config.Color_Hitmarker or Color3.fromRGB(255, 255, 255),
            function(v) Config.Hitmarker = v end,
            function(c) Config.Color_Hitmarker = c end
        )
        W.tofHmMode = TwistSettings:AddDropdown("Hitmarker Position", { "On Killer", "Screen Center" }, Config.HitmarkerMode or "On Killer", function(v)
            Config.HitmarkerMode = v
        end)
        W.tofHmSound = TwistSettings:AddDropdown("Hitmarker Sound", { "CoD", "Neverlose", "Skeet", "Bell", "Rust", "Bonk", "Minecraft", "None" }, Config.HitmarkerSound or "CoD", function(v)
            local prevSound = Config.HitmarkerSound
            Config.HitmarkerSound = v
            if TofCombat and TofCombat.PlayHitSound and prevSound ~= v then
                TofCombat.PlayHitSound(v, Config.HitmarkerVolume or 1.0)
            end
        end)
        W.tofHmVol = TwistSettings:AddSlider("Hit Sound Volume", 10, 200, math.floor((Config.HitmarkerVolume or 1.0) * 100), "%", function(v)
            Config.HitmarkerVolume = v / 100
        end)
    end

    do
        local VeilCombat = WindowObj:CreateModule("Legit_Veil", "Left", "Combat", "")
        W.veilSilent = VeilCombat:AddCheckboxWithDropdown("Silent Aim", Config.Veil_SilentAim, { "Random", "Closest Part", "Torso", "Head", "Arms", "Legs" }, Config.Veil_Hitbox or "Random", function(v)
            Config.Veil_SilentAim = v
            if v and TofCombat and TofCombat.EnsureVeilHooks then TofCombat.EnsureVeilHooks() end
        end, function(mode)
            Config.Veil_Hitbox = mode
        end, "Hitbox")
        W.veilAim = VeilCombat:AddCheckboxWithKeybind("Aimbot", Config.Veil_Aimbot, Config.Veil_AimKeyCode, function(v)
            Config.Veil_Aimbot = v
            if v and TofCombat and TofCombat.EnsureVeilHooks then TofCombat.EnsureVeilHooks() end
            if ctx.UpdateKeybindsHUD then pcall(ctx.UpdateKeybindsHUD) end
        end, function(key)
            Config.Veil_AimKeyCode = key
            Config.Veil_AimKeyName = ConfigSys.FormatKey(key)
            Config.Veil_AimKeyType = key and ((key.EnumType == Enum.UserInputType) and "Mouse" or "Keyboard") or "None"
            if ctx.UpdateKeybindsHUD then pcall(ctx.UpdateKeybindsHUD) end
        end, { key = "Veil_AimMob", title = "Veil Aimbot", order = 2 })
        ConfigSys.KeyedWidgets.Veil_Aimbot = W.veilAim
        W.veilLineup = VeilCombat:AddCheckbox("Throw Lineup", Config.Veil_ThrowLineup, Config.Color_Veil_Lineup or Color3.fromRGB(80, 230, 255),
            function(v) Config.Veil_ThrowLineup = v end,
            function(c) Config.Color_Veil_Lineup = c end
        )
        W.veilLaser = VeilCombat:AddCheckbox("Laser Tracer", Config.Veil_Laser, Config.Color_Veil_Laser or Color3.fromRGB(255, 60, 60),
            function(v) Config.Veil_Laser = v end,
            function(c) Config.Color_Veil_Laser = c end
        )
        W.veilLaserSize = VeilCombat:AddSlider("Laser Size", 3, 80, math.floor(Config.Veil_LaserSize or 20), "", function(v)
            Config.Veil_LaserSize = v
        end)
        W.veilAuto = VeilCombat:AddCheckbox("Auto Target", Config.Veil_AutoOpenTarget ~= false, nil, function(v)
            Config.Veil_AutoOpenTarget = v
        end)
        W.veilWallCheck = VeilCombat:AddCheckbox("Wall Check", Config.Veil_WallCheck ~= false, nil, function(v)
            Config.Veil_WallCheck = v
        end)

        local VeilSettings = WindowObj:CreateModule("Legit_Veil", "Right", "Visuals", "")
        W.veilCh = VeilSettings:AddCheckbox("Crosshair", Config.Veil_Crosshair, Config.Color_Veil_Crosshair or Color3.fromRGB(235, 245, 255),
            function(v) Config.Veil_Crosshair = v end,
            function(c) Config.Color_Veil_Crosshair = c end
        )
        W.veilChSz = VeilSettings:AddSlider("Crosshair Size", 4, 25, math.floor(Config.Veil_CrosshairSize or 8), "", function(v)
            Config.Veil_CrosshairSize = v
        end)
        W.veilTarget = VeilSettings:AddCheckbox("Target Name", Config.Veil_ShowTargetName ~= false, nil, function(v)
            Config.Veil_ShowTargetName = v
        end)
        W.veilFovEn = VeilSettings:AddCheckbox("FOV Circle", Config.Veil_ShowFOV ~= false, Config.Color_Veil_FOV or Color3.fromRGB(235, 245, 255),
            function(v) Config.Veil_ShowFOV = v end,
            function(c) Config.Color_Veil_FOV = c end
        )
        W.veilFov = VeilSettings:AddSlider("FOV Radius", 50, 800, math.floor(Config.Veil_FOV or 350), "", function(v)
            Config.Veil_FOV = v
        end)
        W.veilSmooth = VeilSettings:AddSlider("Smoothness", 1, 25, math.floor(Config.Veil_AimbotSmooth or 10), "", function(v)
            Config.Veil_AimbotSmooth = v
        end)
        W.veilHm = VeilSettings:AddCheckbox("Hitmarker", Config.Veil_Hitmarker ~= false, Config.Color_Veil_Hitmarker or Color3.fromRGB(255, 255, 255),
            function(v) Config.Veil_Hitmarker = v end,
            function(c) Config.Color_Veil_Hitmarker = c end
        )
        W.veilHmSound = VeilSettings:AddDropdown("Hitmarker Sound", { "CoD", "Neverlose", "Skeet", "Bell", "Rust", "Bonk", "Minecraft", "None" }, Config.HitmarkerSound or "CoD", function(v)
            local prevSound = Config.HitmarkerSound
            Config.HitmarkerSound = v
            if TofCombat and TofCombat.PlayHitSound and prevSound ~= v then
                TofCombat.PlayHitSound(v, Config.HitmarkerVolume or 1.0)
            end
        end)
        W.veilHmVol = VeilSettings:AddSlider("Hit Sound Volume", 10, 200, math.floor((Config.HitmarkerVolume or 1.0) * 100), "%", function(v)
            Config.HitmarkerVolume = v / 100
        end)
    end

    do
        local ParryAuto = WindowObj:CreateModule("Legit_Parry", "Left", "Auto Parry", "")
        W.parry = ParryAuto:AddCheckboxWithKeybind("Auto Parry", Config.AutoParry_Enabled, Config.AutoParry_KeyCode, function(v)
            Config.AutoParry_Enabled = v
            local ap = AutoParry or _G.AutoParry or (getgenv and getgenv().AutoParry) or _G.Nexara_VD_AutoParry
            if ap and ap.UpdateCircle then ap.LastCircleUpdateClock = nil; ap.UpdateCircle() end
            if ctx.UpdateKeybindsHUD then pcall(ctx.UpdateKeybindsHUD) end
        end, function(key)
            Config.AutoParry_KeyCode = key
            Config.AutoParry_KeyName = ConfigSys.FormatKey(key)
            Config.AutoParry_KeyType = key and ((key.EnumType == Enum.UserInputType) and "Mouse" or "Keyboard") or "None"
            if ctx.UpdateKeybindsHUD then pcall(ctx.UpdateKeybindsHUD) end
        end, { key = "AutoParry_Mob", title = "Auto Parry", order = 3 })
        ConfigSys.KeyedWidgets.AutoParry_Enabled = W.parry
        W.pRad = ParryAuto:AddSlider("Parry Radius", 6, 20, math.floor(Config.AutoParry_Radius or 12), " studs", function(v)
            Config.AutoParry_Radius = v
            local ap = AutoParry or _G.AutoParry or (getgenv and getgenv().AutoParry) or _G.Nexara_VD_AutoParry
            if ap and ap.UpdateCircle then ap.LastCircleUpdateClock = nil; ap.UpdateCircle() end
        end)
        W.pShowRad = ParryAuto:AddCheckbox("Radius Circle", Config.AutoParry_ShowRadius ~= false, Config.Color_AutoParry_Radius or Color3.fromRGB(150, 85, 255),
            function(v)
                Config.AutoParry_ShowRadius = v
                local ap = AutoParry or _G.AutoParry or (getgenv and getgenv().AutoParry) or _G.Nexara_VD_AutoParry
                if ap and ap.UpdateCircle then ap.LastCircleUpdateClock = nil; ap.UpdateCircle() end
            end,
            function(c)
                Config.Color_AutoParry_Radius = c
                local ap = AutoParry or _G.AutoParry or (getgenv and getgenv().AutoParry) or _G.Nexara_VD_AutoParry
                if ap and ap.UpdateCircle then ap.LastCircleUpdateClock = nil; ap.UpdateCircle() end
            end
        )
        W.pLegit = ParryAuto:AddCheckbox("Legit Mode", Config.AutoParry_LegitMode == true, nil, function(v)
            Config.AutoParry_LegitMode = (v == true)
        end)
        W.pAntiFake = ParryAuto:AddCheckbox("Anti-Fake (Beta)", Config.AutoParry_AntiFake == true, nil, function(v)
            Config.AutoParry_AntiFake = (v == true)
        end)
        ConfigSys.KeyedWidgets.AutoParry_AntiFake = W.pAntiFake

        local ParrySkills = WindowObj:CreateModule("Legit_Parry", "Right", "Killer Skills", "")
        W.pFrenzy = ParrySkills:AddCheckbox("Frenzy Slash", Config.AutoParry_Skill_Frenzy, nil, function(v)
            Config.AutoParry_Skill_Frenzy = v
        end)
        W.pShadow = ParrySkills:AddCheckbox("Shadow Leap", Config.AutoParry_Skill_ShadowLeap, nil, function(v)
            Config.AutoParry_Skill_ShadowLeap = v
        end)
        W.pDark = ParrySkills:AddCheckbox("Dark Severance", Config.AutoParry_Skill_DarkSeverance, nil, function(v)
            Config.AutoParry_Skill_DarkSeverance = v
        end)
        W.pChain = ParrySkills:AddCheckbox("Chainsaw Dash", Config.AutoParry_Skill_ChainsawDash, nil, function(v)
            Config.AutoParry_Skill_ChainsawDash = v
        end)
    end

    table.insert(ConfigSys.SyncHandlers, function()
        W.tofSilent.Set(Config.Tof_SilentAim == true, true); W.tofSilent.SetOption(Config.Tof_ShootMode or "Legit", true)
        W.tofAim.Set(Config.Tof_Aimbot == true, true); W.tofAim.SetKey(Config.Tof_AimKeyCode, true)
        if W.tofWallCheck then W.tofWallCheck.Set(Config.Tof_WallCheck ~= false, true) end
        W.tofFovEn.Set(Config.Tof_ShowFOV == true, true); W.tofFovEn.SetColor(Config.Color_Tof_FOV)
        W.tofFovRad.Set(Config.Tof_FOV or 220, true)
        W.tofSmooth.Set(Config.Tof_AimbotSmooth or 10, true)
        W.tofLaser.Set(Config.Tof_Laser == true, true); W.tofLaser.SetColor(Config.Color_Tof_Laser)
        if W.tofLaserSize then W.tofLaserSize.Set(math.floor(Config.Tof_LaserSize or 11), true) end
        W.tofLaserDur.Set(math.floor((Config.Tof_LaserDuration or 0.6) * 1000), true)
        W.tofHm.Set(Config.Hitmarker == true, true); W.tofHm.SetColor(Config.Color_Hitmarker)
        W.tofHmMode.Set(Config.HitmarkerMode or "On Killer", true)
        W.tofHmSound.Set(Config.HitmarkerSound or "CoD", true)
        W.tofHmVol.Set(math.floor((Config.HitmarkerVolume or 1.0) * 100), true)
        W.veilSilent.Set(Config.Veil_SilentAim == true, true); W.veilSilent.SetOption(Config.Veil_Hitbox or "Random", true)
        W.veilAim.Set(Config.Veil_Aimbot == true, true); W.veilAim.SetKey(Config.Veil_AimKeyCode, true)
        W.veilLineup.Set(Config.Veil_ThrowLineup == true, true); W.veilLineup.SetColor(Config.Color_Veil_Lineup)
        W.veilLaser.Set(Config.Veil_Laser == true, true); W.veilLaser.SetColor(Config.Color_Veil_Laser)
        if W.veilLaserSize then W.veilLaserSize.Set(math.floor(Config.Veil_LaserSize or 20), true) end
        W.veilAuto.Set(Config.Veil_AutoOpenTarget ~= false, true)
        if W.veilWallCheck then W.veilWallCheck.Set(Config.Veil_WallCheck ~= false, true) end
        W.veilCh.Set(Config.Veil_Crosshair == true, true); W.veilCh.SetColor(Config.Color_Veil_Crosshair)
        W.veilChSz.Set(Config.Veil_CrosshairSize or 8, true)
        W.veilTarget.Set(Config.Veil_ShowTargetName ~= false, true)
        if W.veilFovEn then W.veilFovEn.Set(Config.Veil_ShowFOV ~= false, true); W.veilFovEn.SetColor(Config.Color_Veil_FOV) end
        W.veilFov.Set(Config.Veil_FOV or 350, true)
        W.veilSmooth.Set(Config.Veil_AimbotSmooth or 10, true)
        W.veilHm.Set(Config.Veil_Hitmarker ~= false, true); W.veilHm.SetColor(Config.Color_Veil_Hitmarker)
        W.veilHmSound.Set(Config.HitmarkerSound or "CoD", true)
        W.veilHmVol.Set(math.floor((Config.HitmarkerVolume or 1.0) * 100), true)
        W.parry.Set(Config.AutoParry_Enabled == true, true); W.parry.SetKey(Config.AutoParry_KeyCode, true)
        W.pRad.Set(Config.AutoParry_Radius or 12, true)
        W.pShowRad.Set(Config.AutoParry_ShowRadius ~= false, true); W.pShowRad.SetColor(Config.Color_AutoParry_Radius)
        if W.pLegit then W.pLegit.Set(Config.AutoParry_LegitMode == true, true) end
        if W.pAntiFake then W.pAntiFake.Set(Config.AutoParry_AntiFake == true, true) end
        W.pFrenzy.Set(Config.AutoParry_Skill_Frenzy == true, true)
        W.pShadow.Set(Config.AutoParry_Skill_ShadowLeap == true, true)
        W.pDark.Set(Config.AutoParry_Skill_DarkSeverance == true, true)
        W.pChain.Set(Config.AutoParry_Skill_ChainsawDash == true, true)
    end)
    end

    -- 4.5 AUTO FARM TAB
    do
    local AutoFarmTab = WindowObj:CreateAccordionTab("Auto Farm", "rbxassetid://10734966248")
    local W = {}

    local PumpkinFarmMod = WindowObj:CreateModule("Auto Farm", "Left", "Pumpkin Farm", "")
    W.afPumpkins = PumpkinFarmMod:AddCheckbox("Auto Farm Pumpkins", Config.AutoFarmPumpkins == true, nil, function(v)
        Config.AutoFarmPumpkins = v
    end)
    W.afCrush = PumpkinFarmMod:AddCheckbox("Auto Crush Near Pumpkin", Config.AutoCrushPumpkin == true, nil, function(v)
        Config.AutoCrushPumpkin = v
    end)
    W.afSmartChase = PumpkinFarmMod:AddCheckbox("Vault & Pallet Loop", Config.AutoFarm_SmartChase ~= false, nil, function(v)
        Config.AutoFarm_SmartChase = v
    end)
    W.afAvoid = PumpkinFarmMod:AddSlider("Avoid Killer Radius", 20, 90, math.floor(Config.AutoFarm_AvoidDist or 48), " studs", function(v)
        Config.AutoFarm_AvoidDist = v
    end)
    W.afStatus = PumpkinFarmMod:AddLabel("Status: Idle")

    local ServerHopMod = WindowObj:CreateModule("Auto Farm", "Right", "Server Hop", "")
    W.hopSameReg = ServerHopMod:AddCheckbox("Same Region First", Config.ServerHop_SameRegion ~= false, nil, function(v)
        Config.ServerHop_SameRegion = v
    end)
    W.hopStatus = ServerHopMod:AddLabel("Server: Ready")
    ServerHopMod:AddButton("Hop Server (Starting Soon)", function()
        if ctx.TriggerServerHop then
            task.spawn(function()
                pcall(ctx.TriggerServerHop)
            end)
        end
    end)

    table.insert(ConfigSys.SyncHandlers, function()
        W.afPumpkins.Set(Config.AutoFarmPumpkins == true, true)
        W.afCrush.Set(Config.AutoCrushPumpkin == true, true)
        W.afSmartChase.Set(Config.AutoFarm_SmartChase ~= false, true)
        W.afAvoid.Set(math.clamp(math.floor(tonumber(Config.AutoFarm_AvoidDist) or 48), 20, 90), true)
        W.hopSameReg.Set(Config.ServerHop_SameRegion ~= false, true)
    end)

    local lastUiStat = 0
    ConnectUI(RunService.Heartbeat, function()
        if not MainFrame.Visible or CurrentActivePage ~= Pages["Auto Farm"] then return end
        local now = os.clock()
        if now - lastUiStat < 0.35 then return end
        lastUiStat = now
        if ctx.GetAutoFarmStatus then
            local ok, s = pcall(ctx.GetAutoFarmStatus)
            if ok and type(s) == "string" and W.afStatus.Get() ~= s then
                W.afStatus.Set(s)
            end
        end
        if ctx.GetServerHopStatus then
            local ok, s = pcall(ctx.GetServerHopStatus)
            if ok and type(s) == "string" and W.hopStatus.Get() ~= s then
                W.hopStatus.Set(s)
            end
        end
    end)
    end

    -- 5. PLAYER LIST TAB
    do
    local PlayerlistTab = WindowObj:CreateAccordionTab("Player list", "rbxassetid://10734887784")
    local pageGroup = Pages["Player list"]
    local colFull = pageGroup and pageGroup:FindFirstChild("ColFull", true)

    if colFull then
        local RosterHeaderCard = Instance.new("Frame")
        RosterHeaderCard.Name = "RosterHeaderCard"
        RosterHeaderCard.Size = UDim2.new(1, 0, 0, 36)
        RosterHeaderCard.BackgroundColor3 = Theme.Card
        RosterHeaderCard.BorderSizePixel = 0
        RosterHeaderCard.Parent = colFull

        local RhCorner = Instance.new("UICorner")
        RhCorner.CornerRadius = UDim.new(0, 8)
        RhCorner.Parent = RosterHeaderCard

        local RhStroke = Instance.new("UIStroke")
        RhStroke.Color = Theme.CardStroke
        RhStroke.Thickness = 1
        RhStroke.Parent = RosterHeaderCard

        local RhAccent = Instance.new("Frame")
        RhAccent.Size = UDim2.new(0, 3.5, 0, 18)
        RhAccent.Position = UDim2.new(0, 0, 0.5, -9)
        RhAccent.BackgroundColor3 = Theme.Accent
        RhAccent.BorderSizePixel = 0
        RhAccent.Parent = RosterHeaderCard
        Theme.RegisterAccent(RhAccent, "BackgroundColor3")
        local RhaCorner = Instance.new("UICorner")
        RhaCorner.CornerRadius = UDim.new(0, 2)
        RhaCorner.Parent = RhAccent

        local RhIcon = Instance.new("ImageLabel")
        RhIcon.Size = UDim2.fromOffset(18, 18)
        RhIcon.Position = UDim2.fromOffset(10, 9)
        RhIcon.BackgroundTransparency = 1
        RhIcon.Image = "rbxassetid://10734887784"
        RhIcon.ImageColor3 = Theme.Accent
        RhIcon.Parent = RosterHeaderCard
        Theme.RegisterAccent(RhIcon, "ImageColor3")

        local RhTitle = Instance.new("TextLabel")
        RhTitle.Size = UDim2.new(0, 180, 0, 18)
        RhTitle.Position = UDim2.fromOffset(36, 9)
        RhTitle.BackgroundTransparency = 1
        RhTitle.Text = "Match Info Beta"
        RhTitle.TextColor3 = Theme.Text
        RhTitle.TextSize = 13
        RhTitle.TextXAlignment = Enum.TextXAlignment.Left
        RhTitle.Font = Enum.Font.GothamBold
        RhTitle.Parent = RosterHeaderCard

        local RhCount = Instance.new("TextLabel")
        RhCount.Size = UDim2.new(0, 120, 0, 18)
        RhCount.Position = UDim2.new(1, -130, 0.5, -9)
        RhCount.BackgroundTransparency = 1
        RhCount.Text = "Players: 0"
        RhCount.TextColor3 = Theme.TextMuted
        RhCount.TextSize = 11.5
        RhCount.TextXAlignment = Enum.TextXAlignment.Right
        RhCount.Font = Enum.Font.Gotham
        RhCount.Parent = RosterHeaderCard

        local RosterListContainer = Instance.new("Frame")
        RosterListContainer.Name = "RosterListContainer"
        RosterListContainer.Size = UDim2.new(1, 0, 0, 0)
        RosterListContainer.AutomaticSize = Enum.AutomaticSize.Y
        RosterListContainer.BackgroundTransparency = 1
        RosterListContainer.BorderSizePixel = 0
        RosterListContainer.Parent = colFull

        local RosterListLayout = Instance.new("UIListLayout")
        RosterListLayout.SortOrder = Enum.SortOrder.LayoutOrder
        RosterListLayout.Padding = UDim.new(0, 8)
        RosterListLayout.Parent = RosterListContainer

        local cachedRosterRows = {}

        local function ResolveIsKiller(p)
            if not p then return false end
            if ctx.IsKiller then
                local ok, res = pcall(ctx.IsKiller, p)
                if ok and res ~= nil then return res end
            end
            if p:GetAttribute("Role") == "Killer" or p:GetAttribute("IsKiller") == true then return true end
            local char = p.Character
            if char then
                if char:GetAttribute("Role") == "Killer" or char:GetAttribute("IsKiller") == true then return true end
                local kFolder = workspace:FindFirstChild("Killers")
                if kFolder and char.Parent == kFolder then return true end
            end
            return false
        end

        local KillerPortraitAssets = {
            stalker = "rbxassetid://103152126428958",
            killer = "rbxassetid://109871953202785",
            hidden = "rbxassetid://78670711745259",
            abysswalker = "rbxassetid://130732938373805",
            veil = "rbxassetid://125641063412260",
            slasher = "rbxassetid://75973524824374",
            masked = "rbxassetid://114014915014265",
            cure = "rbxassetid://77234835930882",
            butcher = "rbxassetid://85041751089925",
        }

        local function ResolveKillerPortraitAsset(kType)
            local key = tostring(kType or ""):lower():gsub("^%s*the%s+", ""):gsub("[%s_%-]", "")
            return KillerPortraitAssets[key]
        end

        local function ResolveKillerType(p)
            if not p then return "Killer" end
            if ctx.ResolveKillerType then
                local ok, res = pcall(ctx.ResolveKillerType, p)
                if ok and res then return res end
            end
            local char = p.Character
            if char then
                local morph = tostring(char:GetAttribute("MorphedKiller") or ""):lower()
                if morph ~= "" and morph ~= "nil" and morph ~= "none" then return morph end
                local kAttr = char:GetAttribute("Killer") or char:GetAttribute("SelectedKiller") or p:GetAttribute("SelectedKiller")
                if kAttr and tostring(kAttr) ~= "" then return tostring(kAttr) end
                for _, modelName in ipairs({"Slasher", "Stalker", "Butcher", "Hidden", "Veil", "Cure", "Abysswalker", "Masked", "Killer"}) do
                    if char:FindFirstChild(modelName) or (workspace:FindFirstChild("Killers") and workspace.Killers:FindFirstChild(modelName)) then
                        return modelName
                    end
                end
            end
            return tostring(p:GetAttribute("SelectedKiller") or "Killer")
        end

        local function GetItemDisplay(plr, isK)
            if ctx.GetRosterItemDisplay then
                local ok, name, det, col = pcall(ctx.GetRosterItemDisplay, plr, isK)
                if ok and name then return name, det, col end
            end
            if isK then
                local kType = ResolveKillerType(plr)
                return kType .. " Power", "Ready", Color3.fromRGB(255, 100, 120)
            end
            local char = plr.Character
            local bp = plr:FindFirstChild("Backpack")
            local it = plr:GetAttribute("EquippedItem") or (char and char:GetAttribute("EquippedItem"))
            if not it and bp then
                for _, t in ipairs(bp:GetChildren()) do
                    if t:IsA("Tool") and not t.Name:lower():find("fist") then it = t.Name; break end
                end
            end
            if not it and char then
                for _, t in ipairs(char:GetChildren()) do
                    if t:IsA("Tool") and not t.Name:lower():find("fist") then it = t.Name; break end
                end
            end
            if it and it ~= "" then
                return it, "Ready", Color3.fromRGB(80, 255, 120)
            end
            return "No Item", "---", Theme.TextMuted
        end

        local function FindPerkIconInFolder(perksRoot, clean)
            if not perksRoot then return nil end
            for _, f in ipairs(perksRoot:GetChildren()) do
                if f.Name:lower():gsub("%s+", ""):gsub("[^%a]", "") == clean then
                    for _, t in ipairs({"3", "2", "1"}) do
                        local tObj = f:FindFirstChild(t)
                        if tObj and (tObj:IsA("ImageLabel") or tObj:IsA("ImageButton")) and tObj.Image ~= "" then
                            return tObj.Image
                        end
                    end
                end
            end
            return nil
        end

        local function GetPerkIconAsset(pName)
            if not pName or pName == "" or pName == "---" then return nil end
            if ctx.GetPerkIcon then
                local ok, res = pcall(ctx.GetPerkIcon, pName, 3)
                if ok and res then return res end
            end
            local clean = pName:lower():gsub("%s+", ""):gsub("[^%a]", "")
            local rs = game:GetService("ReplicatedStorage")
            local found = FindPerkIconInFolder(rs:FindFirstChild("Perks"), clean)
            if found then return found end
            local kRoot = rs:FindFirstChild("Killers")
            if kRoot then
                for _, kFolder in ipairs(kRoot:GetChildren()) do
                    found = FindPerkIconInFolder(kFolder:FindFirstChild("Perks"), clean)
                    if found then return found end
                end
            end
            return nil
        end

        local standaloneLocalPerkKey, standaloneLocalPerkClock, standaloneLocalPerks = nil, 0, nil
        local function ResolveStandalonePerks(plr, isK)
            local list = {}
            local rs = game:GetService("ReplicatedStorage")
            if plr == LocalPlayer then
                local kType = tostring(plr:GetAttribute("SelectedKiller") or "Veil")
                local roleKey = isK and ("K_" .. kType) or "S"
                local now = os.clock()
                if standaloneLocalPerkKey == roleKey and (now - standaloneLocalPerkClock) < 2.5 and standaloneLocalPerks then
                    return standaloneLocalPerks
                end
                local rem = rs:FindFirstChild("Remotes")
                local ok, res = false, nil
                if not _G.Nexara_SafeExecMode then
                    if isK then
                        local rf = rem and rem:FindFirstChild("ShopKillers") and rem.ShopKillers:FindFirstChild("GetEquippedKillerPerks")
                        if rf then ok, res = pcall(function() return rf:InvokeServer(kType) end) end
                    else
                        local rf = rem and rem:FindFirstChild("Shop") and rem.Shop:FindFirstChild("GetEquippedPerks")
                        if rf then ok, res = pcall(function() return rf:InvokeServer() end) end
                    end
                end
                if ok and type(res) == "table" then
                    for i = 1, 3 do
                        local e = res[i]
                        local n = type(e) == "table" and (e.name or e.Name) or (type(e) == "string" and e)
                        if type(n) == "string" and n ~= "" and not table.find(list, n) then table.insert(list, n) end
                    end
                    for _, slot in ipairs({"perk1", "perk2", "perk3", "Perk1", "Perk2", "Perk3"}) do
                        local e = res[slot]
                        local n = type(e) == "table" and (e.name or e.Name) or (type(e) == "string" and e)
                        if type(n) == "string" and n ~= "" and not table.find(list, n) and #list < 3 then table.insert(list, n) end
                    end
                end
                standaloneLocalPerkKey = roleKey
                standaloneLocalPerkClock = now
                standaloneLocalPerks = list
                return list
            end
            local mr = rs:FindFirstChild("MatchResults")
            local entry = mr and mr:FindFirstChild(tostring(plr.UserId))
            local raw = entry and entry:GetAttribute("Perks")
            if type(raw) == "string" and raw ~= "" then
                local ok, dec = pcall(function() return game:GetService("HttpService"):JSONDecode(raw) end)
                if ok and type(dec) == "table" then
                    for _, e in ipairs(dec) do
                        local n = type(e) == "table" and e.name
                        if type(n) == "string" and n ~= "" and not table.find(list, n) and #list < 3 then table.insert(list, n) end
                    end
                end
            end
            return list
        end

        local function GetItemIconAsset(iName)
            if not iName or iName == "" or iName == "No Item" then return nil end
            if ctx.GetItemIcon then
                local ok, res = pcall(ctx.GetItemIcon, iName)
                if ok and res then return res end
            end
            local rs = game:GetService("ReplicatedStorage")
            local itFolder = rs:FindFirstChild("Items")
            if itFolder then
                local itLower = iName:lower()
                for _, it in ipairs(itFolder:GetChildren()) do
                    if it.Name:lower() == itLower or itLower:find(it.Name:lower(), 1, true) then
                        if it:IsA("Decal") and it.Texture ~= "" then
                            return it.Texture
                        end
                        local defObj = it:FindFirstChild("Default", true)
                        if defObj and (defObj:IsA("ImageLabel") or defObj:IsA("ImageButton")) and defObj.Image ~= "" then
                            return defObj.Image
                        end
                    end
                end
            end
            return nil
        end

        local function CreatePlayerRow(plr)
            local card = Instance.new("Frame")
            card.Name = "PlayerCard_" .. plr.Name
            card.Size = UDim2.new(1, 0, 0, 102)
            card.BackgroundColor3 = Theme.Card
            card.BorderSizePixel = 0
            card.Parent = RosterListContainer

            local CardCorner = Instance.new("UICorner")
            CardCorner.CornerRadius = UDim.new(0, 8)
            CardCorner.Parent = card

            local CardStroke = Instance.new("UIStroke")
            CardStroke.Color = Theme.CardStroke
            CardStroke.Thickness = 1
            CardStroke.Parent = card

            -- Left vertical accent line
            local accentBar = Instance.new("Frame")
            accentBar.Size = UDim2.new(0, 3.5, 1, -16)
            accentBar.Position = UDim2.new(0, 0, 0.5, 0)
            accentBar.AnchorPoint = Vector2.new(0, 0.5)
            accentBar.BackgroundColor3 = Theme.Accent
            accentBar.BorderSizePixel = 0
            accentBar.Parent = card
            local AbCorner = Instance.new("UICorner")
            AbCorner.CornerRadius = UDim.new(0, 2)
            AbCorner.Parent = accentBar

            -- Avatar Headshot Frame
            local avatarBox = Instance.new("Frame")
            avatarBox.Size = UDim2.fromOffset(64, 64)
            avatarBox.Position = UDim2.new(0, 14, 0.5, 0)
            avatarBox.AnchorPoint = Vector2.new(0, 0.5)
            avatarBox.BackgroundColor3 = Theme.Input
            avatarBox.BorderSizePixel = 0
            avatarBox.ClipsDescendants = true
            avatarBox.Parent = card
            local AvCorner = Instance.new("UICorner")
            AvCorner.CornerRadius = UDim.new(0, 8)
            AvCorner.Parent = avatarBox
            local avatarStroke = Instance.new("UIStroke")
            avatarStroke.Color = Theme.Accent
            avatarStroke.Thickness = 1.3
            avatarStroke.Parent = avatarBox

            local avatarImg = Instance.new("ImageLabel")
            avatarImg.Size = UDim2.new(1, 0, 1, 0)
            avatarImg.BackgroundTransparency = 1
            avatarImg.ScaleType = Enum.ScaleType.Fit
            avatarImg.Image = "rbxthumb://type=AvatarHeadShot&id=" .. plr.UserId .. "&w=150&h=150"
            avatarImg.Parent = avatarBox
            local AiCorner = Instance.new("UICorner")
            AiCorner.CornerRadius = UDim.new(0, 8)
            AiCorner.Parent = avatarImg

            -- Level Badge (Top-left corner of avatar)
            local lvlBadge = Instance.new("Frame")
            lvlBadge.Size = UDim2.fromOffset(19, 16)
            lvlBadge.Position = UDim2.fromOffset(8, 7)
            lvlBadge.BackgroundColor3 = Color3.fromRGB(12, 14, 20)
            lvlBadge.BorderSizePixel = 0
            lvlBadge.ZIndex = 8
            lvlBadge.Parent = card
            local LbCorner = Instance.new("UICorner")
            LbCorner.CornerRadius = UDim.new(0, 4)
            LbCorner.Parent = lvlBadge
            local lvlStroke = Instance.new("UIStroke")
            lvlStroke.Color = Theme.Accent
            lvlStroke.Thickness = 1
            lvlStroke.Parent = lvlBadge

            local lvlText = Instance.new("TextLabel")
            lvlText.Size = UDim2.new(1, 0, 1, 0)
            lvlText.BackgroundTransparency = 1
            lvlText.Text = "1"
            lvlText.TextColor3 = Color3.fromRGB(240, 245, 255)
            lvlText.TextSize = 8.5
            lvlText.Font = Enum.Font.GothamBold
            lvlText.ZIndex = 9
            lvlText.Parent = lvlBadge

            -- Top Row: Left has Name & @Username, Right has Platform Icon, Role & Status
            local topRow = Instance.new("Frame")
            topRow.Size = UDim2.new(1, -104, 0, 18)
            topRow.Position = UDim2.fromOffset(90, 10)
            topRow.BackgroundTransparency = 1
            topRow.Parent = card

            -- Left container: Name & @Username
            local nameContainer = Instance.new("Frame")
            nameContainer.Size = UDim2.new(0.55, 0, 1, 0)
            nameContainer.BackgroundTransparency = 1
            nameContainer.Parent = topRow
            local nameLayout = Instance.new("UIListLayout")
            nameLayout.FillDirection = Enum.FillDirection.Horizontal
            nameLayout.VerticalAlignment = Enum.VerticalAlignment.Center
            nameLayout.SortOrder = Enum.SortOrder.LayoutOrder
            nameLayout.Padding = UDim.new(0, 6)
            nameLayout.Parent = nameContainer

            local nameLabel = Instance.new("TextLabel")
            nameLabel.AutomaticSize = Enum.AutomaticSize.X
            nameLabel.Size = UDim2.new(0, 0, 1, 0)
            nameLabel.BackgroundTransparency = 1
            nameLabel.Text = (plr == LocalPlayer and "★ " or "") .. plr.DisplayName
            nameLabel.TextColor3 = Theme.Text
            nameLabel.TextSize = 13
            nameLabel.TextXAlignment = Enum.TextXAlignment.Left
            nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
            nameLabel.Font = Enum.Font.GothamBold
            nameLabel.LayoutOrder = 1
            nameLabel.Parent = nameContainer

            local userLabel = Instance.new("TextLabel")
            userLabel.AutomaticSize = Enum.AutomaticSize.X
            userLabel.Size = UDim2.new(0, 0, 1, 0)
            userLabel.BackgroundTransparency = 1
            userLabel.Text = "@" .. plr.Name
            userLabel.TextColor3 = Theme.TextMuted
            userLabel.TextSize = 10
            userLabel.TextXAlignment = Enum.TextXAlignment.Left
            userLabel.TextTruncate = Enum.TextTruncate.AtEnd
            userLabel.Font = Enum.Font.Gotham
            userLabel.LayoutOrder = 2
            userLabel.Parent = nameContainer

            -- Right container: Platform Icon + Role / Killer Name + Status
            local topRightContainer = Instance.new("Frame")
            topRightContainer.AnchorPoint = Vector2.new(1, 0)
            topRightContainer.Position = UDim2.new(1, 0, 0, 0)
            topRightContainer.Size = UDim2.new(0.45, 0, 1, 0)
            topRightContainer.BackgroundTransparency = 1
            topRightContainer.Parent = topRow
            local rightLayout = Instance.new("UIListLayout")
            rightLayout.FillDirection = Enum.FillDirection.Horizontal
            rightLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
            rightLayout.VerticalAlignment = Enum.VerticalAlignment.Center
            rightLayout.SortOrder = Enum.SortOrder.LayoutOrder
            rightLayout.Padding = UDim.new(0, 8)
            rightLayout.Parent = topRightContainer

            -- Platform Icon (PC / Mobile / Console)
            local platIcon = Instance.new("ImageLabel")
            platIcon.Name = "PlatformIcon"
            platIcon.Size = UDim2.fromOffset(16, 16)
            platIcon.BackgroundTransparency = 1
            platIcon.ScaleType = Enum.ScaleType.Fit
            platIcon.Image = "rbxassetid://10734896881" -- PC Monitor default
            platIcon.ImageColor3 = Color3.fromRGB(180, 205, 235)
            platIcon.LayoutOrder = 1
            platIcon.Parent = topRightContainer

            -- Role / Killer Name Text
            local roleText = Instance.new("TextLabel")
            roleText.Name = "RoleText"
            roleText.AutomaticSize = Enum.AutomaticSize.X
            roleText.Size = UDim2.new(0, 0, 1, 0)
            roleText.BackgroundTransparency = 1
            roleText.Text = "Survivor"
            roleText.TextColor3 = Color3.fromRGB(80, 210, 255)
            roleText.TextSize = 12
            roleText.Font = Enum.Font.GothamBold
            roleText.LayoutOrder = 2
            roleText.Parent = topRightContainer

            -- Bottom Row (Starts at Y = 30): Perks, Item and Rank
            local bottomRow = Instance.new("Frame")
            bottomRow.Size = UDim2.new(1, -104, 0, 64)
            bottomRow.Position = UDim2.fromOffset(90, 30)
            bottomRow.BackgroundTransparency = 1
            bottomRow.Parent = card
            local bLayout = Instance.new("UIListLayout")
            bLayout.FillDirection = Enum.FillDirection.Horizontal
            bLayout.VerticalAlignment = Enum.VerticalAlignment.Top
            bLayout.SortOrder = Enum.SortOrder.LayoutOrder
            bLayout.Padding = UDim.new(0, 14)
            bLayout.Parent = bottomRow

            -- 1. Perks Section
            local perksSection = Instance.new("Frame")
            perksSection.Name = "PerksSection"
            perksSection.Size = UDim2.new(0, 3 * 44 + 2 * 7, 0, 58)
            perksSection.BackgroundTransparency = 1
            perksSection.LayoutOrder = 1
            perksSection.Parent = bottomRow

            local perksHeader = Instance.new("TextLabel")
            perksHeader.Size = UDim2.new(1, 0, 0, 11)
            perksHeader.BackgroundTransparency = 1
            perksHeader.Text = "Perks"
            perksHeader.TextColor3 = Theme.TextMuted
            perksHeader.TextSize = 9.5
            perksHeader.TextXAlignment = Enum.TextXAlignment.Left
            perksHeader.Font = Enum.Font.GothamBold
            perksHeader.Parent = perksSection

            local perksRow = Instance.new("Frame")
            perksRow.Size = UDim2.new(1, 0, 0, 44)
            perksRow.Position = UDim2.fromOffset(0, 13)
            perksRow.BackgroundTransparency = 1
            perksRow.Parent = perksSection
            local prLayout = Instance.new("UIListLayout")
            prLayout.FillDirection = Enum.FillDirection.Horizontal
            prLayout.SortOrder = Enum.SortOrder.LayoutOrder
            prLayout.Padding = UDim.new(0, 7)
            prLayout.Parent = perksRow

            local perkBoxes = {}
            local perkImgs = {}
            local perkPlaceholders = {}
            for i = 1, 3 do
                local pb = Instance.new("Frame")
                pb.Name = "PerkSlot_" .. i
                pb.Size = UDim2.fromOffset(44, 44)
                pb.BackgroundColor3 = Theme.Input
                pb.BorderSizePixel = 0
                pb.ClipsDescendants = true
                pb.LayoutOrder = i
                pb.Parent = perksRow
                local PbCorner = Instance.new("UICorner")
                PbCorner.CornerRadius = UDim.new(0, 6)
                PbCorner.Parent = pb
                local pbStroke = Instance.new("UIStroke")
                pbStroke.Color = Theme.CardStroke
                pbStroke.Thickness = 1
                pbStroke.Parent = pb

                local pImg = Instance.new("ImageLabel")
                pImg.Size = UDim2.fromOffset(36, 36)
                pImg.AnchorPoint = Vector2.new(0.5, 0.5)
                pImg.Position = UDim2.new(0.5, 0, 0.5, 0)
                pImg.BackgroundTransparency = 1
                pImg.ScaleType = Enum.ScaleType.Fit
                pImg.Visible = false
                pImg.Parent = pb

                local pPlaceholder = Instance.new("TextLabel")
                pPlaceholder.Size = UDim2.new(1, 0, 1, 0)
                pPlaceholder.BackgroundTransparency = 1
                pPlaceholder.Text = "?"
                pPlaceholder.TextColor3 = Color3.fromRGB(55, 60, 80)
                pPlaceholder.TextSize = 12
                pPlaceholder.Font = Enum.Font.GothamBold
                pPlaceholder.Visible = true
                pPlaceholder.Parent = pb

                table.insert(perkBoxes, pb)
                table.insert(perkImgs, pImg)
                table.insert(perkPlaceholders, pPlaceholder)
            end

            -- 2. Item Section (SURVIVOR ONLY)
            local itemSection = Instance.new("Frame")
            itemSection.Name = "ItemSection"
            itemSection.Size = UDim2.new(0, 44, 0, 58)
            itemSection.BackgroundTransparency = 1
            itemSection.LayoutOrder = 2
            itemSection.Parent = bottomRow

            local itemHeader = Instance.new("TextLabel")
            itemHeader.Size = UDim2.new(1, 0, 0, 11)
            itemHeader.BackgroundTransparency = 1
            itemHeader.Text = "Item"
            itemHeader.TextColor3 = Theme.TextMuted
            itemHeader.TextSize = 9.5
            itemHeader.TextXAlignment = Enum.TextXAlignment.Left
            itemHeader.Font = Enum.Font.GothamBold
            itemHeader.Parent = itemSection

            local itemBox = Instance.new("Frame")
            itemBox.Name = "ItemSlot"
            itemBox.Size = UDim2.fromOffset(44, 44)
            itemBox.Position = UDim2.fromOffset(0, 13)
            itemBox.BackgroundColor3 = Theme.Input
            itemBox.BorderSizePixel = 0
            itemBox.ClipsDescendants = true
            itemBox.Parent = itemSection
            local IbCorner = Instance.new("UICorner")
            IbCorner.CornerRadius = UDim.new(0, 6)
            IbCorner.Parent = itemBox
            local itemStroke = Instance.new("UIStroke")
            itemStroke.Color = Theme.CardStroke
            itemStroke.Thickness = 1
            itemStroke.Parent = itemBox

            local itImg = Instance.new("ImageLabel")
            itImg.Size = UDim2.fromScale(1.02, 1.02)
            itImg.AnchorPoint = Vector2.new(0.5, 0.5)
            itImg.Position = UDim2.new(0.5, 0, 0.5, 0)
            itImg.BackgroundTransparency = 1
            itImg.ScaleType = Enum.ScaleType.Stretch
            itImg.Visible = false
            itImg.Parent = itemBox
            local ItCorner = Instance.new("UICorner")
            ItCorner.CornerRadius = UDim.new(0, 6)
            ItCorner.Parent = itImg

            local itPlaceholder = Instance.new("TextLabel")
            itPlaceholder.Size = UDim2.new(1, 0, 1, 0)
            itPlaceholder.BackgroundTransparency = 1
            itPlaceholder.Text = "?"
            itPlaceholder.TextColor3 = Color3.fromRGB(55, 60, 80)
            itPlaceholder.TextSize = 12
            itPlaceholder.Font = Enum.Font.GothamBold
            itPlaceholder.Visible = true
            itPlaceholder.Parent = itemBox

            local rankSection = Instance.new("Frame")
            rankSection.Name = "RankSection"
            rankSection.Size = UDim2.new(0, 268, 0, 64)
            rankSection.BackgroundTransparency = 1
            rankSection.LayoutOrder = 3
            rankSection.Parent = bottomRow

            local rankHeader = Instance.new("TextLabel")
            rankHeader.Size = UDim2.new(1, 0, 0, 11)
            rankHeader.BackgroundTransparency = 1
            rankHeader.Text = "Rank / Elo"
            rankHeader.TextColor3 = Theme.TextMuted
            rankHeader.TextSize = 9.5
            rankHeader.TextXAlignment = Enum.TextXAlignment.Left
            rankHeader.Font = Enum.Font.GothamBold
            rankHeader.Parent = rankSection

            local rankBox = Instance.new("Frame")
            rankBox.Name = "RankBox"
            rankBox.Size = UDim2.new(1, 0, 0, 50)
            rankBox.Position = UDim2.fromOffset(0, 13)
            rankBox.BackgroundColor3 = Theme.Input
            rankBox.BorderSizePixel = 0
            rankBox.ClipsDescendants = true
            rankBox.Parent = rankSection
            local rbCorner = Instance.new("UICorner")
            rbCorner.CornerRadius = UDim.new(0, 6)
            rbCorner.Parent = rankBox
            local rankStroke = Instance.new("UIStroke")
            rankStroke.Color = Theme.CardStroke
            rankStroke.Thickness = 1
            rankStroke.Parent = rankBox

            local crestFrame = Instance.new("Frame")
            crestFrame.Name = "CrestFrame"
            crestFrame.Size = UDim2.fromOffset(46, 46)
            crestFrame.Position = UDim2.fromOffset(5, 2)
            crestFrame.BackgroundTransparency = 1
            crestFrame.ClipsDescendants = true
            crestFrame.Parent = rankBox

            local rankCrest = Instance.new("ImageLabel")
            rankCrest.Name = "RankCrest"
            rankCrest.AnchorPoint = Vector2.new(0.5, 0.5)
            rankCrest.Position = UDim2.fromScale(0.5, 0.5)
            rankCrest.Size = UDim2.fromScale(1.28, 1.28)
            rankCrest.BackgroundTransparency = 1
            rankCrest.ScaleType = Enum.ScaleType.Stretch
            rankCrest.Visible = false
            rankCrest.Parent = crestFrame

            local rankTierLabel = Instance.new("TextLabel")
            rankTierLabel.Name = "RankTierLabel"
            rankTierLabel.Position = UDim2.fromOffset(56, 4)
            rankTierLabel.Size = UDim2.new(1, -64, 0, 16)
            rankTierLabel.BackgroundTransparency = 1
            rankTierLabel.Text = "NO RANK"
            rankTierLabel.TextColor3 = Color3.fromRGB(150, 150, 150)
            rankTierLabel.TextSize = 13
            rankTierLabel.TextXAlignment = Enum.TextXAlignment.Left
            rankTierLabel.TextTruncate = Enum.TextTruncate.AtEnd
            rankTierLabel.Font = Enum.Font.GothamBold
            rankTierLabel.Parent = rankBox

            local rankEloLabel = Instance.new("TextLabel")
            rankEloLabel.Name = "RankEloLabel"
            rankEloLabel.Position = UDim2.fromOffset(56, 20)
            rankEloLabel.Size = UDim2.new(1, -64, 0, 14)
            rankEloLabel.BackgroundTransparency = 1
            rankEloLabel.Text = "---"
            rankEloLabel.TextColor3 = Theme.Text
            rankEloLabel.TextSize = 10.5
            rankEloLabel.TextXAlignment = Enum.TextXAlignment.Left
            rankEloLabel.TextTruncate = Enum.TextTruncate.AtEnd
            rankEloLabel.Font = Enum.Font.GothamBold
            rankEloLabel.Parent = rankBox

            local rankAltLabel = Instance.new("TextLabel")
            rankAltLabel.Name = "RankAltLabel"
            rankAltLabel.Position = UDim2.fromOffset(56, 34)
            rankAltLabel.Size = UDim2.new(1, -64, 0, 12)
            rankAltLabel.BackgroundTransparency = 1
            rankAltLabel.Text = ""
            rankAltLabel.TextColor3 = Theme.TextMuted
            rankAltLabel.TextSize = 9.5
            rankAltLabel.TextXAlignment = Enum.TextXAlignment.Left
            rankAltLabel.TextTruncate = Enum.TextTruncate.AtEnd
            rankAltLabel.Font = Enum.Font.Gotham
            rankAltLabel.Parent = rankBox

            local rowObj = {
                Card = card,
                AccentBar = accentBar,
                AvatarBox = avatarBox,
                AvatarImg = avatarImg,
                AvatarStroke = avatarStroke,
                LvlBadge = lvlBadge,
                LvlStroke = lvlStroke,
                LvlText = lvlText,
                NameLabel = nameLabel,
                UserLabel = userLabel,
                PlatIcon = platIcon,
                RoleText = roleText,
                PerksSection = perksSection,
                PerksHeader = perksHeader,
                PerkBoxes = perkBoxes,
                PerkImgs = perkImgs,
                PerkPlaceholders = perkPlaceholders,
                ItemSection = itemSection,
                ItemHeader = itemHeader,
                ItemBox = itemBox,
                ItemStroke = itemStroke,
                ItemImg = itImg,
                ItemPlaceholder = itPlaceholder,
                RankSection = rankSection,
                RankHeader = rankHeader,
                RankBox = rankBox,
                RankStroke = rankStroke,
                RankCrest = rankCrest,
                RankTierLabel = rankTierLabel,
                RankEloLabel = rankEloLabel,
                RankAltLabel = rankAltLabel,
            }
            cachedRosterRows[plr] = rowObj
            return rowObj
        end

        local RANK_TIERS = {
            { name = "Pebble",    elo = 0,    crest = "rbxassetid://85007191697175",  color = Color3.fromRGB(184, 171, 157) },
            { name = "Hollow",    elo = 300,  crest = "rbxassetid://127962422435341", color = Color3.fromRGB(112, 128, 182) },
            { name = "Mortal",    elo = 600,  crest = "rbxassetid://135108634235277", color = Color3.fromRGB(170, 170, 20) },
            { name = "Graven",    elo = 900,  crest = "rbxassetid://102394445781049", color = Color3.fromRGB(12, 208, 208) },
            { name = "Awakened",  elo = 1200, crest = "rbxassetid://128269362852644", color = Color3.fromRGB(206, 131, 10) },
            { name = "Unholy",    elo = 1500, crest = "rbxassetid://108078047560206", color = Color3.fromRGB(150, 112, 208) },
            { name = "Celestial", elo = 1800, crest = "rbxassetid://129726415843258", color = Color3.fromRGB(156, 191, 176) },
        }
        local RANK_ETERNAL = { name = "Eternal", crest = "rbxassetid://125760853919334", color = Color3.fromRGB(214, 44, 48) }
        local RANK_UNRANKED = { name = "Unranked", color = Color3.fromRGB(150, 150, 150) }
        local RANK_ROMAN = { "I", "II", "III" }
        local _HttpSvc = game:GetService("HttpService")

        local function ResolveTierFromStats(elo, games, boardPos, placementReq)
            if type(elo) ~= "number" or elo ~= elo then
                return nil, nil
            end
            if type(games) == "number" and games < (placementReq or 5) then
                return RANK_UNRANKED, nil
            end
            if elo >= 2100 and type(boardPos) == "number" and boardPos > 0 and boardPos <= 100 then
                return RANK_ETERNAL, nil
            end
            local chosen = RANK_TIERS[1]
            for _, t in ipairs(RANK_TIERS) do
                if t.elo <= elo then
                    chosen = t
                end
            end
            local div = math.clamp(math.floor((elo - chosen.elo) / 100) + 1, 1, 3)
            return chosen, RANK_ROMAN[div]
        end

        local function DecodeKillerEloMap(plr)
            local raw = plr and plr:GetAttribute("KillerElo")
            if type(raw) ~= "string" or raw == "" or raw == "[]" then
                return {}
            end
            local ok, dec = pcall(function() return _HttpSvc:JSONDecode(raw) end)
            return (ok and type(dec) == "table") and dec or {}
        end

        local function LookupKillerMapElo(kMap, name)
            if type(kMap) ~= "table" or not name or name == "" then return nil end
            local direct = tonumber(kMap[name])
            if direct then return direct end
            local targetLower = name:lower():gsub("^the%s+", "")
            for k, v in pairs(kMap) do
                if type(k) == "string" and k:lower():gsub("^the%s+", "") == targetLower then
                    local num = tonumber(v)
                    if num then return num end
                end
            end
            return nil
        end

        local function ResolvePlayerRankInfo(plr, isK, cleanK, isLobby)
            local placementReq = tonumber(plr:GetAttribute("RankedPlacementMatches")) or 5
            local lobbyRole = tostring(plr:GetAttribute("LobbyRole") or "")

            local sElo = tonumber(plr:GetAttribute("SurvivorElo"))
            local sGames = tonumber(plr:GetAttribute("SurvivorGames"))
            local sPos = tonumber(plr:GetAttribute("SurvivorBoardPosition"))

            local rawSelK = plr:GetAttribute("SelectedKiller")
            local selK = (type(rawSelK) == "string" and rawSelK ~= "") and rawSelK:gsub("^The%s+", "") or nil
            local targetK = (isK and cleanK and cleanK ~= "") and cleanK or selK
            local kMap = DecodeKillerEloMap(plr)

            local kElo, kGames, kPos = nil, nil, nil
            if targetK and selK and targetK:lower() == selK:lower() then
                kElo = tonumber(plr:GetAttribute("SelectedKillerElo"))
                kGames = tonumber(plr:GetAttribute("SelectedKillerGames"))
                kPos = tonumber(plr:GetAttribute("SelectedKillerBoardPosition"))
            elseif not targetK then
                kElo = tonumber(plr:GetAttribute("SelectedKillerElo"))
                kGames = tonumber(plr:GetAttribute("SelectedKillerGames"))
                kPos = tonumber(plr:GetAttribute("SelectedKillerBoardPosition"))
            end
            local mappedElo = LookupKillerMapElo(kMap, targetK)
            if kElo == nil and mappedElo ~= nil then
                kElo = mappedElo
            end

            local bestMapK, bestMapElo = nil, nil
            for k, v in pairs(kMap) do
                local num = tonumber(v)
                if type(k) == "string" and num and (not bestMapElo or num > bestMapElo) then
                    bestMapK, bestMapElo = k:gsub("^The%s+", ""), num
                end
            end

            local useKiller = false
            if isK then
                useKiller = true
            elseif isLobby then
                if lobbyRole == "Killer" then
                    useKiller = true
                elseif lobbyRole == "Survivor" then
                    useKiller = false
                else
                    local sRanked = (type(sGames) == "number" and sGames >= placementReq)
                    local kRanked = (type(kGames) == "number" and kGames >= placementReq)
                    if sRanked ~= kRanked then
                        useKiller = kRanked
                    elseif sElo == nil and (kElo ~= nil or bestMapElo ~= nil) then
                        useKiller = true
                    end
                end
            end

            local pElo = useKiller and (kElo or bestMapElo) or sElo
            local pGames = useKiller and kGames or sGames
            local pPos = useKiller and kPos or sPos
            local pRoleTag = useKiller and (targetK or bestMapK or "Killer") or "Surv"
            local rankedUnplaced = false

            -- Ranked Match subplace stores rank as JSON in plr:GetAttribute("RankedRank") or MatchResults[UserId]:GetAttribute("Rank").
            if pElo == nil then
                local rawRR = plr:GetAttribute("RankedRank")
                if type(rawRR) ~= "string" or rawRR == "" then
                    local rsR = game:GetService("ReplicatedStorage")
                    local mrR = rsR and rsR:FindFirstChild("MatchResults")
                    local mrE = mrR and mrR:FindFirstChild(tostring(plr.UserId))
                    rawRR = mrE and mrE:GetAttribute("Rank") or nil
                end
                if type(rawRR) == "string" and rawRR ~= "" then
                    local okRR, decRR = pcall(function() return _HttpSvc:JSONDecode(rawRR) end)
                    if okRR and type(decRR) == "table" and tonumber(decRR.elo) ~= nil then
                        pElo = tonumber(decRR.elo)
                        pPos = tonumber(decRR.boardPosition or decRR.pos or decRR.rank)
                        if decRR.placed == false then
                            pGames = 0
                            rankedUnplaced = true
                        else
                            pGames = placementReq
                        end
                    end
                end
            end

            local pTier, pDiv = ResolveTierFromStats(pElo, pGames, pPos, placementReq)
            local crest = pTier and pTier.crest or nil
            local tierColor = (pTier and pTier.color) or Color3.fromRGB(150, 150, 150)
            local tierText = "NO RANK"
            if pTier then
                tierText = pTier.name:upper() .. (pDiv and (" " .. pDiv) or "")
                if pTier ~= RANK_UNRANKED and type(pPos) == "number" and pPos > 0 and pPos <= 1000 then
                    tierText = tierText .. " #" .. tostring(pPos)
                end
            end

            local eloText = "---"
            if type(pElo) == "number" then
                local rElo = math.floor(pElo + 0.5)
                if pTier == RANK_UNRANKED and rankedUnplaced then
                    eloText = tostring(rElo) .. " ELO (Unplaced)"
                elseif pTier == RANK_UNRANKED and type(pGames) == "number" then
                    eloText = tostring(rElo) .. " ELO (" .. tostring(pGames) .. "/" .. tostring(placementReq) .. ")"
                else
                    eloText = tostring(rElo) .. " ELO • " .. pRoleTag
                end
            end

            local altText = ""
            if useKiller then
                if type(sElo) == "number" then
                    local sTier, sDiv = ResolveTierFromStats(sElo, sGames, sPos, placementReq)
                    local sDesc = (sTier and sTier ~= RANK_UNRANKED) and (sTier.name .. (sDiv and (" " .. sDiv) or "")) or ((type(sGames) == "number" and sGames < placementReq) and (tostring(sGames) .. "/" .. tostring(placementReq)) or "")
                    altText = "Surv: " .. tostring(math.floor(sElo + 0.5)) .. (sDesc ~= "" and (" • " .. sDesc) or "")
                end
            else
                local altKName = (kElo ~= nil and (type(kGames) ~= "number" or kGames >= placementReq)) and (targetK or "Killer") or (bestMapK or targetK)
                local altKElo = (kElo ~= nil and (type(kGames) ~= "number" or kGames >= placementReq)) and kElo or (bestMapElo or kElo)
                local altKGames = (altKName and selK and altKName:lower() == selK:lower()) and kGames or nil
                local altKPos = (altKName and selK and altKName:lower() == selK:lower()) and kPos or nil
                if type(altKElo) == "number" then
                    local kTier, kDiv = ResolveTierFromStats(altKElo, altKGames, altKPos, placementReq)
                    local kDesc = (kTier and kTier ~= RANK_UNRANKED) and (kTier.name .. (kDiv and (" " .. kDiv) or "")) or ((type(altKGames) == "number" and altKGames < placementReq) and (tostring(altKGames) .. "/" .. tostring(placementReq)) or "")
                    altText = (altKName or "Killer") .. ": " .. tostring(math.floor(altKElo + 0.5)) .. (kDesc ~= "" and (" • " .. kDesc) or "")
                end
            end

            return {
                TierText = tierText,
                TierColor = tierColor,
                Crest = crest,
                EloText = eloText,
                AltText = altText,
                LobbyRole = lobbyRole,
                SelectedKiller = selK,
            }
        end

        local function UpdateRoster(force)
            local allPlayers = Players:GetPlayers()
            RhCount.Text = "Players: " .. tostring(#allPlayers)

            for p, row in pairs(cachedRosterRows) do
                if not table.find(allPlayers, p) then
                    pcall(function() row.Card:Destroy() end)
                    cachedRosterRows[p] = nil
                end
            end

            local killerPlr = nil
            local survivors = {}
            for _, p in ipairs(allPlayers) do
                if not killerPlr and ResolveIsKiller(p) then
                    killerPlr = p
                else
                    table.insert(survivors, p)
                end
            end

            local ordered = {}
            if killerPlr then table.insert(ordered, killerPlr) end
            if table.find(survivors, LocalPlayer) then table.insert(ordered, LocalPlayer) end
            table.sort(survivors, function(a, b) return a.DisplayName:lower() < b.DisplayName:lower() end)
            for _, s in ipairs(survivors) do
                if s ~= LocalPlayer and not table.find(ordered, s) then
                    table.insert(ordered, s)
                end
            end

            for rank, plr in ipairs(ordered) do
                pcall(function()
                    local row = cachedRosterRows[plr] or CreatePlayerRow(plr)
                    row.Card.LayoutOrder = rank
                    local isK = (plr == killerPlr)

                    local plrLevel = tonumber(plr:GetAttribute("Level")) or 1
                    local rawPlat = tostring(plr:GetAttribute("platform") or "PC")
                    local platUpper = rawPlat:upper()

                    -- Platform icon lookup (PC / Mobile / Console)
                    if platUpper == "MOBILE" then
                        row.PlatIcon.Image = "rbxassetid://10734963940"
                    elseif platUpper == "CONSOLE" then
                        row.PlatIcon.Image = "rbxassetid://10723395215"
                    else
                        row.PlatIcon.Image = "rbxassetid://10734896881" -- PC Monitor
                    end

                    if plr == LocalPlayer then
                        if Config.AvatarCopy_BlurName == true then
                            row.NameLabel.Text = "★ " .. plr.DisplayName
                            row.UserLabel.Text = "@" .. plr.Name
                            ApplyNexaraNameBlur(row.NameLabel, true)
                            ApplyNexaraNameBlur(row.UserLabel, true)
                        else
                            ApplyNexaraNameBlur(row.NameLabel, false)
                            ApplyNexaraNameBlur(row.UserLabel, false)
                            if Config.StreamerMode then
                                row.NameLabel.Text = "★ NexaraScript"
                                row.UserLabel.Text = "@NexaraScript"
                            else
                                row.NameLabel.Text = "★ " .. plr.DisplayName
                                row.UserLabel.Text = "@" .. plr.Name
                            end
                        end
                    else
                        ApplyNexaraNameBlur(row.NameLabel, false)
                        ApplyNexaraNameBlur(row.UserLabel, false)
                        row.NameLabel.Text = plr.DisplayName
                        row.UserLabel.Text = "@" .. plr.Name
                    end

                    local avatarUid = plr.UserId
                    if plr == LocalPlayer and Config.AvatarCopy_Enabled and _G.Nexara_AvatarManager and _G.Nexara_AvatarManager.ActiveUserId then
                        avatarUid = _G.Nexara_AvatarManager.ActiveUserId
                    end
                    local targetAvatar = "rbxthumb://type=AvatarHeadShot&id=" .. tostring(avatarUid) .. "&w=150&h=150"
                    local isLobby = (ctx.IsInLobby and ctx.IsInLobby()) or (ctx.IsPlayerInLobby and ctx.IsPlayerInLobby(plr)) or (not ctx.IsInLobby and plr.Team ~= nil and (plr.Team.Name == "Spectator" or plr.Team.Name == "Lobby"))
                    local cleanK = nil
                    if isK then
                        local kCol = Color3.fromRGB(245, 65, 85)
                        row.AccentBar.BackgroundColor3 = kCol
                        row.AvatarStroke.Color = kCol
                        row.AvatarBox.BackgroundColor3 = Color3.fromRGB(38, 14, 18)

                        local kType = ResolveKillerType(plr)
                        cleanK = tostring(kType or "Killer"):gsub("^The%s+", "")
                        local kLevel = tonumber(plr:GetAttribute("KillerLevel") or plr:GetAttribute("Level")) or plrLevel
                        local kPortrait = ResolveKillerPortraitAsset(cleanK)
                        if kPortrait then
                            targetAvatar = kPortrait
                        end

                        row.LvlBadge.BackgroundColor3 = Color3.fromRGB(36, 10, 15)
                        row.LvlStroke.Color = kCol
                        row.LvlText.Text = tostring(kLevel)
                        row.LvlText.TextColor3 = Color3.fromRGB(255, 215, 220)

                        row.RoleText.Text = cleanK:upper()
                        row.RoleText.TextColor3 = kCol

                        row.PerksHeader.Text = "Perks"
                        -- KILLER HAS NO ITEM!
                        row.ItemSection.Visible = false
                    else
                        local accentCol = Color3.fromRGB(0, 195, 255)
                        row.AccentBar.BackgroundColor3 = accentCol
                        row.AvatarStroke.Color = accentCol
                        row.AvatarBox.BackgroundColor3 = Theme.Input

                        row.LvlBadge.BackgroundColor3 = Color3.fromRGB(12, 18, 28)
                        row.LvlStroke.Color = accentCol
                        row.LvlText.Text = tostring(plrLevel)
                        row.LvlText.TextColor3 = Color3.fromRGB(240, 248, 255)

                        local lobbyRoleAttr = tostring(plr:GetAttribute("LobbyRole") or "")
                        if isLobby and lobbyRoleAttr == "Killer" then
                            local selKName = tostring(plr:GetAttribute("SelectedKiller") or "Killer"):gsub("^The%s+", "")
                            row.RoleText.Text = "Lobby • " .. selKName
                            row.RoleText.TextColor3 = Color3.fromRGB(255, 130, 145)
                        elseif isLobby and lobbyRoleAttr == "Survivor" then
                            row.RoleText.Text = "Lobby • Surv"
                            row.RoleText.TextColor3 = Color3.fromRGB(80, 210, 255)
                        else
                            row.RoleText.Text = isLobby and "Lobby" or "Survivor"
                            row.RoleText.TextColor3 = Color3.fromRGB(80, 210, 255)
                        end

                        row.PerksHeader.Text = "Perks"
                        -- SURVIVOR HAS ITEM!
                        row.ItemSection.Visible = true
                        row.ItemStroke.Color = Color3.fromRGB(220, 160, 40)
                    end

                    local rInfo = ResolvePlayerRankInfo(plr, isK, cleanK, isLobby)
                    row.RankHeader.Text = (plr:GetAttribute("RankedSeasonNumber") and ("Rank • S" .. tostring(plr:GetAttribute("RankedSeasonNumber")))) or "Rank / Elo"
                    row.RankTierLabel.Text = rInfo.TierText
                    row.RankTierLabel.TextColor3 = rInfo.TierColor
                    row.RankEloLabel.Text = rInfo.EloText
                    row.RankAltLabel.Text = rInfo.AltText
                    row.RankAltLabel.Visible = rInfo.AltText ~= ""
                    row.RankStroke.Color = (rInfo.TierText ~= "NO RANK") and rInfo.TierColor or Theme.CardStroke
                    if rInfo.Crest then
                        row.RankCrest.Image = rInfo.Crest
                        row.RankCrest.Visible = true
                        row.RankTierLabel.Position = UDim2.fromOffset(56, rInfo.AltText ~= "" and 4 or 7)
                        row.RankTierLabel.Size = UDim2.new(1, -64, 0, 16)
                        row.RankEloLabel.Position = UDim2.fromOffset(56, rInfo.AltText ~= "" and 20 or 25)
                        row.RankEloLabel.Size = UDim2.new(1, -64, 0, 14)
                        row.RankAltLabel.Position = UDim2.fromOffset(56, 34)
                        row.RankAltLabel.Size = UDim2.new(1, -64, 0, 12)
                    else
                        row.RankCrest.Visible = false
                        row.RankTierLabel.Position = UDim2.fromOffset(10, rInfo.AltText ~= "" and 4 or 7)
                        row.RankTierLabel.Size = UDim2.new(1, -18, 0, 16)
                        row.RankEloLabel.Position = UDim2.fromOffset(10, rInfo.AltText ~= "" and 20 or 25)
                        row.RankEloLabel.Size = UDim2.new(1, -18, 0, 14)
                        row.RankAltLabel.Position = UDim2.fromOffset(10, 34)
                        row.RankAltLabel.Size = UDim2.new(1, -18, 0, 12)
                    end
                    if row.AvatarImg.Image ~= targetAvatar then
                        row.AvatarImg.Image = targetAvatar
                    end

                    -- Perks populate
                    local perks = {}
                    if ctx.GetPlayerPerks then
                        pcall(function() perks = ctx.GetPlayerPerks(plr) or {} end)
                    else
                        pcall(function() perks = ResolveStandalonePerks(plr, isK) or {} end)
                    end
                    for i = 1, 3 do
                        local pb = row.PerkBoxes[i]
                        local pImg = row.PerkImgs[i]
                        local pPlace = row.PerkPlaceholders[i]
                        local pName = perks[i]
                        if pName and pName ~= "" and pName ~= "---" then
                            local icon = GetPerkIconAsset(pName)
                            if icon then
                                pImg.Image = icon
                                pImg.Visible = true
                                pPlace.Visible = false
                            else
                                pImg.Visible = false
                                pPlace.Text = string.sub(pName, 1, 2):upper()
                                pPlace.TextColor3 = Color3.fromRGB(200, 210, 230)
                                pPlace.Visible = true
                            end
                        else
                            pImg.Visible = false
                            pPlace.Text = "?"
                            pPlace.TextColor3 = Color3.fromRGB(55, 60, 80)
                            pPlace.Visible = true
                        end
                    end

                    -- Item populate (Survivor only)
                    if not isK then
                        local itemName, itemDet, itemCol = GetItemDisplay(plr, isK)
                        local itIcon = GetItemIconAsset(itemName)
                        if itIcon and itemName ~= "No Item" then
                            row.ItemImg.Image = itIcon
                            row.ItemImg.Visible = true
                            row.ItemPlaceholder.Visible = false
                            row.ItemStroke.Color = Theme.CardStroke
                        elseif itemName and itemName ~= "No Item" and itemName ~= "" then
                            row.ItemImg.Visible = false
                            row.ItemPlaceholder.Text = string.sub(itemName, 1, 2):upper()
                            row.ItemPlaceholder.TextColor3 = Color3.fromRGB(220, 180, 80)
                            row.ItemPlaceholder.Visible = true
                            row.ItemStroke.Color = Color3.fromRGB(220, 160, 40)
                        else
                            row.ItemImg.Visible = false
                            row.ItemPlaceholder.Text = "?"
                            row.ItemPlaceholder.TextColor3 = Color3.fromRGB(55, 60, 80)
                            row.ItemPlaceholder.Visible = true
                            row.ItemStroke.Color = Theme.CardStroke
                        end
                    end
                end)
            end
        end

        Theme._refreshPlayerList = UpdateRoster
        _G.Nexara_RefreshPlayerList = UpdateRoster
        ConnectUI(PlayerlistTab.Btn.MouseButton1Click, function()
            task.spawn(function()
                task.wait(0.04)
                UpdateRoster(true)
            end)
        end)

        task.spawn(function()
            while ScreenGui and ScreenGui.Parent do
                task.wait(1.5)
                if not (ScreenGui and ScreenGui.Parent) then break end
                if CurrentActivePage == Pages["Player list"] and MainFrame.Visible then
                    pcall(function() UpdateRoster() end)
                end
            end
        end)
    end
    end

    do
    local SettingsTab = WindowObj:CreateAccordionTab("Settings", "rbxassetid://10734950309")
    local W = {}

    local MenuMod = WindowObj:CreateModule("Settings", "Left", "Menu", "")

    W.menuKey = MenuMod:AddKeybind("Menu Keybind", Config.MenuToggleKey or Enum.KeyCode.RightControl, function(newKey)
        local resolved = newKey or Enum.KeyCode.RightControl
        Config.MenuToggleKey = resolved
        WindowObj.ToggleKey = resolved
        if ctx.UpdateKeybindsHUD then pcall(ctx.UpdateKeybindsHUD) end
        print("[Nexara] Menu Keybind updated to:", ConfigSys.FormatKey(resolved))
    end)

    W.antiAfk = MenuMod:AddCheckbox("Anti-AFK", Config.AntiAFK, nil, function(v)
        Config.AntiAFK = v
        if ctx.ApplyAntiAfkState then
            pcall(ctx.ApplyAntiAfkState, v)
        end
        if v then
            pcall(function()
                if not _G.__Nexara_AntiAFK_Hooked then
                    _G.__Nexara_AntiAFK_Hooked = true
                    LocalPlayer.Idled:Connect(function()
                        if Config.AntiAFK then
                            local vu = game:GetService("VirtualUser")
                            if vu then
                                vu:Button2Down(Vector2.new(0, 0), workspace.CurrentCamera.CFrame)
                                task.wait(0.1)
                                vu:Button2Up(Vector2.new(0, 0), workspace.CurrentCamera.CFrame)
                            end
                        end
                    end)
                end
            end)
        end
    end)

    W.minStart = MenuMod:AddCheckbox("Minimize UI on Start", Config.MinimizeUIOnStart, nil, function(v)
        Config.MinimizeUIOnStart = v
    end)
    W.lockGui = MenuMod:AddCheckbox("Lock GUI", Config.LockGUI, nil, function(v)
        Config.LockGUI = v
    end)
    ConfigSys.KeyedWidgets.LockGUI = W.lockGui

    W.uiAccent = MenuMod:AddColorRow("UI Accent Color", Config.UI_AccentColor or Theme.Accent, function(c)
        Config.UI_AccentColor = c
        if Theme.ApplyAccent then Theme.ApplyAccent(c) end
    end)

    W.uiFont = MenuMod:AddDropdown("UI Font", Theme._fontOptions or { "Gotham" }, Config.UI_Font or "Gotham", function(fontName)
        Config.UI_Font = fontName
        if Theme.ApplyFont then Theme.ApplyFont(fontName) end
    end)

    MenuMod:AddButton("Unload", function()
        pcall(function()
            if _G.Nexara_CustomUI_Cleanup then _G.Nexara_CustomUI_Cleanup() end
            if ctx.UnloadScript then ctx.UnloadScript() end
        end)
    end, Color3.fromRGB(240, 80, 80))

    local curPlatformIdx = (Config.PlatformMode == "Mobile" or UIState.Touch) and 2 or 1
    if curPlatformIdx == 2 and Config.PlatformMode ~= "Mobile" then
        Config.PlatformMode = "Mobile"
    end
    UpdateResponsiveScale()
    W.platform = MenuMod:AddSegmented("Platform Mode", { "PC", "Mobile" }, curPlatformIdx, function(mode)
        UIState.UserSetPlatform = true
        Config.PlatformMode = mode
        if mode == "Mobile" then
            MobileToggleBtn.Visible = true
        else
            MobileToggleBtn.Visible = false
        end
        UpdateResponsiveScale()
        if Theme._closeAllFlyouts then pcall(Theme._closeAllFlyouts) end
        if Theme._syncMobileButtons then Theme._syncMobileButtons() end
        local kbVis = (Config.ShowKeybindsList ~= false) and (mode ~= "Mobile")
        if ctx.SetKeybindsVisible then pcall(ctx.SetKeybindsVisible, kbVis) end
    end)
    UIState.SyncPlatformBtn = function(mode)
        if W and W.platform then
            W.platform.Set(mode, true)
        end
    end

    W.showKb = MenuMod:AddCheckbox("Show Keybinds List", Config.ShowKeybindsList ~= false, nil, function(v)
        Config.ShowKeybindsList = v
        if _G.Nexara_KeybindsContainer then
            _G.Nexara_KeybindsContainer.Visible = v
        end
        if ctx.SetKeybindsVisible then
            pcall(ctx.SetKeybindsVisible, v and Config.PlatformMode ~= "Mobile")
        elseif _G.Nexara_VD_KeybindsHUD then
            _G.Nexara_VD_KeybindsHUD.Visible = v and Config.PlatformMode ~= "Mobile"
        end
    end)

    W.streamer = MenuMod:AddCheckbox("Streamer Mode", Config.StreamerMode, nil, function(v)
        Config.StreamerMode = v
        _G.__Nexara_StreamerMode = v
        if ctx.SetStreamerMode then
            pcall(ctx.SetStreamerMode, v)
        elseif _G.Nexara_SetStreamerMode then
            pcall(_G.Nexara_SetStreamerMode, v)
        end
    end)

    W.specList = MenuMod:AddCheckbox("Spectator List", Config.ShowSpectatorList == true, nil, function(v)
        Config.ShowSpectatorList = (v == true)
        if ctx.SetSpectatorListVisible then
            pcall(ctx.SetSpectatorListVisible, v == true)
        elseif _G.Nexara_SetSpectatorListVisible then
            pcall(_G.Nexara_SetSpectatorListVisible, v == true)
        end
    end)

    local CombatLogsMod = WindowObj:CreateModule("Settings", "Right", "Hit Logs", "")
    W.hitLog = CombatLogsMod:AddCheckbox("Hit Log", Config.HitLog, nil, function(v)
        Config.HitLog = v
        if _G.Nexara_VD_HitLogContainer then
            _G.Nexara_VD_HitLogContainer.Visible = v
        end
    end)

    ConfigSys.UpdateStatusLabel = function()
        if Theme and Theme.RefreshTopConfigUI then pcall(Theme.RefreshTopConfigUI) end
    end
    ConfigSys.OnProfilesChanged = function()
        ConfigSys.UpdateStatusLabel()
    end

    table.insert(ConfigSys.SyncHandlers, function()
        W.menuKey.Set(Config.MenuToggleKey or Enum.KeyCode.RightControl, true)
        W.antiAfk.Set(Config.AntiAFK == true, true)
        W.minStart.Set(Config.MinimizeUIOnStart == true, true)
        if W.lockGui then W.lockGui.Set(Config.LockGUI == true, true) end
        W.uiAccent.Set(Config.UI_AccentColor or Theme.Accent)
        if typeof(Config.UI_AccentColor) == "Color3" and Theme.ApplyAccent then
            Theme.ApplyAccent(Config.UI_AccentColor)
        end
        if W.uiFont then
            W.uiFont.Set(Config.UI_Font or "Gotham", true)
        end
        if type(Config.UI_Font) == "string" and Theme.ApplyFont then
            Theme.ApplyFont(Config.UI_Font)
        end
        if UIState.Touch and not UIState.UserSetPlatform and Config.PlatformMode ~= "Mobile" then
            Config.PlatformMode = "Mobile"
        end
        W.platform.Set((Config.PlatformMode == "Mobile") and "Mobile" or "PC", true)
        UpdateResponsiveScale()
        W.showKb.Set(Config.ShowKeybindsList ~= false, true)
        W.streamer.Set(Config.StreamerMode == true, true)
        if W.specList then W.specList.Set(Config.ShowSpectatorList == true, true) end
        W.hitLog.Set(Config.HitLog == true, true)
        if Theme and Theme.RefreshTopConfigUI then pcall(Theme.RefreshTopConfigUI) end
        if Theme.ApplyLanguage then Theme.ApplyLanguage("EN") end
    end)

    end

    task.defer(function()
        Config.UI_Language = "EN"
        local espTab = AccordionTabs["Player ESP"]
        if espTab then
            espTab.Indicator.Visible = true
            espTab.Title.TextColor3 = Theme.Text
            espTab.Icon.ImageColor3 = Theme.Accent
            espTab.ToggleAccordion(true)
            if espTab.SubButtons["Survivor"] then
                local sBtn = espTab.SubButtons["Survivor"]
                sBtn.TextColor3 = Theme.Text
                if Theme.SetTextWeight then Theme.SetTextWeight(sBtn, "Bold") else sBtn.Font = Enum.Font.GothamBold end
                sBtn.BackgroundTransparency = 0.88
                sBtn.BackgroundColor3 = Theme.Input
            end
            SwitchToPage("Player ESP_Survivor", "Player ESP", "Survivor")
        end
    end)

    WindowObjRef = WindowObj
    WindowObj.Gui = ScreenGui
    WindowObj.MainFrame = MainFrame
    WindowObj.Theme = Theme
    WindowObj.Visible = UIState.Visible
    WindowObj.ToggleKey = Config.MenuToggleKey or Enum.KeyCode.RightControl
    WindowObj.UnlockMouse = true
    WindowObj.ToggleUI = ToggleUI
    WindowObj.SetVisible = function(self, vis)
        ToggleUI(vis)
    end
    WindowObj.RegisterAccent = function(self, obj, prop)
        if Theme and Theme.RegisterAccent then
            Theme.RegisterAccent(obj, prop)
        end
    end
    WindowObj.SetAccent = function(self, col)
        if Theme and Theme.ApplyAccent then
            Theme.ApplyAccent(col)
        end
    end
    WindowObj.SetFont = function(self, fontName)
        if Theme and Theme.ApplyFont then
            Theme.ApplyFont(fontName)
        end
    end
    WindowObj.SyncWidget = function(self, key, val, silent)
        local w = ConfigSys.KeyedWidgets[key]
        if w and w.Set then
            pcall(w.Set, val, silent ~= false)
        end
    end
    ConfigSys.ApplySideEffects = function()
        if typeof(Config.UI_AccentColor) == "Color3" and Theme.ApplyAccent then
            Theme.ApplyAccent(Config.UI_AccentColor)
        end
        if type(Config.UI_Font) == "string" and Theme.ApplyFont then
            Theme.ApplyFont(Config.UI_Font)
        end
        WindowObj.ToggleKey = Config.MenuToggleKey or Enum.KeyCode.RightControl
        if Config.SelectedWorldPreset and ctx.ApplyWorldPreset then
            pcall(ctx.ApplyWorldPreset, Config.SelectedWorldPreset)
        elseif RestoreOriginalLighting then
            pcall(RestoreOriginalLighting)
        end
        if Config.Fullbright and ApplyFullbrightNow then
            pcall(ApplyFullbrightNow)
        end
        if (Config.NoFog or Config.RemoveFog) and ctx.ApplyNoFogNow then
            pcall(ctx.ApplyNoFogNow)
        end
        if ApplyCustomRedStainNow then
            pcall(ApplyCustomRedStainNow)
        end
        if ctx.RefreshWorldCustomLighting then
            pcall(ctx.RefreshWorldCustomLighting)
        elseif ctx.ApplyWorldCustomNow then
            pcall(ctx.ApplyWorldCustomNow)
        end
        _G.__Nexara_AlwaysFastVault = (Config.AlwaysFastVault == true)
        if ctx and ctx.SyncKillerFastVault then pcall(ctx.SyncKillerFastVault) end
        if ctx and ctx.SyncSurvVaultSpeed then pcall(ctx.SyncSurvVaultSpeed) end
        if ctx and ctx.SyncPerfectLanding then pcall(ctx.SyncPerfectLanding) end
        if ctx and ctx.SyncFlowstate then pcall(ctx.SyncFlowstate) end
        if ctx and ctx.SyncConstSpeed then pcall(ctx.SyncConstSpeed) end
        if ctx and ctx.SyncNoTurnSlow then pcall(ctx.SyncNoTurnSlow) end
        if not Config.Surv_QuickRecovery and not Config.Surv_PerfectLanding and ctx and ctx.StopQuickRecovery then
            pcall(ctx.StopQuickRecovery)
        end
        if Config.CustomFOVEnabled then
            pcall(function() workspace.CurrentCamera.FieldOfView = Config.FOV or 80 end)
        end
        if ctx and ctx.SyncCameraStretch then
            pcall(ctx.SyncCameraStretch)
        elseif not Config.StretchedEnabled and ctx and ctx.RestoreCameraStretch then
            pcall(ctx.RestoreCameraStretch)
        elseif Config.StretchedEnabled and ctx and ctx.ApplyCameraStretch then
            pcall(ctx.ApplyCameraStretch)
        end
        if UIState.Touch and not UIState.UserSetPlatform and Config.PlatformMode ~= "Mobile" then
            Config.PlatformMode = "Mobile"
        end
        if UIState.SyncPlatformBtn then
            UIState.SyncPlatformBtn((Config.PlatformMode == "Mobile") and "Mobile" or "PC")
        end
        if Config.PlatformMode == "Mobile" then
            MobileToggleBtn.Visible = true
        else
            MobileToggleBtn.Visible = false
        end
        UpdateResponsiveScale()
        if Theme._syncMobileButtons then pcall(Theme._syncMobileButtons) end
        local kbVis = (Config.ShowKeybindsList ~= false) and (Config.PlatformMode ~= "Mobile")
        if ctx.SetKeybindsVisible then pcall(ctx.SetKeybindsVisible, kbVis) end
        if ctx.SetStreamerMode then pcall(ctx.SetStreamerMode, Config.StreamerMode == true) end
        if ctx.SetSpectatorListVisible then pcall(ctx.SetSpectatorListVisible, Config.ShowSpectatorList == true) end
        if ctx.SetBlurName then pcall(ctx.SetBlurName, Config.AvatarCopy_BlurName == true) end
        if Config.AvatarCopy_Enabled and Config.AvatarCopy_Username and Config.AvatarCopy_Username ~= "" and ctx.CopyAvatarByName then
            pcall(ctx.CopyAvatarByName, Config.AvatarCopy_Username)
        elseif not Config.AvatarCopy_Enabled and _G.Nexara_AvatarManager and _G.Nexara_AvatarManager.ActiveUserId and ctx.ResetAvatar then
            pcall(ctx.ResetAvatar)
        end
        if Theme._refreshPlayerList then pcall(Theme._refreshPlayerList) end
        if ctx.ApplyAntiAfkState then pcall(ctx.ApplyAntiAfkState, Config.AntiAFK == true) end
        if _G.Nexara_VD_HitLogContainer then _G.Nexara_VD_HitLogContainer.Visible = (Config.HitLog == true) end
        if (Config.Tof_Aimbot or Config.Tof_SilentAim) and TofCombat and TofCombat.EnsureHooksActive then
            pcall(TofCombat.EnsureHooksActive)
        end
        if TofCombat and TofCombat.ApplyShootMode then pcall(TofCombat.ApplyShootMode) end
        if TofCombat and TofCombat.SyncFovWithAimbot then pcall(TofCombat.SyncFovWithAimbot, "Init") end
        if (Config.Veil_Aimbot or Config.Veil_SilentAim) and TofCombat and TofCombat.EnsureVeilHooks then
            pcall(TofCombat.EnsureVeilHooks)
        end
        if Config.Butcher_HookSilentAim and TofCombat and TofCombat.EnsureButcherHooks then
            pcall(TofCombat.EnsureButcherHooks)
        elseif TofCombat and TofCombat.HideButcherDrawings then
            pcall(TofCombat.HideButcherDrawings)
        end
        local ap = AutoParry or _G.AutoParry or (getgenv and getgenv().AutoParry) or _G.Nexara_VD_AutoParry
        if ap and ap.UpdateCircle then ap.LastCircleUpdateClock = nil; pcall(ap.UpdateCircle) end
        if PumpkinAuras and Config.Color_PumpkinAura then
            for _, hl in pairs(PumpkinAuras) do
                pcall(function() hl.FillColor = Config.Color_PumpkinAura; hl.OutlineColor = Config.Color_PumpkinAura end)
            end
        end
        if ctx.UpdateKeybindsHUD then pcall(ctx.UpdateKeybindsHUD) end
    end
    task.defer(ConfigSys.ApplySideEffects)
    WindowObj.Unload = function(self)
        if _G.Nexara_CustomUI_Cleanup then
            pcall(_G.Nexara_CustomUI_Cleanup)
        end
    end

    do
        local origApplySideEffects = ConfigSys.ApplySideEffects
        ConfigSys.ApplySideEffects = function(...)
            if origApplySideEffects then origApplySideEffects(...) end
            if Theme._syncMobileButtons then Theme._syncMobileButtons() end
        end
        task.defer(function()
            if Theme._syncMobileButtons then Theme._syncMobileButtons() end
        end)
    end

    if Config.MinimizeUIOnStart then
        MainFrame.Visible = false
        UIState.Visible = false
        WindowObj.Visible = false
        if UIState.Touch or Config.PlatformMode == "Mobile" then
            MobileToggleBtn.Visible = true
        end
    else
        UpdateResponsiveScale()
        task.defer(function()
            UpdateResponsiveScale()
            local openTargetPos = Theme._clampMainPos(UIState.SavedPos or UDim2.new(0.5, 0, 0.5, 0), UIState.BaseScale or 1.0)
            UIState.SavedPos = openTargetPos
            local openStartPos = UDim2.new(openTargetPos.X.Scale, openTargetPos.X.Offset, openTargetPos.Y.Scale, openTargetPos.Y.Offset + 18)
            MainFrame.Position = openStartPos
            MainScale.Scale = (UIState.BaseScale or 1.0) * 0.90
            if Theme._mainIsCanvas then MainFrame.GroupTransparency = 1 end
            MainFrame.Visible = true

            local initProps = Theme._mainIsCanvas and { Position = openTargetPos, GroupTransparency = 0 } or { Position = openTargetPos }
            TweenService:Create(MainFrame, TweenInfo.new(0.26, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), initProps):Play()
            TweenService:Create(MainScale, TweenInfo.new(0.26, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
                Scale = UIState.BaseScale or 1.0
            }):Play()
            task.delay(0.28, function()
                if UIState.Visible and not UIState.Animating then
                    MainScale.Scale = UIState.BaseScale or 1.0
                    Theme._refreshScaledLayouts()
                end
            end)
        end)
    end

    _G.Nexara_CustomUI_Cleanup = function()
        if ConfigSys and ConfigSys.FlushAutoSave then pcall(ConfigSys.FlushAutoSave) end
        _G.Nexara_IsCapturingKeybind = false
        for _, conn in ipairs(UI_Connections) do
            pcall(function() conn:Disconnect() end)
        end
        table.clear(UI_Connections)
        if _G._Nexara_UI_InputConns then
            for _, conn in ipairs(_G._Nexara_UI_InputConns) do
                pcall(function() conn:Disconnect() end)
            end
            table.clear(_G._Nexara_UI_InputConns)
        end
        pcall(function() ScreenGui:Destroy() end)
    end
    -- Finalize migration: expose the VOID window through Nexara's expected interface.
    WindowObj.VoidWindow = voidWin
    WindowObj.Gui = voidWin.ScreenGui
    WindowObj.MainFrame = voidWin.MainWindow
    WindowObj.Visible = voidWin.MainWindow and voidWin.MainWindow.Visible
    WindowObj.UnlockMouse = true
    WindowObj.ToggleKey = voidWin.Keybind or Config.MenuToggleKey or Enum.KeyCode.RightControl
    WindowObj.SetVisible = function(self, state)
        if voidWin.SetVisible then pcall(voidWin.SetVisible, voidWin, state) elseif voidWin.MainWindow then voidWin.MainWindow.Visible = state == true end
        self.Visible = state == true
    end
    WindowObj.ToggleUI = function(self) self:SetVisible(not self.Visible) end
    WindowObj.Unload = function(self)
        if _G.Nexara_CustomUI_Cleanup then pcall(_G.Nexara_CustomUI_Cleanup) end
        if voidWin.ScreenGui and voidWin.ScreenGui.Parent then pcall(function() voidWin.ScreenGui:Destroy() end) end
    end
    _G.Nexara_CurrentWindow = WindowObj
    ctx.Window = WindowObj
    return WindowObj
end

local varargs = ...
if type(varargs) == "table" and (varargs.Config or varargs.Window) then
    return CreateNexaraCustomUI(varargs)
end

return CreateNexaraCustomUI({ Config = _G.Nexara_Config or (getgenv and getgenv().Config) or {} })
