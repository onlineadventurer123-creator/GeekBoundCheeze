local Luna = loadstring(game:HttpGet(
    "https://raw.githubusercontent.com/Nebula-Softworks/Luna-Interface-Suite/refs/heads/master/source.lua",
    true
))()
print("[Hub] Luna loaded:", typeof(Luna))

local Window = Luna:CreateWindow({
    Name = "GeekBound",
    Subtitle = "",
    LogoID = "82795327169782",

    LoadingEnabled = true,
    LoadingTitle = "Luna",
    LoadingSubtitle = "Loading...",

    ConfigSettings = {
        RootFolder = nil,
        ConfigFolder = "Big Hub"
    },

    KeySystem = false
})
print("[Hub] window created:", typeof(Window))

Window:CreateHomeTab({
    SupportedExecutors = {},
    DiscordInvite = "",
    Icon = 1
})

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

--==========================================================================--
-- Shared helpers (used by more than one tab below)
--==========================================================================--

local TELEPORT_HEIGHT_OFFSET = 0 -- studs added to Y, my choice; raise it if you clip into the floor

local function teleportTo(position)
    local character = Players.LocalPlayer.Character
    local root = character and character:FindFirstChild("HumanoidRootPart")
    if not root then
        warn("[Teleport] no HumanoidRootPart, character not loaded")
        return false
    end
    character:PivotTo(CFrame.new(position + Vector3.new(0, TELEPORT_HEIGHT_OFFSET, 0)))
    root.AssemblyLinearVelocity = Vector3.zero
    return true
end

local MANUAL_HOME_NAME = nil -- e.g. "Home3"; set this to skip the House attribute
local TARGET_NAME = "GlobalLeaderboard" -- model name from you
local TARGET_HEIGHT_OFFSET = 3 -- studs above the model pivot, my choice; uncalibrated

local function getHomesFolder()
    local map = workspace:FindFirstChild("Map")
    return map and map:FindFirstChild("Homes")
end

-- Home number comes from the player attribute "House" (seen in your HomeMarker script)
local function findMyHome()
    local homes = getHomesFolder()
    if not homes then
        return nil, "Workspace.Map.Homes not found"
    end
    if MANUAL_HOME_NAME then
        return homes:FindFirstChild(MANUAL_HOME_NAME), "manual"
    end
    local houseNumber = Players.LocalPlayer:GetAttribute("House")
    if type(houseNumber) ~= "number" then
        return nil, "player attribute House is not set (yet)"
    end
    local home = homes:FindFirstChild("Home" .. houseNumber)
    if not home then
        return nil, "no Home" .. houseNumber .. " folder under Workspace.Map.Homes"
    end
    return home, "player attribute House=" .. houseNumber
end

local function targetPosition(target)
    if target:IsA("Model") then
        return target:GetPivot().Position
    end
    return target.Position
end

local function findLeaderboard()
    local home, how = findMyHome()
    if home then
        local inHome = home:FindFirstChild(TARGET_NAME, true)
        if inHome then
            return inHome, "inside " .. home.Name
        end
    end
    local homes = getHomesFolder()
    if homes then
        local besideHomes = homes:FindFirstChild(TARGET_NAME) -- direct child only
        if besideHomes then
            return besideHomes, "direct child of Homes"
        end
    end
    local map = workspace:FindFirstChild("Map")
    local inMap = map and map:FindFirstChild(TARGET_NAME) -- direct child only
    if inMap then
        return inMap, "direct child of Map"
    end
    return nil, TARGET_NAME .. " not found (home lookup said: " .. tostring(how) .. ")"
end

local function teleportToLeaderboard()
    local target, how = findLeaderboard()
    if not target then
        warn("[AutoCurfew] " .. tostring(how))
        return
    end
    if not (target:IsA("Model") or target:IsA("BasePart")) then
        warn("[AutoCurfew] " .. target:GetFullName() .. " is a " .. target.ClassName .. ", not a Model or part")
        return
    end
    print("[AutoCurfew] " .. target:GetFullName() .. " via " .. how)
    teleportTo(targetPosition(target) + Vector3.new(0, TARGET_HEIGHT_OFFSET, 0))
end

--==========================================================================--
-- Main tab: quick one-off actions
--==========================================================================--

local MainTab = Window:CreateTab({
    Name = "Main",
    Icon = "view_in_ar",
    ImageSource = "Material",
    ShowTitle = true
})

MainTab:CreateButton({
    Name = "Get 300 Tickets",
    Callback = function()
        local Event = ReplicatedStorage.MoneyRemotes.Tickets

        Event:InvokeServer(
            "won",
            300
        )
    end
})

