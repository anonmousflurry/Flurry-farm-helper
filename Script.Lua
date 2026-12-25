--// Flurry's Farmer (key system built in, single file)
--
-- WHO CAN USE IT
--  * Only the Roblox account named in WHITELIST. On any other account the file does nothing and shows nothing.
--  * Put this file in your executor's "autoexec" folder and it starts by itself when you join a game.
--    The key box shows up, and once a key has been accepted it is remembered and logs in on its own next time.
--
-- HOW KEYS WORK
--  * A key is 33 digits: 5 digits for the minutes it lasts (00000 = lifetime), 14 random digits,
--    and 14 check digits worked out from the rest. The file never contains a list of keys; it
--    only checks that a key's check digits are right.
--  * The first time a key is used on a device, the clock starts and the key is saved to that device
--    (in a small file in your executor's workspace folder). The time keeps going down while offline.
--  * A key's saved file can't be copied to another device: it is tied to the device ID.
--
-- TO MAKE NEW KEYS
--  Set MAKE_COUNT (how many) and MAKE_MINUTES (0 = lifetime, 60 = one hour) below, run the script,
--  and the keys print in the console. Then set MAKE_COUNT back to 0.
--  Do not change SALT after making keys, or every key stops working.
--  To switch off a key you gave out, put its 14 random digits (digits 6 to 19) in BLOCKED.

local SALT = "6b57d31fa7ec2eb9"
local MAKE_COUNT, MAKE_MINUTES = 0, 60
local BLOCKED = {}   -- e.g. BLOCKED = {["12345678901234"] = true}

local WHITELIST = "Anonymous_flurry"   -- only this Roblox account can use the script; anyone else gets nothing at all
if not game:IsLoaded() then game.Loaded:Wait() end
local _me = game:GetService("Players").LocalPlayer
if not _me or _me.Name:lower() ~= WHITELIST:lower() then return end

local function checkDigits(body)   -- the 14 check digits for the first 19 digits
    local a, b = 7, 11
    local s = body .. "|" .. SALT
    for i = 1, #s do
        local c = s:byte(i)
        a = (a * 131 + c) % 2147483647
        b = (b * 137 + c) % 2147483629
    end
    return string.format("%07d%07d", a % 10000000, b % 10000000)
end
local function keyInfo(k)   -- minutes the key lasts (0 = lifetime) if it is genuine, otherwise nil
    if #k ~= 33 or k:find("%D") then return nil end
    if k:sub(20) ~= checkDigits(k:sub(1, 19)) then return nil end
    if BLOCKED[k:sub(6, 19)] then return nil end
    return tonumber(k:sub(1, 5))
end
if MAKE_COUNT > 0 then
    local rng = Random.new()
    for _ = 1, MAKE_COUNT do
        local body = string.format("%05d", math.clamp(MAKE_MINUTES, 0, 99999))
        for _ = 1, 14 do body = body .. rng:NextInteger(0, 9) end
        print(body .. checkDigits(body))
    end
    warn("Those are your new keys. Set MAKE_COUNT back to 0.")
    return
end

local function hashKey(k)
    local a, b = 7, 11
    local s = k .. "|" .. SALT
    for i = 1, #s do
        local c = s:byte(i)
        a = (a * 131 + c) % 2147483647
        b = (b * 137 + c) % 2147483629
    end
    return a .. "-" .. b
end

local KEY_FILE = "FlurryKey.txt"

if not game:IsLoaded() then game.Loaded:Wait() end
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local LP = Players.LocalPlayer

local parentGui
pcall(function() parentGui = gethui and gethui() end)
parentGui = parentGui or LP:WaitForChild("PlayerGui")
for _, n in ipairs({"FlurryKeyGui", "FlurryTimer"}) do
    local old = parentGui:FindFirstChild(n)
    if old then old:Destroy() end
end

--// KEY CHECK: the farmer calls gate() in many places. Without a valid key it stops working.
local AUTH = {}                        -- filled in only after a key is accepted
local dead, lastOk, lastAt = false, false, 0
local killers = {}                     -- functions that tear the script down
local function mix(str)
    local h = 7
    for i = 1, #str do h = (h * 131 + str:byte(i)) % 2147483647 end
    return h
end
local function remaining()   -- seconds left on the key, or nil for no limit
    if (AUTH.expires or 0) <= 0 then return nil end
    return (AUTH.expires - AUTH.now) / 1000 - (os.clock() - AUTH.t0)
end
local function kill()
    if dead then return end
    dead, lastOk, AUTH = true, false, {}
    for _, f in ipairs(killers) do pcall(f) end
end
local function authProof()
    return mix(AUTH.token .. "|" .. AUTH.hwid .. "|" .. string.format("%.0f", AUTH.expires)
        .. "|" .. string.format("%.0f", AUTH.now) .. "|" .. SALT)
end
local function gate()
    if dead then return false end
    local now = os.clock()
    if now - lastAt < 0.5 and lastOk then return true end
    lastAt = now
    local ok = type(AUTH.token) == "string" and type(AUTH.hwid) == "string" and type(AUTH.m) == "number"
        and type(AUTH.expires) == "number" and type(AUTH.now) == "number" and type(AUTH.t0) == "number"
        and AUTH.m >= 2 and AUTH.proof == authProof() and LP.Name:lower() == WHITELIST:lower()
    if ok then
        local r = remaining()
        if r and r <= 0 then ok = false end   -- time is up
    end
    lastOk = ok
    if not ok then kill() end
    return ok
end
local function dep(n)   -- a value the script needs in order to work; only comes out with a valid key
    if not gate() then error("key required") end
    return (n * AUTH.m) / AUTH.m
end

--==================== MAIN SCRIPT (runs only after the key is accepted) ====================
local function runMain()
if not gate() then return end
--// Flurry’s Farmer

local AR = {on = false}   -- shared between the two parts

--==================== FARMER ====================
task.spawn(function()
--// Flurry’s Farmer: Interact Range (fixed at 17), Size, Anchor and Auto Interact. "-" minimizes, RightShift hides/shows.
if not game:IsLoaded() then game.Loaded:Wait() end

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local PPS = game:GetService("ProximityPromptService")
local LP = Players.LocalPlayer

local RANGE = dep(17)   -- interact range in studs (fixed)
local size = 1     -- interaction button size (fixed)
local showHitbox, anchored = true, false
local auto, rate = false, dep(500)  -- auto interact, and tries per second (fixed)
local lowGfx = false

local SKIP = {"coin", "shop", "fuse", "fusion", "machine"}      -- these keep the normal button

local parentGui
pcall(function() parentGui = gethui and gethui() end)
parentGui = parentGui or LP:WaitForChild("PlayerGui")
local old = parentGui:FindFirstChild("FlurrysAutoFarmer")
if old then old:Destroy() end

local function make(class, props, parent)
    local o = Instance.new(class)
    for k, v in pairs(props) do o[k] = v end
    o.Parent = parent
    return o
end
local DARK, WHITE = Color3.fromRGB(30, 12, 48), Color3.new(1, 1, 1)

local gui = make("ScreenGui", {Name = "FlurrysAutoFarmer", ResetOnSpawn = false}, parentGui)
table.insert(killers, function() gui:Destroy() end)
local conns, prompts, styled, shown = {}, {}, {}, {}
local function on(signal, fn) table.insert(conns, signal:Connect(fn)) end

local function has(text, words)
    text = text:lower()
    for _, w in ipairs(words) do
        if text:find(w, 1, true) then return true end
    end
    return false
end

--// RANGE
local function applyRange(p)
    local d = prompts[p]
    if not d then return end
    p.MaxActivationDistance = RANGE
end

--// SIZE
local markBrainrot   -- defined in the low graphics section
local function track(p)
    if not gate() then return end
    if not p:IsA("ProximityPrompt") or prompts[p] then return end
    prompts[p] = p.MaxActivationDistance
    applyRange(p)
    on(p:GetPropertyChangedSignal("MaxActivationDistance"), function() applyRange(p) end)
    local text = p.ActionText .. " " .. p.ObjectText .. " " .. p.Name
    local inst = p.Parent
    for _ = 1, 6 do
        if not inst or inst == workspace then break end
        text = text .. " " .. inst.Name
        inst = inst.Parent
    end
    if p.Style == Enum.ProximityPromptStyle.Default and not has(text, SKIP) then
        styled[p] = true
        p.Style = Enum.ProximityPromptStyle.Custom
    end
    if markBrainrot and not has(text, SKIP) then
        local m = p:FindFirstAncestorOfClass("Model")
        if m and not Players:GetPlayerFromCharacter(m) then markBrainrot(m) end
    end
end

local function buttonSize()
    local w = 60 + size * 2.5   -- pixels wide
    return UDim2.fromOffset(w, w * 0.375)
end

local function hide(p)
    local e = shown[p]
    if not e then return end
    shown[p] = nil
    for _, c in ipairs(e.conns) do c:Disconnect() end
    e.gui:Destroy()
end

on(PPS.PromptShown, function(p)
    if not styled[p] or shown[p] then return end
    local a = p.Parent
    if a and a:IsA("Model") then a = a.PrimaryPart or a:FindFirstChildWhichIsA("BasePart", true) end
    if not a then p.Style = Enum.ProximityPromptStyle.Default return end
    local bb = make("BillboardGui", {Adornee = a, AlwaysOnTop = true, Active = true, ResetOnSpawn = false,
        Size = buttonSize()}, gui.Parent)
    local b = make("TextButton", {Size = UDim2.fromScale(1, 1), BackgroundColor3 = DARK, TextColor3 = WHITE,
        Font = Enum.Font.GothamBold, TextScaled = true,
        Text = (p.ActionText ~= "" and p.ActionText or "Interact") .. (p.ObjectText ~= "" and "\n" .. p.ObjectText or "")}, bb)
    make("UICorner", {CornerRadius = UDim.new(0, 12)}, b)
    local function press(i)
        return i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1
    end
    shown[p] = {gui = bb, conns = {
        b.InputBegan:Connect(function(i) if press(i) then p:InputHoldBegin() end end),
        b.InputEnded:Connect(function(i) if press(i) then p:InputHoldEnd() end end),
        p.PromptButtonHoldBegan:Connect(function() b.BackgroundColor3 = Color3.fromRGB(150, 60, 230) end),
        p.PromptButtonHoldEnded:Connect(function() b.BackgroundColor3 = DARK end),
    }}
end)
on(PPS.PromptHidden, hide)

--// HITBOX (flat circle at your feet showing the reach)
local HEIGHT = 2   -- studs above the ground
local ring = make("CylinderHandleAdornment", {Height = 0.1, Transparency = 0.2,
    Color3 = Color3.fromRGB(185, 95, 255)}, gui)

local function updateHitbox()
    local char = LP.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    ring.Adornee = root
    if root then
        local hum = char:FindFirstChildOfClass("Humanoid")
        local toGround = (hum and hum.RigType == Enum.HumanoidRigType.R15 and hum.HipHeight or 2) + root.Size.Y / 2
        ring.CFrame = CFrame.new(0, -toGround + HEIGHT, 0) * CFrame.Angles(math.pi / 2, 0, 0)
    end
    ring.Visible = showHitbox and root ~= nil
    ring.Radius = RANGE
    ring.InnerRadius = math.max(RANGE - 0.4, 0)
end

--// AUTO INTERACT (checks where each prompt is right now, so walking brainrots work)
local WANT = {"steal", "grab", "collect", "pick", "take", "buy", "purchase"}
local saved, acc = {}, 0
local MAX_PER_FRAME = 10

local function position(p)
    local a = p.Parent
    if not a then return end
    if a:IsA("BasePart") then return a.Position end
    if a:IsA("Attachment") then return a.WorldPosition end
    if a:IsA("Model") then return a:GetPivot().Position end
end

local function fire(p)
    if not gate() then return end
    if fireproximityprompt then
        pcall(fireproximityprompt, p)
    else
        pcall(function() p:InputHoldBegin() p:InputHoldEnd() end)
    end
end

local function stopAuto()
    for p, v in pairs(saved) do
        pcall(function() p.HoldDuration, p.RequiresLineOfSight = v[1], v[2] end)
    end
    saved = {}
    acc = 0
end

on(RunService.Heartbeat, function(dt)
    if not gate() then return end
    if not auto then return end
    acc = math.min(acc + dt * rate, MAX_PER_FRAME)
    local n = math.floor(acc)
    if n < 1 then return end
    acc -= n
    local root = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
    if not root then return end
    for p in pairs(prompts) do
        local text = p.ActionText .. " " .. p.ObjectText
        local pos = position(p)
        if pos and p.Enabled and has(text, WANT) and not has(text .. " " .. p.Parent.Name, SKIP) then
            applyRange(p)
            if (pos - root.Position).Magnitude <= p.MaxActivationDistance then
                saved[p] = saved[p] or {p.HoldDuration, p.RequiresLineOfSight}
                p.HoldDuration, p.RequiresLineOfSight = 0, false
                for _ = 1, n do fire(p) end
            end
        end
    end
end)

--// LOW GRAPHICS (strong: flattens materials, kills shadows, effects, particles, textures, terrain detail)
local Lighting = game:GetService("Lighting")
local gfxOld, gfxSet, gfxQueue = {}, {}, {}
local gfxToken = 0
local brSet = {}   -- brainrot models: stay visible (textures kept) but stripped to the bare minimum
local CLOTHES = {Shirt = true, Pants = true, ShirtGraphic = true, CharacterMesh = true,
    Accessory = true, Accoutrement = true, Hat = true}
local LOOKS = {Decal = true, Texture = true, SurfaceAppearance = true}

local function isBrainrot(o)
    local inst = o
    for _ = 1, 10 do
        if not inst or inst == workspace or inst == game then return false end
        if brSet[inst] or inst.Name:lower():find("brainrot", 1, true) then return true end
        inst = inst.Parent
    end
    return false
end

local function isPlayerChar(m)
    return m ~= nil and m:IsA("Model") and Players:GetPlayerFromCharacter(m) ~= nil
end

local function lowOne(o)
    if gfxSet[o] then return end
    pcall(function()
        local cn = o.ClassName
        if CLOTHES[cn] and isPlayerChar(o.Parent) then
            gfxSet[o] = {removed = true, parent = o.Parent}
            o.Parent = nil
        elseif LOOKS[cn] then
            if isBrainrot(o) then return end   -- brainrots keep their look so they always show up
            if cn == "SurfaceAppearance" then
                gfxSet[o] = {removed = true, parent = o.Parent}
                o.Parent = nil
            else
                gfxSet[o] = {value = o.Transparency}
                o.Transparency = 1
            end
        elseif o:IsA("BasePart") then
            gfxSet[o] = {mat = o.Material, shadow = o.CastShadow, refl = o.Reflectance}
            o.Material, o.CastShadow, o.Reflectance = Enum.Material.SmoothPlastic, false, 0
            if o:IsA("MeshPart") then o.RenderFidelity = Enum.RenderFidelity.Performance end
        elseif o:IsA("ParticleEmitter") or o:IsA("Trail") or o:IsA("Beam") or o:IsA("Fire")
            or o:IsA("Smoke") or o:IsA("Sparkles") or o:IsA("PostEffect") or o:IsA("Atmosphere")
            or o:IsA("PointLight") or o:IsA("SpotLight") or o:IsA("SurfaceLight") then
            gfxSet[o] = {value = o.Enabled}
            o.Enabled = false
        end
    end)
end

local function restoreOne(o, v)
    pcall(function()
        if v.removed then
            o.Parent = v.parent
        elseif v.mat then
            o.Material, o.CastShadow, o.Reflectance = v.mat, v.shadow, v.refl
        elseif o:IsA("Decal") or o:IsA("Texture") then
            o.Transparency = v.value
        else
            o.Enabled = v.value
        end
    end)
end

-- a prompt was found on this model, so it's a brainrot: give back anything that was hidden on it
markBrainrot = function(model)
    if brSet[model] then return end
    brSet[model] = true
    for _, d in ipairs(model:GetDescendants()) do
        local v = gfxSet[d]
        if v and LOOKS[d.ClassName] then
            restoreOne(d, v)
            gfxSet[d] = nil
        end
    end
end

local function setLowGfx(v)
    if v and not gate() then return end
    lowGfx = v
    gfxToken += 1
    local token = gfxToken
    if v then
        pcall(function()
            gfxOld.Shadows = Lighting.GlobalShadows
            gfxOld.Brightness = Lighting.Brightness
            gfxOld.FogEnd = Lighting.FogEnd
            gfxOld.Quality = settings().Rendering.QualityLevel
            Lighting.GlobalShadows = false
            Lighting.FogEnd = 9e9
            settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
        end)
        pcall(function()
            local t = workspace.Terrain
            gfxOld.Deco, gfxOld.WW, gfxOld.WR, gfxOld.WT = t.Decoration, t.WaterWaveSize, t.WaterReflectance, t.WaterTransparency
            t.Decoration, t.WaterWaveSize, t.WaterReflectance, t.WaterTransparency = false, 0, 0, 1
        end)
        task.spawn(function()
            local count = 0
            for _, d in ipairs(game:GetDescendants()) do
                if gfxToken ~= token then return end
                if not d:IsDescendantOf(gui) and not d:IsDescendantOf(LP) then lowOne(d) end
                count += 1
                if count % 400 == 0 then task.wait() end
            end
        end)
    else
        pcall(function()
            Lighting.GlobalShadows, Lighting.FogEnd = gfxOld.Shadows, gfxOld.FogEnd
            settings().Rendering.QualityLevel = gfxOld.Quality
            local t = workspace.Terrain
            t.Decoration, t.WaterWaveSize, t.WaterReflectance, t.WaterTransparency = gfxOld.Deco, gfxOld.WW, gfxOld.WR, gfxOld.WT
        end)
        task.spawn(function()
            local count = 0
            for o, val in pairs(gfxSet) do
                restoreOne(o, val)
                gfxSet[o] = nil
                count += 1
                if count % 400 == 0 then task.wait() end
            end
        end)
    end
end

on(game.DescendantAdded, function(d)
    if lowGfx and not d:IsDescendantOf(gui) then lowOne(d) end
end)

--// UI
local ROW, GREEN = Color3.fromRGB(62, 30, 94), Color3.fromRGB(150, 60, 230)   -- purple (GREEN = "ON" colour)

local function round(o) make("UICorner", {CornerRadius = UDim.new(0, 8)}, o) return o end
local function button(props, parent)
    props.BackgroundColor3 = props.BackgroundColor3 or ROW
    props.TextColor3, props.Font, props.TextSize = WHITE, Enum.Font.GothamBold, 14
    props.BorderSizePixel = 0
    return round(make("TextButton", props, parent))
end
local function label(text, y, parent)
    return make("TextLabel", {Text = text, Size = UDim2.fromOffset(110, 30), Position = UDim2.fromOffset(12, y),
        BackgroundTransparency = 1, TextColor3 = WHITE, Font = Enum.Font.GothamBold, TextSize = 14,
        TextXAlignment = Enum.TextXAlignment.Left}, parent)
end

local panel = round(make("Frame", {Size = UDim2.fromOffset(210, 306), Position = UDim2.new(1, -220, 0.5, -153),
    BackgroundColor3 = DARK, BorderSizePixel = 0, Active = true}, gui))
local title = label("Flurry’s Farmer", 4, panel)
title.Size = UDim2.fromOffset(158, 30)
title.TextScaled = true
title.Font = Enum.Font.GothamBlack
local mini = button({Text = "-", Size = UDim2.fromOffset(28, 24), Position = UDim2.new(1, -36, 0, 7)}, panel)
local bubble = button({Text = "+", Size = UDim2.fromOffset(42, 42), Position = UDim2.new(1, -52, 0.5, -96),
    BackgroundColor3 = DARK, Visible = false}, gui)
on(mini.Activated, function() panel.Visible, bubble.Visible = false, true end)
local home = panel.Position
on(bubble.Activated, function()   -- also brings the panel back if you dragged it off the screen
    panel.Position = home
    panel.Visible, bubble.Visible = true, false
end)
pcall(function()   -- let the panel slide past the screen edges instead of being cut off at the safe area
    gui.ScreenInsets = Enum.ScreenInsets.None
    gui.ClipToDeviceSafeArea = false
end)

local function toggle(y, name, get, set)
    label(name, y, panel)
    local b = button({Size = UDim2.fromOffset(70, 30), Position = UDim2.new(1, -82, 0, y)}, panel)
    local function refresh()
        b.Text = get() and "ON" or "OFF"
        b.BackgroundColor3 = get() and GREEN or ROW
    end
    on(b.Activated, function() if not gate() then return end set(not get()) refresh() end)
    refresh()
    return refresh
end

toggle(38, "Show hitbox", function() return showHitbox end, function(v) showHitbox = v updateHitbox() end)

local antiDie = false
local ANCHOR_BLOCK = {}   -- saved humanoid values while anchored
local lockCF
local function enforceAnchor()
    if not gate() then return end
    if not anchored then return end
    local char = LP.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not root then return end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if hum then
        hum.WalkSpeed, hum.JumpPower, hum.JumpHeight, hum.AutoRotate = 0, 0, 0, false
        hum.Jump = false
        hum:Move(Vector3.zero)
    end
    root.Anchored = true   -- stays anchored even if a flying gear tries to undo it
    root.AssemblyLinearVelocity, root.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
    if lockCF and root.CFrame ~= lockCF then root.CFrame = lockCF end   -- undo any gear teleporting/pushing you
end

local function tell(name, value)   -- asks the server (SafeMode.server.lua) to protect you
    local r = game:GetService("ReplicatedStorage"):FindFirstChild("SafeMode")
    if r then r:FireServer(name, value) elseif value then warn("SafeMode.server.lua is not running") end
end

local function setReset(allowed)   -- Roblox's Reset Character button
    pcall(function() game:GetService("StarterGui"):SetCore("ResetButtonCallback", allowed) end)
end

local function setAnchor(v)
    if v and not gate() then return end
    anchored = v
    tell("Anchor", v)
    setReset(not (v or antiDie))
    local char = LP.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if v then
        lockCF = root and root.CFrame
        if hum then
            ANCHOR_BLOCK = {hum.WalkSpeed, hum.JumpPower, hum.JumpHeight, hum.AutoRotate}
        end
        enforceAnchor()
    else
        lockCF = nil
        if root then root.Anchored = false end
        if hum then
            local SP = game:GetService("StarterPlayer")
            local speed, power, height = ANCHOR_BLOCK[1], ANCHOR_BLOCK[2], ANCHOR_BLOCK[3]
            -- if you were stunned when anchoring, don't restore 0 (you'd stay stuck)
            hum.WalkSpeed = (speed and speed > 0) and speed or SP.CharacterWalkSpeed
            hum.JumpPower = (power and power > 0) and power or SP.CharacterJumpPower
            hum.JumpHeight = (height and height > 0) and height or SP.CharacterJumpHeight
            hum.AutoRotate = true
            hum:ChangeState(Enum.HumanoidStateType.GettingUp)
        end
        ANCHOR_BLOCK = {}
    end
end
on(RunService.Stepped, enforceAnchor)
on(RunService.Heartbeat, enforceAnchor)
local refreshAnchor = toggle(76, "Anchor", function() return anchored end, setAnchor)

toggle(114, "Auto interact", function() return auto end, function(v)
    auto = v
    if not v then stopAuto() end
end)
toggle(152, "Low graphics", function() return lowGfx end, setLowGfx)

--// ANTI DIE (damage is blocked by the server; this part only rescues you from the void)
local safeCF, guarded = nil, nil

local function releaseHumanoid()
    if guarded then pcall(function() guarded:SetStateEnabled(Enum.HumanoidStateType.Dead, true) end) end
    guarded = nil
end

on(RunService.Heartbeat, function()
    if not gate() then return end
    if not antiDie then return end
    local char = LP.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not hum or not root then return end
    if guarded ~= hum then
        guarded, safeCF = hum, nil
    end
    if root.Position.Y < workspace.FallenPartsDestroyHeight + 60 then   -- falling into the void
        if safeCF then
            root.AssemblyLinearVelocity = Vector3.zero
            root.CFrame = safeCF + Vector3.new(0, 3, 0)
        end
    elseif hum.FloorMaterial ~= Enum.Material.Air then
        safeCF = root.CFrame
    end
end)

toggle(190, "Anti die", function() return antiDie end, function(v)
    antiDie = v
    tell("AntiDie", v)
    setReset(not (v or anchored))
    if not v then releaseHumanoid() end
end)

toggle(228, "Anti ragdoll", function() return AR.on end, function(v)
    if AR.set then AR.set(v) end
end)
AR.isAnchored = function() return anchored end

--// CLICK TO WALK: press the button, then tap / click a spot on the map. You walk there at once, and keep walking to it
-- again the moment you move by hand, get pushed or get hit. Arriving, dying or pressing the button again ends it.
local GuiService = game:GetService("GuiService")
local walkArmed, walkTarget, walkMarker, walkDownPos = false, nil, nil, nil
local walkBtn
label("Walk to beam", 266, panel)
walkBtn = button({Size = UDim2.fromOffset(70, 30), Position = UDim2.new(1, -82, 0, 266), Text = "BEAM"}, panel)
local function walkRefresh()
    walkBtn.Text = walkArmed and "TAP GROUND" or (walkTarget and "STOP" or "BEAM")
    walkBtn.BackgroundColor3 = (walkArmed or walkTarget) and GREEN or ROW
end
local lockOff   -- (defined with the beam loop below)
local function stopWalk()
    walkArmed, walkTarget = false, nil
    if lockOff then lockOff() end
    if walkMarker then pcall(function() walkMarker:Destroy() end) walkMarker = nil end
    local char = LP.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if hum and root then pcall(function() hum:MoveTo(root.Position) end) end
    walkRefresh()
end
local function setWalkTarget(pos)
    if not gate() then return end
    walkArmed, walkTarget = false, pos
    if walkMarker then pcall(function() walkMarker:Destroy() end) end
    local m = Instance.new("Part")
    m.Name, m.Anchored, m.CanCollide, m.CanQuery, m.CanTouch = "FlurryWalkMarker", true, false, false, false
    m.Shape, m.Size, m.Material = Enum.PartType.Block, Vector3.new(1, 10, 1), Enum.Material.Neon   -- purple beam: 1 x 1 studs, 10 studs tall
    m.Color, m.Transparency = Color3.fromRGB(185, 95, 255), 0.25
    m.CFrame = CFrame.new(pos + Vector3.new(0, 5, 0))   -- starts at the floor, goes 10 studs up
    m.Parent = workspace
    walkMarker = m
    walkRefresh()
end
on(walkBtn.Activated, function()
    if walkArmed or walkTarget then stopWalk() else walkArmed = true walkRefresh() end
end)
local function isTap(i) return i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch end
local function overPanel(p)   -- a tap on this script's own panel / bubble is never a map tap
    for _, o in ipairs({panel, bubble}) do
        if o.Visible then
            local a, z = o.AbsolutePosition, o.AbsoluteSize
            if p.X >= a.X and p.X <= a.X + z.X and p.Y >= a.Y and p.Y <= a.Y + z.Y then return true end
        end
    end
    return false
end
local function walkTapAt(i)   -- screen point for the ray (viewport coordinates, top bar included)
    if i.UserInputType == Enum.UserInputType.Touch then
        return i.Position + Vector2.new(0, GuiService:GetGuiInset().Y)
    end
    return UIS:GetMouseLocation()
end
on(UIS.InputBegan, function(i)
    if not walkArmed or not isTap(i) then return end
    if overPanel(walkTapAt(i)) then   -- (the panel's ScreenGui has ScreenInsets None, so its coordinates are viewport coordinates)
        walkDownPos = nil return end
    walkDownPos = i.Position
end)
on(UIS.InputEnded, function(i)
    if not walkArmed or not walkDownPos or not isTap(i) then return end
    local moved = (i.Position - walkDownPos).Magnitude
    walkDownPos = nil
    if moved > 25 then return end   -- a camera drag, not a tap
    local cam = workspace.CurrentCamera
    if not cam then return end
    local screen = walkTapAt(i)
    local ray = cam:ViewportPointToRay(screen.X, screen.Y)
    local rp = RaycastParams.new()
    rp.FilterType = Enum.RaycastFilterType.Exclude
    local ex = {}
    if LP.Character then ex[#ex + 1] = LP.Character end
    if walkMarker then ex[#ex + 1] = walkMarker end
    rp.FilterDescendantsInstances = ex
    local hit = workspace:Raycast(ray.Origin, ray.Direction * 3000, rp)
    if hit then setWalkTarget(hit.Position) end
end)
-- The next click after pressing the button goes through the game's mouse (LP:GetMouse()), the same way a mouse click works.
-- On a phone a tap on the map is a mouse click too, so Mouse.Hit is the exact spot you touched.
do
    local mouse = LP:GetMouse()
    local downX, downY
    on(mouse.Button1Down, function()
        if not walkArmed then return end
        downX, downY = mouse.X, mouse.Y
    end)
    on(mouse.Button1Up, function()
        if not walkArmed or not downX then return end
        local moved = math.abs(mouse.X - downX) + math.abs(mouse.Y - downY)
        downX = nil
        if moved > 30 then return end   -- a camera drag, not a click
        if overPanel(Vector2.new(mouse.X, mouse.Y + GuiService:GetGuiInset().Y)) then return end   -- the click was on this panel
        pcall(function() mouse.TargetFilter = LP.Character end)
        local hit = mouse.Hit
        if hit then setWalkTarget(hit.Position) end
    end)
end
--// BEAM LOOP
--  * hit / ragdolled: nothing is forced, the hit throws you wherever it throws you
--  * as soon as you can walk again: you run straight back to the middle of the beam
--  * in the beam and not ragdolled: you cannot move at all (like Anchor)
local BEAM_HALF = 0.5                 -- the beam is 1 x 1 studs
local lockSaved, hitUntil = nil, 0
local BAD = {
    [Enum.HumanoidStateType.Ragdoll] = true, [Enum.HumanoidStateType.FallingDown] = true,
    [Enum.HumanoidStateType.PlatformStanding] = true, [Enum.HumanoidStateType.Physics] = true,
}
local HIT_WORDS = {"ragdoll", "stun", "knock", "faint", "stagger"}
local function hitName(n)
    n = n:lower()
    for _, w in ipairs(HIT_WORDS) do if n:find(w, 1, true) then return true end end
    return false
end
local function ragdolled(char, hum)
    if hum.PlatformStand or BAD[hum:GetState()] then return true end
    for _, holder in ipairs({char, hum}) do
        for name, v in pairs(holder:GetAttributes()) do
            if v == true and hitName(name) then return true end
        end
    end
    return false
end
local function lockOn(hum)
    if not lockSaved then lockSaved = {hum.WalkSpeed, hum.JumpPower, hum.JumpHeight} end
    hum.WalkSpeed, hum.JumpPower, hum.JumpHeight = 0, 0, 0
    hum.Jump = false
    hum:Move(Vector3.zero)
end
lockOff = function()
    local saved = lockSaved
    lockSaved = nil
    if not saved then return end
    local char = LP.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if root then pcall(function() root.Anchored = false end) end
    if hum then
        local SP = game:GetService("StarterPlayer")
        hum.WalkSpeed = (saved[1] and saved[1] > 0) and saved[1] or SP.CharacterWalkSpeed
        hum.JumpPower = (saved[2] and saved[2] > 0) and saved[2] or SP.CharacterJumpPower
        hum.JumpHeight = (saved[3] and saved[3] > 0) and saved[3] or SP.CharacterJumpHeight
    end
end
on(RunService.Heartbeat, function(dt)
    if not gate() then return end
    local t = walkTarget
    if not t then return end
    local char = LP.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not (hum and root) or hum.Health <= 0 then stopWalk() return end
    local now = os.clock()
    local dx, dz = t.X - root.Position.X, t.Z - root.Position.Z
    local dist = math.sqrt(dx * dx + dz * dz)

    -- a hit: ragdoll, or a sudden big push -> let it happen, hold nothing
    local v = root.AssemblyLinearVelocity
    local flat = math.sqrt(v.X * v.X + v.Z * v.Z)
    if ragdolled(char, hum) or flat > 25 or v.Y > 30 then hitUntil = now + 0.3 end
    if now < hitUntil then
        lockOff()
        return
    end

    if dist <= BEAM_HALF then
        -- inside the beam and not ragdolled: no movement at all, like Anchor
        lockOn(hum)
        root.AssemblyLinearVelocity = Vector3.new(0, math.min(v.Y, 0), 0)
        return
    end

    -- outside the beam and able to walk: run straight back
    lockOff()
    pcall(function()
        if dist > 1.5 then
            hum:MoveTo(t)
        else
            local step = math.min(dist, math.max(hum.WalkSpeed, 16) * dt)   -- the last stretch: glide onto the middle
            root.CFrame = root.CFrame + Vector3.new(dx / dist * step, 0, dz / dist * step)
            hum:MoveTo(root.Position)
        end
    end)
end)
-- after respawning: anchor starts off again and the hitbox moves to the new character
local function newCharacter(char)
    anchored, lockCF, ANCHOR_BLOCK = false, nil, {}
    tell("Anchor", false)
    setReset(not antiDie)
    refreshAnchor()
    char:WaitForChild("HumanoidRootPart", 10)
    updateHitbox()
end
on(LP.CharacterAdded, newCharacter)
if LP.Character then task.spawn(newCharacter, LP.Character) end

-- drag by the title
local dragFrom, startPos
on(title.InputBegan, function(i)
    if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then
        dragFrom, startPos = i.Position, panel.Position
    end
end)
on(UIS.InputChanged, function(i)
    if dragFrom and (i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseMovement) then
        local d = i.Position - dragFrom
        panel.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
    end
end)
on(UIS.InputEnded, function(i)
    if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then
        dragFrom = nil
    end
end)
title.Active = true

on(UIS.InputBegan, function(i, typing)
    if not typing and i.KeyCode == Enum.KeyCode.RightShift then gui.Enabled = not gui.Enabled end
end)

on(workspace.DescendantAdded, track)
on(workspace.DescendantRemoving, function(p)
    hide(p)
    prompts[p], styled[p], saved[p] = nil, nil, nil
end)
for _, d in ipairs(workspace:GetDescendants()) do track(d) end

-- undo everything if the script is run again
gui.Destroying:Connect(function()
    stopWalk()
    if anchored then setAnchor(false) end
    auto = false
    stopAuto()
    if lowGfx then setLowGfx(false) end
    antiDie = false
    tell("AntiDie", false)
    setReset(true)
    releaseHumanoid()
    for _, c in ipairs(conns) do c:Disconnect() end
    for p in pairs(shown) do hide(p) end
    for p, d in pairs(prompts) do p.MaxActivationDistance = d end
    for p in pairs(styled) do p.Style = Enum.ProximityPromptStyle.Default end
end)

end)

--==================== ANTI RAGDOLL ====================
task.spawn(function()
--// Anti Ragdoll only (taken from Flurry's Hub)
if not game:IsLoaded() then game.Loaded:Wait() end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local LP = Players.LocalPlayer
local FH = {}
local S = {antiRagdoll = false}
local A1 = Color3.fromRGB(80, 255, 190)

local parentGui
do
    local ok, res = pcall(function() return gethui and gethui() end)
    parentGui = (ok and res) or LP:WaitForChild("PlayerGui")
end
local old = parentGui:FindFirstChild("FlurryAntiRagdoll")
if old then old:Destroy() end

local conns = {}
local function on(signal, fn) local c = signal:Connect(fn) table.insert(conns, c) return c end


local BAD_STATES = {
    [Enum.HumanoidStateType.Ragdoll] = true,
    [Enum.HumanoidStateType.FallingDown] = true,
    [Enum.HumanoidStateType.PlatformStanding] = true,
    [Enum.HumanoidStateType.Physics] = true,
}

-- FLYABLE ITEMS (flying carpet / jetpack / glider ...): while one is equipped the hub stops fighting it
-- (no speed override, no Anti Ragdoll mover removal, no Laser Cape re-equip).
FH.FLY_WORDS = {"fly", "flight", "carpet", "jetpack", "glider", "hover", "broom", "cloud", "rocket", "heli", "propeller", "balloon", "wing", "parachute", "drone"}
FH.MOVER_CLASSES = {BodyVelocity = true, BodyForce = true, BodyThrust = true, BodyGyro = true, BodyPosition = true, LinearVelocity = true,
    VectorForce = true, AlignPosition = true, AlignOrientation = true, BodyAngularVelocity = true, AngularVelocity = true}
function FH.isFlyName(n)
    n = n:lower():gsub("[^%a]", "")
    for _, w in ipairs(FH.FLY_WORDS) do if n:find(w, 1, true) then return true end end
    return false
end
FH.flyToolCache = setmetatable({}, {__mode = "k"})
function FH.flyItem(force)
    local now = os.clock()
    if not force and FH.flyCheckAt and now - FH.flyCheckAt < 0.1 then return now < (FH.flyUntil or 0) end
    FH.flyCheckAt = now
    local char, flying = LP.Character, false
    if char then
        for _, t in ipairs(char:GetChildren()) do
            if t:IsA("Tool") then
                local c = FH.flyToolCache[t]
                if c == nil then
                    c = FH.isFlyName(t.Name)
                    if not c then
                        for _, d in ipairs(t:GetDescendants()) do if FH.MOVER_CLASSES[d.ClassName] then c = true break end end
                    end
                    FH.flyToolCache[t] = c
                end
                if c then flying = true break end
            end
        end
        local hum = char:FindFirstChildOfClass("Humanoid")
        if hum and hum:GetState() == Enum.HumanoidStateType.Flying then flying = true end
    end
    if flying then FH.flyUntil = now + 0.6 end   -- short latch so it never flickers
    return now < (FH.flyUntil or 0)
end
function FH.flyNow(force) return FH.flyItem(force) end

local RAGDOLL_WORDS = {"ragdoll", "stun", "knock", "faint", "stagger"}
local function ragdollName(n)
    n = n:lower()
    for _, w in ipairs(RAGDOLL_WORDS) do if n:find(w, 1, true) then return true end end
    return false
end
-- HIT BOX: while you are being ragdolled / hit, a box around your character is shown (only you see it)
-- and stays up until the ragdoll is over.
local hitBox, ragSeen = nil, 0
local function markRagdoll() ragSeen = os.clock() end
local function hideHitbox() if hitBox then hitBox.Visible = false end end
function FH.updateHitbox(char)
    if os.clock() - ragSeen >= 0.35 then hideHitbox() return end
    local root = char:FindFirstChild("HumanoidRootPart")
    if not root then return end
    if not hitBox or hitBox.Parent ~= root then
        if hitBox then pcall(function() hitBox:Destroy() end) end
        hitBox = Instance.new("BoxHandleAdornment")
        hitBox.Name = "FlurryHitbox"
        hitBox.Adornee = root
        hitBox.AlwaysOnTop = true
        hitBox.ZIndex = 5
        hitBox.Color3 = A1
        hitBox.Transparency = 0.4
        hitBox.Parent = root
    end
    local ok, cf, size = pcall(function() return char:GetBoundingBox() end)
    if ok then
        hitBox.CFrame = root.CFrame:ToObjectSpace(cf)
        hitBox.Size = size
    else
        hitBox.CFrame, hitBox.Size = CFrame.new(), root.Size
    end
    hitBox.Visible = true
end

local arLast, ctrlT = 0, 0
local function antiRagdoll(char, hum)
    if not gate() then return end
    -- a flyable item is equipped: leave your character alone so the item works
    if FH.flyNow() then
        if not FH.flyWas then
            FH.flyWas = true
            pcall(function()
                hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, true)
                hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, true)
                hum:SetStateEnabled(Enum.HumanoidStateType.Physics, true)
            end)
        end
        hideHitbox()
        return
    end
    FH.flyWas = false
    -- every frame: block the ragdoll states and get back up instantly
    pcall(function()
        hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
        hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
        hum:SetStateEnabled(Enum.HumanoidStateType.Physics, false)
    end)
    if BAD_STATES[hum:GetState()] or hum.PlatformStand then
        markRagdoll()
        hum.PlatformStand = false
        hum:ChangeState(Enum.HumanoidStateType.GettingUp)
    end
    local root = char:FindFirstChild("HumanoidRootPart")
    local held = AR.isAnchored and AR.isAnchored()   -- don't fight the Anchor setting
    if not held then
        if root and root.Anchored then root.Anchored = false end
        if not hum.AutoRotate then hum.AutoRotate = true end
        -- stuns usually zero your movement: put it back
        if hum.WalkSpeed < 1 then hum.WalkSpeed = 16 end
        if hum.UseJumpPower then
            if hum.JumpPower < 1 then hum.JumpPower = 50 end
        elseif hum.JumpHeight < 0.5 then
            hum.JumpHeight = 7.2
        end
    end

    FH.updateHitbox(char)

    -- Steal a Brainrot style hits (bat / slap / lasers): they ragdoll you AND throw you with a big velocity.
    -- While a hit is active, cancel the throw and the spin so you stay where you were.
    if root and os.clock() - ragSeen < 0.35 then
        local v = root.AssemblyLinearVelocity
        if Vector3.new(v.X, 0, v.Z).Magnitude > 60 or v.Y > 60 then
            -- keep walking the way you're steering instead of stopping dead
            local move = hum.MoveDirection * hum.WalkSpeed
            root.AssemblyLinearVelocity = Vector3.new(move.X, math.min(v.Y, 0), move.Z)
        end
        root.AssemblyAngularVelocity = Vector3.zero
        if hum.Sit then hum.Sit = false end
        -- stuns often disable your controls: switch them back on
        local t = os.clock()
        if t - ctrlT > 0.25 then
            ctrlT = t
            pcall(function()
                local ps = LP:FindFirstChild("PlayerScripts")
                local pm = ps and ps:FindFirstChild("PlayerModule")
                if pm then require(pm):GetControls():Enable() end
            end)
        end
    end

    -- 20x per second: undo how games usually ragdoll you (flags, constraints, disabled joints)
    local now = os.clock()
    if now - arLast < 0.05 then return end
    arLast = now
    for _, holder in ipairs({char, hum}) do
        for name, v in pairs(holder:GetAttributes()) do
            if v == true and ragdollName(name) then markRagdoll() holder:SetAttribute(name, false) end
        end
    end
    for _, d in ipairs(char:GetDescendants()) do
        if d:IsA("Motor6D") then
            if not d.Enabled then d.Enabled = true markRagdoll() end
        elseif d:IsA("BallSocketConstraint") then
            if d.Enabled then d.Enabled = false markRagdoll() end
        elseif d:IsA("BoolValue") and d.Value and ragdollName(d.Name) then
            markRagdoll()
            d.Value = false
        end
    end
end

local hookedChars = setmetatable({}, {__mode = "k"})
function FH.hookCharacter(char)
    if hookedChars[char] then return end
    hookedChars[char] = true
    local hum = char:WaitForChild("Humanoid", 5)
    if not hum then return end
    hum.StateChanged:Connect(function(_, new)
        if S.antiRagdoll and BAD_STATES[new] and not FH.flyNow(true) then
            markRagdoll()
            pcall(function()
                hum.PlatformStand = false
                hum:ChangeState(Enum.HumanoidStateType.GettingUp)
            end)
        end
    end)
    local function guard(d, isNew)
        if isNew and S.antiRagdoll and d.Parent and d.Parent:IsA("BasePart") and not d:FindFirstAncestorOfClass("Tool")
            and not FH.flyNow(true) and not FH.isFlyName(d.Name)
            and (d:IsA("BodyVelocity") or d:IsA("BodyForce") or d:IsA("BodyThrust") or d:IsA("LinearVelocity")
                or d:IsA("VectorForce") or d:IsA("BodyAngularVelocity") or d:IsA("AngularVelocity")) then
            -- knockback mover the game attached to your body: remove it before it moves you
            markRagdoll()
            task.defer(function() pcall(function() d:Destroy() end) end)
            return
        end
        if d:IsA("Motor6D") then
            d:GetPropertyChangedSignal("Enabled"):Connect(function()
                if S.antiRagdoll and not d.Enabled then markRagdoll() d.Enabled = true end
            end)
        elseif d:IsA("BallSocketConstraint") then
            if S.antiRagdoll then if d.Enabled then markRagdoll() end d.Enabled = false end
        elseif d:IsA("BoolValue") and ragdollName(d.Name) then
            d:GetPropertyChangedSignal("Value"):Connect(function()
                if S.antiRagdoll and d.Value then markRagdoll() d.Value = false end
            end)
        end
    end
    for _, d in ipairs(char:GetDescendants()) do guard(d) end
    char.DescendantAdded:Connect(function(d) guard(d, true) end)
    for _, holder in ipairs({char, hum}) do
        holder.AttributeChanged:Connect(function(name)
            if S.antiRagdoll and ragdollName(name) and holder:GetAttribute(name) == true then
                markRagdoll()
                holder:SetAttribute(name, false)
            end
        end)
    end
end
if LP.Character then task.spawn(FH.hookCharacter, LP.Character) end
on(LP.CharacterAdded, function(c) task.spawn(FH.hookCharacter, c) end)

--// THE ONE SETTING
local gui = Instance.new("ScreenGui")
gui.Name = "FlurryAntiRagdoll"
gui.ResetOnSpawn = false
gui.Parent = parentGui
table.insert(killers, function() gui:Destroy() end)

local function restore()
    local char = LP.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    hideHitbox()
    if not hum then return end
    pcall(function()
        hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, true)
        hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, true)
        hum:SetStateEnabled(Enum.HumanoidStateType.Physics, true)
        Workspace.CurrentCamera.CameraSubject = hum
    end)
