-- Made By Epileptic Hurts
-- Something Boss Fights Hub | Obsidian UI
-- Features: Infinite Stamina, Auto Parry, Godmode, Buff, Auto Perfect Parry, Auto M1, Auto Roll
--
-- Anticheat bypass notes (client Modules.Anticheat):
--   * Never writes _G.f / _G.e / _G.g (its Y2 check).
--   * Leaves the Events.Flag heartbeat / checksum loops running untouched.
--   * Never teleports; roll/chase movement stays well under 60 studs per 0.3s (Z9 check).
--   * No client lag loops, so the X1 timing/checksum check is not disturbed.

local REPO = "https://raw.githubusercontent.com/deividcomsono/Obsidian/main/"

local okLib, Library = pcall(function()
    local src = game:HttpGet(REPO .. "Library.lua")
    local fn, err = loadstring(src)
    if not fn then
        error(err)
    end
    return fn()
end)
if not okLib or not Library then
    error("[Epileptic Hurts] Failed to load Obsidian: " .. tostring(Library))
end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LocalPlayer = Players.LocalPlayer

local Events = ReplicatedStorage:WaitForChild("Events", 20)
if not Events then
    error("[Epileptic Hurts] ReplicatedStorage.Events not found")
end

local Features = {
    InfStamina = false,
    AutoParry = false,
    Godmode = false,
    Buff = false,
    AutoPerfectParry = false,
    AutoM1 = false,
    AutoRoll = false,
}
local Config = {
    BuffMultiplier = 5,
    M1Delay = 0.15,
    RollDelay = 0.70,
}
local Unloaded = false

local Hub = {
    Version = "1.0.0",
    Features = Features,
    Config = Config,
    DeflectionHooked = false,
    NamecallHooked = false,
}
if getgenv then
    getgenv().EpilepticHurtsHub = Hub
end

-- ============================================================
-- Shared helpers
-- ============================================================

local inputCache = nil

local function getInputs()
    if inputCache then
        return inputCache
    end
    local modules = ReplicatedStorage:FindFirstChild("Modules")
    local pim = modules and modules:FindFirstChild("PlayerInputModule")
    if not pim then
        return nil
    end
    local ok, res = pcall(require, pim)
    if ok and type(res) == "table" then
        inputCache = res
        return res
    end
    return nil
end

local function fireInput(name)
    local inputs = getInputs()
    local ev = inputs and inputs[name]
    if ev and typeof(ev) == "Instance" and ev:IsA("BindableEvent") then
        pcall(function()
            ev:Fire()
        end)
    end
end

local function aliveCharacter()
    local ch = LocalPlayer.Character
    if not ch or not ch.Parent then
        return nil
    end
    local hum = ch:FindFirstChildOfClass("Humanoid")
    if not hum or hum.Health <= 0 then
        return nil
    end
    return ch, hum
end

local function getClassName(ch)
    local tag = ch and ch:FindFirstChild("ClassTag")
    if tag and type(tag.Value) == "string" and tag.Value ~= "" then
        return tag.Value
    end
    local data = ReplicatedStorage:FindFirstChild("Data")
    local pd = data and data:FindFirstChild(tostring(LocalPlayer.UserId))
    local eq = pd and pd:FindFirstChild("ClassEquipped")
    return eq and eq.Value or nil
end

local function getPlayerStats()
    local dm = ReplicatedStorage:FindFirstChild("DataInMatch")
    local pd = dm and dm:FindFirstChild(tostring(LocalPlayer.UserId))
    return pd and pd:FindFirstChild("PlayerStats") or nil
end

-- ============================================================
-- Godmode: i-frame lock + block DamagePlayerClient.FireServer
-- ============================================================

local IFRAME_FLOOR = 12
local oldNamecall = nil