local DEVICE_SALE_AMOUNT = 35000 -- from your capture
local DEVICE_SALE_KIND = "devicesale" -- from your capture

local function sellDevice()
    local remotes = ReplicatedStorage:FindFirstChild("MoneyRemotes")
    local change = remotes and remotes:FindFirstChild("Change")
    if not change then
        error("MoneyRemotes.Change not found")
    end
    return change:InvokeServer(DEVICE_SALE_AMOUNT, DEVICE_SALE_KIND)
end

MainTab:CreateButton({
    Name = "Sell Device",
    Callback = function()
        local ok, result = pcall(sellDevice)
        print("[DeviceSale]", ok, typeof(result), tostring(result))
    end
})

--==========================================================================--
-- Economy tab: tickets, sales and shift pay
--==========================================================================--

local EconomyTab = Window:CreateTab({
    Name = "Economy",
    Icon = "payments",
    ImageSource = "Material",
    ShowTitle = true
})

-- Auto Ticket Farm
local FARM_INTERVAL = 5 -- seconds between claims, uncalibrated
local farmToken = 0

EconomyTab:CreateToggle({
    Name = "Auto Ticket Farm",
    Description = "Claims 300 tickets every interval",
    CurrentValue = false,
    Flag = "AutoTicketFarm",
    Callback = function(Value)
        farmToken += 1
        if not Value then
            return
        end

        local myToken = farmToken
        task.spawn(function()
            while farmToken == myToken do
                local ok, err = pcall(function()
                    local remotes = ReplicatedStorage:FindFirstChild("MoneyRemotes")
                    local tickets = remotes and remotes:FindFirstChild("Tickets")
                    if not tickets then
                        error("MoneyRemotes.Tickets not found")
                    end
                    tickets:InvokeServer("won", 300)
                end)
                if not ok then
                    warn("[AutoTicketFarm] " .. tostring(err))
                end
                task.wait(FARM_INTERVAL)
            end
        end)
    end
})

-- Auto Sell
local SELL_INTERVAL = 5 -- seconds between sells, uncalibrated
local SELL_AMOUNT = 300 -- from your Cobalt capture
local sellToken = 0

EconomyTab:CreateToggle({
    Name = "Auto Sell",
    Description = "Cashes out tickets every interval",
    CurrentValue = false,
    Flag = "AutoSell",
    Callback = function(Value)
        sellToken += 1
        if not Value then
            return
        end

        local myToken = sellToken
        task.spawn(function()
            while sellToken == myToken do
                local ok, err = pcall(function()
                    local remotes = ReplicatedStorage:FindFirstChild("MoneyRemotes")
                    local tickets = remotes and remotes:FindFirstChild("Tickets")
                    if not tickets then
                        error("MoneyRemotes.Tickets not found")
                    end
                    tickets:InvokeServer("cash", SELL_AMOUNT)
                end)
                if not ok then
                    warn("[AutoSell] " .. tostring(err))
                end
                task.wait(SELL_INTERVAL)
            end
        end)
    end
})

-- Auto Device Sale
local DEVICE_SALE_INTERVAL = 5 -- seconds between sales, my choice; uncalibrated
local DEVICE_REFUSED_WAIT = 60 -- seconds to wait after a false reply, my choice; uncalibrated
local deviceSaleToken = 0

EconomyTab:CreateToggle({
    Name = "Auto Device Sale",
    Description = "Sells every interval, backs off when the server refuses",
    CurrentValue = false,
    Flag = "AutoDeviceSale",
    Callback = function(Value)
        deviceSaleToken += 1
        if not Value then
            return
        end

        local myToken = deviceSaleToken
        task.spawn(function()
            local sold = 0
            while deviceSaleToken == myToken do
                local ok, result = pcall(sellDevice)
                local waitFor = DEVICE_SALE_INTERVAL
                if not ok then
                    warn("[AutoDeviceSale] " .. tostring(result))
                elseif result == false then
                    print("[AutoDeviceSale] refused after " .. sold .. " accepted calls, waiting " .. DEVICE_REFUSED_WAIT .. "s")
                    sold = 0
                    waitFor = DEVICE_REFUSED_WAIT
                else
                    sold += 1
                    if sold == 1 then
                        print("[AutoDeviceSale] first reply: " .. tostring(result))
                    end
                end
                local deadline = os.clock() + waitFor
                while deviceSaleToken == myToken and os.clock() < deadline do
                    task.wait(0.25)
                end
            end
        end)
    end
})

-- Daily Sales Cap (slider)
local DAILY_SALES_DEFAULT = 6 -- the module's own value, from your paste
local salesModule = nil