end

AR.set = function(v)
    if v and not gate() then return end
    S.antiRagdoll, AR.on = v, v
    if not v then restore() end
end

on(RunService.Heartbeat, function()
    if not gate() then return end
    if not S.antiRagdoll then return end
    local char = LP.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not hum or hum.Health <= 0 then return end
    antiRagdoll(char, hum)
    -- only while ragdolled: follow the body part that is moving, then go back to normal
    local cam = Workspace.CurrentCamera
    if not cam then return end
    if BAD_STATES[hum:GetState()] or hum.PlatformStand or os.clock() - ragSeen < 0.35 then
        local now = cam.CameraSubject
        -- keep the current part while it's still moving, so the view doesn't flick around
        if now and now:IsA("BasePart") and now.Parent == char and now.AssemblyLinearVelocity.Magnitude > 2 then return end
        local best = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
        local speed = best and best.AssemblyLinearVelocity.Magnitude or 0
        for _, d in ipairs(char:GetChildren()) do
            if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" and d.AssemblyLinearVelocity.Magnitude > speed + 2 then
                best, speed = d, d.AssemblyLinearVelocity.Magnitude
            end
        end
        if best then cam.CameraSubject = best end
    elseif cam.CameraSubject ~= hum then
        cam.CameraSubject = hum
    end
end)

