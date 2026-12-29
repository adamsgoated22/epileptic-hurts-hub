-- Made By Epileptic Hurts
-- Something Boss Fights Hub v2 | Obsidian UI
-- Features: Infinite Stamina, Auto Parry, Auto Perfect Parry, Godmode, Buff, Damage Multiplier,
-- Auto M1, Auto Roll + Roll Extender, Hitbox Extender (M1 + all abilities), AimBot Raycast,
-- Kill Aura, Speed, Fly, No Cooldowns, Auto Ready, Auto Retry, Auto Farm, Staff/Mod/Owner scan,
-- Block Anticheat (clean heartbeat spoof), Adonis remote block, Sethiddenstack stealth.
--
-- Client Modules.Anticheat is neutralized without killing the Events.Flag proof-of-life:
-- its Flag calls are blocked and replaced with bare clean heartbeats at the exact original
-- cadence (2 x 0.9s + 1 x 7.5s). No _G.f/_G.e/_G.g writes. No teleports.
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
    BlockAnticheat = true,
    BlockAdonis = true,
    Stealth = true,
}
local Config = {
    BuffMultiplier = 5,
    DamageMultiplier = 5,
    HitboxSize = 3,
    RollDistance = 1,
    RollDelay = 1.05,
    M1Delay = 0.15,
    AimbotRange = 400,
    KillAuraRange = 35,
    KillAuraDelay = 0.15,
    WalkSpeed = 80,
    FlySpeed = 80,
    FarmBoss = "",
    FarmOrbitRadius = 9,
}
local Unloaded = false
local WindowCreated = false
local StaffLabel = nil

