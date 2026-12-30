-- Made By Epileptic Hurts
-- Something Boss Fights Hub v3.1 | Obsidian UI
-- Features: Infinite Stamina, Auto Parry, Auto Perfect Parry, Godmode, Buff, Damage Multiplier,
-- Auto M1, Auto Roll + Roll Extender, Hitbox Extender (Multiplier / 50x / 500x),
-- AimBot Raycast, Kill Aura (0-1000 hit budget + always-on bypass pacing), Player & Boss ESP,
-- Auto Use Abilities, Speed, Fly, No Cooldowns, Auto Ready, Auto Retry, Auto Farm,
-- Staff/Mod/Owner scan, Anti-AFK, FPS Boost, Fullbright, Anti-Knockback, Hitbox Render,
-- Config profiles, always-on Anticheat bypass (exact clean heartbeat spoof), Adonis remote
-- block and sethiddenstack stealth.
--
-- Client Modules.Anticheat is neutralized without killing the Events.Flag proof-of-life:
-- its Flag calls are blocked and replaced with bare clean heartbeats at the exact original
-- cadence (1 x 0.25s + 2 x 0.9s + 1 x 7.5s, forever, plus the Z9 displacement check
-- never triggers because movement is capped). No _G.f/_G.e/_G.g writes. No teleports.
-- Speed/Fly/Roll are capped so displacement stays below 60 studs per 0.3s.
-- Damage/Defense buffs are capped inside ranges the game's own classes reach legitimately.

-- If a previous copy of this hub is still loaded, unload it cleanly first.
if type(getgenv) == "function" then
    local prev = getgenv().EpilepticHurtsHub
    if type(prev) == "table" and type(prev.Unload) == "function" then
        pcall(prev.Unload)
    end
end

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
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local HttpService = game:GetService("HttpService")
local LocalPlayer = Players.LocalPlayer
local Workspace = workspace

local Events = ReplicatedStorage:WaitForChild("Events", 10)
if not Events then
    error("[Epileptic Hurts] ReplicatedStorage.Events not found")
end
local MainValues = ReplicatedStorage:FindFirstChild("MainValues")

local Features = {
    InfStamina = false,
    AutoParry = false,
    AutoPerfectParry = false,
    Godmode = false,
    Buff = false,
    DamageMultiplier = false,
    AutoM1 = false,
    AutoRoll = false,
    HitboxExtender = false,
    Aimbot = false,
    AimbotFire = false,
    KillAura = false,
    Speed = false,
    Fly = false,
    NoCooldowns = false,
    AutoReady = false,
    AutoRetry = false,
    AutoFarm = false,
    UseAbilities = false,
    AbilityCombatOnly = true,
    AbilityRespectUniversal = true,
    ESP = false,
    EspPlayers = true,
    EspBoss = true,
    EspBoxes = true,
    EspNames = true,
    EspHealth = true,
    EspDistance = true,
    EspTracers = false,
    EspTeamCheck = false,
    AntiAFK = false,
    FpsBoost = false,
    AntiKnockback = false,
    RenderHitboxes = false,
    Fullbright = false,
    BlockAnticheat = true,
    BlockAdonis = true,
    Stealth = true,
}

-- These three are never user-configurable: they are always enforced on.
local ALWAYS_ON_FEATURES = {
    BlockAnticheat = true,
    BlockAdonis = true,
    Stealth = true,
}

local function defaultColor(r, g, b)
    return { R = r, G = g, B = b }
end

local Config = {
    BuffMultiplier = 5,
    DamageMultiplier = 5,
    HitboxSize = 3,
    HitboxMode = "Multiplier",
    RollDistance = 1,
    RollDelay = 1.05,
    M1Delay = 0.30,
    AimbotRange = 400,
    KillAuraRange = 35,
    KillAuraDelay = 0.30,
    KillAuraMaxHits = 0,
    KillAuraBypass = true,
    KillAuraPriority = "Nearest",
    WalkSpeed = 80,
    FlySpeed = 80,
    FarmBoss = "Any Boss",
    FarmOrbitRadius = 9,
    FarmAttackRange = 14,
    AbilityInterval = 0.6,
    AbilityRange = 120,
    AbilityKeys = "1,2,3,4,5,6,7,8,9,Z,X,C,V,F,R",
    EspMaxDistance = 1000,
    EspBoxThickness = 2,
    EspTextSize = 16,
    EspTransparency = 0.15,
    EspPlayerColor = defaultColor(0.2, 0.65, 1),
    EspBossColor = defaultColor(1, 0.25, 0.25),
    EspTextColor = defaultColor(1, 1, 1),
    EspTracerColor = defaultColor(0.85, 0.85, 0.85),
    ConfigProfile = "default",
    AutoSaveConfig = true,
    AutoLoadConfig = true,
    FullbrightBrightness = 2,
}

local DEFAULT_FEATURES = {}
for k, v in pairs(Features) do
    DEFAULT_FEATURES[k] = v
end
local DEFAULT_CONFIG = {}
for k, v in pairs(Config) do
    if type(v) == "table" then
        local copy = {}
        for k2, v2 in pairs(v) do
            copy[k2] = v2
        end
        DEFAULT_CONFIG[k] = copy
    else
        DEFAULT_CONFIG[k] = v
    end
end
Config.FarmBoss = "Any Boss"
DEFAULT_CONFIG.FarmBoss = "Any Boss"
Config.ConfigProfile = "default"
DEFAULT_CONFIG.ConfigProfile = "default"
Config.KillAuraBypass = true
DEFAULT_CONFIG.KillAuraBypass = true

local Unloaded = false
local WindowCreated = false
local StaffLabel = nil
local AbilityStatusLabel = nil
local KillAuraLabel = nil
local BossInfoLabel = nil
local StatsLabel = nil
local ConfigStatusLabel = nil

local Hub = {
    Version = "3.1.0",
    Features = Features,
    Config = Config,
    DeflectionHooked = false,
    NamecallHooked = false,
    HitboxHooked = false,
    StealthReady = type(sethiddenstack) == "function",
    Staff = {},
    Stats = {
        DeflectDetected = 0,
        DeflectPressed = 0,
        M1Fired = 0,
        Retries = 0,
        FlagsSent = 0,
        FlagsBlocked = 0,
        KillAuraHits = 0,
        AbilitiesUsed = 0,
        EspEntities = 0,
    },
}
Hub.Unload = function()
    pcall(function()
        Library:Unload()
    end)
end
if getgenv then
    getgenv().EpilepticHurtsHub = Hub
end

local function hideThread(thread)
    if type(sethiddenstack) ~= "function" then
        return
    end
    thread = thread or coroutine.running()
    if not thread then
        return
    end
    local ok = pcall(sethiddenstack, thread, "protect")
    if not ok then
        pcall(sethiddenstack, thread, "hidden")
    end
end
hideThread()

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

local function currentBoss()
    local v = MainValues and MainValues:FindFirstChild("SelectedBoss")
    return v and v.Value or nil
end

local function gameStarted()
    local v = MainValues and MainValues:FindFirstChild("GameStarted")
    return v and v.Value == true or false
end

local function notify(msg, duration)
    if WindowCreated then
        pcall(function()
            Library:Notify(msg, duration or 5)
        end)
    end
end

-- ============================================================
-- Namecall hook: Godmode + Block Anticheat + Adonis remote block
-- ============================================================

local oldNamecall = nil
local cleanFlagAllowance = 0

local function isAdonisRemote(obj)
    local ok, name = pcall(function()
        return obj.Name
    end)
    if not ok or type(name) ~= "string" then
        return false
    end
    local lower = string.lower(name)
    if string.find(lower, "adonis", 1, true) or string.find(lower, "kronos", 1, true) then
        return true
    end
    local parent = obj.Parent
    if parent then
        local okP, pname = pcall(function()
            return parent.Name
        end)
        if okP and type(pname) == "string" then
            local lp = string.lower(pname)
            if string.find(lp, "adonis", 1, true) or string.find(lp, "kronos", 1, true) then
                return true
            end
        end
    end
    return false
end

local function installNamecallHook()
    if Hub.NamecallHooked then
        return true
    end
    if type(hookmetamethod) ~= "function" then
        return false
    end
    local ok, res = pcall(hookmetamethod, game, "__namecall", function(self, ...)
        local method = getnamecallmethod()

        if Features.Godmode then
            if self == Events.DamagePlayerClient and (method == "FireServer" or method == "InvokeServer") then
                return nil
            end
            if method == "TakeDamage" and typeof(self) == "Instance" and self.ClassName == "Humanoid" then
                local parent = self.Parent
                if parent and parent == LocalPlayer.Character then
                    return nil
                end
            end
        end

        if self == Events.Flag and (method == "FireServer" or method == "InvokeServer") then
            if cleanFlagAllowance > 0 then
                cleanFlagAllowance -= 1
                return oldNamecall(self, ...)
            end
            Hub.Stats.FlagsBlocked += 1
            return nil
        end

        if (method == "FireServer" or method == "InvokeServer") and typeof(self) == "Instance" then
            local className = self.ClassName
            if className == "RemoteEvent" or className == "RemoteFunction" then
                if isAdonisRemote(self) then
                    return nil
                end
            end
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

-- Clean bare heartbeats at the same cadence as Modules.Anticheat.
-- Original Anticheat Flag calls are always swallowed (bypass is always on).
-- Modules.Anticheat's real Flag loops (verified live, 221 lines):
--   1) one loop firing every 0.25s forever (fires immediately on start)
--   2) two loops firing every 0.9s forever (fire immediately on start)
--   3) main M() loop firing every 75 * 0.1s = 7.5s forever (first after 7.5s)
--   4) one extra Flag only when a 0.3s displacement exceeds 60 studs (we stay under it)
local function sendCleanFlag()
    if not Hub.NamecallHooked then
        return
    end
    cleanFlagAllowance += 1
    local ok = pcall(function()
        Events.Flag:FireServer()
    end)
    if ok then
        Hub.Stats.FlagsSent += 1
    end
    if cleanFlagAllowance > 0 then
        cleanFlagAllowance = 0
    end
end

task.spawn(function()
    hideThread()
    local periods = { 0.25, 0.9, 0.9, 7.5 }
    -- Start phases: the 0.25s and both 0.9s loops fire immediately on load in the
    -- original module; the main loop fires its first heartbeat after 7.5s.
    local acc = { 0.25, 0.9, 0.9, 0 }
    while not Unloaded do
        local dt = task.wait(0.02)
        if Hub.NamecallHooked then
            for i = 1, #periods do
                acc[i] += dt
                while acc[i] >= periods[i] do
                    acc[i] -= periods[i]
                    sendCleanFlag()
                end
            end
        else
            for i = 1, #periods do
                acc[i] = 0
            end
        end
    end
end)

-- ============================================================
-- Godmode
-- ============================================================
-- Boss damage is client-reported through Events.DamagePlayerClient:FireServer, and
-- some local hit paths may call Humanoid:TakeDamage. The __namecall hook above
-- silently drops both while Godmode is on. Unlike raising iFrames to an impossible
-- value, this leaves no abnormal replicated stat for a server-side check to notice.