-- running the script again shuts this copy down first
gui.Destroying:Connect(function()
    S.antiRagdoll = false
    restore()
    for _, c in ipairs(conns) do c:Disconnect() end
end)

end)

end


--// device id
local function getHwid()
    local id
    pcall(function() id = game:GetService("RbxAnalyticsService"):GetClientId() end)
    if not id or id == "" then pcall(function() id = gethwid and gethwid() end) end
    return id
end

--// saved license (one small file per key, tied to this device)
local canFile = (writefile and readfile and isfile) and true or false
local curLic
local function licName(kh) return "Flurry_" .. kh .. ".dat" end
local function sign(d)
    return mix(table.concat({d.kh, d.hwid, string.format("%.0f", d.start), string.format("%.0f", d.last),
        string.format("%.0f", d.mins), SALT}, "|"))
end
local function loadLic(kh)
    local ok, d = pcall(function()
        if not isfile(licName(kh)) then return nil end
        return HttpService:JSONDecode(readfile(licName(kh)))
    end)
    if ok and type(d) == "table" then return d end
    if ok then return nil end
    return false   -- file exists but can't be read
end
local function saveLic(d)
    d.sig = sign(d)
    pcall(function() writefile(licName(d.kh), HttpService:JSONEncode(d)) end)
end