local Hub = {
    Version = "2.2.0",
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
    if not Features.Stealth then
        return
    end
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
local allowCleanFlag = false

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

        if self == Events.Flag and method == "FireServer" and Features.BlockAnticheat then
            if allowCleanFlag then
                allowCleanFlag = false
                return oldNamecall(self, ...)
            end
            return nil
        end

        if Features.BlockAdonis and (method == "FireServer" or method == "InvokeServer") and typeof(self) == "Instance" then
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
-- Original Anticheat Flag calls are swallowed while BlockAnticheat is on.
local function sendCleanFlag()
    if not Hub.NamecallHooked or not Features.BlockAnticheat then
        return
    end
    allowCleanFlag = true
    local ok = pcall(function()
        Events.Flag:FireServer()
    end)
    if not ok then
        allowCleanFlag = false
    end
end

task.spawn(function()
    hideThread()
    -- Exact cadence of Modules.Anticheat:
    --   two loops fire Flag every 0.9s, the main loop fires Flag every 75 * 0.1s (7.5s).
    local periods = { 0.9, 0.9, 7.5 }
    local acc = { 0, 0, 0 }
    while not Unloaded do
        local dt = task.wait(0.02)
        if Features.BlockAnticheat and Hub.NamecallHooked then
            for i = 1, #periods do
                acc[i] += dt
                if acc[i] >= periods[i] then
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
    -- With No Cooldowns the client gate is cleared; still keep M1 at natural speed
    -- (the fastest normal M1 gate is 0.3s) so no extra remote traffic is generated.
    local minGap = Features.NoCooldowns and 0.30 or 0.05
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

local function getTarget(maxDist, needLOS)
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
    local best, bestPart, bestDist = nil, nil, maxDist or 300

    for _, enemy in ipairs(enemiesFolder:GetChildren()) do
        local hum = enemy:FindFirstChildOfClass("Humanoid")
        if hum and hum.Health > 0 then
            local part = enemy.PrimaryPart or enemy:FindFirstChild("HumanoidRootPart") or enemy:FindFirstChild("Head")
            if part and part:IsA("BasePart") then
                local dist = (part.Position - hrp.Position).Magnitude
                if dist <= bestDist then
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
                        best = enemy
                        bestPart = part
                        bestDist = dist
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
                    if fireAccum >= 0.12 then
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

task.spawn(function()
    hideThread()
    local accum = 0
    while not Unloaded do
        local dt = task.wait(0.03)
        if Features.KillAura then
            local target = getTarget(tonumber(Config.KillAuraRange) or 35, false)
            if target then
                local ch = aliveCharacter()
                if ch then
                    faceTarget(ch, target.part)
                end
                accum += dt
                local delay = math.max(0.08, tonumber(Config.KillAuraDelay) or 0.15)
                if accum >= delay and fireM1() then
                    accum = 0
                end
            else
                accum = 0
            end
        else
            accum = 0
        end
    end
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
                    local horiz = Vector3.new(hrp.Position.X - bossPos.X, 0, hrp.Position.Z - bossPos.Z).Magnitude
                    local vert = math.abs(hrp.Position.Y - bossPos.Y)
                    if horiz <= 14 and vert <= 15 then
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
                local mult = math.clamp(tonumber(Config.HitboxSize) or 1, 1, 15)
                if mult > 1.001 then
                    pcall(function()
                        local base = hitboxBase[self]
                        if not base then
                            base = self.Size
                            hitboxBase[self] = base
                        end
                        self.Size = base * mult
                    end)
                end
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
-- Obsidian UI
-- ============================================================

local Window = Library:CreateWindow({
    Title = "Epileptic Hurts | Something Boss Fights v2",
    Footer = "Made By Epileptic Hurts | Obsidian",
    NotifySide = "Right",
})
WindowCreated = true

local MainTab = Window:AddTab("Main", "user")
local CombatTab = Window:AddTab("Combat", "settings")
local MoveTab = Window:AddTab("Movement", "boxes")
local AutoTab = Window:AddTab("Automation", "wrench")
local InfoTab = Window:AddTab("Info", "user")

local SurvivalBox = MainTab:AddLeftGroupbox("Survival", "boxes")
local MainCombatBox = MainTab:AddRightGroupbox("Combat", "boxes")
local HitboxBox = CombatTab:AddLeftGroupbox("Damage & Hitbox", "boxes")
local AimBox = CombatTab:AddRightGroupbox("Aimbot & Kill Aura", "boxes")
local MoveBox = MoveTab:AddLeftGroupbox("Speed & Fly", "boxes")
local RollBox = MoveTab:AddRightGroupbox("Roll & Cooldowns", "boxes")
local FarmBox = AutoTab:AddLeftGroupbox("Lobby & Auto Farm", "boxes")
local SecBox = AutoTab:AddRightGroupbox("Anticheat & Staff Scan", "boxes")
local InfoBox = InfoTab:AddLeftGroupbox("Epileptic Hurts Hub v2", "boxes")
local MenuBox = InfoTab:AddRightGroupbox("Menu", "boxes")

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
    Tooltip = "Faces the nearest enemy in range and fires real M1 hits. No direct DamageEnemy spam.",
    Callback = function(v)
        Features.KillAura = v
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
    Tooltip = "Scales every player attack hitbox sent to Enemies. Local only, no extra remotes.",
    Callback = function(v)
        Features.HitboxExtender = v
        if not v then
            restoreHitboxes()
        end
    end,
})
HitboxBox:AddSlider("HitboxSize", {
    Text = "Hitbox Size Multiplier",
    Default = 3,
    Min = 1,
    Max = 15,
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
HitboxBox:AddSlider("RollDistanceSlider", {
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
HitboxBox:AddLabel("Roll speed is internally capped at 180 studs/s (under 60 studs / 0.3s). Slider scales the real roll body velocity.", true)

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
    Text = "Kill Aura Hit Interval",
    Default = 0.15,
    Min = 0.08,
    Max = 0.6,
    Rounding = 2,
    Suffix = "s",
    Callback = function(v)
        Config.KillAuraDelay = v
    end,
})
AimBox:AddSlider("M1DelaySlider", {
    Text = "Auto M1 Interval",
    Default = 0.15,
    Min = 0.05,
    Max = 0.5,
    Rounding = 2,
    Suffix = "s",
    Callback = function(v)
        Config.M1Delay = v
    end,
})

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
FarmBox:AddLabel("Select the boss to farm above. Auto Farm readies, retries, orbits the boss with native Humanoid movement and attacks in range with real M1s. Match servers take their boss from the lobby, so Auto Farm fights whenever the current match matches your pick (or Any Boss).", true)

SecBox:AddToggle("BlockAnticheat", {
    Text = "Block Anticheat (Clean Heartbeats)",
    Default = true,
    Tooltip = "Blocks Modules.Anticheat Events.Flag calls and replaces them with bare clean heartbeats at the same cadence.",
    Callback = function(v)
        Features.BlockAnticheat = v
    end,
})
SecBox:AddToggle("BlockAdonis", {
    Text = "Bypass & Block Adonis",
    Default = true,
    Tooltip = "Blocks Adonis/Kronos client remotes and keeps movement velocity-capped with hidden stacks.",
    Callback = function(v)
        Features.BlockAdonis = v
    end,
})
SecBox:AddToggle("Stealth", {
    Text = "Sethiddenstack Stealth",
    Default = true,
    Tooltip = "Applies sethiddenstack('protect') to the hub's threads when the executor supports it.",
    Callback = function(v)
        Features.Stealth = v
    end,
})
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

-- Info
InfoBox:AddLabel("Made By Epileptic Hurts | v2.2.0", true)
InfoBox:AddDivider()
InfoBox:AddLabel("AC bypass: Anticheat Flag calls blocked + clean bare heartbeats spoofed at the original cadence (2 x 0.9s + 7.5s); no _G.f/_G.e/_G.g writes; no teleports; movement capped under 60 studs/0.3s.", true)
InfoBox:AddLabel("Auto Parry hooks Normal.Deflection and fires one real E press per real window (never E2, so holds complete; fake p8=3 windows skipped).", true)
InfoBox:AddLabel("Hitbox Extender wraps GameServices.ConvertToHitbox for every player attack (M1 + all abilities) sent to Enemies.", true)
InfoBox:AddLabel("Aimbot uses workspace raycasts for line-of-sight. Kill Aura and Auto Farm use real M1 inputs with no direct DamageEnemy remote spam.", true)
InfoBox:AddLabel("Auto Farm orbits the selected boss with native Humanoid:MoveTo (no teleports or extra movers) and attacks in range with real M1s.", true)
InfoBox:AddLabel("Godmode drops Events.DamagePlayerClient reports and local Humanoid:TakeDamage so boss hits never reach the server; no i-frame stat changes.", true)
InfoBox:AddLabel("Buff restores saved stats when toggled off. Sethiddenstack is applied to all hub loops when supported.", true)
InfoBox:AddLabel("Boss dropdown is the Auto Farm target filter; the Match server's SelectedBoss is server-owned and chosen in the lobby.", true)

MenuBox:AddButton({
    Text = "Unload Hub",
    Func = function()
        Library:Unload()
    end,
    Tooltip = "Stops all loops, restores stats, removes UI.",
})
MenuBox:AddLabel("Menu bind")
    :AddKeyPicker("MenuKeybind", { Default = "RightShift", NoUI = true, Text = "Menu keybind" })
Library.ToggleKeybind = Library.Options.MenuKeybind

Library:OnUnload(function()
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
    if getgenv and getgenv().EpilepticHurtsHub == Hub then
        getgenv().EpilepticHurtsHub = nil
    end
end)

Library:Notify("Epileptic Hurts v2 loaded. RightShift opens the menu.", 5)