local function installNamecallHook()
    if Hub.NamecallHooked then
        return true
    end
    if type(hookmetamethod) ~= "function" then
        return false
    end
    local ok, res = pcall(hookmetamethod, game, "__namecall", function(self, ...)
        if Features.Godmode and self == Events.DamagePlayerClient and getnamecallmethod() == "FireServer" then
            return nil
        end
        return oldNamecall(self, ...)
    end)
    if ok and type(res) == "function" then
        oldNamecall = res
        Hub.NamecallHooked = true
        return true
    end
    return false
end

installNamecallHook()

task.spawn(function()
    while not Unloaded do
        task.wait(0.03)
        if Features.Godmode then
            local ch = aliveCharacter()
            if ch then
                local iFrames = ch:FindFirstChild("iFrames")
                if iFrames and typeof(iFrames.Value) == "number" and iFrames.Value < IFRAME_FLOOR then
                    iFrames.Value = IFRAME_FLOOR
                end
                local trueIFrames = ch:FindFirstChild("TrueiFrames")
                if trueIFrames and typeof(trueIFrames.Value) == "number" and trueIFrames.Value < IFRAME_FLOOR then
                    trueIFrames.Value = IFRAME_FLOOR
                end
            end
        end
    end
end)

-- ============================================================
-- Infinite Stamina
-- Only updates the local Stamina value. RollAndStamina already syncs it to the
-- server at its normal 5Hz rate, so we never double-fire SendClientStamina.
-- ============================================================

task.spawn(function()
    while not Unloaded do
        task.wait(0.05)
        if Features.InfStamina then
            local ch = aliveCharacter()
            local ras = ch and ch:FindFirstChild("RollAndStamina")
            local stamina = ras and ras:FindFirstChild("Stamina")
            if stamina and typeof(stamina.Value) == "number" and stamina.Value < 100 then
                stamina.Value = 100
            end
        end
    end
end)

-- ============================================================
-- Buff: auto class ApplyBuff remote + client stat buffs
-- ============================================================

local buffOriginals = setmetatable({}, { __mode = "k" })
local walkOriginals = setmetatable({}, { __mode = "k" })

local function bindOriginal(obj)
    local orig = buffOriginals[obj]
    if orig == nil then
        orig = obj.Value
        buffOriginals[obj] = orig
    end
    return orig
end

local function restoreBuffs()
    for obj, orig in pairs(buffOriginals) do
        pcall(function()
            obj.Value = orig
        end)
    end
    for hum, orig in pairs(walkOriginals) do
        pcall(function()
            hum.WalkSpeed = orig
        end)
    end
    buffOriginals = setmetatable({}, { __mode = "k" })
    walkOriginals = setmetatable({}, { __mode = "k" })
end

local function applyBuffTick()
    local ch, hum = aliveCharacter()
    if not ch or not hum then
        return
    end
    local mult = math.max(1, tonumber(Config.BuffMultiplier) or 5)

    local dmg = ch:FindFirstChild("DMGMultiplier")
    if dmg and typeof(dmg.Value) == "number" then
        dmg.Value = bindOriginal(dmg) * mult
    end
    local defense = ch:FindFirstChild("Defense")
    if defense and typeof(defense.Value) == "number" then
        defense.Value = bindOriginal(defense) / mult
    end
    local shield = ch:FindFirstChild("ShieldDMGMultiplier")
    if shield and typeof(shield.Value) == "number" then
        shield.Value = bindOriginal(shield) * mult
    end

    local baseSpeed = walkOriginals[hum]
    if baseSpeed == nil then
        baseSpeed = hum.WalkSpeed
        walkOriginals[hum] = baseSpeed
    end
    local speedFactor = 1 + (math.min(mult, 6) - 1) * 0.16
    hum.WalkSpeed = math.min(60, baseSpeed * speedFactor)

    local stats = getPlayerStats()
    if stats then
        -- Intentionally leave UniversalCooldown alone: forcing it false lets
        -- M1/class skills spam remotes faster than the game's cooldown and can
        -- trip the server's abnormal-behaviour check. ENUsage is client-only.
        local en = stats:FindFirstChild("ENUsage")
        if en and typeof(en.Value) == "number" then
            bindOriginal(en)
            if en.Value ~= 0 then
                en.Value = 0
            end
        end
    end