local function check(key, hwid)
    if not canFile then return nil, "Your executor can't save files, so keys can't be checked" end
    local mins = keyInfo(key)
    if not mins then return nil, "Invalid key" end
    local kh = hashKey(key)
    local now = os.time()
    local lic = loadLic(kh)
    if lic == false then return nil, "License file was changed" end
    if lic then
        local ok = pcall(function()
            if lic.sig ~= sign(lic) or lic.kh ~= kh or lic.mins ~= mins then error("bad") end
        end)
        if not ok then return nil, "License file was changed" end
        if lic.hwid ~= hwid then return nil, "This key is locked to another device" end
        if now < lic.last - 120 then return nil, "The system clock was set back" end
    else
        lic = {kh = kh, hwid = hwid, start = now, last = now, mins = mins}   -- first use: the clock starts now
    end
    lic.last = math.max(lic.last, now)
    saveLic(lic)
    if mins > 0 and now >= lic.start + mins * 60 then return nil, "This key has expired" end
    curLic = lic
    return {expires = mins > 0 and (lic.start + mins * 60) * 1000 or 0, now = now * 1000}
end

--// ui
local DARK, ROW, PURPLE, WHITE = Color3.fromRGB(30, 12, 48), Color3.fromRGB(62, 30, 94), Color3.fromRGB(150, 60, 230), Color3.new(1, 1, 1)
local function make(class, props, parent)
    local o = Instance.new(class)
    for k, v in pairs(props) do o[k] = v end
    o.Parent = parent
    return o
