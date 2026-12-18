local env = (getgenv and getgenv()) or _G
if env.AntiFling and env.AntiFling.Disable then
    env.AntiFling.Disable()
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TextChatService = game:GetService("TextChatService")
local me = Players.LocalPlayer

local Config = {
    OtherAngular = 50,
    OtherLinear = 100,
    SelfLimit = 250,
    SelfCalm = 50,
    Notify = true,
    Whitelist = {},
}

local AntiFling = {}
local on = false
local conns = {}
local watching = {}
local oldCollide = setmetatable({}, {__mode = "k"})
local flagged = setmetatable({}, {__mode = "k"})
local safePos = nil

local function isWhitelisted(name)
    return table.find(Config.Whitelist, name) ~= nil
end

local function say(text, color)
    if not Config.Notify then return end
    pcall(function()
        if TextChatService.ChatVersion == Enum.ChatVersion.TextChatService then
            local channels = TextChatService:FindFirstChild("TextChannels")
            local general = channels and channels:FindFirstChild("RBXGeneral")
            if general then
                general:DisplaySystemMessage(text)
                return
            end
        end
        StarterGui:SetCore("ChatMakeSystemMessage", {Text = text, Color = color})
    end)
end

local function xavier()
    for part in pairs(oldCollide) do
        if part.Parent then
            pcall(function() part.CanCollide = true end)
        end
    end
    table.clear(oldCollide)
    table.clear(flagged)
end

local function giveCollisionBack(plr)
    local data = watching[plr]
    if not data then return end
    for part in pairs(data.parts) do
        if part.Parent and oldCollide[part] then
            pcall(function() part.CanCollide = true end)
            oldCollide[part] = nil
        end
    end
end

local function stopWatching(plr)
    local data = watching[plr]
    if not data then return end
    for _, c in ipairs(data.conns) do
        c:Disconnect()
    end
    watching[plr] = nil
end

local function watchCharacter(plr, char)
    stopWatching(plr)
    local data = {parts = {}, conns = {}}
    watching[plr] = data

    local function addPart(obj)
        if obj:IsA("BasePart") then
            data.parts[obj] = true
        end
    end

    for _, obj in ipairs(char:GetDescendants()) do
        addPart(obj)
    end

    table.insert(data.conns, char.DescendantAdded:Connect(addPart))
    table.insert(data.conns, char.DescendantRemoving:Connect(function(obj)
        data.parts[obj] = nil
    end))
    flagged[plr] = nil
end

local function watchPlayer(plr)
    if plr == me then return end
    if plr.Character then
        watchCharacter(plr, plr.Character)
    end
    table.insert(conns, plr.CharacterAdded:Connect(function(char)
        if on then
            watchCharacter(plr, char)
        end
    end))
end

local function onStepped()
    for plr, data in pairs(watching) do
        if not isWhitelisted(plr.Name) then
            for part in pairs(data.parts) do
                if part.Parent and part.CanCollide then
                    oldCollide[part] = true
                    part.CanCollide = false
                end
            end
        end
    end
end

local function onHeartbeat()
    for plr, data in pairs(watching) do
        if not isWhitelisted(plr.Name) then
            local char = plr.Character
            local root = char and char:FindFirstChild("HumanoidRootPart")
            if root and (root.AssemblyAngularVelocity.Magnitude > Config.OtherAngular
                or root.AssemblyLinearVelocity.Magnitude > Config.OtherLinear) then

                if not flagged[plr] then
                    flagged[plr] = true
                    say("Fling Exploit detected, Player: " .. tostring(plr), Color3.fromRGB(255, 200, 0))
                end

                for part in pairs(data.parts) do
                    if part.Parent then
                        part.CanCollide = false
                        part.AssemblyAngularVelocity = Vector3.zero
                        part.AssemblyLinearVelocity = Vector3.zero
                    end
                end
            end
        end
    end

    local char = me.Character
    local root = char and (char.PrimaryPart or char:FindFirstChild("HumanoidRootPart"))
    if root then
        local lin = root.AssemblyLinearVelocity.Magnitude
        local ang = root.AssemblyAngularVelocity.Magnitude

        if lin > Config.SelfLimit or ang > Config.SelfLimit then
            root.AssemblyAngularVelocity = Vector3.zero
            root.AssemblyLinearVelocity = Vector3.zero
            if safePos then
                root.CFrame = safePos
            end
            say("You were flung. Neutralizing velocity.", Color3.fromRGB(255, 0, 0))
        elseif lin < Config.SelfCalm and ang < Config.SelfCalm then
            safePos = root.CFrame
        end
    end
end

function AntiFling.Enable()
    if on then return end
    on = true

    for _, plr in ipairs(Players:GetPlayers()) do
        watchPlayer(plr)
    end

    table.insert(conns, Players.PlayerAdded:Connect(watchPlayer))
    table.insert(conns, Players.PlayerRemoving:Connect(function(plr)
        stopWatching(plr)
        flagged[plr] = nil
    end))
    table.insert(conns, RunService.Stepped:Connect(function()
        pcall(onStepped)
    end))
    table.insert(conns, RunService.Heartbeat:Connect(function()
        pcall(onHeartbeat)
    end))
end

function AntiFling.Disable()
    if not on then return end
    on = false

    for _, c in ipairs(conns) do
        c:Disconnect()
    end
    table.clear(conns)

    for plr in pairs(watching) do
        stopWatching(plr)
    end

    xavier()
    safePos = nil
end

function AntiFling.Toggle()
    if on then
        AntiFling.Disable()
    else
        AntiFling.Enable()
    end
    return on
end

function AntiFling.IsEnabled()
    return on
end

function AntiFling.AddWhitelist(name)
    if typeof(name) ~= "string" or isWhitelisted(name) then
        return false
    end
    table.insert(Config.Whitelist, name)
    local plr = Players:FindFirstChild(name)
    if plr then
        giveCollisionBack(plr)
    end
    return true
end

function AntiFling.RemoveWhitelist(name)
    local i = table.find(Config.Whitelist, name)
    if not i then return false end
    table.remove(Config.Whitelist, i)
    return true
end

function AntiFling.SetWhitelist(list)
    local old = table.clone(Config.Whitelist)
    table.clear(Config.Whitelist)

    for _, name in ipairs(list) do
        if typeof(name) == "string" and not isWhitelisted(name) then
            table.insert(Config.Whitelist, name)
        end
    end

    for _, name in ipairs(Config.Whitelist) do
        if not table.find(old, name) then
            local plr = Players:FindFirstChild(name)
            if plr then
                giveCollisionBack(plr)
            end
        end
    end
end

function AntiFling.ClearWhitelist()
    table.clear(Config.Whitelist)
end

function AntiFling.GetWhitelist()
    return table.clone(Config.Whitelist)
end

function AntiFling.IsWhitelisted(name)
    return isWhitelisted(name)
end

function AntiFling.GetPlayerNames()
    local names = {}
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= me then
            table.insert(names, plr.Name)
        end
    end
    return names
end

AntiFling.xavier = xavier
AntiFling.Config = Config

env.AntiFling = AntiFling
AntiFling.Enable()

return AntiFling