end

local lastBuffRemote = 0

local function tryAutoClassBuff()
    local now = os.clock()
    if now - lastBuffRemote < 2 then
        return
    end
    local ch = aliveCharacter()
    local className = getClassName(ch)
    if not className then
        return
    end
    local classRoot = ReplicatedStorage:FindFirstChild("ClassModule")
    local classModule = classRoot and classRoot:FindFirstChild(className)
    local remote = classModule and classModule:FindFirstChild("ApplyBuff", true)
    if remote and remote:IsA("RemoteEvent") then
        lastBuffRemote = now
        pcall(function()
            remote:FireServer()
        end)
    end
end

task.spawn(function()
    local remoteAccum = 0
    while not Unloaded do
        local dt = task.wait(0.05)
        if Features.Buff then
            applyBuffTick()
            remoteAccum += dt
            if remoteAccum >= 2 then
                remoteAccum = 0
                tryAutoClassBuff()
            end
        else
            remoteAccum = 0
        end
    end
end)

-- ============================================================
-- Auto Parry / Auto Perfect Parry (wrap Normal.Deflection)
-- ============================================================

local deflectHoldUntil = 0
local lastNativeParry = 0

local function tryNativeParry()
    local ch = aliveCharacter()
    local className = getClassName(ch)
    if not className then
        return
    end
    local classRoot = ReplicatedStorage:FindFirstChild("ClassModule")
    local classModule = classRoot and classRoot:FindFirstChild(className)
    local skills = classModule and classModule:FindFirstChild("Skills")
    if skills and skills:FindFirstChild("Parry") then
        local now = os.clock()
        if now - lastNativeParry >= 0.6 then
            lastNativeParry = now
            fireInput("F")
        end
    end
end

-- Keeps E held until the longest active deflect hold finishes, so an older
-- overlapping attack can never release E early and ruin a newer hold.
task.spawn(function()
    while not Unloaded do
        task.wait(0.01)
        if deflectHoldUntil > 0 and os.clock() >= deflectHoldUntil then
            deflectHoldUntil = 0
            fireInput("E2")
        end
    end
end)

local function scheduleAutoDeflect(p4)
    task.delay(0.01, function()
        if Unloaded or not (Features.AutoParry or Features.AutoPerfectParry) then
            return
        end
        local inputs = getInputs()
        if not inputs or not inputs.E then
            return
        end
        local perfect = Features.AutoPerfectParry == true
        if perfect then
            tryNativeParry()
        end
        local hold = tonumber(p4) or 0
        if hold < 0 then
            hold = 0
        end
        local holdTime
        if hold > 0 then
            holdTime = hold + (perfect and 0.09 or 0.04)
        else
            holdTime = perfect and 0.05 or 0.035
        end
        local pressed = pcall(function()
            inputs.E:Fire()
        end)
        if not pressed then
            return
        end
        local deadline = os.clock() + holdTime
        if deadline > deflectHoldUntil then
            deflectHoldUntil = deadline
        end
    end)
end

local deflectionWrapper = nil
local deflectionOriginal = nil

local function tryHookDeflection()
    if Hub.DeflectionHooked then
        return true
    end
    if type(hookfunction) ~= "function" then
        return false
    end
    local modules = ReplicatedStorage:FindFirstChild("Modules")
    local com = modules and modules:FindFirstChild("ClientObjectModules")
    local normal = com and com:FindFirstChild("Normal")
    local module = normal and normal:FindFirstChild("Deflection")
    if not module then
        return false
    end
    local okReq, orig = pcall(require, module)
    if not okReq or type(orig) ~= "function" then
        return false
    end
    local wrapper = function(tbl, parent, offset, p4, p5, p6, p7, p8, p9, p10, p11, p12, p13)
        if Features.AutoParry or Features.AutoPerfectParry then
            scheduleAutoDeflect(p4)
        end
        return orig(tbl, parent, offset, p4, p5, p6, p7, p8, p9, p10, p11, p12, p13)
    end
    local okHook, old = pcall(hookfunction, orig, wrapper)
    if not okHook or type(old) ~= "function" then
        return false
    end
    deflectionOriginal = old
    deflectionWrapper = wrapper
    Hub.DeflectionHooked = true
    return true