end
local gui = make("ScreenGui", {Name = "FlurryKeyGui", ResetOnSpawn = false}, parentGui)
local panel = make("Frame", {Size = UDim2.fromOffset(300, 170), Position = UDim2.new(0.5, -150, 0.5, -85),
    BackgroundColor3 = DARK, BorderSizePixel = 0, Active = true, Draggable = true}, gui)
make("UICorner", {CornerRadius = UDim.new(0, 10)}, panel)
make("TextLabel", {Text = "Flurry's Farmer", Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 1,
    TextColor3 = WHITE, Font = Enum.Font.GothamBlack, TextSize = 18}, panel)
local box = make("TextBox", {Size = UDim2.new(1, -32, 0, 34), Position = UDim2.fromOffset(16, 44), BackgroundColor3 = ROW,
    TextColor3 = WHITE, PlaceholderText = "Enter your 33-digit key", PlaceholderColor3 = Color3.fromRGB(170, 150, 200),
    Font = Enum.Font.Gotham, TextSize = 14, ClearTextOnFocus = false, Text = "", BorderSizePixel = 0}, panel)
make("UICorner", {CornerRadius = UDim.new(0, 8)}, box)
local submit = make("TextButton", {Size = UDim2.new(1, -32, 0, 34), Position = UDim2.fromOffset(16, 88), BackgroundColor3 = PURPLE,
    TextColor3 = WHITE, Text = "Submit", Font = Enum.Font.GothamBold, TextSize = 14, BorderSizePixel = 0}, panel)