local function findSalesModule()
    if typeof(getgc) ~= "function" then
        return nil, "executor lacks getgc"
    end
    for _, t in ipairs(getgc(true)) do
        if type(t) == "table"
            and type(rawget(t, "DAILY_SALES")) == "number"
            and rawget(t, "MEET_SECONDS") ~= nil
            and type(rawget(t, "sell")) == "function" then
            return t
        end
    end
    return nil, "sales table not found, the module may not have loaded yet"
end

local function applyDailySales(value)
    value = math.floor(tonumber(value) or DAILY_SALES_DEFAULT)
    if not salesModule then
        if value == DAILY_SALES_DEFAULT then
            return -- nothing to change, skip the memory search
        end
        local found, why = findSalesModule()
        if not found then
            warn("[DailySales] " .. tostring(why))
            return
        end
        salesModule = found
    end
    rawset(salesModule, "DAILY_SALES", value)
    print("[DailySales] cap is now " .. tostring(rawget(salesModule, "DAILY_SALES")))
end

EconomyTab:CreateSlider({
    Name = "Daily Sales Cap",
    Range = {1, 30},
    Increment = 1,
    CurrentValue = DAILY_SALES_DEFAULT,
    Flag = "DailySalesCap",
    Callback = function(Value)
        local ok, err = pcall(applyDailySales, Value)
        if not ok then
            warn("[DailySales] " .. tostring(err))
        end
    end
})

EconomyTab:CreateButton({
    Name = "Set Daily Sales 30",
    Callback = function()
        local found, why = findSalesModule()
        if not found then
            warn("[DailySales] " .. tostring(why))
            return
        end
        salesModule = found
        rawset(found, "DAILY_SALES", 30)
        print("[DailySales] button set cap to " .. tostring(rawget(found, "DAILY_SALES")))
    end
})

-- No Shift Cooldown
local SHIFT_CD_POLL = 0.5 -- seconds between resets, my choice
local shiftCdToken = 0
local dinerRecords = {}