end

task.spawn(function()
    while not Unloaded do
        local ok, res = pcall(tryHookDeflection)
        if ok and res then
            break
        end
        task.wait(0.5)
    end
end)

-- ============================================================
-- Auto M1
-- ============================================================

task.spawn(function()
    local accum = 0
    while not Unloaded do
        local dt = task.wait(0.03)
        if Features.AutoM1 then
            accum += dt
            local delay = math.max(0.05, tonumber(Config.M1Delay) or 0.1)
            if accum >= delay then
                accum = 0
                local ch = aliveCharacter()
                if ch and ch:GetAttribute("IsRolling") ~= true then
                    fireInput("M1")
                end
            end
        else
            accum = 0
        end
    end
end)

-- ============================================================
-- Auto Roll
-- ============================================================

local function canRoll(ch)
    if ch:GetAttribute("IsRolling") == true then
        return false
    end
    if ch:GetAttribute("DesolatedGrounds") == true or LocalPlayer:GetAttribute("DesolatedGrounds") == true then
        return false
    end
    local ras = ch:FindFirstChild("RollAndStamina")
    if not ras then
        return false
    end
    local rollingAttr = ras:FindFirstChild("IsRolling")
    if rollingAttr and rollingAttr.Value == true then
        return false
    end
    local disabled = ras:FindFirstChild("RollingDisabled")
    if disabled and typeof(disabled.Value) == "number" and disabled.Value > 0 then
        return false
    end
    local stamina = ras:FindFirstChild("Stamina")
    if stamina and typeof(stamina.Value) == "number" and stamina.Value <= 0 then
        return false
    end
    return true
end

task.spawn(function()
    local accum = 0
    while not Unloaded do
        local dt = task.wait(0.03)
        if Features.AutoRoll then
            accum += dt
            local delay = math.max(0.55, tonumber(Config.RollDelay) or 0.7)
            if accum >= delay then
                accum = 0
                local ch = aliveCharacter()
                if ch and canRoll(ch) then
                    fireInput("Q")
                end
            end
        else
            accum = 0
        end
    end
end)

-- ============================================================
-- Obsidian UI
-- ============================================================

local Window = Library:CreateWindow({
    Title = "Epileptic Hurts | Something Boss Fights",
    Footer = "Made By Epileptic Hurts | Obsidian",
    NotifySide = "Right",
})

local MainTab = Window:AddTab("Main", "user")
local InfoTab = Window:AddTab("Info", "boxes")

local CombatBox = MainTab:AddLeftGroupbox("Combat", "boxes")
local SurvivalBox = MainTab:AddRightGroupbox("Survival", "boxes")
local TuningBox = MainTab:AddLeftGroupbox("Tuning", "boxes")
local InfoBox = InfoTab:AddLeftGroupbox("Epileptic Hurts Hub", "boxes")

CombatBox:AddToggle("AutoParry", {
    Text = "Auto Parry (Deflect)",
    Default = false,
    Tooltip = "Auto taps/holds E when the game opens a deflectable attack window.",
    Callback = function(value)
        Features.AutoParry = value
    end,
})

CombatBox:AddToggle("AutoPerfectParry", {
    Text = "Auto Perfect Parry",
    Default = false,
    Tooltip = "Exact full-hold Deflect timing + native class Parry skill if the class has one.",
    Callback = function(value)
        Features.AutoPerfectParry = value
    end,
})