make("UICorner", {CornerRadius = UDim.new(0, 8)}, submit)
local status = make("TextLabel", {Size = UDim2.new(1, -32, 0, 30), Position = UDim2.fromOffset(16, 130), BackgroundTransparency = 1,
    TextColor3 = WHITE, Font = Enum.Font.Gotham, TextSize = 13, TextWrapped = true, Text = ""}, panel)

status.Text = "Welcome, " .. LP.Name .. ". Enter your key."

--// timer at the top of the screen (counts real time, also while you are offline)
local function startTimer()
    local tg = make("ScreenGui", {Name = "FlurryTimer", ResetOnSpawn = false, IgnoreGuiInset = true}, parentGui)
    table.insert(killers, function() tg:Destroy() end)
    local lbl = make("TextLabel", {Size = UDim2.fromOffset(190, 26), Position = UDim2.new(0.5, -95, 0, 6),
        BackgroundColor3 = DARK, BackgroundTransparency = 0.15, TextColor3 = WHITE,
        Font = Enum.Font.GothamBold, TextSize = 14, Text = ""}, tg)
    make("UICorner", {CornerRadius = UDim.new(0, 8)}, lbl)
    task.spawn(function()
        local lastSave = os.clock()
        while tg.Parent and not dead do
            local r = remaining()
            if not r then
                lbl.Text = "No time limit"
            else
                if r <= 0 then kill() break end
                r = math.floor(r)
                lbl.Text = string.format("Time left: %02d:%02d:%02d", math.floor(r / 3600), math.floor(r % 3600 / 60), r % 60)
            end
            if curLic and os.clock() - lastSave > 20 then   -- remember the time, so the clock can't be turned back
                lastSave = os.clock()
                curLic.last = math.max(curLic.last, os.time())
                saveLic(curLic)
            end
            task.wait(0.25)
        end
    end)