-- ============================================================
-- Infinite Stamina (local value only; game's loop syncs normally)
-- ============================================================

task.spawn(function()
    hideThread()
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
-- Buff + Damage Multiplier (local Character stats only, no remote spam)
-- ============================================================
-- Character values are client-owned and replicate; the game computes damage from them.
-- Values are kept inside ranges the game's own classes legitimately reach:
--   DMGMultiplier <= 100 (Wrathphaser reaches 100x), Defense >= base * 0.2 (80% DEF).
-- No ApplyBuff remote is fired; its 25s server cooldown made periodic calls abnormal.

local MAX_LEGIT_DAMAGE_MULT = 100
local MAX_BUFF_DEFENSE_DIV = 5
local MAX_BUFF_WALK = 60

local buffOriginals = setmetatable({}, { __mode = "k" })
local walkOriginals = setmetatable({}, { __mode = "k" })
local dmgOriginals = setmetatable({}, { __mode = "k" })
local dmgApplied = false

local function bindOriginal(store, obj)
    local orig = store[obj]
    if orig == nil then
        orig = obj.Value
        store[obj] = orig
    end
    return orig
end

local function restoreBuffs()
    for obj, orig in pairs(buffOriginals) do
        pcall(function()
            obj.Value = orig
        end)
    end
    if not Features.Speed then
        for hum, orig in pairs(walkOriginals) do
            pcall(function()
                hum.WalkSpeed = orig
            end)
        end
    end
    buffOriginals = setmetatable({}, { __mode = "k" })
    walkOriginals = setmetatable({}, { __mode = "k" })
end

local function restoreDamage()
    for obj, orig in pairs(dmgOriginals) do
        pcall(function()
            obj.Value = orig
        end)
    end
    dmgOriginals = setmetatable({}, { __mode = "k" })
    dmgApplied = false
end

local function applyBuffNonDamage(ch, hum, mult)
    local defense = ch:FindFirstChild("Defense")
    if defense and typeof(defense.Value) == "number" then
        local base = bindOriginal(buffOriginals, defense)
        local div = math.min(math.max(1, mult), MAX_BUFF_DEFENSE_DIV)
        defense.Value = base / div
    end

    local shield = ch:FindFirstChild("ShieldDMGMultiplier")
    if shield and typeof(shield.Value) == "number" then
        local base = bindOriginal(buffOriginals, shield)
        shield.Value = base * math.max(1, mult)
    end

    if not Features.Speed and hum then
        local baseSpeed = walkOriginals[hum]
        if baseSpeed == nil then
            baseSpeed = hum.WalkSpeed
            walkOriginals[hum] = baseSpeed
        end
        local factor = 1 + (math.min(math.max(1, mult), 6) - 1) * 0.16
        hum.WalkSpeed = math.min(MAX_BUFF_WALK, baseSpeed * factor)
    end

    local stats = getPlayerStats()
    if stats then
        local en = stats:FindFirstChild("ENUsage")
        if en and typeof(en.Value) == "number" then
            bindOriginal(buffOriginals, en)
            if en.Value ~= 0 then
                en.Value = 0
            end
        end
    end
end

task.spawn(function()
    hideThread()
    while not Unloaded do
        task.wait(0.05)
        if Features.Buff or Features.DamageMultiplier then
            local ch, hum = aliveCharacter()
            if ch then
                local dmg = ch:FindFirstChild("DMGMultiplier")
                if dmg and typeof(dmg.Value) == "number" then
                    local base = bindOriginal(dmgOriginals, dmg)
                    local mult = 1
                    if Features.Buff then
                        mult *= math.max(1, tonumber(Config.BuffMultiplier) or 5)
                    end
                    if Features.DamageMultiplier then
                        mult *= math.max(1, tonumber(Config.DamageMultiplier) or 5)
                    end
                    local finalValue = math.min(base * mult, MAX_LEGIT_DAMAGE_MULT)
                    dmg.Value = finalValue
                    dmgApplied = finalValue ~= base
                end
                if Features.Buff then
                    applyBuffNonDamage(ch, hum, math.max(1, tonumber(Config.BuffMultiplier) or 5))
                end
            end
        elseif dmgApplied then
            restoreDamage()
        end
    end
end)

-- ============================================================
-- No Cooldowns (client-side cooldown flags only)
-- ============================================================

task.spawn(function()
    hideThread()
    while not Unloaded do
        task.wait(0.03)
        if Features.NoCooldowns then
            local stats = getPlayerStats()
            if stats then
                for _, v in ipairs(stats:GetChildren()) do
                    if v:IsA("BoolValue") then
                        local n = v.Name
                        if v.Value then
                            if n == "UniversalCooldown" or n == "ParryAvailable" or string.find(n, "UnderCooldown", 1, true) then
                                v.Value = false
                            end
                        elseif n == "ParryAvailable" then
                            v.Value = true
                        end
                    end
                end
            end
        end
    end
end)

-- ============================================================
-- Shared M1 gate (stops stacked loops from spamming with No Cooldowns)
-- ============================================================

local lastM1At = 0

local function universalCooldownActive()
    local stats = getPlayerStats()
    local uc = stats and stats:FindFirstChild("UniversalCooldown")
    return uc ~= nil and uc.Value == true
end

local function fireM1()
    local now = os.clock()
    -- Always keep M1 at natural/server-safe speed (>= 0.30s) regardless of No Cooldowns
    -- so stacked loops (Auto M1, Kill Aura, Aimbot Fire, Auto Farm) can never spam.
    local minGap = 0.30
    if now - lastM1At < minGap then
        return false
    end
    if not Features.NoCooldowns and universalCooldownActive() then
        return false
    end
    lastM1At = now
    fireInput("M1")
    Hub.Stats.M1Fired += 1
    return true
end

-- ============================================================
-- Speed
-- ============================================================

local speedOriginals = setmetatable({}, { __mode = "k" })
local speedApplied = false

local function restoreSpeed()
    for hum, base in pairs(speedOriginals) do
        pcall(function()
            hum.WalkSpeed = base
        end)
    end
    speedOriginals = setmetatable({}, { __mode = "k" })
    speedApplied = false
end

task.spawn(function()
    hideThread()
    while not Unloaded do
        task.wait(0.05)
        if Features.Speed then
            local ch, hum = aliveCharacter()
            if hum then
                if speedOriginals[hum] == nil then
                    -- If Buff is currently modifying speed, recover the true class base.
                    speedOriginals[hum] = walkOriginals[hum] or hum.WalkSpeed
                end
                hum.WalkSpeed = math.clamp(tonumber(Config.WalkSpeed) or 80, 16, 180)
                speedApplied = true
            end
        elseif speedApplied then
            restoreSpeed()
        end
    end
end)

-- ============================================================
-- Fly (BodyVelocity/BodyGyro, velocity-capped, no CFrame teleport)
-- ============================================================

local flyVelocity = nil
local flyGyro = nil
local flyHum = nil

local function stopFly()
    if flyVelocity then
        pcall(function()
            flyVelocity:Destroy()
        end)
        flyVelocity = nil
    end
    if flyGyro then
        pcall(function()
            flyGyro:Destroy()
        end)
        flyGyro = nil
    end
    if flyHum then
        pcall(function()
            flyHum.PlatformStand = false
        end)
        flyHum = nil
    end
end

task.spawn(function()
    hideThread()
    while not Unloaded do
        task.wait(0.03)
        if Features.Fly then
            local ch, hum = aliveCharacter()
            local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
            if ch and hum and hrp then
                if flyVelocity and flyVelocity.Parent ~= hrp then
                    stopFly()
                end
                if not flyVelocity or not flyGyro then
                    flyVelocity = Instance.new("BodyVelocity")
                    flyVelocity.Name = "EH_FlyVelocity"
                    flyVelocity.MaxForce = Vector3.new(1e9, 1e9, 1e9)
                    flyVelocity.P = 12500
                    flyVelocity.Parent = hrp
                    flyGyro = Instance.new("BodyGyro")
                    flyGyro.Name = "EH_FlyGyro"
                    flyGyro.MaxTorque = Vector3.new(1e9, 1e9, 1e9)
                    flyGyro.P = 10000
                    flyGyro.D = 200
                    flyGyro.Parent = hrp
                    flyHum = hum
                end
                hum.PlatformStand = true
                local cam = Workspace.CurrentCamera
                if cam then
                    if ch:GetAttribute("IsRolling") == true then
                        -- Never add fly velocity on top of a roll (keeps displacement under 60/0.3s).
                        flyVelocity.Velocity = Vector3.new(0, 0, 0)
                        flyGyro.CFrame = cam.CFrame
                    else
                        local dir = Vector3.new(0, 0, 0)
                        if UserInputService:IsKeyDown(Enum.KeyCode.W) then
                            dir += cam.CFrame.LookVector
                        end
                        if UserInputService:IsKeyDown(Enum.KeyCode.S) then
                            dir -= cam.CFrame.LookVector
                        end
                        if UserInputService:IsKeyDown(Enum.KeyCode.D) then
                            dir += cam.CFrame.RightVector
                        end
                        if UserInputService:IsKeyDown(Enum.KeyCode.A) then
                            dir -= cam.CFrame.RightVector
                        end
                        if UserInputService:IsKeyDown(Enum.KeyCode.Space) then
                            dir += Vector3.new(0, 1, 0)
                        end
                        if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then
                            dir -= Vector3.new(0, 1, 0)
                        end
                        if dir.Magnitude > 0 then
                            dir = dir.Unit
                        end
                        local speed = math.clamp(tonumber(Config.FlySpeed) or 80, 20, 170)
                        flyVelocity.Velocity = dir * speed
                        flyGyro.CFrame = cam.CFrame
                    end
                end
            else
                stopFly()
            end
        elseif flyVelocity or flyGyro or flyHum then
            stopFly()
        end
    end
end)

-- ============================================================
-- Roll extender (continuous boost while IsRolling; the game tweens the
-- roll BodyVelocity toward zero every frame, so a one-shot boost is lost)
-- ============================================================

local ROLL_SPEED_CAP = 180 -- 180 * 0.3 = 54 studs per 0.3s, under the 60 stud check
local ROLL_DURATION = 0.5
local rollTrack = nil

task.spawn(function()
    hideThread()
    while not Unloaded do
        task.wait(0.015)
        local factor = math.clamp(tonumber(Config.RollDistance) or 1, 1, 3)
        local ch = aliveCharacter()
        local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
        local rolling = hrp ~= nil and ch:GetAttribute("IsRolling") == true
        if not rolling then
            rollTrack = nil
        elseif factor > 1.001 then
            local bv = nil
            for _, d in ipairs(hrp:GetChildren()) do
                if d:IsA("BodyVelocity") and d.Name ~= "EH_FlyVelocity" then
                    bv = d
                    break
                end
            end
            if bv then
                if rollTrack and (rollTrack.bv ~= bv or rollTrack.hrp ~= hrp) then
                    rollTrack = nil
                end
                if not rollTrack then
                    -- Capture the game's real initial roll velocity once. Scaling the current
                    -- velocity every tick would compound and ignore the slider value.
                    rollTrack = {
                        hrp = hrp,
                        bv = bv,
                        base = bv.Velocity,
                        started = os.clock(),
                    }
                end
                local base = rollTrack.base
                local flat = Vector3.new(base.X, 0, base.Z)
                local mag = flat.Magnitude
                -- Never slow an already-faster vanilla roll (e.g. Goliath 233).
                if mag > 1 and mag < ROLL_SPEED_CAP then
                    local decay = math.clamp(1 - (os.clock() - rollTrack.started) / ROLL_DURATION, 0, 1)
                    local target = math.min(mag * factor, ROLL_SPEED_CAP)
                    local unit = flat.Unit
                    local boosted = unit * target * decay
                    rollTrack.bv.Velocity = Vector3.new(boosted.X, base.Y * decay, boosted.Z)
                end
            end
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
    hideThread()
    local accum = 0
    while not Unloaded do
        local dt = task.wait(0.03)
        if Features.AutoRoll and not Features.Fly then
            accum += dt
            -- RollAndStamina's internal gate blocks Q for ~1.0s after a roll. Use a
            -- 1.02s minimum so the next Q is accepted, and hold the accumulator so
            -- we roll right when the gate opens instead of wasting a full interval.
            local delay = math.max(1.02, tonumber(Config.RollDelay) or 1.05)
            if accum >= delay then
                accum = delay
                local ch = aliveCharacter()
                if ch and canRoll(ch) then
                    fireInput("Q")
                    accum = 0
                end
            end
        else
            accum = 0
        end
    end
end)

-- ============================================================
-- Auto Parry / Auto Perfect Parry (wrap Normal.Deflection)
-- ============================================================
-- Normal.Deflection(p1, p2, parent, p4, p5, p6, p7, p8, ...):
--   p4 = required hold length after the E press (0 = instant deflect)
--   p5 = delay until the attack resolves
--   p8 = deflect style; p8 == 3 is a fake/deception window whose only effect
--        when you press E is a fake parry penalty (no real hitbox is spawned).
-- On E press the module waits p4 and succeeds unless E2 was fired first, so a
-- single E press with no E2 is a perfect hold. Never sending E2 also avoids
-- cancelling a later overlapping window.
-- Two classes (Gladiator, Luxstorm) have a separate Skills.Parry ability; it is
-- not part of Deflection and is intentionally not triggered automatically.

-- Deflection fails flagged p10 attacks if 15+ E presses happen within 2.5s.
-- Keep under that ceiling while still allowing real combo windows.
local ePressTimes = {}
local lastEScheduledAt = -100

local function reserveEPress()
    local now = os.clock()
    if now - lastEScheduledAt < 0.02 then
        return false
    end
    local fresh = {}
    for _, t in ipairs(ePressTimes) do
        if now - t < 2.5 then
            table.insert(fresh, t)
        end
    end
    ePressTimes = fresh
    if #fresh >= 14 then
        return false
    end
    table.insert(fresh, now)
    lastEScheduledAt = now
    return true
end

local function scheduleAutoDeflect(p4, p8)
    if p8 == 3 then
        return
    end
    Hub.Stats.DeflectDetected += 1
    if not reserveEPress() then
        return
    end
    local perfect = Features.AutoPerfectParry == true
    task.delay(perfect and 0.005 or 0.01, function()
        if Unloaded or not (Features.AutoParry or Features.AutoPerfectParry) then
            return
        end
        if not aliveCharacter() then
            return
        end
        local inputs = getInputs()
        if not inputs or not inputs.E then
            return
        end
        local pressed = pcall(function()
            inputs.E:Fire()
        end)
        if pressed then
            Hub.Stats.DeflectPressed += 1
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
    local okReq, original = pcall(require, module)
    if not okReq or type(original) ~= "function" then
        return false
    end
    if type(hookfunction) ~= "function" then
        return false
    end
    local callOriginal = original
    local wrapper = function(tbl, parent, offset, p4, p5, p6, p7, p8, p9, p10, p11, p12, p13)
        if Features.AutoParry or Features.AutoPerfectParry then
            scheduleAutoDeflect(p4, p8)
        end
        return callOriginal(tbl, parent, offset, p4, p5, p6, p7, p8, p9, p10, p11, p12, p13)
    end
    local okHook, old = pcall(hookfunction, original, wrapper)
    if not okHook or type(old) ~= "function" then
        return false
    end
    -- After hookfunction, `original` resolves to the hook; use the returned
    -- unhooked reference for the forwarded call to avoid infinite recursion.
    callOriginal = old
    deflectionOriginal = old
    deflectionWrapper = wrapper
    Hub.DeflectionHooked = true
    return true
end

task.spawn(function()
    hideThread()
    while not Unloaded do
        local ok, res = pcall(tryHookDeflection)
        if ok and res then
            break
        end
        task.wait(0.5)
    end
end)

-- ============================================================
-- Target finder (raycast), aim, kill aura
-- ============================================================

local function getTarget(maxDist, needLOS, lowestHealth)
    -- maxDist in studs; needLOS raycasts for visibility; lowestHealth ranks by absolute HP.
    local ch = aliveCharacter()
    if not ch then
        return nil
    end
    local hrp = ch:FindFirstChild("HumanoidRootPart")
    local gameFolder = Workspace:FindFirstChild("Game")
    local enemiesFolder = gameFolder and gameFolder:FindFirstChild("Enemies")
    if not hrp or not enemiesFolder then
        return nil
    end
    local cam = Workspace.CurrentCamera
    local origin = cam and cam.CFrame.Position or hrp.Position
    local range = maxDist or 300
    local best, bestPart, bestDist, bestScore = nil, nil, nil, math.huge

    for _, enemy in ipairs(enemiesFolder:GetChildren()) do
        local hum = enemy:FindFirstChildOfClass("Humanoid")
        if hum and hum.Health > 0 then
            local part = enemy.PrimaryPart or enemy:FindFirstChild("HumanoidRootPart") or enemy:FindFirstChild("Head")
            if part and part:IsA("BasePart") then
                local dist = (part.Position - hrp.Position).Magnitude
                if dist <= range then
                    local visible = true
                    if needLOS then
                        local params = RaycastParams.new()
                        params.FilterType = Enum.RaycastFilterType.Exclude
                        params.FilterDescendantsInstances = { ch }
                        local result = Workspace:Raycast(origin, part.Position - origin, params)
                        if result and not result.Instance:IsDescendantOf(enemy) then
                            visible = false
                        end
                    end
                    if visible then
                        local score = dist
                        if lowestHealth then
                            score = hum.Health
                        end
                        if score < bestScore then
                            best = enemy
                            bestPart = part
                            bestDist = dist
                            bestScore = score
                        end
                    end
                end
            end
        end
    end

    if best then
        return { enemy = best, part = bestPart, distance = bestDist }
    end
    return nil
end

local function faceTarget(ch, part)
    local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
    if not hrp or not part then
        return
    end
    local pos = part.Position
    local flat = Vector3.new(pos.X - hrp.Position.X, 0, pos.Z - hrp.Position.Z)
    if flat.Magnitude > 0.05 then
        hrp.CFrame = CFrame.lookAt(hrp.Position, hrp.Position + flat.Unit)
    end
end

local aimTargetPart = nil

local function aimCameraAt(part)
    local cam = Workspace.CurrentCamera
    if cam and part then
        cam.CFrame = CFrame.lookAt(cam.CFrame.Position, part.Position)
    end
end

-- Shoot camera at the target after the default camera updates each frame.
do
    local ok = pcall(function()
        RunService:BindToRenderStep("EH_AimCamera", Enum.RenderPriority.Camera.Value + 1, function()
            if Features.Aimbot and aimTargetPart and aimTargetPart.Parent then
                aimCameraAt(aimTargetPart)
            end
        end)
    end)
    if not ok then
        -- Fallback: the 0.03s loop below still calls aimCameraAt.
    end
end

task.spawn(function()
    hideThread()
    local fireAccum = 0
    while not Unloaded do
        local dt = task.wait(0.03)
        if Features.Aimbot then
            local target = getTarget(tonumber(Config.AimbotRange) or 400, true)
            aimTargetPart = target and target.part or nil
            if target then
                local ch = aliveCharacter()
                if ch and ch:GetAttribute("IsRolling") ~= true then
                    aimCameraAt(target.part)
                    faceTarget(ch, target.part)
                end
                if Features.AimbotFire then
                    fireAccum += dt
                    if fireAccum >= 0.30 then
                        if fireM1() then
                            fireAccum = 0
                        end
                    end
                else
                    fireAccum = 0
                end
            else
                fireAccum = 0
            end
        else
            aimTargetPart = nil
            fireAccum = 0
        end
    end
end)

-- Kill Aura: real M1 swings with a 0-1000 hit budget (0 = unlimited).
-- Bypass pacing is always enforced (>= 0.30s + small jitter) so the shared
-- M1/NoCooldowns race never spams DamageEnemy faster than the game allows.
task.spawn(function()
    hideThread()
    local accum = 0
    local jitter = 0
    while not Unloaded do
        local dt = task.wait(0.03)
        if Features.KillAura then
            local maxHits = math.clamp(math.floor(tonumber(Config.KillAuraMaxHits) or 0), 0, 1000)
            if maxHits > 0 and Hub.Stats.KillAuraHits >= maxHits then
                Features.KillAura = false
                accum = 0
                notify("Kill Aura stopped: hit budget reached (" .. maxHits .. ")", 4)
                pcall(function()
                    local opt = Library and Library.Options and Library.Options.KillAura
                    if opt then
                        opt:SetValue(false)
                    end
                end)
            else
                local target = getTarget(tonumber(Config.KillAuraRange) or 35, false, Config.KillAuraPriority == "Lowest HP")
                if target then
                    local ch = aliveCharacter()
                    if ch then
                        faceTarget(ch, target.part)
                    end
                    accum += dt
                    -- Bypass pacing is always on: >= 0.30s + small random jitter so
                    -- DamageEnemy is never spammed faster than the game allows.
                    if jitter <= 0 then
                        jitter = 0.30 + math.random() * 0.05
                    end
                    local delay = math.max(0.30, tonumber(Config.KillAuraDelay) or 0.30, jitter)
                    if accum >= delay and ch and ch:GetAttribute("IsRolling") ~= true and fireM1() then
                        accum = 0
                        jitter = 0
                        Hub.Stats.KillAuraHits += 1
                    end
                else
                    accum = 0
                end
            end
        else
            accum = 0
            jitter = 0
        end
    end
end)

-- ============================================================
-- ESP (Players + Boss) using executor Drawing API
-- ============================================================

local espAvailable = type(Drawing) == "table" and type(Drawing.new) == "function"
local espEntries = {}
local espBindName = "EH_ESP_Render"

local function toColor3(c, fallback)
    if typeof(c) == "Color3" then
        return c
    end
    if type(c) == "table" then
        local r = tonumber(c.R or c[1])
        local g = tonumber(c.G or c[2])
        local b = tonumber(c.B or c[3])
        if r and g and b then
            return Color3.new(math.clamp(r, 0, 1), math.clamp(g, 0, 1), math.clamp(b, 0, 1))
        end
    end
    return fallback or Color3.new(1, 1, 1)
end

local function fromColor3(c)
    return { R = c.R, G = c.G, B = c.B }
end

local function newEspDrawing(kind)
    if not espAvailable then
        return nil
    end
    local ok, obj = pcall(function()
        return Drawing.new(kind)
    end)
    if ok and obj then
        pcall(function()
            obj.Visible = false
        end)
        return obj
    end
    return nil
end

local function createEspEntry()
    local entry = {
        box = newEspDrawing("Square"),
        hpBg = newEspDrawing("Square"),
        hpFill = newEspDrawing("Square"),
        name = newEspDrawing("Text"),
        dist = newEspDrawing("Text"),
        tracer = newEspDrawing("Line"),
    }
    if entry.hpBg then
        pcall(function()
            entry.hpBg.Filled = true
            entry.hpBg.Color = Color3.new(0, 0, 0)
        end)
    end
    if entry.hpFill then
        pcall(function()
            entry.hpFill.Filled = true
        end)
    end
    if entry.name then
        pcall(function()
            entry.name.Center = true
            entry.name.Outline = true
            entry.name.OutlineColor = Color3.new(0, 0, 0)
        end)
    end
    if entry.dist then
        pcall(function()
            entry.dist.Center = true
            entry.dist.Outline = true
            entry.dist.OutlineColor = Color3.new(0, 0, 0)
        end)
    end
    return entry
end

local function hideEspEntry(entry)
    for _, obj in pairs(entry) do
        if obj then
            pcall(function()
                obj.Visible = false
            end)
        end
    end
end

local function destroyEspEntry(entry)
    for _, obj in pairs(entry) do
        if obj then
            pcall(function()
                obj.Visible = false
                obj:Remove()
            end)
        end
    end
end

local function clearEsp()
    for _, entry in pairs(espEntries) do
        destroyEspEntry(entry)
    end
    espEntries = {}
    Hub.Stats.EspEntities = 0
end

local function renderEsp()
    if Unloaded then
        return
    end
    if not Features.ESP or not espAvailable then
        if next(espEntries) ~= nil then
            clearEsp()
        end
        return
    end
    local cam = Workspace.CurrentCamera
    if not cam then
        clearEsp()
        return
    end
    local vp = cam.ViewportSize
    if vp.X <= 0 or vp.Y <= 0 then
        return
    end
    local maxDist = math.clamp(tonumber(Config.EspMaxDistance) or 1000, 50, 5000)
    local thickness = math.clamp(tonumber(Config.EspBoxThickness) or 2, 1, 8)
    local textSize = math.clamp(tonumber(Config.EspTextSize) or 16, 8, 36)
    local alpha = math.clamp(tonumber(Config.EspTransparency) or 0.15, 0, 0.95)
    local colPlayer = toColor3(Config.EspPlayerColor, Color3.fromRGB(50, 170, 255))
    local colBoss = toColor3(Config.EspBossColor, Color3.fromRGB(255, 70, 70))
    local colText = toColor3(Config.EspTextColor, Color3.new(1, 1, 1))
    local colTracer = toColor3(Config.EspTracerColor, Color3.fromRGB(220, 220, 220))
    local camPos = cam.CFrame.Position
    local localTeam = nil
    pcall(function()
        localTeam = LocalPlayer.Team
    end)
    local seen = {}
    local count = 0

    local function addEntity(model, kind, displayName)
        local entry = espEntries[model]
        local ok = pcall(function()
            local hum = model:FindFirstChildOfClass("Humanoid")
            if not hum or hum.Health <= 0 then
                if entry then
                    hideEspEntry(entry)
                end
                return
            end
            local okBB, bbCF, bbSize = pcall(function()
                return model:GetBoundingBox()
            end)
            if not okBB or not bbCF then
                local root = model.PrimaryPart or model:FindFirstChild("HumanoidRootPart") or model:FindFirstChild("Head")
                if not root then
                    if entry then
                        hideEspEntry(entry)
                    end
                    return
                end
                bbCF = CFrame.new(root.Position)
                bbSize = Vector3.new(4, 6, 4)
            end
            local dist = (bbCF.Position - camPos).Magnitude
            if dist > maxDist then
                if entry then
                    hideEspEntry(entry)
                end
                return
            end
            seen[model] = true
            local hx, hy, hz = bbSize.X * 0.5, bbSize.Y * 0.5, bbSize.Z * 0.5
            local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
            local anyFront = false
            for sx = -1, 1, 2 do
                for sy = -1, 1, 2 do
                    for sz = -1, 1, 2 do
                        local corner = bbCF * Vector3.new(sx * hx, sy * hy, sz * hz)
                        local sp = cam:WorldToViewportPoint(corner)
                        if sp.Z > 0 then
                            anyFront = true
                            if sp.X < minX then minX = sp.X end
                            if sp.X > maxX then maxX = sp.X end
                            if sp.Y < minY then minY = sp.Y end
                            if sp.Y > maxY then maxY = sp.Y end
                        end
                    end
                end
            end
            if not anyFront then
                if entry then
                    hideEspEntry(entry)
                end
                return
            end
            if maxX < 0 or minX > vp.X or maxY < 0 or minY > vp.Y then
                if entry then
                    hideEspEntry(entry)
                end
                return
            end
            minX = math.clamp(minX, 0, vp.X)
            maxX = math.clamp(maxX, 0, vp.X)
            minY = math.clamp(minY, 0, vp.Y)
            maxY = math.clamp(maxY, 0, vp.Y)
            local w = math.max(2, maxX - minX)
            local h = math.max(2, maxY - minY)
            if w < 3 and h < 3 then
                if entry then
                    hideEspEntry(entry)
                end
                return
            end
            count += 1
            if not entry then
                entry = createEspEntry()
                if not entry.box then
                    return
                end
                espEntries[model] = entry
            end
            local isBoss = kind == "boss"
            local baseColor = isBoss and colBoss or colPlayer
            local cx = (minX + maxX) * 0.5

            if entry.box then
                entry.box.Visible = Features.EspBoxes == true
                if Features.EspBoxes then
                    entry.box.Position = Vector2.new(minX, minY)
                    entry.box.Size = Vector2.new(w, h)
                    entry.box.Color = baseColor
                    entry.box.Thickness = thickness
                    entry.box.Transparency = alpha
                end
            end

            local ratio = math.clamp(hum.Health / math.max(1, hum.MaxHealth), 0, 1)
            if entry.hpBg then
                entry.hpBg.Visible = Features.EspHealth == true
                if Features.EspHealth then
                    entry.hpBg.Position = Vector2.new(minX - 7, minY)
                    entry.hpBg.Size = Vector2.new(4, h)
                    entry.hpBg.Transparency = math.min(0.9, alpha + 0.2)
                end
            end
            if entry.hpFill then
                entry.hpFill.Visible = Features.EspHealth == true
                if Features.EspHealth then
                    local fh = math.max(1, h * ratio)
                    entry.hpFill.Color = Color3.fromHSV(ratio * 0.33, 0.85, 1)
                    entry.hpFill.Position = Vector2.new(minX - 7, maxY - fh)
                    entry.hpFill.Size = Vector2.new(4, fh)
                    entry.hpFill.Transparency = alpha
                end
            end

            if entry.name then
                entry.name.Visible = Features.EspNames == true
                if Features.EspNames then
                    entry.name.Text = displayName
                    entry.name.Position = Vector2.new(cx, minY - textSize - 6)
                    entry.name.Size = textSize
                    entry.name.Color = colText
                    entry.name.Transparency = math.clamp(alpha * 0.4, 0, 0.7)
                end
            end

            if entry.dist then
                entry.dist.Visible = Features.EspDistance == true
                if Features.EspDistance then
                    entry.dist.Text = string.format("%d studs | %d HP", math.floor(dist + 0.5), math.ceil(hum.Health))
                    entry.dist.Position = Vector2.new(cx, maxY + 4)
                    entry.dist.Size = math.max(10, textSize - 3)
                    entry.dist.Color = colText
                    entry.dist.Transparency = math.clamp(alpha * 0.4, 0, 0.7)
                end
            end

            if entry.tracer then
                entry.tracer.Visible = Features.EspTracers == true
                if Features.EspTracers then
                    entry.tracer.From = Vector2.new(vp.X * 0.5, vp.Y + 2)
                    entry.tracer.To = Vector2.new(cx, maxY)
                    entry.tracer.Color = colTracer
                    entry.tracer.Thickness = thickness
                    entry.tracer.Transparency = alpha
                end
            end
        end)
        if not ok and entry then
            pcall(hideEspEntry, entry)
        end
    end

    if Features.EspPlayers then
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= LocalPlayer then
                local allowed = true
                if Features.EspTeamCheck and localTeam ~= nil then
                    local okT, team = pcall(function()
                        return plr.Team
                    end)
                    if okT and team ~= nil and team == localTeam then
                        allowed = false
                    end
                end
                local ch = plr.Character
                if allowed and ch then
                    local displayName = plr.Name
                    if plr.DisplayName and plr.DisplayName ~= "" and plr.DisplayName ~= plr.Name then
                        displayName = plr.DisplayName .. " (@" .. plr.Name .. ")"
                    end
                    addEntity(ch, "player", displayName)
                end
            end
        end
    end

    if Features.EspBoss then
        local gameFolder = Workspace:FindFirstChild("Game")
        local enemiesFolder = gameFolder and gameFolder:FindFirstChild("Enemies")
        if enemiesFolder then
            for _, enemy in ipairs(enemiesFolder:GetChildren()) do
                if enemy:IsA("Model") then
                    addEntity(enemy, "boss", enemy.Name)
                end
            end
        end
    end

    for model, entry in pairs(espEntries) do
        if not seen[model] then
            destroyEspEntry(entry)
            espEntries[model] = nil
        end
    end
    Hub.Stats.EspEntities = count
end

local espConnection = nil
if espAvailable then
    local okBind = pcall(function()
        RunService:BindToRenderStep(espBindName, Enum.RenderPriority.Camera.Value + 3, function()
            if not pcall(renderEsp) then
                -- Keep the game running even if a Drawing call fails once.
            end
        end)
    end)
    if not okBind then
        espConnection = RunService.RenderStepped:Connect(function()
            if not Unloaded then
                pcall(renderEsp)
            end
        end)
    end
end

-- ============================================================
-- Auto Use Abilities (current class keys, cooldown-aware)
-- ============================================================

local abilityCache = { at = 0, class = "", weapon = 0, list = {} }
local lastAbilityAt = -100

local function allowedAbilityKeys()
    local set = {}
    for token in string.gmatch(tostring(Config.AbilityKeys or ""), "[^,%s]+") do
        local key = string.upper(token)
        if #key > 0 then
            set[key] = true
        end
    end
    return set
end

local function getEquippedAbilities()
    local ch = LocalPlayer.Character
    local class = getClassName(ch) or ""
    local weapon = 1
    local cw = ch and ch:FindFirstChild("CurrentWeapon")
    if cw and typeof(cw.Value) == "number" then
        weapon = math.floor(cw.Value)
    end
    local now = os.clock()
    if abilityCache.class == class and abilityCache.weapon == weapon and now - abilityCache.at < 1 then
        return abilityCache.list
    end

    local allowed = allowedAbilityKeys()
    local result = {}
    local seen = {}
    local function add(key, ability)
        if type(key) ~= "string" or type(ability) ~= "string" or ability == "" then
            return
        end
        local upper = string.upper(key)
        if allowed[upper] and not seen[upper] then
            seen[upper] = true
            table.insert(result, { key = upper, ability = ability })
        end
    end

    local dm = ReplicatedStorage:FindFirstChild("DataInMatch")
    local pd = dm and dm:FindFirstChild(tostring(LocalPlayer.UserId))
    if pd and weapon > 0 then
        local prefix = "Weapon" .. weapon .. "_"
        for _, child in ipairs(pd:GetChildren()) do
            if child:IsA("StringValue") and string.sub(child.Name, 1, #prefix) == prefix then
                add(string.sub(child.Name, #prefix + 1), child.Value)
            end
        end
    end

    if #result == 0 and class ~= "" then
        local classes = ReplicatedStorage:FindFirstChild("ClassModule")
        local classModule = classes and classes:FindFirstChild(class)
        if classModule then
            local ok, mod = pcall(require, classModule)
            if ok and type(mod) == "table" and type(mod.ClassStats) == "table" then
                local primary = mod.ClassStats["StartingAbilities_W" .. weapon]
                local maps = { primary or mod.ClassStats.StartingAbilities_W1 }
                for _, map in ipairs(maps) do
                    if type(map) == "table" then
                        for k, v in pairs(map) do
                            add(k, v)
                        end
                    end
                end
            end
        end
    end

    table.sort(result, function(a, b)
        return a.key < b.key
    end)
    abilityCache = { at = now, class = class, weapon = weapon, list = result }
    return result
end

local function abilityReady(entry)
    local stats = getPlayerStats()
    if not stats then
        return true
    end
    if Features.AbilityRespectUniversal ~= false then
        local uc = stats:FindFirstChild("UniversalCooldown")
        if uc and uc.Value == true then
            return false
        end
    end
    local cd = stats:FindFirstChild(entry.ability .. "_UnderCooldown")
    if cd and cd.Value == true then
        return false
    end
    return true
end

local function describeAbilities()
    local list = getEquippedAbilities()
    if #list == 0 then
        return "Current class abilities: none detected (equip a class and join a match)"
    end
    local stats = getPlayerStats()
    local parts = {}
    for _, entry in ipairs(list) do
        local ready = true
        if stats then
            local cd = stats:FindFirstChild(entry.ability .. "_UnderCooldown")
            if cd and cd.Value == true then
                ready = false
            end
        end
        table.insert(parts, entry.key .. "=" .. entry.ability .. (ready and "" or " [CD]"))
    end
    return "Current class abilities: " .. table.concat(parts, ", ")
end

task.spawn(function()
    hideThread()
    while not Unloaded do
        task.wait(0.05)
        if Features.UseAbilities then
            local ch, hum = aliveCharacter()
            if ch and hum and ch:GetAttribute("IsRolling") ~= true then
                local allowed = true
                if Features.AbilityCombatOnly then
                    local target = getTarget(math.clamp(tonumber(Config.AbilityRange) or 120, 10, 2000), false)
                    allowed = target ~= nil
                end
                if allowed then
                    local list = getEquippedAbilities()
                    local now = os.clock()
                    local interval = math.clamp(tonumber(Config.AbilityInterval) or 0.6, 0.2, 5)
                    -- True global throttle: at most one ability press per interval.
                    if now - lastAbilityAt >= interval then
                        for _, entry in ipairs(list) do
                            if abilityReady(entry) then
                                lastAbilityAt = now
                                fireInput(entry.key)
                                Hub.Stats.AbilitiesUsed += 1
                                break
                            end
                        end
                    end
                end
            end
        else
            lastAbilityAt = -100
        end
    end
end)

-- ============================================================
-- Utility: Anti-AFK, FPS Boost, Anti-Knockback, Hitbox Render
-- ============================================================

local antiAfkConnection = nil
pcall(function()
    antiAfkConnection = LocalPlayer.Idled:Connect(function()
        if Features.AntiAFK then
            local vu = game:GetService("VirtualUser")
            pcall(function()
                vu:CaptureController()
            end)
            pcall(function()
                vu:ClickButton2(Vector2.new())
            end)
        end
    end)
end)

local fpsOriginals = setmetatable({}, { __mode = "k" })
local fpsConnection = nil
local fpsApplied = false
local fpsShadowOriginal = nil

local function isFpsVisual(inst)
    return inst:IsA("ParticleEmitter")
        or inst:IsA("Smoke")
        or inst:IsA("Fire")
        or inst:IsA("Sparkles")
        or inst:IsA("Trail")
        or inst:IsA("Beam")
end

local function disableFpsVisual(inst)
    if isFpsVisual(inst) then
        local ok, enabled = pcall(function()
            return inst.Enabled
        end)
        if ok and enabled == true then
            fpsOriginals[inst] = true
            pcall(function()
                inst.Enabled = false
            end)
        end
    end
end

local function restoreFpsBoost()
    for obj in pairs(fpsOriginals) do
        pcall(function()
            if obj.Parent then
                obj.Enabled = true
            end
        end)
    end
    fpsOriginals = setmetatable({}, { __mode = "k" })
    if fpsShadowOriginal ~= nil then
        pcall(function()
            Lighting.GlobalShadows = fpsShadowOriginal
        end)
        fpsShadowOriginal = nil
    end
    if fpsConnection then
        pcall(function()
            fpsConnection:Disconnect()
        end)
        fpsConnection = nil
    end
    fpsApplied = false
end

task.spawn(function()
    hideThread()
    while not Unloaded do
        task.wait(0.2)
        if Features.FpsBoost then
            if not fpsApplied then
                fpsApplied = true
                fpsShadowOriginal = Lighting.GlobalShadows
                pcall(function()
                    Lighting.GlobalShadows = false
                end)
                fpsConnection = Workspace.DescendantAdded:Connect(function(inst)
                    if Features.FpsBoost then
                        disableFpsVisual(inst)
                    end
                end)
                for _, inst in ipairs(Workspace:GetDescendants()) do
                    disableFpsVisual(inst)
                end
            end
        elseif fpsApplied then
            restoreFpsBoost()
        end
    end
    restoreFpsBoost()
end)

task.spawn(function()
    hideThread()
    while not Unloaded do
        task.wait(0.03)
        if Features.AntiKnockback and not Features.Fly then
            local ch = aliveCharacter()
            local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
            if hrp then
                local vel = hrp.AssemblyLinearVelocity
                local mag = vel.Magnitude
                -- 185 * 0.3 = 55.5 studs per 0.3s, safely under the 60 stud check.
                if mag > 185 then
                    pcall(function()
                        hrp.AssemblyLinearVelocity = vel * (185 / mag)
                    end)
                end
            end
        end
    end
end)

local displayHitboxOriginal = nil
local displayHitboxApplied = false
task.spawn(function()
    hideThread()
    while not Unloaded do
        task.wait(0.2)
        local mv = ReplicatedStorage:FindFirstChild("MainValues")
        local dh = mv and mv:FindFirstChild("DisplayHitbox")
        if dh and typeof(dh.Value) == "boolean" then
            if Features.RenderHitboxes then
                if displayHitboxOriginal == nil then
                    displayHitboxOriginal = dh.Value
                end
                if dh.Value ~= true then
                    dh.Value = true
                end
                displayHitboxApplied = true
            elseif displayHitboxApplied then
                pcall(function()
                    dh.Value = displayHitboxOriginal == true
                end)
                displayHitboxApplied = false
            end
        end
    end
    if displayHitboxApplied and displayHitboxOriginal ~= nil then
        local mv = ReplicatedStorage:FindFirstChild("MainValues")
        local dh = mv and mv:FindFirstChild("DisplayHitbox")
        if dh then
            pcall(function()
                dh.Value = displayHitboxOriginal
            end)
        end
    end
end)

-- Fullbright: client-only lighting override, fully restored when disabled/unloaded.
local fullbrightOriginal = nil
local function restoreFullbright()
    if not fullbrightOriginal then
        return
    end
    pcall(function()
        Lighting.Brightness = fullbrightOriginal.Brightness
        Lighting.Ambient = fullbrightOriginal.Ambient
        Lighting.OutdoorAmbient = fullbrightOriginal.OutdoorAmbient
        Lighting.FogStart = fullbrightOriginal.FogStart
        Lighting.FogEnd = fullbrightOriginal.FogEnd
    end)
    fullbrightOriginal = nil
end

task.spawn(function()
    hideThread()
    while not Unloaded do
        task.wait(0.4)
        if Features.Fullbright then
            if not fullbrightOriginal then
                fullbrightOriginal = {
                    Brightness = Lighting.Brightness,
                    Ambient = Lighting.Ambient,
                    OutdoorAmbient = Lighting.OutdoorAmbient,
                    FogStart = Lighting.FogStart,
                    FogEnd = Lighting.FogEnd,
                }
            end
            local b = math.clamp(tonumber(Config.FullbrightBrightness) or 2, 0.5, 5)
            pcall(function()
                Lighting.Brightness = b
                Lighting.Ambient = Color3.new(0.85, 0.85, 0.85)
                Lighting.OutdoorAmbient = Color3.new(0.85, 0.85, 0.85)
                Lighting.FogStart = 100000
                Lighting.FogEnd = 100000
            end)
        elseif fullbrightOriginal then
            restoreFullbright()
        end
    end
    restoreFullbright()
end)

-- ============================================================
-- Auto M1
-- ============================================================

task.spawn(function()
    hideThread()
    local accum = 0
    while not Unloaded do
        local dt = task.wait(0.03)
        if Features.AutoM1 then
            accum += dt
            local delay = math.max(0.05, tonumber(Config.M1Delay) or 0.15)
            if accum >= delay then
                local ch = aliveCharacter()
                if ch and ch:GetAttribute("IsRolling") ~= true and fireM1() then
                    accum = 0
                end
            end
        else
            accum = 0
        end
    end
end)

-- ============================================================
-- Auto Ready / Auto Retry / Auto Farm
-- ============================================================
-- ResultScreen is a Frame tweened from X=2 (offscreen) to X=1 (onscreen); its
-- Visible property is always true, so never use Visible to detect the result panel.

local lastRetryAttempt = -100
local farmWarnedBoss = nil
local readySent = false
local readyAccum = 0
local wasStarted = false
local resultActive = false
local resultMarkedAt = -100
local resultSeq = 0
local RETRY_DELAY = 1.1

local function farmBossMatches()
    local target = Config.FarmBoss
    if not target or target == "" or target == "Any Boss" then
        return true
    end
    return currentBoss() == target
end

local function wantsAutoRetry()
    return Features.AutoRetry == true or (Features.AutoFarm == true and farmBossMatches())
end

local function resultOnScreen()
    local pg = LocalPlayer:FindFirstChild("PlayerGui")
    local mg = pg and pg:FindFirstChild("MainGui")
    local rs = mg and mg:FindFirstChild("ResultScreen")
    if not rs then
        return false
    end
    local ok, x = pcall(function()
        return rs.Position.X.Scale
    end)
    return ok and type(x) == "number" and x < 1.5
end

local function doRetry()
    if Unloaded or not wantsAutoRetry() then
        return
    end
    local now = os.clock()
    if now - lastRetryAttempt < 3 then
        return
    end
    lastRetryAttempt = now
    readySent = false
    readyAccum = 0
    Hub.Stats.Retries += 1
    pcall(function()
        Events.RetryEntry:FireServer()
    end)
end

local function scheduleRetry(delay, seq)
    seq = seq or resultSeq
    task.delay(delay or RETRY_DELAY, function()
        hideThread()
        if Unloaded or seq ~= resultSeq then
            return
        end
        doRetry()
    end)
end

local function markResult(fromEvent)
    resultActive = true
    resultMarkedAt = os.clock()
    if fromEvent then
        resultSeq += 1
        readySent = false
        readyAccum = 0
    end
    if wantsAutoRetry() then
        scheduleRetry(RETRY_DELAY, resultSeq)
    end
end

resultActive = resultOnScreen()
if resultActive then
    resultMarkedAt = os.clock()
end

local resultConnection = nil
pcall(function()
    resultConnection = Events.ResultScreen.OnClientEvent:Connect(function()
        markResult(true)
    end)
end)

task.spawn(function()
    hideThread()
    while not Unloaded do
        task.wait(0.15)
        local onScreen = resultOnScreen()
        if onScreen and not resultActive then
            markResult(false)
        elseif not onScreen and resultActive and os.clock() - resultMarkedAt > 2.5 then
            resultActive = false
        end
    end
end)

task.spawn(function()
    hideThread()
    while not Unloaded do
        local dt = task.wait(0.1)
        if gameStarted() then
            wasStarted = true
            readySent = false
            readyAccum = 0
        else
            if wasStarted then
                wasStarted = false
                readySent = false
                readyAccum = 0
            end
            if resultActive then
                readyAccum = 0
            elseif Features.AutoReady or (Features.AutoFarm and farmBossMatches()) then
                if not readySent then
                    readyAccum += dt
                    if readyAccum >= 1.2 then
                        readySent = true
                        readyAccum = 0
                        pcall(function()
                            Events.ToggleReady:FireServer(true)
                        end)
                    end
                end
            else
                readyAccum = 0
            end
        end
    end
end)

-- Auto Farm orbit: native Humanoid:MoveTo around the boss at a steady radius.
-- Uses the game's normal character movement (no BodyVelocity/teleport), so it is
-- safe against movement/displacement anticheat and works on ground bosses while
-- still circling underneath jumping/flying bosses until they land.
local farmOrbitTarget = nil
local farmOrbitAngle = 0
local farmOrbitHum = nil

local function stopFarmOrbit()
    if farmOrbitHum then
        pcall(function()
            if farmOrbitHum.Parent then
                farmOrbitHum:Move(Vector3.new(0, 0, 0), false)
            end
        end)
        farmOrbitHum = nil
    end
end

task.spawn(function()
    hideThread()
    while not Unloaded do
        task.wait(0.04)
        if Features.AutoFarm then
            if not farmBossMatches() then
                local cb = currentBoss()
                if WindowCreated and farmWarnedBoss ~= cb then
                    farmWarnedBoss = cb
                    notify("Auto Farm waiting: desired boss is " .. tostring(Config.FarmBoss) .. ", current boss is " .. tostring(cb), 6)
                end
                farmOrbitTarget = nil
                stopFarmOrbit()
            elseif gameStarted() and not resultActive then
                local target = getTarget(1000, false)
                local ch, hum = aliveCharacter()
                local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
                local rolling = ch ~= nil and ch:GetAttribute("IsRolling") == true
                if target and ch and hum and hrp and not rolling and not Features.Fly then
                    local bossPos = target.part.Position
                    if farmOrbitTarget ~= target.enemy then
                        farmOrbitTarget = target.enemy
                        local flat = Vector3.new(hrp.Position.X - bossPos.X, 0, hrp.Position.Z - bossPos.Z)
                        farmOrbitAngle = flat.Magnitude > 0.5 and math.atan2(flat.Z, flat.X) or 0
                    end
                    local radius = math.clamp(tonumber(Config.FarmOrbitRadius) or 9, 4, 20)
                    -- Step the orbit point ahead of the character's current angle so
                    -- Humanoid:MoveTo continuously walks a circle around the boss.
                    local flat = Vector3.new(hrp.Position.X - bossPos.X, 0, hrp.Position.Z - bossPos.Z)
                    local currentR = flat.Magnitude
                    local currentAngle = currentR > 0.5 and math.atan2(flat.Z, flat.X) or farmOrbitAngle
                    -- If very far away, run toward the nearest point on the circle;
                    -- otherwise lead the target point around the circle.
                    local lead = currentR > radius + 6 and 0.25 or 0.75
                    farmOrbitAngle = currentAngle + lead
                    local desired = Vector3.new(
                        bossPos.X + math.cos(farmOrbitAngle) * radius,
                        hrp.Position.Y,
                        bossPos.Z + math.sin(farmOrbitAngle) * radius
                    )
                    farmOrbitHum = hum
                    hum:MoveTo(desired)
                    faceTarget(ch, target.part)

                    -- Attack as soon as the shared M1/cooldown gate allows it.
                    local attackRange = math.clamp(tonumber(Config.FarmAttackRange) or 14, 6, 40)
                    local horiz = Vector3.new(hrp.Position.X - bossPos.X, 0, hrp.Position.Z - bossPos.Z).Magnitude
                    local vert = math.abs(hrp.Position.Y - bossPos.Y)
                    if horiz <= attackRange and vert <= attackRange + 1 then
                        fireM1()
                    end
                else
                    if not rolling then
                        farmOrbitTarget = nil
                    end
                    stopFarmOrbit()
                end
            else
                farmOrbitTarget = nil
                stopFarmOrbit()
            end
        else
            farmOrbitTarget = nil
            stopFarmOrbit()
        end
    end
    stopFarmOrbit()
end)

-- ============================================================
-- Staff / Mod / Owner / Admin scanner
-- ============================================================

local cachedOwnerName = nil
local groupRankCache = {}

local function scanStaff()
    local found = {}
    local creatorIsGroup = game.CreatorType == Enum.CreatorType.Group
    local creatorId = game.CreatorId
    local ownerName = nil
    if not creatorIsGroup then
        if cachedOwnerName == nil then
            pcall(function()
                cachedOwnerName = Players:GetNameFromUserIdAsync(creatorId)
            end)
        end
        ownerName = cachedOwnerName
    end
    local now = os.clock()
    for _, plr in ipairs(Players:GetPlayers()) do
        local tags = {}
        if not creatorIsGroup and (plr.UserId == creatorId or (ownerName and plr.Name == ownerName)) then
            table.insert(tags, "GAME OWNER")
        end
        local okTeam, team = pcall(function()
            return plr.Team
        end)
        if okTeam and team and type(team.Name) == "string" then
            local lt = string.lower(team.Name)
            if string.find(lt, "admin", 1, true)
                or string.find(lt, "owner", 1, true)
                or string.find(lt, "staff", 1, true)
                or string.find(lt, "mod", 1, true)
                or string.find(lt, "dev", 1, true)
            then
                table.insert(tags, "Team:" .. team.Name)
            end
        end
        local okA, attrs = pcall(function()
            return plr:GetAttributes()
        end)
        if okA and attrs then
            for k, v in pairs(attrs) do
                local lk = string.lower(tostring(k))
                if string.find(lk, "admin", 1, true)
                    or string.find(lk, "owner", 1, true)
                    or string.find(lk, "staff", 1, true)
                    or string.find(lk, "mod", 1, true)
                    or string.find(lk, "rank", 1, true)
                    or string.find(lk, "role", 1, true)
                    or string.find(lk, "dev", 1, true)
                    or string.find(lk, "creator", 1, true)
                then
                    if v == true
                        or (type(v) == "string" and v ~= "" and v ~= "false" and v ~= "0")
                        or (type(v) == "number" and v > 0)
                    then
                        table.insert(tags, tostring(k) .. "=" .. tostring(v))
                    end
                end
            end
        end
        if creatorIsGroup and creatorId > 0 then
            local cached = groupRankCache[plr.UserId]
            if not cached or now - cached.at > 60 then
                cached = { at = now, tag = nil }
                local okR, rank = pcall(function()
                    return plr:GetRankInGroup(creatorId)
                end)
                if okR and type(rank) == "number" and rank > 0 then
                    local okRole, role = pcall(function()
                        return plr:GetRoleInGroup(creatorId)
                    end)
                    cached.tag = "Group:" .. tostring(okRole and role or rank) .. "(" .. rank .. ")"
                end
                groupRankCache[plr.UserId] = cached
            end
            if cached.tag then
                table.insert(tags, cached.tag)
            end
        end
        if #tags > 0 then
            table.insert(found, plr.Name .. " [" .. table.concat(tags, ", ") .. "]")
        end
    end
    return found
end

task.spawn(function()
    hideThread()
    while not Unloaded do
        local ok, found = pcall(scanStaff)
        if ok and type(found) == "table" then
            Hub.Staff = found
            if StaffLabel then
                local text
                if #found == 0 then
                    text = "Staff scan: none found (checked group ranks + player attributes)"
                else
                    text = "Staff/Mods/Owners: " .. table.concat(found, " | ")
                end
                pcall(function()
                    StaffLabel:SetText(text)
                end)
            end
        end
        task.wait(5)
    end
end)

-- ============================================================
-- Hitbox Extender hook (M1 + all abilities using ConvertToHitbox)
-- ============================================================

local hitboxBase = setmetatable({}, { __mode = "k" })
local hitboxHooked = false

local function restoreHitboxes()
    for part, base in pairs(hitboxBase) do
        pcall(function()
            if part.Parent then
                part.Size = base
            end
        end)
    end
    hitboxBase = setmetatable({}, { __mode = "k" })
end

local function scaledHitboxSize(base)
    local mode = Config.HitboxMode or "Multiplier"
    local baseMax = math.max(base.X, base.Y, base.Z)
    if baseMax <= 0 then
        return base
    end
    local mult
    if mode == "500x" or mode == "Infinite" then
        -- Legacy "Infinite" profiles upgrade to the 500x mode.
        mult = 500
    elseif mode == "50x" or mode == "15x" then
        -- Legacy "15x" profiles upgrade to the 50x mode.
        mult = 50
    else
        mult = math.clamp(tonumber(Config.HitboxSize) or 1, 1, 50)
    end
    if mult <= 1.001 then
        return base
    end
    return Vector3.new(
        math.min(2048, base.X * mult),
        math.min(2048, base.Y * mult),
        math.min(2048, base.Z * mult)
    )
end

local function tryHookHitbox()
    if hitboxHooked then
        return true
    end
    local modules = ReplicatedStorage:FindFirstChild("Modules")
    local gsModule = modules and modules:FindFirstChild("GameServices")
    if not gsModule then
        return false
    end
    local okReq, gs = pcall(require, gsModule)
    if not okReq or type(gs) ~= "table" or type(gs.ConvertToHitbox) ~= "function" then
        return false
    end
    local old = gs.ConvertToHitbox
    local wrapper = function(self, p2, p3, p4, p5, p6)
        if p2 == "Enemies" and typeof(self) == "Instance" and self:IsA("BasePart") then
            if Features.HitboxExtender then
                pcall(function()
                    local base = hitboxBase[self]
                    if not base then
                        base = self.Size
                        hitboxBase[self] = base
                    end
                    local target = scaledHitboxSize(base)
                    if (target - self.Size).Magnitude > 0.001 then
                        self.Size = target
                    end
                end)
            else
                local base = hitboxBase[self]
                if base then
                    pcall(function()
                        self.Size = base
                    end)
                    hitboxBase[self] = nil
                end
            end
        end
        return old(self, p2, p3, p4, p5, p6)
    end

    if type(hookfunction) == "function" then
        local okH, res = pcall(hookfunction, old, wrapper)
        if okH and type(res) == "function" then
            old = res
            hitboxHooked = true
            Hub.HitboxHooked = true
            return true
        end
    end
    local okSet = pcall(function()
        gs.ConvertToHitbox = wrapper
    end)
    if okSet then
        hitboxHooked = true
        Hub.HitboxHooked = true
        return true
    end
    return false
end

task.spawn(function()
    hideThread()
    while not Unloaded do
        local ok, res = pcall(tryHookHitbox)
        if ok and res then
            break
        end
        task.wait(0.5)
    end
end)

-- ============================================================
-- Boss list for Auto Farm dropdown
-- ============================================================

local bossList = {}
pcall(function()
    local infoModules = ReplicatedStorage:FindFirstChild("InfomationalModules")
    local gameModeInfo = infoModules and infoModules:FindFirstChild("GamemodeInfo")
    if gameModeInfo then
        local info = require(gameModeInfo)
        for k in pairs(info) do
            table.insert(bossList, k)
        end
    end
end)
table.sort(bossList)
table.insert(bossList, 1, "Any Boss")
local currentBossName = currentBoss()
if currentBossName and table.find(bossList, currentBossName) then
    Config.FarmBoss = currentBossName
else
    Config.FarmBoss = "Any Boss"
end

-- ============================================================
-- Config persistence helpers (UI bindings applied after UI is created)
-- ============================================================

local CONFIG_FOLDER = "EpilepticHurtsHub"
local CONFIG_FILE = CONFIG_FOLDER .. "/configs.json"
local lastSavedSignature = nil
local saveProfile, loadProfile, deleteProfile, resetDefaults, makeConfigSignature, applyProfile

local function loadConfigStore()
    if type(isfile) ~= "function" or type(readfile) ~= "function" then
        return nil
    end
    local exists = false
    pcall(function()
        exists = isfile(CONFIG_FILE)
    end)
    if not exists then
        return { Profiles = {}, LastProfile = "default" }
    end
    local ok, raw = pcall(readfile, CONFIG_FILE)
    if not ok or type(raw) ~= "string" or raw == "" then
        return { Profiles = {}, LastProfile = "default" }
    end
    local okDecode, data = pcall(function()
        return HttpService:JSONDecode(raw)
    end)
    if okDecode and type(data) == "table" then
        if type(data.Profiles) ~= "table" then
            data.Profiles = {}
        end
        if type(data.LastProfile) ~= "string" then
            data.LastProfile = "default"
        end
        return data
    end
    return { Profiles = {}, LastProfile = "default" }
end

local function copyTable(t)
    local out = {}
    for k, v in pairs(t) do
        if type(v) == "table" then
            out[k] = copyTable(v)
        else
            out[k] = v
        end
    end
    return out
end

local function buildProfile()
    local profile = { Config = {}, Features = {} }
    for k, v in pairs(Config) do
        if type(v) == "table" then
            profile.Config[k] = copyTable(v)
        elseif type(v) ~= "function" then
            profile.Config[k] = v
        end
    end
    for k, v in pairs(Features) do
        if type(v) == "boolean" then
            profile.Features[k] = v
        end
    end
    return profile
end

makeConfigSignature = function()
    local entries = {}
    for k, v in pairs(Config) do
        if type(v) == "table" then
            local subKeys = {}
            for sk in pairs(v) do
                table.insert(subKeys, tostring(sk))
            end
            table.sort(subKeys)
            local sub = {}
            for _, sk in ipairs(subKeys) do
                table.insert(sub, sk .. "=" .. tostring(v[sk]))
            end
            table.insert(entries, "C:" .. k .. "={" .. table.concat(sub, ",") .. "}")
        else
            table.insert(entries, "C:" .. k .. "=" .. tostring(v))
        end
    end
    for k, v in pairs(Features) do
        if type(v) == "boolean" then
            table.insert(entries, "F:" .. k .. "=" .. tostring(v))
        end
    end
    table.sort(entries)
    return table.concat(entries, "|")
end

local function setConfigStatus(text)
    if ConfigStatusLabel then
        pcall(function()
            ConfigStatusLabel:SetText(text)
        end)
    end
end

saveProfile = function(name, silent)
    name = tostring(name or Config.ConfigProfile or "default")
    if name == "" then
        name = "default"
    end
    Config.ConfigProfile = name
    if type(writefile) ~= "function" then
        setConfigStatus("Config save unavailable: executor has no writefile")
        if not silent then
            notify("Config save unavailable (no writefile)", 4)
        end
        return false
    end
    local data = loadConfigStore() or { Profiles = {}, LastProfile = name }
    data.Profiles[name] = buildProfile()
    data.LastProfile = name
    pcall(function()
        if type(makefolder) == "function" then
            makefolder(CONFIG_FOLDER)
        end
    end)
    local ok = pcall(writefile, CONFIG_FILE, HttpService:JSONEncode(data))
    if ok then
        lastSavedSignature = makeConfigSignature()
        local count = 0
        for _ in pairs(data.Profiles) do
            count += 1
        end
        setConfigStatus("Saved profile '" .. name .. "' (" .. count .. " saved)")
        if not silent then
            notify("Config saved: " .. name, 3)
        end
        return true
    end
    setConfigStatus("Config save failed for '" .. name .. "'")
    if not silent then
        notify("Config save failed", 4)
    end
    return false
end

applyProfile = function(profile)
    if type(profile) ~= "table" then
        return false
    end
    local savedConfig = type(profile.Config) == "table" and profile.Config or {}
    local savedFeatures = type(profile.Features) == "table" and profile.Features or {}

    for k, def in pairs(DEFAULT_CONFIG) do
        local v = savedConfig[k]
        if v ~= nil then
            if type(def) == "table" then
                if type(v) == "table" then
                    local clean = {}
                    for k2, v2 in pairs(v) do
                        if type(v2) == "number" then
                            clean[k2] = v2
                        end
                    end
                    Config[k] = clean
                end
            elseif type(def) == "number" then
                local num = tonumber(v)
                if num then
                    Config[k] = num
                end
            elseif type(def) == "string" then
                if type(v) == "string" then
                    Config[k] = v
                end
            elseif type(def) == "boolean" then
                if type(v) == "boolean" then
                    Config[k] = v
                end
            end
        end
    end
    for k in pairs(DEFAULT_FEATURES) do
        local v = savedFeatures[k]
        if type(v) == "boolean" and not ALWAYS_ON_FEATURES[k] then
            Features[k] = v
        end
    end
    for k in pairs(ALWAYS_ON_FEATURES) do
        Features[k] = true
    end
    Config.KillAuraBypass = true
    if Config.HitboxMode == "15x" then
        Config.HitboxMode = "50x"
    elseif Config.HitboxMode == "Infinite" then
        Config.HitboxMode = "500x"
    elseif Config.HitboxMode ~= "Multiplier" and Config.HitboxMode ~= "50x" and Config.HitboxMode ~= "500x" then
        Config.HitboxMode = "Multiplier"
    end

    local Options = Library and Library.Options
    if not Options then
        return true
    end

    -- Sync toggles (fires callbacks so restore/setup logic runs)
    local toggleBindings = {
        Godmode = "Godmode",
        InfStamina = "InfStamina",
        AutoParry = "AutoParry",
        AutoPerfectParry = "AutoPerfectParry",
        AutoRoll = "AutoRoll",
        AutoM1 = "AutoM1",
        Buff = "Buff",
        DamageMultiplier = "DamageMultiplier",
        KillAura = "KillAura",
        Aimbot = "Aimbot",
        HitboxExtender = "HitboxExtender",
        AimbotFire = "AimbotFire",
        ESP = "ESP",
        EspPlayers = "EspPlayers",
        EspBoss = "EspBoss",
        EspTeamCheck = "EspTeamCheck",
        EspBoxes = "EspBoxes",
        EspNames = "EspNames",
        EspHealth = "EspHealth",
        EspDistance = "EspDistance",
        EspTracers = "EspTracers",
        UseAbilities = "UseAbilities",
        AbilityCombatOnly = "AbilityCombatOnly",
        AbilityRespectUniversal = "AbilityRespectUniversal",
        Speed = "Speed",
        Fly = "Fly",
        NoCooldowns = "NoCooldowns",
        AutoReady = "AutoReady",
        AutoRetry = "AutoRetry",
        AutoFarm = "AutoFarm",
        AntiAFK = "AntiAFK",
        FpsBoost = "FpsBoost",
        AntiKnockback = "AntiKnockback",
        RenderHitboxes = "RenderHitboxes",
        Fullbright = "Fullbright",
    }
    for optionId, featureKey in pairs(toggleBindings) do
        local opt = Options[optionId]
        if opt then
            pcall(function()
                opt:SetValue(Features[featureKey] == true)
            end)
        end
    end

    local configToggleBindings = {
        AutoSaveConfig = "AutoSaveConfig",
        AutoLoadConfig = "AutoLoadConfig",
    }
    for optionId, configKey in pairs(configToggleBindings) do
        local opt = Options[optionId]
        if opt then
            pcall(function()
                opt:SetValue(Config[configKey] == true)
            end)
        end
    end

    local sliderBindings = {
        HitboxSize = "HitboxSize",
        DamageMultSlider = "DamageMultiplier",
        BuffMultSlider = "BuffMultiplier",
        RollDistanceSlider = "RollDistance",
        AimbotRange = "AimbotRange",
        KillAuraRange = "KillAuraRange",
        KillAuraDelay = "KillAuraDelay",
        KillAuraMaxHits = "KillAuraMaxHits",
        M1DelaySlider = "M1Delay",
        EspMaxDistance = "EspMaxDistance",
        EspBoxThickness = "EspBoxThickness",
        EspTextSize = "EspTextSize",
        EspTransparency = "EspTransparency",
        AbilityInterval = "AbilityInterval",
        AbilityRange = "AbilityRange",
        WalkSpeedSlider = "WalkSpeed",
        FlySpeedSlider = "FlySpeed",
        RollDelaySlider = "RollDelay",
        FarmOrbitRadiusSlider = "FarmOrbitRadius",
        FarmAttackRangeSlider = "FarmAttackRange",
        FullbrightBrightnessSlider = "FullbrightBrightness",
    }
    for optionId, configKey in pairs(sliderBindings) do
        local opt = Options[optionId]
        if opt then
            pcall(function()
                opt:SetValue(Config[configKey])
            end)
        end
    end

    local dropdownBindings = {
        HitboxModeDropdown = "HitboxMode",
        KillAuraPriorityDropdown = "KillAuraPriority",
        FarmBossDropdown = "FarmBoss",
    }
    for optionId, configKey in pairs(dropdownBindings) do
        local opt = Options[optionId]
        if opt then
            local ok = pcall(function()
                opt:SetValue(Config[configKey])
            end)
            if ok and opt.Value ~= nil then
                Config[configKey] = opt.Value
            end
        end
    end

    local inputBindings = {
        AbilityKeysInput = "AbilityKeys",
        ConfigProfileInput = "ConfigProfile",
    }
    for optionId, configKey in pairs(inputBindings) do
        local opt = Options[optionId]
        if opt then
            pcall(function()
                opt:SetValue(tostring(Config[configKey] or ""))
            end)
        end
    end

    local colorBindings = {
        EspPlayerColorPicker = { key = "EspPlayerColor", fallback = Color3.fromRGB(50, 170, 255) },
        EspBossColorPicker = { key = "EspBossColor", fallback = Color3.fromRGB(255, 70, 70) },
        EspTextColorPicker = { key = "EspTextColor", fallback = Color3.new(1, 1, 1) },
        EspTracerColorPicker = { key = "EspTracerColor", fallback = Color3.fromRGB(220, 220, 220) },
    }
    for optionId, bind in pairs(colorBindings) do
        local opt = Options[optionId]
        if opt then
            pcall(function()
                opt:SetValueRGB(toColor3(Config[bind.key], bind.fallback))
            end)
        end
    end

    -- Refresh the ability cache if the key filter changed.
    abilityCache.at = 0
    return true
end

loadProfile = function(name, silent)
    name = tostring(name or Config.ConfigProfile or "default")
    if name == "" then
        name = "default"
    end
    local data = loadConfigStore()
    if not data then
        setConfigStatus("Config load unavailable: executor has no readfile/isfile")
        return false
    end
    local profile = data.Profiles and data.Profiles[name]
    if not profile then
        setConfigStatus("No saved profile named '" .. name .. "'")
        if not silent then
            notify("No saved config profile: " .. name, 4)
        end
        return false
    end
    local ok = applyProfile(profile)
    if ok then
        Config.ConfigProfile = name
        local input = Library and Library.Options and Library.Options.ConfigProfileInput
        if input then
            pcall(function()
                input:SetValue(name)
            end)
        end
        lastSavedSignature = makeConfigSignature()
        setConfigStatus("Loaded profile '" .. name .. "'")
        if not silent then
            notify("Config loaded: " .. name, 3)
        end
    end
    return ok
end

deleteProfile = function(name)
    name = tostring(name or Config.ConfigProfile or "default")
    if name == "" then
        name = "default"
    end
    local data = loadConfigStore()
    if not data or not data.Profiles or not data.Profiles[name] then
        setConfigStatus("No saved profile named '" .. name .. "' to delete")
        return false
    end
    data.Profiles[name] = nil
    if data.LastProfile == name then
        data.LastProfile = "default"
    end
    if type(writefile) ~= "function" then
        return false
    end
    pcall(function()
        if type(makefolder) == "function" then
            makefolder(CONFIG_FOLDER)
        end
    end)
    local ok = pcall(writefile, CONFIG_FILE, HttpService:JSONEncode(data))
    if ok then
        setConfigStatus("Deleted profile '" .. name .. "'")
        notify("Config deleted: " .. name, 3)
    end
    return ok
end

resetDefaults = function()
    for k, v in pairs(DEFAULT_CONFIG) do
        if type(v) == "table" then
            Config[k] = copyTable(v)
        else
            Config[k] = v
        end
    end
    for k, v in pairs(DEFAULT_FEATURES) do
        Features[k] = v
    end
    for k in pairs(ALWAYS_ON_FEATURES) do
        Features[k] = true
    end
    Config.KillAuraBypass = true
    Config.ConfigProfile = "default"
    applyProfile({ Config = Config, Features = Features })
    setConfigStatus("Reset to defaults")
    notify("Config reset to defaults", 3)
end

Hub.SaveConfig = function(name)
    return saveProfile(name)
end
Hub.LoadConfig = function(name)
    return loadProfile(name)
end
Hub.DeleteConfig = function(name)
    return deleteProfile(name)
end
Hub.ResetConfig = resetDefaults
Hub.GetAbilities = getEquippedAbilities
Hub.DescribeAbilities = describeAbilities
Hub.ClearESP = clearEsp

-- ============================================================
-- Obsidian UI
-- ============================================================

local Window = Library:CreateWindow({
    Title = "Epileptic Hurts | Something Boss Fights v3.1",
    Footer = "Made By Epileptic Hurts | Obsidian",
    NotifySide = "Right",
})
WindowCreated = true

local MainTab = Window:AddTab("Main", "user")
local CombatTab = Window:AddTab("Combat", "settings")
local EspTab = Window:AddTab("ESP", "boxes")
local AbilityTab = Window:AddTab("Abilities", "settings")
local MoveTab = Window:AddTab("Movement", "boxes")
local AutoTab = Window:AddTab("Automation", "wrench")
local ConfigTab = Window:AddTab("Config", "wrench")
local InfoTab = Window:AddTab("Info", "user")

local SurvivalBox = MainTab:AddLeftGroupbox("Survival", "boxes")
local MainCombatBox = MainTab:AddRightGroupbox("Combat", "boxes")
local HitboxBox = CombatTab:AddLeftGroupbox("Damage & Hitbox", "boxes")
local AimBox = CombatTab:AddRightGroupbox("Aimbot & Kill Aura", "boxes")
local EspFilterBox = EspTab:AddLeftGroupbox("ESP Filters & Options", "boxes")
local EspVisualBox = EspTab:AddRightGroupbox("ESP Visuals & Colors", "boxes")
local AbilityBox = AbilityTab:AddLeftGroupbox("Auto Use Abilities", "boxes")
local AbilityInfoBox = AbilityTab:AddRightGroupbox("Ability Status", "boxes")
local MoveBox = MoveTab:AddLeftGroupbox("Speed & Fly", "boxes")
local RollBox = MoveTab:AddRightGroupbox("Roll & Cooldowns", "boxes")
local FarmBox = AutoTab:AddLeftGroupbox("Lobby & Auto Farm", "boxes")
local SecBox = AutoTab:AddRightGroupbox("Anticheat Status & Staff Scan", "boxes")
local ConfigBox = ConfigTab:AddLeftGroupbox("Config Profiles", "boxes")
local ConfigInfoBox = ConfigTab:AddRightGroupbox("Config Info", "boxes")
local InfoBox = InfoTab:AddLeftGroupbox("Epileptic Hurts Hub v3.1", "boxes")
local UtilityMenuBox = InfoTab:AddRightGroupbox("Utility & Menu", "boxes")

-- Main / Survival
SurvivalBox:AddToggle("Godmode", {
    Text = "Godmode (AC Bypass)",
    Default = false,
    Tooltip = "Silently drops Events.DamagePlayerClient reports and local Humanoid:TakeDamage on your character so boss hits never reach the server. No i-frame values touched.",
    Callback = function(v)
        Features.Godmode = v
    end,
})
SurvivalBox:AddToggle("InfStamina", {
    Text = "Infinite Stamina",
    Default = false,
    Tooltip = "Keeps Stamina at 100; game's own RollAndStamina loop syncs it normally.",
    Callback = function(v)
        Features.InfStamina = v
    end,
})
SurvivalBox:AddToggle("AutoParry", {
    Text = "Auto Parry (Deflect)",
    Default = false,
    Tooltip = "Automatically presses E (and holds when required) whenever the game opens a Deflect window.",
    Callback = function(v)
        Features.AutoParry = v
    end,
})
SurvivalBox:AddToggle("AutoPerfectParry", {
    Text = "Auto Perfect Parry",
    Default = false,
    Tooltip = "Faster exact-timing full-hold Deflect press; skips fake deception windows.",
    Callback = function(v)
        Features.AutoPerfectParry = v
    end,
})
SurvivalBox:AddToggle("AutoRoll", {
    Text = "Auto Roll",
    Default = false,
    Tooltip = "Automatically rolls with Q when the game allows it. Combine with Roll Extender.",
    Callback = function(v)
        Features.AutoRoll = v
    end,
})

-- Main / Combat quick toggles
MainCombatBox:AddToggle("AutoM1", {
    Text = "Auto M1",
    Default = false,
    Tooltip = "Continuously fires the real M1 input. Cooldown gating stays natural.",
    Callback = function(v)
        Features.AutoM1 = v
    end,
})
MainCombatBox:AddToggle("Buff", {
    Text = "Buff (Stats)",
    Default = false,
    Tooltip = "Scales local DMG/Defense/Shield/ENUsage and adds a capped speed boost. No ApplyBuff remote spam.",
    Callback = function(v)
        Features.Buff = v
        if not v then
            restoreBuffs()
        end
    end,
})
MainCombatBox:AddToggle("DamageMultiplier", {
    Text = "Damage Multiplier",
    Default = false,
    Tooltip = "Multiplies Character.DMGMultiplier by the slider value. Client-side, no remote calls.",
    Callback = function(v)
        Features.DamageMultiplier = v
    end,
})
MainCombatBox:AddToggle("KillAura", {
    Text = "Kill Aura (Real M1 Hitbox)",
    Default = false,
    Tooltip = "Faces the selected target in range and fires real M1 hits. Hit budget 0-1000 with bypass pacing.",
    Callback = function(v)
        Features.KillAura = v
        if v then
            Hub.Stats.KillAuraHits = 0
        end
    end,
})
MainCombatBox:AddToggle("Aimbot", {
    Text = "Aimbot (Raycast)",
    Default = false,
    Tooltip = "Raycast line-of-sight aim at nearest enemy; rotates camera and character.",
    Callback = function(v)
        Features.Aimbot = v
    end,
})

-- Combat sliders
HitboxBox:AddToggle("HitboxExtender", {
    Text = "Hitbox Extender (M1 + All Abilities)",
    Default = false,
    Tooltip = "Scales every player attack hitbox sent to Enemies. Modes: Multiplier slider 1-50x, fixed 50x, or fixed 500x (capped at the 2048 engine max). Local only, no extra remotes.",
    Callback = function(v)
        Features.HitboxExtender = v
        if not v then
            restoreHitboxes()
        end
    end,
})
HitboxBox:AddDropdown("HitboxModeDropdown", {
    Text = "Hitbox Mode",
    Values = { "Multiplier", "50x", "500x" },
    Default = "Multiplier",
    Tooltip = "Multiplier uses the slider (1-50x). 50x and 500x are fixed multipliers, clamped to Roblox's 2048-stud part limit.",
    Callback = function(v)
        Config.HitboxMode = v
    end,
})
HitboxBox:AddSlider("HitboxSize", {
    Text = "Hitbox Size Multiplier (Multiplier mode)",
    Default = 3,
    Min = 1,
    Max = 50,
    Rounding = 1,
    Suffix = "x",
    Callback = function(v)
        Config.HitboxSize = v
    end,
})
HitboxBox:AddSlider("DamageMultSlider", {
    Text = "Damage Multiplier",
    Default = 5,
    Min = 1,
    Max = 100,
    Rounding = 0,
    Suffix = "x",
    Callback = function(v)
        Config.DamageMultiplier = v
    end,
})
HitboxBox:AddSlider("BuffMultSlider", {
    Text = "Buff Multiplier",
    Default = 5,
    Min = 1,
    Max = 20,
    Rounding = 0,
    Suffix = "x",
    Callback = function(v)
        Config.BuffMultiplier = v
    end,
})
HitboxBox:AddLabel("Hitbox base sizes are saved once and restored when disabled. All attack hitboxes stay capped at the engine-safe 2048 stud limit.", true)

AimBox:AddToggle("AimbotFire", {
    Text = "Aimbot Auto Fire",
    Default = false,
    Tooltip = "Fires real M1 while raycast aimbot has a visible target. Paced.",
    Callback = function(v)
        Features.AimbotFire = v
    end,
})
AimBox:AddSlider("AimbotRange", {
    Text = "Aimbot Raycast Range",
    Default = 400,
    Min = 50,
    Max = 1000,
    Rounding = 0,
    Suffix = " studs",
    Callback = function(v)
        Config.AimbotRange = v
    end,
})
AimBox:AddSlider("KillAuraRange", {
    Text = "Kill Aura Range",
    Default = 35,
    Min = 10,
    Max = 150,
    Rounding = 0,
    Suffix = " studs",
    Callback = function(v)
        Config.KillAuraRange = v
    end,
})
AimBox:AddSlider("KillAuraDelay", {
    Text = "Kill Aura Hit Interval (bypass min 0.30s)",
    Default = 0.30,
    Min = 0.30,
    Max = 0.8,
    Rounding = 2,
    Suffix = "s",
    Callback = function(v)
        Config.KillAuraDelay = v
    end,
})
AimBox:AddSlider("KillAuraMaxHits", {
    Text = "Kill Aura Max Hits (0 = Unlimited)",
    Default = 0,
    Min = 0,
    Max = 1000,
    Rounding = 0,
    Suffix = " hits",
    Callback = function(v)
        Config.KillAuraMaxHits = math.floor(v)
    end,
})
AimBox:AddLabel("Bypass pacing is always on: every Kill Aura hit waits >= 0.30s + random jitter so DamageEnemy is never spammed.", true)
AimBox:AddDropdown("KillAuraPriorityDropdown", {
    Text = "Kill Aura Target Priority",
    Values = { "Nearest", "Lowest HP" },
    Default = "Nearest",
    Callback = function(v)
        Config.KillAuraPriority = v
    end,
})
AimBox:AddSlider("M1DelaySlider", {
    Text = "Auto M1 Interval (min 0.30s)",
    Default = 0.30,
    Min = 0.30,
    Max = 0.8,
    Rounding = 2,
    Suffix = "s",
    Callback = function(v)
        Config.M1Delay = v
    end,
})
KillAuraLabel = AimBox:AddLabel("Kill Aura hits: 0", true)

-- ESP
EspFilterBox:AddToggle("ESP", {
    Text = "ESP Master Switch",
    Default = false,
    Tooltip = "Draws customizable ESP for players and the boss using the executor Drawing API.",
    Callback = function(v)
        Features.ESP = v
    end,
})
EspFilterBox:AddToggle("EspPlayers", {
    Text = "Players ESP",
    Default = true,
    Callback = function(v)
        Features.EspPlayers = v
    end,
})
EspFilterBox:AddToggle("EspBoss", {
    Text = "Boss ESP",
    Default = true,
    Callback = function(v)
        Features.EspBoss = v
    end,
})
EspFilterBox:AddToggle("EspTeamCheck", {
    Text = "Team Check (skip teammates)",
    Default = false,
    Callback = function(v)
        Features.EspTeamCheck = v
    end,
})
EspFilterBox:AddSlider("EspMaxDistance", {
    Text = "ESP Max Distance",
    Default = 1000,
    Min = 50,
    Max = 5000,
    Rounding = 0,
    Suffix = " studs",
    Callback = function(v)
        Config.EspMaxDistance = v
    end,
})

EspVisualBox:AddToggle("EspBoxes", {
    Text = "Boxes",
    Default = true,
    Callback = function(v)
        Features.EspBoxes = v
    end,
})
EspVisualBox:AddToggle("EspNames", {
    Text = "Names",
    Default = true,
    Callback = function(v)
        Features.EspNames = v
    end,
})
EspVisualBox:AddToggle("EspHealth", {
    Text = "Health Bars",
    Default = true,
    Callback = function(v)
        Features.EspHealth = v
    end,
})
EspVisualBox:AddToggle("EspDistance", {
    Text = "Distance + HP Text",
    Default = true,
    Callback = function(v)
        Features.EspDistance = v
    end,
})
EspVisualBox:AddToggle("EspTracers", {
    Text = "Tracers",
    Default = false,
    Callback = function(v)
        Features.EspTracers = v
    end,
})
EspVisualBox:AddSlider("EspBoxThickness", {
    Text = "Box / Tracer Thickness",
    Default = 2,
    Min = 1,
    Max = 8,
    Rounding = 0,
    Suffix = "px",
    Callback = function(v)
        Config.EspBoxThickness = v
    end,
})
EspVisualBox:AddSlider("EspTextSize", {
    Text = "Text Size",
    Default = 16,
    Min = 8,
    Max = 36,
    Rounding = 0,
    Suffix = "px",
    Callback = function(v)
        Config.EspTextSize = v
    end,
})
EspVisualBox:AddSlider("EspTransparency", {
    Text = "ESP Transparency",
    Default = 0.15,
    Min = 0,
    Max = 0.9,
    Rounding = 2,
    Callback = function(v)
        Config.EspTransparency = v
    end,
})
EspVisualBox:AddLabel("Player ESP Color"):AddColorPicker("EspPlayerColorPicker", {
    Default = toColor3(Config.EspPlayerColor, Color3.fromRGB(50, 170, 255)),
    Title = "Player ESP Color",
    Transparency = 0.2,
    Callback = function(c)
        Config.EspPlayerColor = fromColor3(c)
    end,
})
EspVisualBox:AddLabel("Boss ESP Color"):AddColorPicker("EspBossColorPicker", {
    Default = toColor3(Config.EspBossColor, Color3.fromRGB(255, 70, 70)),
    Title = "Boss ESP Color",
    Transparency = 0.2,
    Callback = function(c)
        Config.EspBossColor = fromColor3(c)
    end,
})
EspVisualBox:AddLabel("Text Color"):AddColorPicker("EspTextColorPicker", {
    Default = toColor3(Config.EspTextColor, Color3.new(1, 1, 1)),
    Title = "ESP Text Color",
    Transparency = 0.2,
    Callback = function(c)
        Config.EspTextColor = fromColor3(c)
    end,
})
EspVisualBox:AddLabel("Tracer Color"):AddColorPicker("EspTracerColorPicker", {
    Default = toColor3(Config.EspTracerColor, Color3.fromRGB(220, 220, 220)),
    Title = "ESP Tracer Color",
    Transparency = 0.2,
    Callback = function(c)
        Config.EspTracerColor = fromColor3(c)
    end,
})

-- Abilities
AbilityBox:AddToggle("UseAbilities", {
    Text = "Auto Use Abilities",
    Default = false,
    Tooltip = "Automatically presses your current class's equipped ability keys when their cooldowns are ready.",
    Callback = function(v)
        Features.UseAbilities = v
    end,
})
AbilityBox:AddToggle("AbilityCombatOnly", {
    Text = "Only Use In Combat (enemy nearby)",
    Default = true,
    Tooltip = "Only triggers abilities while a boss enemy is within Ability Range.",
    Callback = function(v)
        Features.AbilityCombatOnly = v
    end,
})
AbilityBox:AddToggle("AbilityRespectUniversal", {
    Text = "Respect Universal Cooldown",
    Default = true,
    Tooltip = "Waits for the game's UniversalCooldown flag to clear before firing the next ability. Recommended for anticheat safety.",
    Callback = function(v)
        Features.AbilityRespectUniversal = v
    end,
})
AbilityBox:AddSlider("AbilityInterval", {
    Text = "Ability Press Interval",
    Default = 0.6,
    Min = 0.2,
    Max = 5,
    Rounding = 2,
    Suffix = "s",
    Callback = function(v)
        Config.AbilityInterval = v
    end,
})
AbilityBox:AddSlider("AbilityRange", {
    Text = "Ability Combat Range",
    Default = 120,
    Min = 10,
    Max = 2000,
    Rounding = 0,
    Suffix = " studs",
    Callback = function(v)
        Config.AbilityRange = v
    end,
})
AbilityBox:AddInput("AbilityKeysInput", {
    Text = "Ability Keys To Auto Press",
    Default = "1,2,3,4,5,6,7,8,9,Z,X,C,V,F,R",
    Placeholder = "1,2,3,Z,X,C,V,F,R",
    Finished = true,
    ClearTextOnFocus = false,
    Callback = function(v)
        Config.AbilityKeys = tostring(v or "")
        abilityCache.at = 0
    end,
})
AbilityBox:AddLabel("Only keys that map to a real equipped ability for your current class/weapon are pressed. Cooldowns are checked from PlayerStats.", true)
AbilityInfoBox:AddLabel("Current class abilities update below. The auto loop fires at most ONE ready ability per interval (global throttle) and never spams through UniversalCooldown while 'Respect Universal Cooldown' is on.", true)
AbilityStatusLabel = AbilityInfoBox:AddLabel("Current class abilities: waiting...", true)

-- Movement
MoveBox:AddToggle("Speed", {
    Text = "Speed Walk",
    Default = false,
    Tooltip = "Sets WalkSpeed. Capped at 180 studs/s to stay under the 60 studs/0.3s check.",
    Callback = function(v)
        Features.Speed = v
    end,
})
MoveBox:AddSlider("WalkSpeedSlider", {
    Text = "Walk Speed",
    Default = 80,
    Min = 16,
    Max = 180,
    Rounding = 0,
    Suffix = " studs/s",
    Callback = function(v)
        Config.WalkSpeed = v
    end,
})
MoveBox:AddToggle("Fly", {
    Text = "Fly (Velocity, Adonis-safe)",
    Default = false,
    Tooltip = "WASD to move, Space up, LeftCtrl down. Velocity-based, capped at 170 studs/s.",
    Callback = function(v)
        Features.Fly = v
    end,
})
MoveBox:AddSlider("FlySpeedSlider", {
    Text = "Fly Speed",
    Default = 80,
    Min = 20,
    Max = 170,
    Rounding = 0,
    Suffix = " studs/s",
    Callback = function(v)
        Config.FlySpeed = v
    end,
})

RollBox:AddSlider("RollDistanceSlider", {
    Text = "Roll Distance Extender (1x = vanilla)",
    Default = 1,
    Min = 1,
    Max = 3,
    Rounding = 2,
    Suffix = "x",
    Callback = function(v)
        Config.RollDistance = v
    end,
})
RollBox:AddLabel("Roll speed is internally capped at 180 studs/s (under 60 studs / 0.3s).", true)
RollBox:AddSlider("RollDelaySlider", {
    Text = "Auto Roll Interval (game gate is ~1.0s)",
    Default = 1.05,
    Min = 1.0,
    Max = 3.00,
    Rounding = 2,
    Suffix = "s",
    Callback = function(v)
        Config.RollDelay = v
    end,
})
RollBox:AddToggle("NoCooldowns", {
    Text = "No Cooldowns (Abilities)",
    Default = false,
    Tooltip = "Clears client UnderCooldown/UniversalCooldown flags. Shared M1 gate paces attacks to avoid remote spam kicks.",
    Callback = function(v)
        Features.NoCooldowns = v
    end,
})
RollBox:AddLabel("No Cooldowns keeps server cooldown-safe pacing on auto M1/Kill Aura.", true)

-- Automation
FarmBox:AddToggle("AutoReady", {
    Text = "Auto Ready Up",
    Default = false,
    Tooltip = "Fires ToggleReady(true) once per intermission while waiting in the lobby.",
    Callback = function(v)
        Features.AutoReady = v
    end,
})
FarmBox:AddToggle("AutoRetry", {
    Text = "Auto Retry",
    Default = false,
    Tooltip = "Fires RetryEntry once when the result screen appears (1.1s after the event).",
    Callback = function(v)
        Features.AutoRetry = v
        if v and resultOnScreen() then
            task.delay(0.2, function()
                hideThread()
                doRetry()
            end)
        end
    end,
})
FarmBox:AddToggle("AutoFarm", {
    Text = "Auto Farm Selected Boss",
    Default = false,
    Tooltip = "Auto ready + auto retry + auto attack for the selected boss. Boss selection itself is done in the lobby.",
    Callback = function(v)
        Features.AutoFarm = v
        if v and resultOnScreen() then
            task.delay(0.2, function()
                hideThread()
                doRetry()
            end)
        end
    end,
})
FarmBox:AddDropdown("FarmBossDropdown", {
    Text = "Boss To Farm",
    Values = bossList,
    Default = Config.FarmBoss,
    Searchable = true,
    Tooltip = "Choose the boss you are farming (or Any Boss). Auto Farm only acts while the current match boss matches.",
    Callback = function(v)
        Config.FarmBoss = v
        farmWarnedBoss = nil
    end,
})
FarmBox:AddSlider("FarmOrbitRadiusSlider", {
    Text = "Auto Farm Orbit Radius",
    Default = 9,
    Min = 4,
    Max = 20,
    Rounding = 0,
    Suffix = " studs",
    Callback = function(v)
        Config.FarmOrbitRadius = v
    end,
})
FarmBox:AddSlider("FarmAttackRangeSlider", {
    Text = "Auto Farm Attack Range",
    Default = 14,
    Min = 6,
    Max = 40,
    Rounding = 0,
    Suffix = " studs",
    Callback = function(v)
        Config.FarmAttackRange = v
    end,
})
FarmBox:AddLabel("Select the boss to farm above. Auto Farm readies, retries, orbits the boss with native Humanoid movement and attacks in range with real M1s. Pair with Auto Use Abilities and Kill Aura for faster clears.", true)

SecBox:AddLabel("Anticheat bypass: ALWAYS ON", true)
SecBox:AddLabel("All Modules.Anticheat Events.Flag calls are swallowed and replaced with bare clean heartbeats at the exact original cadence (0.25s + 2 x 0.9s + 7.5s, forever). No _G.f/_G.e/_G.g writes, no teleports.", true)
SecBox:AddLabel("Adonis/Kronos remote block: ALWAYS ON", true)
SecBox:AddLabel("Sethiddenstack stealth: ALWAYS ON (applied to every hub loop when supported)", true)
SecBox:AddDivider()
SecBox:AddButton({
    Text = "Scan Staff / Mods / Owners Now",
    Func = function()
        task.spawn(function()
            hideThread()
            local ok, found = pcall(scanStaff)
            if ok and type(found) == "table" then
                Hub.Staff = found
                if StaffLabel then
                    local text = #found == 0 and "Staff scan: none found (checked group ranks + player attributes)"
                        or ("Staff/Mods/Owners: " .. table.concat(found, " | "))
                    StaffLabel:SetText(text)
                end
                notify(#found == 0 and "Staff scan: none found" or ("Staff scan: " .. #found .. " flagged"), 5)
            end
        end)
    end,
})
StaffLabel = SecBox:AddLabel("Staff scan: waiting...", true)

-- Config
ConfigBox:AddInput("ConfigProfileInput", {
    Text = "Profile Name",
    Default = "default",
    Placeholder = "default",
    Finished = true,
    ClearTextOnFocus = false,
    Callback = function(v)
        local name = tostring(v or ""):gsub("%s+", "_")
        if name == "" then
            name = "default"
        end
        Config.ConfigProfile = name
    end,
})
ConfigBox:AddToggle("AutoSaveConfig", {
    Text = "Auto Save Changes",
    Default = true,
    Tooltip = "Automatically writes the active profile to workspace/" .. CONFIG_FILE .. " when settings change.",
    Callback = function(v)
        Config.AutoSaveConfig = v
    end,
})
ConfigBox:AddToggle("AutoLoadConfig", {
    Text = "Auto Load Last Profile On Execute",
    Default = true,
    Tooltip = "Loads the last saved profile automatically when the script is executed again.",
    Callback = function(v)
        Config.AutoLoadConfig = v
    end,
})
ConfigBox:AddButton({
    Text = "Save Config Profile",
    Func = function()
        saveProfile(Config.ConfigProfile)
    end,
})
ConfigBox:AddButton({
    Text = "Load Config Profile",
    Func = function()
        loadProfile(Config.ConfigProfile)
    end,
})
ConfigBox:AddButton({
    Text = "Delete Config Profile",
    Func = function()
        deleteProfile(Config.ConfigProfile)
    end,
})
ConfigBox:AddButton({
    Text = "Reset To Defaults",
    Func = function()
        resetDefaults()
    end,
})
ConfigStatusLabel = ConfigBox:AddLabel("Config: ready", true)

ConfigInfoBox:AddLabel("Configs save every slider, toggle, dropdown, input and ESP color into a named profile at workspace/" .. CONFIG_FILE .. ". Change the Profile Name, hit Save Config Profile, and load it any time. Auto Save writes changes within a few seconds; Auto Load applies your last profile on execute.", true)
ConfigInfoBox:AddLabel("Use one profile per boss/class or keep a single 'default' profile. Reset To Defaults restores the original settings and saves the current profile when Auto Save is on.", true)

-- Info + Utility
InfoBox:AddLabel("Made By Epileptic Hurts | v3.1.0", true)
InfoBox:AddDivider()
InfoBox:AddLabel("AC bypass (always on): every Anticheat Events.Flag call is swallowed; bare clean heartbeats spoofed at the exact cadence (0.25s + 2 x 0.9s + 7.5s, forever); no _G.f/_G.e/_G.g writes; no teleports; all movement capped under 60 studs/0.3s.", true)
InfoBox:AddLabel("Hitbox Extender wraps GameServices.ConvertToHitbox for M1 + all abilities with Multiplier (1-50x), 50x, and 500x modes; originals restored on disable.", true)
InfoBox:AddLabel("Kill Aura uses real M1 inputs with a 0-1000 hit budget, Nearest/Lowest HP priority and always-on bypass pacing (>= 0.30s + jitter). All M1 sources share the same 0.30s gate.", true)
InfoBox:AddLabel("ESP draws boxes, names, health bars, distance/HP and tracers for players and bosses with full color/size/distance/team customization.", true)
InfoBox:AddLabel("Auto Use Abilities reads your current class/weapon ability keys and presses at most one ready ability per interval when its cooldown flags and UniversalCooldown are clear.", true)
InfoBox:AddLabel("Auto Parry hooks Normal.Deflection and fires one real E press per real window (never E2; fake p8=3 windows skipped).", true)
InfoBox:AddLabel("Auto Farm uses native Humanoid:MoveTo orbit with no teleports or extra movers, plus auto ready/retry and real M1 attacks.", true)
InfoBox:AddLabel("Godmode drops Events.DamagePlayerClient reports and local Humanoid:TakeDamage; no i-frame stat changes. Buff restores saved stats when toggled off.", true)
InfoBox:AddDivider()
BossInfoLabel = InfoBox:AddLabel("Match info: waiting...", true)
StatsLabel = InfoBox:AddLabel("Stats: waiting...", true)

UtilityMenuBox:AddToggle("AntiAFK", {
    Text = "Anti-AFK (Prevent Idle Kick)",
    Default = false,
    Tooltip = "When Roblox fires the idle warning, simulates a harmless right-click to reset the idle timer.",
    Callback = function(v)
        Features.AntiAFK = v
    end,
})
UtilityMenuBox:AddToggle("FpsBoost", {
    Text = "FPS Boost (Disable Particles/Shadows)",
    Default = false,
    Tooltip = "Disables particle emitters, smoke, fire, sparks, trails, beams and GlobalShadows while on; restores originals when off.",
    Callback = function(v)
        Features.FpsBoost = v
    end,
})
UtilityMenuBox:AddToggle("AntiKnockback", {
    Text = "Anti-Knockback (Velocity Guard)",
    Default = false,
    Tooltip = "Clamps your velocity to 185 studs/s so boss knockback cannot push you past the 60 studs/0.3s anticheat limit.",
    Callback = function(v)
        Features.AntiKnockback = v
    end,
})
UtilityMenuBox:AddToggle("RenderHitboxes", {
    Text = "Show Game Hitboxes",
    Default = false,
    Tooltip = "Turns on MainValues.DisplayHitbox so the game renders attack hitboxes; restores original setting when off.",
    Callback = function(v)
        Features.RenderHitboxes = v
    end,
})
UtilityMenuBox:AddToggle("Fullbright", {
    Text = "Fullbright (Night Vision)",
    Default = false,
    Tooltip = "Client-only lighting override: brightens dark arenas and removes fog while on; restores original lighting when off/unloaded.",
    Callback = function(v)
        Features.Fullbright = v
    end,
})
UtilityMenuBox:AddSlider("FullbrightBrightnessSlider", {
    Text = "Fullbright Brightness",
    Default = 2,
    Min = 0.5,
    Max = 5,
    Rounding = 1,
    Callback = function(v)
        Config.FullbrightBrightness = v
    end,
})
UtilityMenuBox:AddButton({
    Text = "Unload Hub",
    Func = function()
        Library:Unload()
    end,
    Tooltip = "Stops all loops, restores stats, closes ESP drawings, removes UI.",
})
UtilityMenuBox:AddLabel("Menu bind")
    :AddKeyPicker("MenuKeybind", { Default = "RightShift", NoUI = true, Text = "Menu keybind" })
Library.ToggleKeybind = Library.Options.MenuKeybind

-- ============================================================
-- Startup config load + status loops
-- ============================================================

local startupStore = loadConfigStore()
if startupStore and type(startupStore.Profiles) == "table" then
    local startupName = startupStore.LastProfile
    if type(startupName) ~= "string" or startupName == "" then
        startupName = Config.ConfigProfile or "default"
    end
    local startupProfile = startupStore.Profiles[startupName]
    if type(startupProfile) == "table" then
        local allowLoad = true
        if type(startupProfile.Config) == "table" and startupProfile.Config.AutoLoadConfig == false then
            allowLoad = false
        end
        if allowLoad then
            Config.ConfigProfile = startupName
            applyProfile(startupProfile)
            lastSavedSignature = makeConfigSignature()
            local input = Library.Options and Library.Options.ConfigProfileInput
            if input then
                pcall(function()
                    input:SetValue(startupName)
                end)
            end
            setConfigStatus("Auto-loaded profile '" .. startupName .. "'")
        else
            setConfigStatus("Auto-load disabled; using defaults")
        end
    else
        lastSavedSignature = makeConfigSignature()
    end
else
    lastSavedSignature = makeConfigSignature()
end

task.spawn(function()
    hideThread()
    local lastAutoSave = os.clock()
    while not Unloaded do
        task.wait(2)
        if Config.AutoSaveConfig and os.clock() - lastAutoSave >= 8 then
            lastAutoSave = os.clock()
            if lastSavedSignature ~= makeConfigSignature() then
                pcall(function()
                    saveProfile(Config.ConfigProfile or "default", true)
                end)
            end
        end
    end
end)

task.spawn(function()
    hideThread()
    local lastDealt = nil
    local lastDealtAt = os.clock()
    local dps = 0
    while not Unloaded do
        task.wait(0.5)
        local now = os.clock()
        local elapsed = now - lastDealtAt
        lastDealtAt = now
        local pd = nil
        local dm = ReplicatedStorage:FindFirstChild("DataInMatch")
        if dm then
            pd = dm:FindFirstChild(tostring(LocalPlayer.UserId))
        end
        local totalDealt = 0
        if pd then
            local dmg = pd:FindFirstChild("DamageDealt")
            if dmg and typeof(dmg.Value) == "number" then
                totalDealt = dmg.Value
            end
        end
        if lastDealt then
            local inst = math.max(0, (totalDealt - lastDealt) / math.max(0.05, elapsed))
            dps = dps * 0.5 + inst * 0.5
        end
        lastDealt = totalDealt

        -- Kill Aura label
        if KillAuraLabel then
            local maxHits = math.clamp(math.floor(tonumber(Config.KillAuraMaxHits) or 0), 0, 1000)
            local budget = maxHits == 0 and "Unlimited" or ("/" .. maxHits)
            local text = string.format(
                "Kill Aura hits: %d %s | Pacing: Bypass (0.30s+) | Priority: %s",
                Hub.Stats.KillAuraHits,
                budget,
                tostring(Config.KillAuraPriority or "Nearest")
            )
            pcall(function()
                KillAuraLabel:SetText(text)
            end)
        end

        -- Ability status label
        if AbilityStatusLabel then
            local okDesc, desc = pcall(describeAbilities)
            if okDesc then
                pcall(function()
                    AbilityStatusLabel:SetText(desc)
                end)
            end
        end

        -- Match / boss HUD
        if BossInfoLabel then
            local parts = {}
            local ch, hum = aliveCharacter()
            local class = getClassName(ch) or "none"
            local hpText = hum and string.format("%d/%d", math.ceil(hum.Health), math.ceil(hum.MaxHealth)) or "dead/none"
            local lives = pd and pd:FindFirstChild("Lives")
            local livesVal = lives and tostring(lives.Value) or "?"
            local ln = string.format("%d", math.floor(totalDealt + 0.5))
            table.insert(parts, string.format("HP %s | Class %s | Lives %s | DPS %d | Damage %s", hpText, class, livesVal, math.floor(dps + 0.5), ln))
            local bossParts = {}
            local gameFolder = Workspace:FindFirstChild("Game")
            local enemiesFolder = gameFolder and gameFolder:FindFirstChild("Enemies")
            if enemiesFolder then
                for _, enemy in ipairs(enemiesFolder:GetChildren()) do
                    if enemy:IsA("Model") then
                        local ehum = enemy:FindFirstChildOfClass("Humanoid")
                        if ehum and ehum.Health > 0 then
                            table.insert(bossParts, string.format("%s %d/%d", enemy.Name, math.ceil(ehum.Health), math.ceil(ehum.MaxHealth)))
                        end
                    end
                end
            end
            local timer = "?"
            if MainValues then
                local ts = MainValues:FindFirstChild("TimeStarted")
                if ts and typeof(ts.Value) == "number" and ts.Value > 0 then
                    local secs = math.max(0, math.floor(os.time() - ts.Value))
                    if secs > 3600 then
                        secs = math.max(0, math.floor(workspace:GetServerTimeNow() - ts.Value))
                    end
                    timer = string.format("%02d:%02d", math.floor(secs / 60), secs % 60)
                end
            end
            local bossText = #bossParts > 0 and table.concat(bossParts, ", ") or "none"
            table.insert(parts, string.format("Boss: %s | Selected: %s | Time %s", bossText, tostring(currentBoss() or "?"), timer))
            pcall(function()
                BossInfoLabel:SetText(table.concat(parts, "\n"))
            end)
        end

        if StatsLabel then
            local text = string.format(
                "v%s | Flag sent %d / blocked %d | M1 %d | KA hits %d | Abilities %d | ESP %d | Staff %d",
                Hub.Version,
                Hub.Stats.FlagsSent,
                Hub.Stats.FlagsBlocked,
                Hub.Stats.M1Fired,
                Hub.Stats.KillAuraHits,
                Hub.Stats.AbilitiesUsed,
                Hub.Stats.EspEntities,
                #Hub.Staff
            )
            pcall(function()
                StatsLabel:SetText(text)
            end)
        end
    end
end)

Library:OnUnload(function()
    -- Save pending config changes before we reset Features.
    if Config.AutoSaveConfig and lastSavedSignature ~= makeConfigSignature() then
        pcall(function()
            saveProfile(Config.ConfigProfile or "default", true)
        end)
    end
    Unloaded = true
    for key, val in pairs(Features) do
        if type(val) == "boolean" then
            Features[key] = false
        end
    end
    restoreBuffs()
    restoreDamage()
    restoreSpeed()
    restoreHitboxes()
    stopFly()
    stopFarmOrbit()
    restoreFullbright()
    pcall(function()
        RunService:UnbindFromRenderStep(espBindName)
    end)
    pcall(function()
        RunService:UnbindFromRenderStep("EH_AimCamera")
    end)
    if espConnection then
        pcall(function()
            espConnection:Disconnect()
        end)
        espConnection = nil
    end
    pcall(clearEsp)
    if antiAfkConnection then
        pcall(function()
            antiAfkConnection:Disconnect()
        end)
    end
    pcall(restoreFpsBoost)
    if displayHitboxApplied and displayHitboxOriginal ~= nil then
        local mv = ReplicatedStorage:FindFirstChild("MainValues")
        local dh = mv and mv:FindFirstChild("DisplayHitbox")
        if dh then
            pcall(function()
                dh.Value = displayHitboxOriginal
            end)
        end
    end
    if getgenv and getgenv().EpilepticHurtsHub == Hub then
        getgenv().EpilepticHurtsHub = nil
    end
end)

Library:Notify("Epileptic Hurts v3.1 loaded. RightShift opens the menu.", 5)
