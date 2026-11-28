local function CreateNexaraCustomUI(ctx)
    ctx = ctx or {}
    local Config = ctx.Config or _G.Nexara_Config or {}
    local BitUI = _G.BitUI
    if not BitUI and type(getgenv) == "function" then
        local g = getgenv()
        BitUI = g and g.BitUI
    end
    if not BitUI or type(BitUI.CreateWindow) ~= "function" then
        error("VOIDGUI_Library is not available", 0)
    end

    local function call(fn, ...)
        if type(fn) ~= "function" then return false end
        local ok = pcall(fn, ...)
        return ok
    end
    local function setConfig(key, value, sync)
        Config[key] = value
        if sync then call(sync) end
    end
    local function notify(title, content)
        if BitUI.Notify then
            call(function() BitUI:Notify({Title = title, Content = content, Duration = 3}) end)
        end
    end
    local function group(tab, side, title, icon)
        return tab:CreateGroupBox(side, title, title, icon)
    end
    local function toggle(box, label, key, callback)
        return box:AddToggle(label, "", Config[key] == true, function(v)
            setConfig(key, v, callback)
        end)
    end
    local function slider(box, label, key, minv, maxv, default, suffix, callback)
        return box:AddSlider(label, minv, maxv, tonumber(Config[key]) or default, suffix or "", function(v)
            setConfig(key, v, callback)
        end)
    end

    local Window = BitUI:CreateWindow({
        Title = "NEXARA",
        SubTitle = "VOID EDITION",
        Size = UDim2.new(0, 720, 0, 485),
        ToggleKey = Config.MenuToggleKey or Enum.KeyCode.RightControl,
        Logo = (BitUI.Settings and BitUI.Settings.CustomLogoUrl) or nil
    })
    Window:AddNavHeader("MODULES", 1)

    local Dashboard = Window:CreateTab({Title = "Dashboard", IconId = BitUI.Icons.Dashboard, BadgeText = "LIVE", LayoutOrder = 2})
    local Status = group(Dashboard, "Left", "STATUS", BitUI.Icons.Info)
    Status:AddActionRow("Nexara VOID", "Clean UI active", BitUI.Icons.Check, function()
        notify("NEXARA", "Clean VOID interface is active")
    end)
    Status:AddActionRow("Unload", "Remove script and UI", BitUI.Icons.Close, function()
        call(ctx.UnloadScript)
    end)
    local Actions = group(Dashboard, "Right", "QUICK ACTIONS", BitUI.Icons.Zap)
    Actions:AddActionRow("Server Hop", "Find another server", BitUI.Icons.Server, function()
        call(ctx.TriggerServerHop)
    end)
    Actions:AddActionRow("Refresh Lighting", "Apply current lighting settings", BitUI.Icons.Visuals, function()
        call(ctx.ApplyWorldCustomNow)
        call(ctx.RefreshWorldCustomLighting)
    end)

    local ESP = Window:CreateTab({Title = "ESP", IconId = BitUI.Icons.Visuals, LayoutOrder = 3})
    local PlayerESP = group(ESP, "Left", "PLAYER ESP", BitUI.Icons.Visuals)
    toggle(PlayerESP, "Survivor ESP", "ESP_SurvivorEnabled", ctx.SyncOptionalRenderSteps)
    toggle(PlayerESP, "Survivor Boxes", "ESP_SurvivorBoxes", ctx.SyncOptionalRenderSteps)
    toggle(PlayerESP, "Survivor Names", "ESP_SurvivorNames", ctx.SyncOptionalRenderSteps)
    toggle(PlayerESP, "Survivor Distance", "ESP_SurvivorDistance", ctx.SyncOptionalRenderSteps)
    toggle(PlayerESP, "Killer ESP", "ESP_KillerEnabled", ctx.SyncOptionalRenderSteps)
    toggle(PlayerESP, "Killer Boxes", "ESP_KillerBoxes", ctx.SyncOptionalRenderSteps)
    toggle(PlayerESP, "Killer Names", "ESP_KillerNames", ctx.SyncOptionalRenderSteps)
    toggle(PlayerESP, "Killer Distance", "ESP_KillerDistance", ctx.SyncOptionalRenderSteps)
    local WorldESP = group(ESP, "Right", "WORLD ESP", BitUI.Icons.Teleport)
    toggle(WorldESP, "Generator ESP", "ESP_Generators", ctx.SyncOptionalRenderSteps)
    toggle(WorldESP, "Exit Gate ESP", "ESP_ExitGates", ctx.SyncOptionalRenderSteps)
    toggle(WorldESP, "Pallet ESP", "ESP_Pallets", ctx.SyncOptionalRenderSteps)
    toggle(WorldESP, "Window ESP", "ESP_Windows", ctx.SyncOptionalRenderSteps)

    local Movement = Window:CreateTab({Title = "Movement", IconId = BitUI.Icons.Combat, LayoutOrder = 4})
    local MoveBox = group(Movement, "Left", "MOVEMENT", BitUI.Icons.Zap)
    toggle(MoveBox, "Fast Vault", "AlwaysFastVault", ctx.SyncKillerFastVault)
    toggle(MoveBox, "Constant Speed", "Surv_ConstSpeedEnabled", ctx.SyncConstSpeed)
    slider(MoveBox, "Speed Percent", "Surv_ConstSpeedPct", 1, 2, 2, "%", ctx.SyncConstSpeed)
    toggle(MoveBox, "No Turn Slow", "Surv_NoTurnSlow", ctx.SyncNoTurnSlow)
    toggle(MoveBox, "Quick Recovery", "Surv_QuickRecovery", ctx.SyncQuickRecovery)
    local Camera = group(Movement, "Right", "CAMERA", BitUI.Icons.Visuals)
    toggle(Camera, "Custom Camera", "CustomCam_Enabled", ctx.ApplyCustomCamera)
    slider(Camera, "Camera Distance", "CustomCam_Distance", 5, 25, 10, " studs", ctx.ApplyCustomCamera)
    slider(Camera, "Camera Height", "CustomCam_OffsetY", -10, 45, 24, "", ctx.ApplyCustomCamera)
    Camera:AddDropdown("Camera Preset", {"DBD Movement", "DBD Classic", "DBD Wide", "DBD Close", "Custom"}, Config.CustomCam_Preset or "DBD Movement", function(v)
        Config.CustomCam_Preset = v
        call(ctx.ApplyCustomCamera)
    end)

    local Combat = Window:CreateTab({Title = "Combat", IconId = BitUI.Icons.Combat, LayoutOrder = 5})
    local Aim = group(Combat, "Left", "AIM", BitUI.Icons.Combat)
    toggle(Aim, "Silent Aim", "Tof_SilentAim", ctx.SyncTofCombat)
    toggle(Aim, "Aimbot", "Tof_Aim", ctx.SyncTofCombat)
    slider(Aim, "Aim FOV", "Tof_Fov", 10, 360, 120, "°", ctx.SyncTofCombat)
    local Parry = group(Combat, "Right", "PARRY", BitUI.Icons.Zap)
    toggle(Parry, "Auto Parry", "AutoParry_Enabled", ctx.SyncAutoParry)
    toggle(Parry, "Parry Killer Skills", "AutoParry_Skills", ctx.SyncAutoParry)
    toggle(Parry, "Perfect Landing", "Surv_PerfectLanding", ctx.SyncPerfectLanding)

    local Farm = Window:CreateTab({Title = "Auto Farm", IconId = BitUI.Icons.Refresh, LayoutOrder = 6})
    local FarmBox = group(Farm, "Left", "FARM", BitUI.Icons.Refresh)
    toggle(FarmBox, "Auto Farm Pumpkins", "AutoFarmPumpkins", ctx.SyncAutoFarm)
    toggle(FarmBox, "Vault & Pallet Loop", "AutoFarm_SmartChase", ctx.SyncAutoFarm)
    toggle(FarmBox, "Auto Crush Near Pumpkin", "AutoCrushPumpkin", ctx.SyncAutoFarm)
    slider(FarmBox, "Avoid Killer Radius", "AutoFarm_AvoidDist", 20, 90, 48, " studs", ctx.SyncAutoFarm)
    local FarmStatus = group(Farm, "Right", "STATUS", BitUI.Icons.Info)
    FarmStatus:AddActionRow("Refresh Status", "Read current farm state", BitUI.Icons.Refresh, function()
        local status = "Status unavailable"
        if type(ctx.GetAutoFarmStatus) == "function" then
            local ok, value = pcall(ctx.GetAutoFarmStatus)
            if ok and value then status = tostring(value) end
        end
        notify("AUTO FARM", status)
    end)

    Window:AddNavHeader("PREFERENCES", 7)
    local Settings = Window:CreateTab({Title = "Settings", IconId = BitUI.Icons.Settings, LayoutOrder = 8})
    local General = group(Settings, "Left", "GENERAL", BitUI.Icons.Settings)
    toggle(General, "Anti AFK", "AntiAFK", ctx.ApplyAntiAfkState)
    toggle(General, "No Fog", "NoFog", ctx.ApplyNoFogNow)
    toggle(General, "Fullbright", "Fullbright", ctx.ApplyFullbrightNow)
    toggle(General, "Streamer Mode", "StreamerMode", ctx.SetStreamerMode)
    local Theme = group(Settings, "Right", "THEME", BitUI.Icons.Palette)
    Theme:AddColorPickerRow("Accent Color", Config.UI_AccentColor or Color3.fromRGB(235, 55, 75), function(c)
        Config.UI_AccentColor = c
        if Window.SetAccent then call(Window.SetAccent, Window, c) end
    end)
    Theme:AddActionRow("Save Config", "Save current settings", BitUI.Icons.Save, function()
        notify("NEXARA", "Configuration updated")
    end)

    Window._NexaraCleanUI = true
    _G.Nexara_CurrentWindow = Window
    if type(getgenv) == "function" then getgenv().Nexara_CurrentWindow = Window end
    return Window
end

return CreateNexaraCustomUI({Config = _G.Nexara_Config or (getgenv and getgenv().Config) or {}})