-- Diner records from the shift module you pasted: cooldownUntil number, prompts table, model Instance
local function findDinerRecords()
    if typeof(getgc) ~= "function" then
        return nil, "executor lacks getgc"
    end
    local found = {}
    for _, t in ipairs(getgc(true)) do
        if type(t) == "table"
            and type(rawget(t, "cooldownUntil")) == "number"
            and type(rawget(t, "prompts")) == "table"
            and typeof(rawget(t, "model")) == "Instance" then
            found[#found + 1] = t
        end
    end
    if #found == 0 then
        return nil, "no diner records found, the shift module may not have started yet"
    end
    return found
end

EconomyTab:CreateToggle({
    Name = "No Shift Cooldown",
    Description = "Resets every diner's client-side shift cooldown",
    CurrentValue = false,
    Flag = "NoShiftCooldown",
    Callback = function(Value)
        shiftCdToken += 1
        if not Value then
            return
        end

        local myToken = shiftCdToken
        task.spawn(function()
            local lastErr
            while shiftCdToken == myToken do
                local ok, err = pcall(function()
                    if #dinerRecords == 0 then
                        local found, why = findDinerRecords()
                        if not found then
                            error(why)
                        end
                        dinerRecords = found
                        print("[ShiftCD] found " .. #found .. " diner records")
                    end
                    for _, rec in ipairs(dinerRecords) do
                        rawset(rec, "cooldownUntil", 0)
                    end
                end)
                if not ok and tostring(err) ~= lastErr then
                    lastErr = tostring(err)
                    warn("[ShiftCD] " .. lastErr)
                end
                task.wait(SHIFT_CD_POLL)
            end
        end)
    end
})

-- Auto Shift (server cooldown ~22s, measured with the ShiftProbe)
local SHIFT_ARG = 100
local SHIFT_KIND = "shift"
local SHIFT_PAID_WAIT = 23 -- seconds after a payout, a little over the measured 22.4, my choice
local SHIFT_RETRY_WAIT = 2 -- seconds between tries after a refusal, my choice
local SHIFT_LONG_REFUSAL = 120 -- seconds of nonstop refusals before assuming a longer limit, my choice
local shiftToken = 0

EconomyTab:CreateToggle({
    Name = "Auto Shift",
    Description = "Claims shift pay every ~23s, retries while the server cooldown runs",
    CurrentValue = false,
    Flag = "AutoShift",
    Callback = function(Value)
        shiftToken += 1
        if not Value then
            return
        end

        local myToken = shiftToken
        task.spawn(function()
            local paid = 0
            local refusedSince = nil
            while shiftToken == myToken do
                local ok, result = pcall(function()
                    local remotes = ReplicatedStorage:FindFirstChild("MoneyRemotes")
                    local change = remotes and remotes:FindFirstChild("Change")
                    if not change then
                        error("MoneyRemotes.Change not found")
                    end
                    return change:InvokeServer(SHIFT_ARG, SHIFT_KIND)
                end)

                local waitFor = SHIFT_RETRY_WAIT
                if not ok then
                    warn("[AutoShift] " .. tostring(result))
                elseif result == false then
                    refusedSince = refusedSince or os.clock()
                    if os.clock() - refusedSince > SHIFT_LONG_REFUSAL then
                        warn("[AutoShift] refused for over " .. SHIFT_LONG_REFUSAL .. "s, maybe a daily earning limit, backing off to 30s tries")
                        waitFor = 30
                    end
                else
                    paid += 1
                    refusedSince = nil
                    waitFor = SHIFT_PAID_WAIT
                    print("[AutoShift] paid call #" .. paid)
                end

                local deadline = os.clock() + waitFor
                while shiftToken == myToken and os.clock() < deadline do
                    task.wait(0.25)
                end
            end
        end)
    end
})

--==========================================================================--
-- Teleport tab: fixed spots and home lookup
--==========================================================================--

local TeleportTab = Window:CreateTab({
    Name = "Teleport",
    Icon = "near_me",
    ImageSource = "Material",
    ShowTitle = true
})

-- Coordinates from you, as (X, Y, Z)
local TeleportSpots = {
    { Name = "Bathroom",     Position = Vector3.new(396, 3, -38) },
    { Name = "Sewer Dealer", Position = Vector3.new(539, -38, 13) },
    { Name = "Arcade",       Position = Vector3.new(1033, 3, -33) },
}

for _, spot in ipairs(TeleportSpots) do
    TeleportTab:CreateButton({
        Name = "Teleport: " .. spot.Name,
        Callback = function()
            teleportTo(spot.Position)
        end
    })
end

TeleportTab:CreateButton({
    Name = "Teleport: Global Leaderboard",
    Callback = function()
        local target, how = findLeaderboard()
        if not target then
            warn("[Leaderboard] " .. tostring(how))
            return
        end
        if not (target:IsA("Model") or target:IsA("BasePart")) then
            warn("[Leaderboard] " .. target:GetFullName() .. " is a " .. target.ClassName .. ", not a Model or part")
            return
        end
        print("[Leaderboard] " .. target:GetFullName() .. " via " .. how)
        teleportTo(targetPosition(target) + Vector3.new(0, TARGET_HEIGHT_OFFSET, 0))
    end
})

TeleportTab:CreateButton({
    Name = "Dump My Home",
    Callback = function()
        local home, how = findMyHome()
        if not home then
            warn("[Dump] " .. tostring(how))
            return
        end
        print("[Dump] " .. home:GetFullName() .. " via " .. how)
        for k, v in pairs(home:GetAttributes()) do
            print("  attr " .. k .. " = " .. tostring(v))
        end
        for _, d in ipairs(home:GetDescendants()) do
            print("  " .. d.ClassName .. " " .. d:GetFullName())
        end
    end
})

local DUMP_LINE_CAP = 150 -- lines printed per home, my choice

local function describeInteresting(d)
    if d:IsA("ValueBase") then
        return d.ClassName .. " " .. d:GetFullName() .. " = " .. tostring(d.Value)
    end
    if d:IsA("TextLabel") or d:IsA("TextButton") then
        return d.ClassName .. " " .. d:GetFullName() .. " text=" .. d.Text
    end
    local parts = {}
    for k, v in pairs(d:GetAttributes()) do
        parts[#parts + 1] = k .. "=" .. tostring(v)
    end
    if #parts > 0 then
        return d.ClassName .. " " .. d:GetFullName() .. " attrs: " .. table.concat(parts, ", ")
    end
    return nil
end

TeleportTab:CreateButton({
    Name = "Dump All Homes",
    Callback = function()
        local homes = getHomesFolder()
        if not homes then
            warn("[DumpAll] Workspace.Map.Homes not found")
            return
        end
        for _, home in ipairs(homes:GetChildren()) do
            print("[DumpAll] ===== " .. home:GetFullName() .. " =====")
            local printed = 0
            local function emit(line)
                if printed < DUMP_LINE_CAP then
                    print("  " .. line)
                    printed += 1
                end
            end
            local own = describeInteresting(home)
            if own then emit(own) end
            for _, d in ipairs(home:GetDescendants()) do
                local line = describeInteresting(d)
                if line then emit(line) end
                if d.Name == TARGET_NAME then
                    emit("TARGET " .. d.ClassName .. " " .. d:GetFullName())
                end
            end
            if printed >= DUMP_LINE_CAP then
                print("  (capped at " .. DUMP_LINE_CAP .. " lines)")
            end
        end
    end
})

--==========================================================================--
-- Player tab: things that change your own character
--==========================================================================--

local PlayerTab = Window:CreateTab({
    Name = "Player",
    Icon = "person",
    ImageSource = "Material",
    ShowTitle = true
})

-- Noclip (wrapped, so an error here can never stop the other tabs)
local noclipOk, noclipErr = pcall(function()
    local Workspace = workspace
    local Plr = Players.LocalPlayer
    local Stepped

    PlayerTab:CreateToggle({
        Name = "Noclip",
        Description = "Walk through walls and objects",
        CurrentValue = false,
        Flag = "Noclip",
        Callback = function(Value)
            if Stepped then
                Stepped:Disconnect()
                Stepped = nil
            end
            if not Value then
                return
            end
            Stepped = RunService.Stepped:Connect(function()
                for _, b in pairs(Workspace:GetChildren()) do
                    if b.Name == Plr.Name then
                        for _, v in pairs(b:GetChildren()) do
                            if v:IsA("BasePart") then
                                v.CanCollide = false
                            end
                        end
                    end
                end
            end)
        end
    })
end)

if noclipOk then
    print("[Noclip] toggle built")
else
    warn("[Noclip] failed to build: " .. tostring(noclipErr))
end

-- WalkSpeed (customizable, wrapped so it can't stop the other tabs)
local WALKSPEED_DEFAULT = 16 -- Roblox's own default, my choice as the slider start
local walkSpeedValue = WALKSPEED_DEFAULT
local walkSpeedEnabled = false
local walkSpeedConn = nil

local walkSpeedOk, walkSpeedErr = pcall(function()
    PlayerTab:CreateToggle({
        Name = "Custom WalkSpeed",
        Description = "Overrides WalkSpeed every frame while on",
        CurrentValue = false,
        Flag = "CustomWalkSpeedEnabled",
        Callback = function(Value)
            walkSpeedEnabled = Value
            if walkSpeedConn then
                walkSpeedConn:Disconnect()
                walkSpeedConn = nil
            end
            if not Value then
                local char = Players.LocalPlayer.Character
                local hum = char and char:FindFirstChildOfClass("Humanoid")
                if hum then
                    hum.WalkSpeed = WALKSPEED_DEFAULT
                end
                return
            end
            walkSpeedConn = RunService:BindToRenderStep("CustomWalkSpeed", Enum.RenderPriority.Camera.Value + 5, function()
                local char = Players.LocalPlayer.Character
                local hum = char and char:FindFirstChildOfClass("Humanoid")
                if hum then
                    hum.WalkSpeed = walkSpeedValue
                end
            end) or true
        end
    })

    PlayerTab:CreateSlider({
        Name = "WalkSpeed Value",
        Range = {16, 150},
        Increment = 1,
        CurrentValue = WALKSPEED_DEFAULT,
        Flag = "CustomWalkSpeedValue",
        Callback = function(Value)
            walkSpeedValue = Value
        end
    })
end)

if walkSpeedOk then
    print("[WalkSpeed] toggle built")
else
    warn("[WalkSpeed] failed to build: " .. tostring(walkSpeedErr))
end

-- Infinite Stamina (customizable, unconfirmed path: LocalPlayer.PlayerScripts.GameClient.Player)
local STAMINA_DEFAULT = 999999 -- your pasted value, my default for the slider
local staminaValue = STAMINA_DEFAULT
local staminaToken = 0
local staminaModule = nil

local staminaOk, staminaErr = pcall(function()
    PlayerTab:CreateToggle({
        Name = "Infinite Stamina",
        Description = "Keeps stamina at the value below and clears winded",
        CurrentValue = false,
        Flag = "InfiniteStamina",
        Callback = function(Value)
            staminaToken += 1
            if not Value then
                return
            end

            local myToken = staminaToken
            task.spawn(function()
                while staminaToken == myToken do
                    local ok, err = pcall(function()
                        if not staminaModule then
                            staminaModule = require(
                                Players.LocalPlayer:WaitForChild("PlayerScripts")
                                    :WaitForChild("GameClient")
                                    :WaitForChild("Player")
                            )
                            staminaModule.maxStamina = function()
                                return staminaValue
                            end
                        end
                        staminaModule.stamina = staminaValue
                        staminaModule.winded = false
                    end)
                    if not ok then
                        warn("[Stamina] " .. tostring(err))
                        task.wait(2)
                    else
                        task.wait(0.5)
                    end
                end
            end)
        end
    })

    PlayerTab:CreateSlider({
        Name = "Stamina Value",
        Range = {100, 999999},
        Increment = 100,
        CurrentValue = STAMINA_DEFAULT,
        Flag = "InfiniteStaminaValue",
        Callback = function(Value)
            staminaValue = Value
        end
    })
end)

if staminaOk then
    print("[Stamina] toggle built")
else
    warn("[Stamina] failed to build: " .. tostring(staminaErr))
end

--==========================================================================--
-- World tab: things that run against the map/server on their own
--==========================================================================--

local WorldTab = Window:CreateTab({
    Name = "World",
    Icon = "public",
    ImageSource = "Material",
    ShowTitle = true
})

-- Auto Curfew
local CURFEW_TELEPORT_MINUTE = 21 * 60 + 31 -- 9:31 PM, minutes after midnight; your time, read as PM
local CLOCK_POLL = 0.25 -- seconds between clock checks, my choice
local MAX_CLOCK_JUMP = 10 -- game minutes; a bigger jump (stall, sleep) is ignored, my choice
local curfewToken = 0

-- Constants copied from the game's clock module you pasted
local CLOCK_DAY_START = 420
local CLOCK_SCHOOL_START = 555
local CLOCK_SCHOOL_END = 945
local CLOCK_SLOW = 2.5
local CLOCK_MORNING = CLOCK_SCHOOL_START - CLOCK_DAY_START
local CLOCK_SCHOOL = (CLOCK_SCHOOL_END - CLOCK_SCHOOL_START) * CLOCK_SLOW
local CLOCK_EVENING = CLOCK_DAY_START + 1440 - CLOCK_SCHOOL_END
local CLOCK_DAY_SECONDS = CLOCK_MORNING + CLOCK_SCHOOL + CLOCK_EVENING

-- Returns game minutes after midnight, or nil if ClockStart is not a number
local function gameMinutes()
    local start = workspace:GetAttribute("ClockStart")
    if type(start) ~= "number" then
        return nil
    end
    local seconds = math.max(workspace:GetServerTimeNow() - start, 0) % CLOCK_DAY_SECONDS
    local minutes
    if seconds < CLOCK_MORNING then
        minutes = CLOCK_DAY_START + seconds
    else
        local school = seconds - CLOCK_MORNING
        if school < CLOCK_SCHOOL then
            minutes = CLOCK_SCHOOL_START + school / CLOCK_SLOW
        else
            minutes = CLOCK_SCHOOL_END + (school - CLOCK_SCHOOL)
        end
    end
    return minutes % 1440
end

WorldTab:CreateToggle({
    Name = "Auto Curfew",
    Description = "Teleports to Global Leaderboard at 9:31 PM game time",
    CurrentValue = false,
    Flag = "AutoCurfew",
    Callback = function(Value)
        curfewToken += 1
        if not Value then
            return
        end

        local myToken = curfewToken
        task.spawn(function()
            local warnedNoClock = false
            local previous = gameMinutes()
            while curfewToken == myToken do
                task.wait(CLOCK_POLL)
                local current = gameMinutes()
                if current == nil then
                    if not warnedNoClock then
                        warn("[AutoCurfew] workspace attribute ClockStart is not a number, waiting")
                        warnedNoClock = true
                    end
                elseif previous ~= nil
                    and previous < CURFEW_TELEPORT_MINUTE
                    and current >= CURFEW_TELEPORT_MINUTE
                    and current - previous < MAX_CLOCK_JUMP then
                    local ok, err = pcall(teleportToLeaderboard)
                    if not ok then
                        warn("[AutoCurfew] " .. tostring(err))
                    end
                end
                previous = current
            end
        end)
    end
})

-- Auto Cash Pickup
local CASH_INTERVAL = 1 -- seconds between sweeps, from you
local CASH_PROMPT_RANGE = 7 -- MaxActivationDistance in the CashDrops module you pasted
local CASH_STAND_OFFSET = Vector3.new(0, 3, 0) -- where I stand relative to the drop, my choice
local cashToken = 0

local function collectCash(drop)
    local prompt = drop:FindFirstChildOfClass("ProximityPrompt")
    if not prompt or not prompt.Enabled then
        return
    end
    if typeof(fireproximityprompt) == "function" then
        fireproximityprompt(prompt)
    else
        prompt:InputHoldBegin()
        task.wait(0.05)
        prompt:InputHoldEnd()
    end
end

local function sweepCash(myToken)
    local folder = workspace:FindFirstChild("CashDrops")
    local character = Players.LocalPlayer.Character
    local root = character and character:FindFirstChild("HumanoidRootPart")
    if not folder or not root then
        return
    end

    local origin
    for _, drop in ipairs(folder:GetChildren()) do
        if cashToken ~= myToken then
            break
        end
        if drop:IsA("BasePart") and drop.Name == "Cash" and drop.Parent then
            if (root.Position - drop.Position).Magnitude > CASH_PROMPT_RANGE - 1 then
                origin = origin or character:GetPivot()
                character:PivotTo(CFrame.new(drop.Position + CASH_STAND_OFFSET))
                root.AssemblyLinearVelocity = Vector3.zero
                task.wait(0.1)
            end
            collectCash(drop)
        end
    end
    if origin then
        character:PivotTo(origin)
        root.AssemblyLinearVelocity = Vector3.zero
    end
end

WorldTab:CreateToggle({
    Name = "Auto Cash Pickup",
    Description = "Grabs every dropped cash pile each second",
    CurrentValue = false,
    Flag = "AutoCashPickup",
    Callback = function(Value)
        cashToken += 1
        if not Value then
            return
        end

        local myToken = cashToken
        task.spawn(function()
            while cashToken == myToken do
                local ok, err = pcall(sweepCash, myToken)
                if not ok then
                    warn("[AutoCash] " .. tostring(err))
                end
                task.wait(CASH_INTERVAL)
            end
        end)
    end
})

-- Force Cash Drops
local CASH_SPAWN_INTERVAL = 5 -- seconds between spawn attempts, my choice; uncalibrated
local CASH_MAX_LIVE = 3 -- same cap as the module's own 3-drop limit; raise to test, my choice
local cashSpawnToken = 0
local spawnNearFn = nil

-- Finds the module's spawnNear by name, then confirms it by its CashDrops folder upvalue
local function findSpawnNear()
    if typeof(getgc) ~= "function" or not (debug and debug.getupvalues) then
        return nil, "executor lacks getgc or debug.getupvalues"
    end
    for _, f in ipairs(getgc()) do
        if type(f) == "function" and debug.info(f, "n") == "spawnNear" then
            local okUp, ups = pcall(debug.getupvalues, f)
            if okUp then
                for _, up in pairs(ups) do
                    if typeof(up) == "Instance" and up.Name == "CashDrops" then
                        return f
                    end
                end
            end
        end
    end
    return nil, "spawnNear not found, the module may not have started yet"
end

local function liveCashCount()
    local folder = workspace:FindFirstChild("CashDrops")
    if not folder then
        return 0
    end
    local n = 0
    for _, c in ipairs(folder:GetChildren()) do
        if c.Name == "Cash" then
            n += 1
        end
    end
    return n
end

WorldTab:CreateToggle({
    Name = "Force Cash Drops",
    Description = "Spawns cash drops on demand instead of waiting 90-150 seconds",
    CurrentValue = false,
    Flag = "ForceCashDrops",
    Callback = function(Value)
        cashSpawnToken += 1
        if not Value then
            return
        end

        local myToken = cashSpawnToken
        task.spawn(function()
            local lastErr
            while cashSpawnToken == myToken do
                local ok, err = pcall(function()
                    if not spawnNearFn then
                        local f, why = findSpawnNear()
                        if not f then
                            error(why)
                        end
                        spawnNearFn = f
                    end
                    local character = Players.LocalPlayer.Character
                    local root = character and character:FindFirstChild("HumanoidRootPart")
                    if root and liveCashCount() < CASH_MAX_LIVE then
                        spawnNearFn(root.Position)
                    end
                end)
                if not ok and tostring(err) ~= lastErr then
                    lastErr = tostring(err)
                    warn("[ForceCash] " .. lastErr)
                end
                task.wait(CASH_SPAWN_INTERVAL)
            end
        end)
    end
})

--==========================================================================--
-- Weapons tab: cooldown removal, infinite ammo, auto fire
--==========================================================================--

local WeaponsTab = Window:CreateTab({
    Name = "Weapons",
    Icon = "gavel",
    ImageSource = "Material",
    ShowTitle = true
})

local weaponModule = nil
local weaponUps = {} -- cache of upvalue indices by name

local function getWeaponModule()
    if weaponModule then
        return weaponModule
    end
    local ps = Players.LocalPlayer:FindFirstChild("PlayerScripts")
    if not ps then return nil end
    local gc = ps:FindFirstChild("GameClient")
    if not gc then return nil end
    local w = gc:FindFirstChild("Weapons") or gc:FindFirstChild("Weapon")
    if not w then return nil end
    weaponModule = require(w)
    return weaponModule
end

local function findUpvalue(fn, name)
    for i = 1, 100 do
        local n, v = debug.getupvalue(fn, i)
        if not n then break end
        if n == name then
            return i, v
        end
    end
    return nil
end

local function cacheWeaponUps()
    local mod = getWeaponModule()
    if not mod or not mod.attack then return false end
    local fn = mod.attack
    for _, name in ipairs({ "mag", "u71", "u15", "u16" }) do
        local idx = findUpvalue(fn, name)
        if idx then
            weaponUps[name] = idx
        end
    end
    return #weaponUps > 0
end

local function setUpvalue(name, value)
    if not weaponUps[name] then return false end
    local mod = getWeaponModule()
    if not mod or not mod.attack then return false end
    debug.setupvalue(mod.attack, weaponUps[name], value)
    return true
end

-- Infinite Ammo
local ammoToken = 0
WeaponsTab:CreateToggle({
    Name = "Infinite Ammo",
    Description = "Keeps the airsoft magazine full",
    CurrentValue = false,
    Flag = "InfiniteAmmo",
    Callback = function(Value)
        ammoToken += 1
        if not Value then return end
        local myToken = ammoToken
        task.spawn(function()
            while ammoToken == myToken do
                local ok = pcall(function()
                    if not cacheWeaponUps() then return end
                    local mod = getWeaponModule()
                    if mod and mod.out == "airsoft" then
                        local idx = weaponUps["mag"]
                        if idx then
                            local _, current = debug.getupvalue(mod.attack, idx)
                            local maxMag = 20 -- WeaponData.list.airsoft.mag
                            if type(current) == "number" and current < maxMag then
                                debug.setupvalue(mod.attack, idx, maxMag)
                            end
                        end
                    end
                end)
                task.wait(0.25)
            end
        end)
    end
})

-- No Swing Cooldown
local swingCdToken = 0
WeaponsTab:CreateToggle({
    Name = "No Swing Cooldown",
    Description = "Removes the per-shot delay between swings",
    CurrentValue = false,
    Flag = "NoSwingCooldown",
    Callback = function(Value)
        swingCdToken += 1
        if not Value then return end
        local myToken = swingCdToken
        task.spawn(function()
            while swingCdToken == myToken do
                local ok = pcall(function()
                    if not cacheWeaponUps() then return end
                    local idx = weaponUps["u71"]
                    if idx then
                        local mod = getWeaponModule()
                        local _, current = debug.getupvalue(mod.attack, idx)
                        if type(current) == "number" and current > 0 then
                            debug.setupvalue(mod.attack, idx, 0)
                        end
                    end
                end)
                task.wait(0.05)
            end
        end)
    end
})


local koCdToken = 0
WeaponsTab:CreateToggle({
    Name = "No KO Cooldown",
    Description = "Removes the 60s cooldown after a knockout",
    CurrentValue = false,
    Flag = "NoKOCooldown",
    Callback = function(Value)
        koCdToken += 1
        if not Value then return end
        local myToken = koCdToken
        task.spawn(function()
            while koCdToken == myToken do
                local ok = pcall(function()
                    if not cacheWeaponUps() then return end
                    local idx = weaponUps["u15"]
                    if idx then
                        local mod = getWeaponModule()
                        local _, table = debug.getupvalue(mod.attack, idx)
                        if type(table) == "table" then
                            for k, v in pairs(table) do
                                if type(v) == "number" and v > os.clock() then
                                    table[k] = 0
                                end
                            end
                        end
                    end
                end)
                task.wait(0.1)
            end
        end)
    end
})

-- Auto Fire
local autoFireToken = 0
WeaponsTab:CreateToggle({
    Name = "Auto Fire",
    Description = "Spams attack every frame while a weapon is out",
    CurrentValue = false,
    Flag = "AutoFire",
    Callback = function(Value)
        autoFireToken += 1
        if not Value then return end
        local myToken = autoFireToken
        task.spawn(function()
            while autoFireToken == myToken do
                local ok = pcall(function()
                    local mod = getWeaponModule()
                    if mod and mod.out then
                        mod.attack()
                    end
                end)
                task.wait()
            end
        end)
    end
})   

--==========================================================================--
-- Theme and Settings
--==========================================================================--

local ThemeTab = Window:CreateTab({
    Name = "Theme",
    Icon = "palette",
    ImageSource = "Material",
    ShowTitle = true
})

ThemeTab:BuildThemeSection()

local SettingsTab = Window:CreateTab({
    Name = "Settings",
    Icon = "settings",
    ImageSource = "Material",
    ShowTitle = true
})

SettingsTab:BuildConfigSection()

print("[Hub] reached the end")