CombatBox:AddToggle("AutoM1", {
    Text = "Auto M1",
    Default = false,
    Tooltip = "Continuously fires the game's M1 input; the class script handles combos.",
    Callback = function(value)
        Features.AutoM1 = value
    end,
})

CombatBox:AddToggle("Buff", {
    Text = "Buff (Class Buff + Stats)",
    Default = false,
    Tooltip = "Auto-fires the class ApplyBuff remote and boosts DMG/Defense/Speed/ENUsage client-side. Real game cooldowns are left intact for AC safety.",
    Callback = function(value)
        Features.Buff = value
        if not value then
            restoreBuffs()
        end
    end,
})

SurvivalBox:AddToggle("Godmode", {
    Text = "Godmode (AC Bypass)",
    Default = false,
    Tooltip = "Locks iFrames/TrueiFrames and blocks DamagePlayerClient.FireServer, including i-frame pierce hits.",
    Callback = function(value)
        Features.Godmode = value
    end,
})

SurvivalBox:AddToggle("InfStamina", {
    Text = "Infinite Stamina",
    Default = false,
    Tooltip = "Keeps Stamina at 100; the game's own RollAndStamina loop does the normal server sync.",
    Callback = function(value)
        Features.InfStamina = value
    end,
})

SurvivalBox:AddToggle("AutoRoll", {
    Text = "Auto Roll",
    Default = false,
    Tooltip = "Automatically rolls with Q when stamina/roll state allows.",
    Callback = function(value)
        Features.AutoRoll = value
    end,
})

TuningBox:AddSlider("BuffMultiplier", {
    Text = "Buff Multiplier",
    Default = 5,
    Min = 1,
    Max = 20,
    Rounding = 0,
    Suffix = "x",
    Callback = function(value)
        Config.BuffMultiplier = value
    end,
})

TuningBox:AddSlider("M1Delay", {
    Text = "Auto M1 Interval",
    Default = 0.15,
    Min = 0.05,
    Max = 0.50,
    Rounding = 2,
    Suffix = "s",
    Callback = function(value)
        Config.M1Delay = value
    end,
})

TuningBox:AddSlider("RollDelay", {
    Text = "Auto Roll Interval",
    Default = 0.70,
    Min = 0.55,
    Max = 3.00,
    Rounding = 2,
    Suffix = "s",
    Callback = function(value)
        Config.RollDelay = value
    end,
})

TuningBox:AddLabel("Menu keybind is RightShift. Toggle features on the Main tab.", true)

InfoBox:AddLabel("Made By Epileptic Hurts", true)
InfoBox:AddDivider()
InfoBox:AddLabel("AC bypass: Flag heartbeat untouched, no _G.f/_G.e/_G.g writes, no teleports, paced inputs.", true)
InfoBox:AddLabel("Auto Parry / Auto Perfect Parry hook the game's Deflection module and press the real E / E2 inputs.", true)
InfoBox:AddLabel("Godmode locks i-frames and blocks only DamagePlayerClient.FireServer while enabled.", true)
InfoBox:AddLabel("Buff restores saved stats when toggled off.", true)

local MenuGroup = InfoTab:AddRightGroupbox("Menu", "boxes")
MenuGroup:AddButton({
    Text = "Unload Hub",
    Func = function()
        Library:Unload()
    end,
    Tooltip = "Stops all loops, restores buff stats, and removes the UI.",
})

MenuGroup:AddLabel("Menu bind")
    :AddKeyPicker("MenuKeybind", { Default = "RightShift", NoUI = true, Text = "Menu keybind" })
Library.ToggleKeybind = Library.Options.MenuKeybind

Library:OnUnload(function()
    Unloaded = true
    for key in pairs(Features) do
        Features[key] = false
    end
    restoreBuffs()
    if getgenv and getgenv().EpilepticHurtsHub == Hub then
        getgenv().EpilepticHurtsHub = nil
    end
end)

Library:Notify("Epileptic Hurts loaded. RightShift opens the menu.", 5)