end

local busy = false
local function attempt(key, silent)
    if busy then return end
    key = (key or ""):gsub("%s+", "")
    if key == "" then status.Text = "Enter a key first" return end
    local hwid = getHwid()
    if not hwid then status.Text = "Could not read your device ID" return end
    busy = true
    local res, err = check(key, hwid)
    busy = false
    if not res then
        status.TextColor3, status.Text = Color3.fromRGB(255, 110, 110), err
        if silent then pcall(function() if delfile and isfile(KEY_FILE) then delfile(KEY_FILE) end end) end
        return
    end
    pcall(function() if writefile then writefile(KEY_FILE, key) end end)
    AUTH.token, AUTH.hwid, AUTH.m = HttpService:GenerateGUID(false), hwid, math.random(2, 9)
    AUTH.expires, AUTH.now, AUTH.t0 = res.expires, res.now, os.clock()
    AUTH.proof = authProof()
    lastAt, lastOk = 0, false
    if not gate() then status.TextColor3, status.Text = Color3.fromRGB(255, 110, 110), "Key check failed" return end
    status.TextColor3, status.Text = Color3.fromRGB(120, 255, 160), "Key accepted"
    gui:Destroy()
    startTimer()
    task.spawn(runMain)
end

submit.Activated:Connect(function() attempt(box.Text, false) end)
box.FocusLost:Connect(function(enter) if enter then attempt(box.Text, false) end end)

-- remembered key: log in automatically
local saved
pcall(function() if isfile and isfile(KEY_FILE) then saved = readfile(KEY_FILE) end end)
if saved and saved ~= "" then
    box.Text = saved
    task.spawn(attempt, saved, true)
end
