-- Nexara BitUI adapter
-- Uses the 128bit UI library shown in example_usage.lua while preserving
-- Nexara's existing Config table and callback contract.

local function CreateNexaraCustomUI(ctx)
    ctx = type(ctx) == "table" and ctx or {}
    local Config = ctx.Config or _G.Nexara_Config or ((type(getgenv) == "function" and getgenv().Config) or {})
    local HttpService = game:GetService("HttpService")
    local UserInputService = game:GetService("UserInputService")

    local BITUI_URL = "https://raw.githubusercontent.com/Kaia-Zero/VOID/refs/heads/main/Library/VOIDGUI_Library.lua"
    local BitUI
    do
        local ok, result = pcall(function()
            local source
            if type(readfile) == "function" and type(isfile) == "function" then
                local fileOk, exists = pcall(isfile, "128bitUI_Library.lua")
                if fileOk and exists then
                    local readOk, contents = pcall(readfile, "128bitUI_Library.lua")
                    if readOk and type(contents) == "string" and #contents > 5000 then
                        source = contents
                    end
                end
            end
            if not source then
                source = game:HttpGet(BITUI_URL)
            end
            assert(type(source) == "string" and #source > 5000, "128bit UI library could not be downloaded")
            local chunk, compileErr = loadstring(source)
            assert(type(chunk) == "function", tostring(compileErr or "loadstring failed"))
            return chunk()
        end)
        if not ok or type(result) ~= "table" or type(result.CreateWindow) ~= "function" then
            error("[Nexara BitUI] Failed to load 128bit UI: " .. tostring(result), 0)
        end
        BitUI = result
    end

    local function safeCall(fn, ...)
        if type(fn) == "function" then
            local args = {...}
            return pcall(function() return fn(table.unpack(args)) end)
        end
        return false
    end

    local function safeCtx(name, ...)
        return safeCall(ctx[name], ...)
    end

    local function currentTheme()
        return BitUI.Themes[BitUI.Settings.CurrentTheme] or BitUI.Themes.NeverloseCrimson or {}
    end

    local toggleKey = Config.MenuToggleKey
    if typeof(toggleKey) ~= "EnumItem" or toggleKey.EnumType ~= Enum.KeyCode then
        toggleKey = Enum.KeyCode.RightControl
        Config.MenuToggleKey = toggleKey
    end
    BitUI.Settings.ToggleKey = toggleKey.Name
    BitUI.Settings.AutoSaveEnabled = true

    local WindowObj = BitUI:CreateWindow({
        Title = "NEXARA",
        SubTitle = "128bit UI  |  Nexara Studio",
        Size = UDim2.new(0, 720, 0, 485),
        ToggleKey = toggleKey,
    })
    assert(type(WindowObj) == "table" and WindowObj.MainWindow and WindowObj.ScreenGui, "128bit UI returned an invalid Window")

    -- Keep the adapter's menu key aligned with Nexara's Config key.
    WindowObj.Keybind = toggleKey

    WindowObj:AddNavHeader("MODULES", 1)
    local DashTab = WindowObj:CreateTab({
        Title = "Dashboard", IconId = BitUI.Icons.Dashboard, BadgeText = "LIVE", LayoutOrder = 2
    })
    pcall(function() WindowObj:CreateDualColumnDashboard(DashTab) end)
    local EspTab = WindowObj:CreateTab({ Title = "Player ESP", IconId = BitUI.Icons.Visuals, LayoutOrder = 3 })
    local ObjectTab = WindowObj:CreateTab({ Title = "Objects", IconId = BitUI.Icons.Search, LayoutOrder = 4 })
    local MovementTab = WindowObj:CreateTab({ Title = "Movement", IconId = BitUI.Icons.Zap, LayoutOrder = 5 })
    local CombatTab = WindowObj:CreateTab({ Title = "Combat", IconId = BitUI.Icons.Combat, LayoutOrder = 6 })
    local VisualTab = WindowObj:CreateTab({ Title = "Visuals", IconId = BitUI.Icons.Visuals, LayoutOrder = 7 })
    local WorldTab = WindowObj:CreateTab({ Title = "World", IconId = BitUI.Icons.Teleport, LayoutOrder = 8 })
    local CosmeticTab = WindowObj:CreateTab({ Title = "Cosmetics", IconId = BitUI.Icons.Palette, LayoutOrder = 9 })
    local FarmTab = WindowObj:CreateTab({ Title = "Auto Farm", IconId = BitUI.Icons.Server, LayoutOrder = 10 })
    WindowObj:AddNavHeader("PREFERENCES", 11)
    local SettingsTab = WindowObj:CreateTab({ Title = "System & Theme", IconId = BitUI.Icons.Settings, LayoutOrder = 12 })
    pcall(function() WindowObj:CreateDualColumnSettings(SettingsTab) end)

    local tabs = {
        ESP = EspTab, Objects = ObjectTab, Movement = MovementTab,
        Combat = CombatTab, Visuals = VisualTab, World = WorldTab,
        Cosmetics = CosmeticTab, Farm = FarmTab, Settings = SettingsTab,
    }

    local widgetMap = {}
    local groupMap = {}
    local groupSide = {}
    local syncingWidgets = false
    local isLoadingProfile = false
    local saveToken = 0
    local currentProfile = "Default"

    local function prettyName(key)
        local s = tostring(key):gsub("_", " "):gsub("([a-z])([A-Z])", "%1 %2")
        s = s:gsub("ESP", "ESP"):gsub("FOV", "FOV"):gsub("AFK", "AFK")
        s = s:gsub("UI", "UI"):gsub("Auto Parry", "Auto Parry")
        return s
    end

    local function getBucket(key)
        -- Player ESP
        if key:match("^ESP_Killer") or key:match("^KillerSkeleton") or key:match("^Color_Killer")
            or key == "Color_NameKiller" or key == "CustomRedStain" or key == "Color_CustomRedStain"
            or key:match("^TopKillerSkill") or key:match("^Alert_") then
            return "ESP", "KILLER ESP"
        end
        if key:match("^ESP_Survivor") or key:match("^SurvivorSkeleton") or key:match("^SurvivorChams")
            or key:match("^Color_Survivor") or key == "BlindProgressEnabled" then
            return "ESP", "SURVIVOR ESP"
        end
        if key:match("^ESP_Lobby") then return "ESP", "LOBBY ESP" end

        -- Dedicated utility pages are matched before object names (for example AutoFarmPumpkins contains "Pumpkin").
        if key:match("^AutoFarm") or key == "AutoCrushPumpkin" or key:match("^ServerHop") then
            return "Farm", "AUTO FARM & SERVER HOP"
        end
        if key:match("^AutoPallet_") then return "Movement", "AUTO PALLET" end

        -- World objects
        if key:match("Pumpkin") or key:match("^Color_Pumpkin") then
            return "Objects", "EVENT / PUMPKINS"
        end
        if key:match("Generator") or key:match("^ESP_Gen") or key:match("^Color_Gen") then
            return "Objects", "GENERATORS"
        end
        if key:match("Pallet") or key:match("Window") or key:match("^Color_Pallet") or key:match("^Color_Window") then
            return "Objects", "PALLETS & WINDOWS"
        end
        if key:match("ExitGate") or key:match("^Color_Exit") then return "Objects", "EXIT GATES" end
        if key:match("BearTrap") or key:match("Zombie") or key:match("^Color_Bear") or key:match("^Color_Zombie") then
            return "Objects", "TRAPS & HAZARDS"
        end

        -- Movement and utility
        if key == "AlwaysFastVault" or key:match("^FastVault") or key:match("^Surv_")
            or key:match("^AutoPallet_") or key:match("^AutoCrouch_") or key:match("^AutoDodge_") then
            return "Movement", "SURVIVOR MOVEMENT"
        end
        if key:match("^AutoSkillCheck") or key == "Surv_FlashlightLock" or key == "Surv_FlashlightLockSmooth"
            or key:match("^RiotShield") or key == "NoKillerCollision" then
            return "Movement", "UTILITY & INTERACTION"
        end

        -- Combat modules
        if key:match("^Tof_") or key:match("^Color_Tof") then return "Combat", "TWIST OF FATE" end
        if key:match("^Veil_") or key:match("^Color_Veil") then return "Combat", "VEIL" end
        if key:match("^AutoParry_") or key:match("^Color_AutoParry") then return "Combat", "AUTO PARRY" end
        if key:match("^Killer_") or key:match("^Hidden_") or key:match("^Butcher_") then return "Combat", "KILLER COMBAT" end
        if key:match("^Hitmarker") or key:match("^HitLog") or key:match("^Color_Hitmarker") then return "Combat", "HITMARKER & HIT LOG" end

        -- Visual and camera options
        if key:match("^CustomCam_") or key == "CustomFOVEnabled" or key == "FOV" or key == "StretchedEnabled" or key == "StretchedAmount" then
            return "Visuals", "CAMERA"
        end
        if key == "Fullbright" or key == "NoFog" or key == "RemoveFog" then return "Visuals", "LIGHTING" end

        -- World, cosmetics, farming and system
        if key:match("^WorldCustom_") then return "World", "WORLD CUSTOMIZATION" end
        if key:match("^Cosmetic_") or key:match("^Color_Cosmetic_") then return "Cosmetics", "COSMETIC EFFECTS" end
        return "Settings", "GENERAL SETTINGS"
    end

    local function getGroup(tabKey, title)
        local id = tabKey .. "|" .. title
        if groupMap[id] then return groupMap[id] end
        local side = groupSide[tabKey] or 0
        groupSide[tabKey] = side + 1
        local sideName = (side % 2 == 0) and "Left" or "Right"
        local badge = (tabKey == "Combat" and "COMBAT") or (tabKey == "ESP" and "ESP") or (tabKey == "World" and "WORLD") or nil
        local icon = BitUI.Icons.Settings
        if tabKey == "ESP" or tabKey == "Visuals" then icon = BitUI.Icons.Visuals end
        if tabKey == "Combat" then icon = BitUI.Icons.Combat end
        if tabKey == "Objects" or tabKey == "World" then icon = BitUI.Icons.Teleport end
        if tabKey == "Farm" then icon = BitUI.Icons.Server end
        if tabKey == "Cosmetics" then icon = BitUI.Icons.Palette end
        local ok, box = pcall(function() return tabs[tabKey]:CreateGroupBox(sideName, title, badge, icon) end)
        if not ok or not box then
            -- Fall back to the left column if a custom badge/icon is rejected.
            box = tabs[tabKey]:CreateGroupBox("Left", title, nil, BitUI.Icons.Settings)
        end
        groupMap[id] = box
        return box
    end

    local function serializeValue(v)
        local kind = typeof(v)
        if kind == "Color3" then
            return { __type = "Color3", R = v.R, G = v.G, B = v.B }
        elseif kind == "EnumItem" then
            return { __type = "EnumItem", EnumType = tostring(v.EnumType), Name = v.Name }
        elseif type(v) == "table" then
            local out = {}
            for k, item in pairs(v) do
                if type(k) == "string" or type(k) == "number" then
                    local converted = serializeValue(item)
                    if converted ~= nil then out[k] = converted end
                end
            end
            return out
        elseif type(v) == "boolean" or type(v) == "number" or type(v) == "string" then
            return v
        end
        return nil
    end

    local function deserializeValue(v)
        if type(v) == "table" and v.__type == "Color3" then
            return Color3.new(tonumber(v.R) or 1, tonumber(v.G) or 1, tonumber(v.B) or 1)
        elseif type(v) == "table" and v.__type == "EnumItem" then
            local enumName = tostring(v.EnumType or ""):gsub("^Enum%.", "")
            local ok, result = pcall(function() return Enum[enumName][v.Name] end)
            if ok then return result end
            return nil
        elseif type(v) == "table" then
            local out = {}
            for k, item in pairs(v) do out[k] = deserializeValue(item) end
            return out
        end
        return v
    end

    local function profilePath(name)
        return "Nexara Studio Config/" .. tostring(name or "Default") .. ".json"
    end

    local function ensureConfigFolder()
        pcall(function()
            if type(isfolder) == "function" and type(makefolder) == "function" and not isfolder("Nexara Studio Config") then
                makefolder("Nexara Studio Config")
            end
        end)
    end

    local function saveProfile(name)
        if type(writefile) ~= "function" then return false end
        local ok = false
        pcall(function()
            ensureConfigFolder()
            local encoded = HttpService:JSONEncode(serializeValue(Config))
            writefile(profilePath(name or currentProfile), encoded)
            ok = true
        end)
        return ok
    end

    local function applySideEffect(key, value)
        if syncingWidgets or isLoadingProfile then return end
        if key == "NoFog" or key == "RemoveFog" then
            Config.NoFog = value == true
            Config.RemoveFog = value == true
        end
        if key == "StreamerMode" then
            safeCtx("SetStreamerMode", value == true)
        elseif key == "AvatarCopy_BlurName" then
            safeCtx("SetBlurName", value == true)
        elseif key == "AvatarCopy_Enabled" then
            if value == true then safeCtx("CopyAvatarByName", Config.AvatarCopy_Username or "")
            else safeCtx("ResetAvatar") end
        elseif key == "AvatarCopy_Username" and Config.AvatarCopy_Enabled == true then
            safeCtx("CopyAvatarByName", tostring(value or ""))
        elseif key == "ShowKeybindsList" then
            safeCtx("SetKeybindsVisible", value == true)
        elseif key == "ShowSpectatorList" then
            safeCtx("SetSpectatorListVisible", value == true)
        elseif key == "AntiAFK" then
            safeCtx("ApplyAntiAfkState", value == true)
        elseif key == "Fullbright" then
            if value == true then safeCtx("ApplyFullbrightNow") else safeCtx("RestoreOriginalLighting") end
        elseif key == "NoFog" or key == "RemoveFog" then
            safeCtx("ApplyNoFogNow")
        elseif key == "StretchedEnabled" or key == "StretchedAmount" then
            safeCtx("SyncCameraStretch")
        elseif key == "CustomRedStain" then
            safeCtx("ApplyCustomRedStainNow")
        elseif key:match("^WorldCustom_") then
            safeCtx("ApplyWorldCustomNow")
            safeCtx("RefreshWorldCustomLighting")
        elseif key:match("^CustomCam_") then
            if Config.CustomCam_Enabled ~= true then safeCtx("RestoreCustomCamera") end
            if key == "CustomCam_LockDist" and value ~= true then safeCtx("RestoreCustomCameraZoom") end
        elseif key:match("^Tof_") then
            local combat = ctx.TofCombat
            if combat then
                if Config.Tof_Aimbot == true or Config.Tof_SilentAim == true then safeCall(combat.EnsureHooksActive) end
                if combat.ApplyShootMode then safeCall(combat.ApplyShootMode) end
                if combat.SyncFovWithAimbot then safeCall(combat.SyncFovWithAimbot) end
                if combat.FovCircle then
                    if key == "Tof_ShowFOV" then combat.FovCircle.Visible = value == true end
                    if key == "Tof_FOV" then combat.FovCircle.Radius = value end
                end
            end
        elseif key:match("^Veil_") then
            local combat = ctx.TofCombat
            if combat and (Config.Veil_Aimbot == true or Config.Veil_SilentAim == true) then
                safeCall(combat.EnsureVeilHooks)
            end
        elseif key:match("^AutoParry_") or key == "Color_AutoParry_Radius" then
            local ap = ctx.AutoParry or _G.Nexara_VD_AutoParry
            if ap and ap.UpdateCircle then
                ap.LastCircleUpdateClock = nil
                safeCall(ap.UpdateCircle)
            end
        elseif key == "Butcher_HookSilentAim" then
            local combat = ctx.TofCombat
            if combat then
                if value == true and combat.EnsureButcherHooks then safeCall(combat.EnsureButcherHooks)
                elseif value ~= true and combat.HideButcherDrawings then safeCall(combat.HideButcherDrawings) end
            end
        elseif key == "Hidden_DashLock" then
            local combat = ctx.TofCombat
            if combat then
                if value == true and combat.EnsureHiddenHooks then safeCall(combat.EnsureHiddenHooks)
                elseif value ~= true and combat.ClearHiddenLock then safeCall(combat.ClearHiddenLock) end
            end
        elseif key == "Killer_LungeLock" then
            local combat = ctx.TofCombat
            if combat then
                if value == true and combat.EnsureKillerLungeHooks then safeCall(combat.EnsureKillerLungeHooks)
                elseif value ~= true and combat.ClearKillerLungeLock then safeCall(combat.ClearKillerLungeLock) end
            end
        elseif key == "Killer_FastVault" or key == "Killer_FastVaultSpeed" then
            safeCtx("SyncKillerFastVault")
        elseif key == "Surv_DeadHardBtn" then
            local ap = ctx.AutoParry or _G.Nexara_VD_AutoParry
            if ap and ap.UpdateDeadHardButton then safeCall(ap.UpdateDeadHardButton, value == true) end
        elseif key == "Surv_AntiFallSlow" then
            local ap = ctx.AutoParry or _G.Nexara_VD_AutoParry
            if ap and ap.SyncAntiFallSlow then safeCall(ap.SyncAntiFallSlow) end
        elseif key == "Surv_Moonwalk" and value ~= true then
            local ap = ctx.AutoParry or _G.Nexara_VD_AutoParry
            if ap and ap.StopSurvMoonwalk then safeCall(ap.StopSurvMoonwalk) end
        elseif key == "Surv_FakeBackLook" and value ~= true then
            local ap = ctx.AutoParry or _G.Nexara_VD_AutoParry
            if ap and ap.StopSurvFakeLook then safeCall(ap.StopSurvFakeLook) end
        elseif key == "AlwaysFastVault" or key:match("^FastVault") or key:match("^Surv_") then
            safeCtx("SyncKillerFastVault")
            safeCtx("SyncSurvVaultSpeed")
            safeCtx("SyncPerfectLanding")
            safeCtx("SyncFlowstate")
            safeCtx("SyncConstSpeed")
            safeCtx("SyncNoTurnSlow")
            if Config.Surv_QuickRecovery ~= true and Config.Surv_PerfectLanding ~= true then safeCtx("StopQuickRecovery") end
        elseif key == "Tof_ShowFOV" or key == "Color_Tof_FOV" or key == "Tof_FOV" then
            local combat = ctx.TofCombat
            if combat and combat.FovCircle then
                if key == "Tof_ShowFOV" then combat.FovCircle.Visible = value == true end
                if key == "Color_Tof_FOV" then combat.FovCircle.Color = value end
                if key == "Tof_FOV" then combat.FovCircle.Radius = value end
            end
        elseif key == "HitmarkerSound" then
            local combat = ctx.TofCombat
            if combat and combat.PlayHitSound then safeCall(combat.PlayHitSound, value, Config.HitmarkerVolume or 1.0) end
        elseif key == "AutoCrouch_Abyss" and value ~= true then
            if type(_G.Nexara_StopAbyssAutoCrouch) == "function" then pcall(_G.Nexara_StopAbyssAutoCrouch) end
        elseif key == "AutoDodge_Veil" and value ~= true then
            if type(_G.Nexara_StopVeilAutoDodge) == "function" then pcall(_G.Nexara_StopVeilAutoDodge) end
        end
        if key:find("KeyCode", 1, true) or key:find("KeyName", 1, true) or key:find("KeyType", 1, true) then
            safeCtx("UpdateKeybindsHUD")
        end
    end

    local function scheduleSave()
        if isLoadingProfile or Config.ConfigAutoSaveEnabled == false then return end
        if type(_G.Nexara_ScheduleAutoSave) == "function" and _G.Nexara_SafeCfgV2 then
            pcall(_G.Nexara_ScheduleAutoSave)
            return
        end
        saveToken = saveToken + 1
        local token = saveToken
        task.delay(0.2, function()
            if token ~= saveToken or Config.ConfigAutoSaveEnabled == false then return end
            saveProfile(currentProfile)
        end)
    end

    local function setConfig(key, value)
        if syncingWidgets or isLoadingProfile then return end
        Config[key] = value
        applySideEffect(key, value)
        scheduleSave()
    end

    local function loadProfile(name, isStartup)
        if type(readfile) ~= "function" or type(isfile) ~= "function" then return false end
        local path = profilePath(name)
        local exists = false
        pcall(function() exists = isfile(path) end)
        if not exists then return false end
        local ok = false
        isLoadingProfile = true
        pcall(function()
            local data = HttpService:JSONDecode(readfile(path))
            if type(data) ~= "table" then error("invalid profile") end
            for k, raw in pairs(data) do
                local decoded = deserializeValue(raw)
                if decoded ~= nil then Config[k] = decoded end
            end
            currentProfile = tostring(name or "Default")
            ok = true
        end)
        isLoadingProfile = false
        if ok then
            syncingWidgets = true
            for key, widget in pairs(widgetMap) do
                local value = Config[key]
                if value ~= nil and type(widget) == "table" and type(widget.Set) == "function" then
                    pcall(widget.Set, value)
                end
            end
            syncingWidgets = false
            if not isStartup then
                for key, value in pairs(Config) do applySideEffect(key, value) end
            end
            local key = Config.MenuToggleKey
            if typeof(key) == "EnumItem" and key.EnumType == Enum.KeyCode then
                WindowObj.Keybind = key
                WindowObj.ToggleKey = key
            end
            safeCtx("UpdateKeybindsHUD")
        end
        return ok
    end

    -- Read the same autoload markers used by Nexara's original configuration UI.
    pcall(function()
        ensureConfigFolder()
        if type(isfile) == "function" and type(readfile) == "function" then
            local uid = tostring((game:GetService("Players").LocalPlayer and game:GetService("Players").LocalPlayer.UserId) or "0")
            local autoName
            local explicitNone = false
            local accountPath = "Nexara Studio Config/autoload_" .. uid .. ".txt"
            local globalPath = "Nexara Studio Config/autoload.txt"
            if isfile(accountPath) then autoName = readfile(accountPath)
            elseif isfile(globalPath) then autoName = readfile(globalPath) end
            if type(autoName) == "string" then
                autoName = autoName:gsub("^%s+", ""):gsub("%s+$", "")
                if autoName == "none" then explicitNone = true
                elseif autoName ~= "" then loadProfile(autoName, true) end
            end
            if not explicitNone and not autoName and isfile(profilePath("Default")) and Config.ConfigAutoSaveEnabled ~= false then
                loadProfile("Default", true)
            end
        end
    end)

    local function rangeFor(key, value)
        local v = tonumber(value) or 0
        local explicit = {
            SkeletonMaxDistance = {50, 500}, TopKillerSkillSize = {12, 32},
            PalletMaxDist = {20, 600}, WindowMaxDist = {20, 600}, PumpkinMaxDist = {50, 3000},
            BearTrapMaxDist = {50, 2500}, ZombieMaxDist = {50, 2500},
            CustomCam_Distance = {5, 25}, CustomCam_Lag = {0, 100},
            CustomCam_OffsetX = {-40, 40}, CustomCam_OffsetY = {-10, 45}, CustomCam_OffsetZ = {-40, 40},
            AutoPallet_KillerDist = {2, 10}, Surv_DeadHardDist = {3, 16}, Surv_DeadHardCd = {1, 40},
            Surv_ConstSpeedPct = {1, 2}, AutoFarm_AvoidDist = {20, 90},
            WorldCustom_Brightness = {0, 500}, WorldCustom_Exposure = {-300, 300},
            WorldCustom_Diffuse = {0, 100}, WorldCustom_Specular = {0, 100}, WorldCustom_FogDist = {50, 5000},
            WorldCustom_AtmoDensity = {0, 100}, WorldCustom_AtmoHaze = {0, 100}, WorldCustom_AtmoGlare = {0, 100},
            WorldCustom_Stars = {0, 5000}, WorldCustom_CloudCover = {0, 100}, WorldCustom_CloudDensity = {0, 100},
            WorldCustom_Contrast = {-100, 100}, WorldCustom_Saturation = {-100, 100}, WorldCustom_TintBrightness = {-50, 50},
            WorldCustom_WaterTrans = {0, 100}, WorldCustom_WaterWaveSize = {0, 100}, WorldCustom_WaterWaveSpeed = {0, 50},
            WorldCustom_WeatherInt = {10, 200}, WorldCustom_BloomInt = {0, 300}, WorldCustom_SunRaysInt = {0, 100},
            WorldCustom_LanternRange = {10, 80}, Cosmetic_WingScale = {50, 180},
            Cosmetic_CircleRadius = {20, 90}, Cosmetic_CircleSpeed = {20, 300},
            Tof_FOV = {30, 800}, Tof_AimbotSmooth = {1, 25}, Tof_LaserSize = {3, 80},
            Veil_LaserSize = {3, 80}, Veil_CrosshairSize = {4, 25}, Veil_FOV = {50, 800},
            Veil_AimbotSmooth = {1, 25}, AutoParry_Radius = {6, 20},
        }
        if explicit[key] then return explicit[key][1], explicit[key][2] end
        if key == "KillerSkeletonThickness" or key == "SurvivorSkeletonThickness" then lo, hi = 1, 4
        elseif key == "FOV" then lo, hi = 30, 120
        elseif key == "CustomCam_Distance" then lo, hi = 1, 40
        elseif key == "CustomCam_OffsetX" or key == "CustomCam_OffsetY" or key == "CustomCam_OffsetZ" then lo, hi = -100, 100
        elseif key == "CustomCam_Smooth" then lo, hi = 1, 30
        elseif key == "WorldCustom_ClockTime" then lo, hi = 0, 24
        elseif key:find("Exposure", 1, true) or key:find("Contrast", 1, true) or key:find("Saturation", 1, true) or key:find("TintBrightness", 1, true) then lo, hi = -100, 100
        elseif key:find("Thickness", 1, true) then lo, hi = 1, 50
        elseif key:find("MaxDist", 1, true) or key:find("Distance", 1, true) or key:find("AvoidDist", 1, true) then lo, hi = 0, math.max(100, math.min(5000, math.ceil(v * 2)))
        elseif key:find("Volume", 1, true) then lo, hi = 0, 200
        elseif key:find("Angle", 1, true) then lo, hi = 0, 180
        elseif key:find("Delay", 1, true) then lo, hi = 0, 20
        elseif key:find("Duration", 1, true) then lo, hi = 0, 30
        elseif key:find("FOV", 1, true) then lo, hi = 0, 1000
        elseif key:find("Opacity", 1, true) or key:find("Fill", 1, true) or key:find("Cover", 1, true) or key:find("Density", 1, true) or key:find("Intensity", 1, true) then lo, hi = 0, 100
        elseif key:find("Offset", 1, true) then lo, hi = -100, 100
        elseif v < 0 then lo, hi = math.floor(v * 2), 100
        elseif v == 0 then lo, hi = 0, 100
        else lo, hi = 0, math.max(10, math.min(5000, math.ceil(v * 2))) end
        if hi <= lo then hi = lo + 1 end
        return lo, hi
    end

    local numberScales = {
        Tof_LaserDuration = 10,
        AutoParry_Delay = 10,
        KillerSkeletonThickness = 10,
        SurvivorSkeletonThickness = 10,
        HitmarkerVolume = 100,
    }

    local stringOptions = {
        PlatformMode = {"PC", "Mobile"},
        AutoSkillCheckMode = {"Perfect", "Normal", "Random"},
        Tof_ShootMode = {"Legit", "Semi-Legit", "Instant"},
        Tof_TargetMode = {"Auto (Killer)", "Closest", "Distance"},
        Veil_Hitbox = {"Random", "Closest Part", "Torso", "Head", "Arms", "Legs"},
        HitmarkerMode = {"On Killer", "Screen Center"},
        HitmarkerSound = {"CoD", "Neverlose", "Skeet", "Bell", "Rust", "Bonk", "Minecraft", "None"},
        HitLogType = {"Top-Right Stack", "Bottom-Right", "Top-Left", "Bottom-Left"},
        CustomCam_Preset = {"DBD Movement", "DBD Classic", "DBD Wide", "DBD Close", "Custom"},
        WorldCustom_SkyPreset = {"Game Default", "Night Stars", "Butcher", "Crimson", "Masked", "Stalker", "Cure", "Halloween", "Christmas", "Custom ID"},
        WorldCustom_Weather = {"None", "Rain", "Snow", "Sakura", "Embers", "Fireflies", "Ash"},
        Cosmetic_HaloStyle = {"Angel Ring", "Star Crown", "Double Orbit"},
        Cosmetic_WingStyle = {"Cyber Neon", "Angel Feather", "Demon Bat"},
        Cosmetic_CircleStyle = {"Hexagram Sigil", "Pentagram", "Arcane Clock"},
        UI_Language = {"EN", "TH"},
        AutoloadMode = {"All accounts", "Current account only"},
    }

    local excludedKeys = {
        AvatarCopy_SavedNames = true,
        MenuToggleKey = true,
    }
    local function isInternalKey(key)
        return excludedKeys[key] or key:find("KeyCode", 1, true) or key:find("KeyName", 1, true)
            or key:find("KeyType", 1, true) or key:find("_MobUI", 1, true)
            or key:find("_MobX", 1, true) or key:find("_MobY", 1, true)
            or key == "Surv_DeadHardBtnX" or key == "Surv_DeadHardBtnY"
    end

    local keys = {}
    for key, value in pairs(Config) do
        if type(key) == "string" and not isInternalKey(key) then
            local t = typeof(value)
            if type(value) == "boolean" or type(value) == "number" or type(value) == "string" or t == "Color3" then
                keys[#keys + 1] = key
            end
        end
    end
    table.sort(keys)

    for _, key in ipairs(keys) do
        local value = Config[key]
        local tabKey, groupTitle = getBucket(key)
        local box = getGroup(tabKey, groupTitle)
        local label = prettyName(key)
        if type(value) == "boolean" then
            widgetMap[key] = box:AddToggle(label, "Nexara setting: " .. key, value, function(v)
                if syncingWidgets then return end
                setConfig(key, v == true)
            end)
        elseif type(value) == "number" then
            local factor = numberScales[key] or ((value % 1 ~= 0) and 10 or 1)
            local minVal, maxVal = rangeFor(key, value)
            minVal = math.floor(minVal * factor)
            maxVal = math.floor(maxVal * factor)
            if maxVal <= minVal then maxVal = minVal + 1 end
            local shown = math.clamp(math.floor(value * factor + 0.5), minVal, maxVal)
            local suffix = factor == 10 and "×0.1" or (factor == 100 and "×0.01" or "")
            widgetMap[key] = box:AddSlider(label, minVal, maxVal, shown, suffix, function(v)
                if syncingWidgets then return end
                setConfig(key, v / factor)
            end)
        elseif typeof(value) == "Color3" then
            widgetMap[key] = box:AddColorPickerRow(label, value, function(c)
                if syncingWidgets then return end
                setConfig(key, c)
            end)
        elseif type(value) == "string" then
            local choices = stringOptions[key]
            if choices then
                local exists = false
                for _, choice in ipairs(choices) do if choice == value then exists = true break end end
                if not exists then table.insert(choices, value) end
                widgetMap[key] = box:AddDropdown(label, choices, value, function(v)
                    if syncingWidgets then return end
                    setConfig(key, v)
                end)
            else
                widgetMap[key] = box:AddInput(label, "Enter " .. label:lower() .. "...", value, function(v)
                    if syncingWidgets then return end
                    setConfig(key, v)
                end)
            end
        end
    end

    -- Key capture controls are separate so keybind metadata is not accidentally
    -- rendered as ordinary text settings.
    local function keyDisplay(code, name)
        if code == Enum.UserInputType.MouseButton3 or name == "MB3" then return "MB3" end
        if typeof(code) == "EnumItem" then return code.Name end
        return tostring(name or "None")
    end

    local keybindDefs = {
        { Title = "Menu Toggle", Code = "MenuToggleKey", Menu = true },
        { Title = "Always Fast Vault", Code = "AlwaysFastVaultKeyCode", Name = "AlwaysFastVaultKeyName", Type = "AlwaysFastVaultKeyType" },
        { Title = "Fake Back Look", Code = "Surv_FakeBackLookKeyCode", Name = "Surv_FakeBackLookKeyName", Type = "Surv_FakeBackLookKeyType" },
        { Title = "Moonwalk", Code = "Surv_MoonwalkKeyCode", Name = "Surv_MoonwalkKeyName", Type = "Surv_MoonwalkKeyType" },
        { Title = "Dead Hard", Code = "Surv_DeadHardKeyCode", Name = "Surv_DeadHardKeyName", Type = "Surv_DeadHardKeyType" },
        { Title = "Auto Parry", Code = "AutoParry_KeyCode", Name = "AutoParry_KeyName", Type = "AutoParry_KeyType" },
        { Title = "Twist of Fate Aim", Code = "Tof_AimKeyCode", Name = "Tof_AimKeyName", Type = "Tof_AimKeyType" },
        { Title = "Veil Aim", Code = "Veil_AimKeyCode", Name = "Veil_AimKeyName", Type = "Veil_AimKeyType" },
    }
    local activeCapture
    local function requestKeybind(def)
        activeCapture = def
        _G.Nexara_IsCapturingKeybind = true
        if WindowObj.Notify then
            WindowObj:Notify({Title = "KEYBIND", Content = "Press a key for " .. def.Title .. " (ESC clears)", Duration = 4})
        end
    end
    local bindBox = SettingsTab:CreateGroupBox("Right", "KEYBINDS", "INPUT", BitUI.Icons.Zap)
    for _, def in ipairs(keybindDefs) do
        local code = Config[def.Code]
        local name = def.Name and Config[def.Name] or (def.Menu and keyDisplay(code) or "None")
        bindBox:AddActionRow(def.Title, "Current: " .. keyDisplay(code, name) .. "  ·  Click to rebind", BitUI.Icons.Zap, function()
            requestKeybind(def)
        end)
    end

    local profileBox = SettingsTab:CreateGroupBox("Left", "CONFIGURATION", "SAVE", BitUI.Icons.Save)
    profileBox:AddActionRow("Save Current Config", "Save to Nexara Studio Config/" .. currentProfile .. ".json", BitUI.Icons.Save, function()
        local ok = saveProfile(currentProfile)
        if WindowObj.Notify then WindowObj:Notify({Title = ok and "CONFIG SAVED" or "SAVE FAILED", Content = ok and "Nexara configuration saved." or "Executor file functions are unavailable.", Duration = 3}) end
    end)
    profileBox:AddActionRow("Load Default Config", "Load Nexara Studio Config/Default.json", BitUI.Icons.Refresh, function()
        local ok = loadProfile("Default", false)
        if WindowObj.Notify then WindowObj:Notify({Title = ok and "CONFIG LOADED" or "LOAD FAILED", Content = ok and "Default profile loaded." or "Default profile was not found.", Duration = 3}) end
    end)
    profileBox:AddActionRow("Reset Avatar", "Restore the local avatar appearance", BitUI.Icons.Refresh, function()
        safeCtx("ResetAvatar")
    end)
    profileBox:AddActionRow("Unload Nexara", "Close the interface and stop Nexara", BitUI.Icons.Close, function()
        safeCtx("UnloadScript")
    end)

    local dashBox = DashTab:CreateGroupBox("Left", "NEXARA STATUS", "READY", BitUI.Icons.Info)
    dashBox:AddActionRow("Save Config", "Quickly save the current Nexara profile", BitUI.Icons.Save, function()
        local ok = saveProfile(currentProfile)
        WindowObj:Notify({Title = ok and "SAVED" or "SAVE FAILED", Content = ok and "Current profile saved." or "File API unavailable.", Duration = 3})
    end)
    dashBox:AddActionRow("Server Hop", "Use Nexara's server-hop handler", BitUI.Icons.Server, function()
        local ok, result = safeCall(ctx.TriggerServerHop)
        if not ok or result == false then
            WindowObj:Notify({Title = "SERVER HOP", Content = tostring(result or "Unable to start server hop"), Duration = 3})
        end
    end)
    local dashRight = DashTab:CreateGroupBox("Right", "LIVE INFORMATION", "128BIT", BitUI.Icons.Bell)
    dashRight:AddActionRow("Auto Farm Status", "Click to check Nexara's live farm state", BitUI.Icons.Info, function()
        local ok, result = safeCall(ctx.GetAutoFarmStatus)
        WindowObj:Notify({Title = "AUTO FARM", Content = ok and tostring(result) or "Status unavailable", Duration = 3})
    end)
    dashRight:AddActionRow("Server Status", "Click to check the current server-hop status", BitUI.Icons.Server, function()
        local ok, result = safeCall(ctx.GetServerHopStatus)
        WindowObj:Notify({Title = "SERVER", Content = ok and tostring(result) or "Status unavailable", Duration = 3})
    end)

    local farmBox = getGroup("Farm", "FARM ACTIONS")
    farmBox:AddActionRow("Start Server Hop", "Use Nexara's server-hop feature", BitUI.Icons.Server, function()
        safeCall(ctx.TriggerServerHop)
    end)
    farmBox:AddActionRow("Check Farm Status", "Show current automatic farming status", BitUI.Icons.Info, function()
        local ok, result = safeCall(ctx.GetAutoFarmStatus)
        WindowObj:Notify({Title = "AUTO FARM", Content = ok and tostring(result) or "Status unavailable", Duration = 3})
    end)

    -- Map the 128bit UI object to the properties Nexara expects.
    local Window = WindowObj
    Window.Gui = WindowObj.ScreenGui
    Window.MainFrame = WindowObj.MainWindow
    Window.UnlockMouse = true
    Window.ToggleKey = toggleKey
    Window.ConfigFlags = {}
    Window.Notify = function(_, cfg) return BitUI:Notify(cfg or {}) end
    Window.ShowDiscordModal = function(_, url) return WindowObj:ShowDiscordModal(url) end
    Window.RegisterAccent = function(_, obj, property)
        if obj and property then pcall(function() obj[property] = currentTheme().Accent end) end
    end
    Window.SetAccent = function(_, color)
        if typeof(color) == "Color3" then
            local theme = currentTheme()
            theme.Accent, theme.AccentLight = color, color
            theme.Grad1, theme.Grad2 = color, color
        end
    end
    Window.SetVisible = function(_, state)
        WindowObj.MainWindow.Visible = state == true
        return WindowObj.MainWindow.Visible
    end
    Window.ToggleUI = function()
        WindowObj.MainWindow.Visible = not WindowObj.MainWindow.Visible
        return WindowObj.MainWindow.Visible
    end
    Window.SyncWidget = function(_, key, value)
        local widget = widgetMap[key]
        if not widget or type(widget.Set) ~= "function" then return false end
        syncingWidgets = true
        local ok = pcall(widget.Set, value)
        syncingWidgets = false
        return ok
    end
    Window.Unload = function()
        if WindowObj.ScreenGui and WindowObj.ScreenGui.Parent then
            WindowObj.ScreenGui:Destroy()
        end
    end
    local themeProxy = setmetatable({}, {
        __index = function(_, key)
            local theme = currentTheme()
            if key == "Text" then return theme.TextTitle end
            if key == "SubText" then return theme.TextDim end
            if key == "TextBody" then return theme.TextBody end
            return theme[key]
        end,
    })
    Window.Theme = themeProxy

    -- Window.Visible is a live view of MainWindow.Visible. Nexara both reads
    -- and writes this property throughout the script.
    setmetatable(Window, {
        __index = function(t, key)
            if key == "Visible" then return WindowObj.MainWindow.Visible end
            return nil
        end,
        __newindex = function(t, key, value)
            if key == "Visible" then
                WindowObj.MainWindow.Visible = value == true
            else
                rawset(t, key, value)
            end
        end,
    })

    UserInputService.InputBegan:Connect(function(input, gameProcessed)
        if not activeCapture then return end
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then return end
        local def = activeCapture
        activeCapture = nil
        _G.Nexara_IsCapturingKeybind = false
        local isEscape = input.KeyCode == Enum.KeyCode.Escape
        local codeValue, nameValue, typeValue
        if not isEscape then
            if input.UserInputType == Enum.UserInputType.MouseButton3 then
                codeValue, nameValue, typeValue = Enum.UserInputType.MouseButton3, "MB3", "Mouse"
            elseif input.KeyCode and input.KeyCode ~= Enum.KeyCode.Unknown then
                codeValue, nameValue, typeValue = input.KeyCode, input.KeyCode.Name, "Keyboard"
            else
                activeCapture = def
                _G.Nexara_IsCapturingKeybind = true
                return
            end
        else
            codeValue, nameValue, typeValue = nil, "None", "None"
        end
        if def.Menu then
            if typeof(codeValue) ~= "EnumItem" or codeValue.EnumType ~= Enum.KeyCode then
                codeValue = Enum.KeyCode.RightControl
                nameValue = "RightControl"
                typeValue = "Keyboard"
            end
            Config.MenuToggleKey = codeValue
            WindowObj.Keybind = codeValue
            Window.ToggleKey = codeValue
            BitUI.Settings.ToggleKey = codeValue.Name
        else
            Config[def.Code] = codeValue
            if def.Name then Config[def.Name] = nameValue end
            if def.Type then Config[def.Type] = typeValue end
        end
        safeCtx("UpdateKeybindsHUD")
        scheduleSave()
        if WindowObj.Notify then
            WindowObj:Notify({Title = "KEYBIND UPDATED", Content = def.Title .. ": " .. tostring(nameValue), Duration = 2.5})
        end
    end)

    -- Start hidden only when the existing Nexara configuration requests it.
    if Config.MinimizeUIOnStart == true then
        WindowObj.MainWindow.Visible = false
    else
        WindowObj.MainWindow.Visible = true
    end

    -- Apply important states once after the UI is built.
    task.defer(function()
        if Config.StreamerMode == true then safeCtx("SetStreamerMode", true) end
        if Config.AvatarCopy_BlurName == true then safeCtx("SetBlurName", true) end
        if Config.ShowKeybindsList ~= nil then safeCtx("SetKeybindsVisible", Config.ShowKeybindsList == true) end
        if Config.ShowSpectatorList ~= nil then safeCtx("SetSpectatorListVisible", Config.ShowSpectatorList == true) end
        if Config.AntiAFK == true then safeCtx("ApplyAntiAfkState", true) end
        if Config.Fullbright == true then safeCtx("ApplyFullbrightNow") end
        if Config.NoFog == true or Config.RemoveFog == true then safeCtx("ApplyNoFogNow") end
        if Config.StretchedEnabled == true then safeCtx("SyncCameraStretch") end
        if Config.CustomRedStain == true then safeCtx("ApplyCustomRedStainNow") end
        if Config.WorldCustom_Lighting == true or Config.WorldCustom_Fog == true or Config.WorldCustom_Sky == true then
            safeCtx("ApplyWorldCustomNow")
            safeCtx("RefreshWorldCustomLighting")
        end
        if ctx.TofCombat and (Config.Tof_Aimbot == true or Config.Tof_SilentAim == true) then safeCall(ctx.TofCombat.EnsureHooksActive) end
        if ctx.TofCombat and (Config.Veil_Aimbot == true or Config.Veil_SilentAim == true) then safeCall(ctx.TofCombat.EnsureVeilHooks) end
        if ctx.AutoParry and ctx.AutoParry.UpdateCircle then safeCall(ctx.AutoParry.UpdateCircle) end
        safeCtx("UpdateKeybindsHUD")
    end)

    -- Preserve the globals used by other Nexara subsystems for autosaving.
    _G.Nexara_ScheduleAutoSave = scheduleSave
    _G.Nexara_FlushAutoSave = function()
        saveToken = saveToken + 1
        if Config.ConfigAutoSaveEnabled ~= false then saveProfile(currentProfile) end
    end
    _G.Nexara_CaptureDefaults = function() end
    _G.Nexara_SafeCfgV2 = true

    return Window
end

local varargs = ...
if type(varargs) == "table" and (varargs.Config or varargs.Window) then
    return CreateNexaraCustomUI(varargs)
end
return CreateNexaraCustomUI({ Config = _G.Nexara_Config or ((type(getgenv) == "function" and getgenv().Config) or {}) })
