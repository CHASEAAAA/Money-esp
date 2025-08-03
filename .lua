--[[
    Dress To Impress MoneyESP by: L0st_Illusi0n
    Version: 2.1 (Fixed)
    This script creates a ESP for money in "Dress To Impress" game.
    Features: Money ESP, Gold Money ESP, Gold Money Notifications and Sound Notifications.

    FIXES:
    - Added proper error handling and validation
    - Fixed memory leaks with proper cleanup
    - Improved performance with better event management
    - Added safety checks for missing objects
    - Fixed potential infinite loops
    - Better resource management
]]

-- Prevent multiple instances
if workspace:FindFirstChild("MoneyESP_Container") then
    warn("[MoneyESP] Script already loaded")
    pcall(function()
        game.StarterGui:SetCore("SendNotification", {
            Title = "MoneyESP",
            Text = "Script Already Loaded, Canceling Execution",
            Duration = 5
        })
    end)
    return
end

-- Services
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local StarterGui = game:GetService("StarterGui")

-- Configuration
local RESPAWN_TIME = 120
local UPDATE_INTERVAL = 0.2
local GOLD_MONEY_ASSET_ID = "17116160495"

-- Variables
local moneyFolder = workspace:FindFirstChild("CollectibleMoney")
local containerName = "MoneyESP_Container"
local highlightName = "MoneyESP_Highlight"
local activeTimers = {}
local lastTransparency = {}
local connections = {}
local isRunning = true

-- Create notification sound with error handling
local notificationSound
pcall(function()
    notificationSound = Instance.new("Sound")
    notificationSound.SoundId = "rbxassetid://644569388"
    notificationSound.Volume = 0.5 -- Reduced volume
    notificationSound.Parent = SoundService
end)

-- Utility Functions
local function safeNotify(title, text, duration)
    pcall(function()
        StarterGui:SetCore("SendNotification", {
            Title = title,
            Text = text,
            Duration = duration or 5
        })
    end)
end

local function safePlaySound()
    if notificationSound then
        pcall(function()
            notificationSound:Play()
        end)
    end
end

local function formatTime(seconds)
    if not seconds or seconds < 0 then return "0:00" end
    local mins = math.floor(seconds / 60)
    local secs = seconds % 60
    return string.format("%d:%02d", mins, secs)
end

local function isValidPart(part)
    return part and part.Parent and part:IsA("BasePart")
end

local function isGoldDecal(decal)
    if not decal or not decal.Texture then return false end
    
    local success, result = pcall(function()
        if typeof(decal.Texture) == "string" then
            local assetId = decal.Texture:match("rbxassetid://(%d+)") or decal.Texture:match("(%d+)")
            return assetId == GOLD_MONEY_ASSET_ID
        end
        return false
    end)
    
    return success and result
end

-- Timer Management
local function createRespawnBillboard(part, duration)
    if not isValidPart(part) or not duration or duration <= 0 then return end
    
    -- Clean up existing timer
    if activeTimers[part] then
        activeTimers[part]:Disconnect()
        activeTimers[part] = nil
    end
    
    -- Remove existing billboard
    local existing = part:FindFirstChild("MoneyESP_RespawnTimer")
    if existing then existing:Destroy() end
    
    local success, billboard = pcall(function()
        local bb = Instance.new("BillboardGui")
        bb.Name = "MoneyESP_RespawnTimer"
        bb.Size = UDim2.new(0, 100, 0, 40)
        bb.StudsOffset = Vector3.new(0, 2, 0)
        bb.AlwaysOnTop = true
        bb.Adornee = part
        bb.Parent = part
        
        local textLabel = Instance.new("TextLabel")
        textLabel.Size = UDim2.new(1, 0, 1, 0)
        textLabel.BackgroundTransparency = 1
        textLabel.TextStrokeTransparency = 0.5
        textLabel.TextStrokeColor3 = Color3.new(0, 0, 0)
        textLabel.Font = Enum.Font.SourceSansBold
        textLabel.TextScaled = true
        textLabel.Parent = bb
        
        return bb, textLabel
    end)
    
    if not success or not billboard then return end
    
    local textLabel = billboard:FindFirstChild("TextLabel")
    if not textLabel then return end
    
    local startTime = tick()
    local soonMode = false
    
    local function update()
        if not isValidPart(part) or not billboard.Parent then
            if activeTimers[part] then
                activeTimers[part]:Disconnect()
                activeTimers[part] = nil
            end
            return
        end
        
        local elapsed = tick() - startTime
        local remaining = math.max(0, math.ceil(duration - elapsed))
        
        local hasVisibleDecal = false
        pcall(function()
            for _, child in ipairs(part:GetChildren()) do
                if child:IsA("Decal") and child.Transparency == 0 then
                    hasVisibleDecal = true
                    break
                end
            end
        end)
        
        if remaining > 0 then
            textLabel.Text = "Respawn: " .. formatTime(remaining)
            soonMode = false
        elseif not hasVisibleDecal then
            textLabel.Text = "Respawn: Soon"
            soonMode = true
        end
        
        -- Color coding based on time remaining
        if remaining > 60 then
            textLabel.TextColor3 = Color3.new(1, 0, 0) -- Red
            billboard.MaxDistance = 25
        elseif remaining > 30 then
            textLabel.TextColor3 = Color3.new(1, 1, 0) -- Yellow
            billboard.MaxDistance = 50
        else
            textLabel.TextColor3 = Color3.new(0, 1, 0) -- Green
            billboard.MaxDistance = math.huge
        end
        
        -- Clean up when money respawns
        if (soonMode or remaining <= 0) and hasVisibleDecal then
            pcall(function() billboard:Destroy() end)
            if activeTimers[part] then
                activeTimers[part]:Disconnect()
                activeTimers[part] = nil
            end
        end
    end
    
    update()
    local conn = RunService.RenderStepped:Connect(update)
    activeTimers[part] = conn
end

local function removeRespawnBillboard(part)
    if not part then return end
    
    local bb = part:FindFirstChild("MoneyESP_RespawnTimer")
    if bb then pcall(function() bb:Destroy() end) end
    
    if activeTimers[part] then
        activeTimers[part]:Disconnect()
        activeTimers[part] = nil
    end
end

-- Container Management
local function getOrCreateContainer()
    local container = workspace:FindFirstChild(containerName)
    if not container then
        local success, newContainer = pcall(function()
            local c = Instance.new("Model")
            c.Name = containerName
            c.Parent = workspace
            
            local highlight = Instance.new("Highlight")
            highlight.Name = highlightName
            highlight.FillColor = Color3.fromRGB(255, 0, 255)
            highlight.OutlineColor = Color3.fromRGB(255, 255, 255)
            highlight.FillTransparency = 0.25
            highlight.OutlineTransparency = 0.25
            highlight.Parent = c
            
            return c
        end)
        
        if success then
            container = newContainer
        end
    end
    return container
end

local function clearContainer()
    local container = workspace:FindFirstChild(containerName)
    if not container then return end
    
    pcall(function()
        for _, child in ipairs(container:GetChildren()) do
            if not child:IsA("Highlight") then
                child:Destroy()
            end
        end
    end)
end

-- ESP Management
local function syncClones()
    if not moneyFolder or not isRunning then return end
    
    local container = getOrCreateContainer()
    if not container then return end
    
    clearContainer()
    
    pcall(function()
        for _, part in ipairs(moneyFolder:GetDescendants()) do
            if not isValidPart(part) then continue end
            
            local hasVisibleDecal = false
            local isGold = false
            
            for _, child in ipairs(part:GetChildren()) do
                if child:IsA("Decal") and child.Transparency == 0 then
                    hasVisibleDecal = true
                    if isGoldDecal(child) then
                        isGold = true
                    end
                end
            end
            
            if hasVisibleDecal then
                if isGold then
                    -- Handle gold money
                    if not part:FindFirstChild("GoldMoneyESP_Highlight") then
                        pcall(function()
                            local goldHighlight = Instance.new("Highlight")
                            goldHighlight.Name = "GoldMoneyESP_Highlight"
                            goldHighlight.FillColor = Color3.fromRGB(255, 255, 0)
                            goldHighlight.OutlineColor = Color3.fromRGB(255, 255, 255)
                            goldHighlight.FillTransparency = 0.25
                            goldHighlight.OutlineTransparency = 0.25
                            goldHighlight.Parent = part
                            
                            safeNotify("MoneyESP", "Gold Money Spawned", 7.5)
                            
                            -- Play notification sounds
                            spawn(function()
                                for i = 1, 3 do
                                    safePlaySound()
                                    if i < 3 then task.wait(1) end
                                end
                            end)
                        end)
                    end
                    part.Transparency = 0
                else
                    -- Handle regular money
                    pcall(function()
                        local clone = part:Clone()
                        clone.Name = part:GetFullName():gsub("[%.%/\\]", "_")
                        clone.Parent = container
                        clone.Anchored = true
                        clone.CanCollide = false
                        clone.Transparency = 0
                        clone.CFrame = part.CFrame
                        clone:SetAttribute("OriginalRef", part:GetDebugId(1))
                    end)
                end
            else
                -- Hide money and remove gold highlight
                local goldHighlight = part:FindFirstChild("GoldMoneyESP_Highlight")
                if goldHighlight then
                    pcall(function() goldHighlight:Destroy() end)
                end
                part.Transparency = 1
            end
        end
    end)
end

local function refreshMoneyESP()
    if not isRunning then return end
    
    syncClones()
    
    local container = workspace:FindFirstChild(containerName)
    if container then
        pcall(function()
            for _, clone in ipairs(container:GetChildren()) do
                if clone:IsA("BasePart") then
                    removeRespawnBillboard(clone)
                end
            end
        end)
    end
end

-- Event Handlers
local function onDecalTransparencyChanged(decal)
    if not decal or not decal.Parent then return end
    
    local parentPart = decal.Parent
    if not isValidPart(parentPart) then return end
    
    local prev = lastTransparency[decal]
    local curr = decal.Transparency
    lastTransparency[decal] = curr
    
    if prev == 0 and curr == 1 then
        createRespawnBillboard(parentPart, RESPAWN_TIME)
    elseif prev == 1 and curr == 0 then
        removeRespawnBillboard(parentPart)
    end
end

local function connectDecal(decal)
    if not decal or not decal:IsA("Decal") then return end
    
    lastTransparency[decal] = decal.Transparency
    
    local conn = decal:GetPropertyChangedSignal("Transparency"):Connect(function()
        onDecalTransparencyChanged(decal)
        task.spawn(refreshMoneyESP)
    end)
    
    table.insert(connections, conn)
end

-- Position Update Loop
local function startPositionUpdater()
    local conn = RunService.RenderStepped:Connect(function()
        if not isRunning then return end
        
        local container = workspace:FindFirstChild(containerName)
        if not container or not moneyFolder then return end
        
        pcall(function()
            for _, clone in ipairs(container:GetChildren()) do
                if not clone:IsA("BasePart") then continue end
                
                local originalRef = clone:GetAttribute("OriginalRef")
                if not originalRef then continue end
                
                for _, part in ipairs(moneyFolder:GetDescendants()) do
                    if isValidPart(part) and part:GetDebugId(1) == originalRef then
                        clone.CFrame = part.CFrame
                        clone.Size = part.Size
                        break
                    end
                end
            end
        end)
        
        task.wait(UPDATE_INTERVAL)
    end)
    
    table.insert(connections, conn)
end

-- Cleanup Function
local function cleanup()
    isRunning = false
    
    -- Disconnect all connections
    for _, conn in ipairs(connections) do
        if conn then
            pcall(function() conn:Disconnect() end)
        end
    end
    connections = {}
    
    -- Clean up timers
    for part, timer in pairs(activeTimers) do
        if timer then
            pcall(function() timer:Disconnect() end)
        end
    end
    activeTimers = {}
    
    -- Clean up container
    local container = workspace:FindFirstChild(containerName)
    if container then
        pcall(function() container:Destroy() end)
    end
    
    -- Clean up sound
    if notificationSound then
        pcall(function() notificationSound:Destroy() end)
    end
    
    lastTransparency = {}
    
    print("[MoneyESP] Cleanup completed")
end

-- Initialization
if not moneyFolder then
    warn("[MoneyESP] CollectibleMoney folder not found!")
    safeNotify("MoneyESP", "Error: CollectibleMoney folder not found", 5)
    return
end

-- Connect existing decals
pcall(function()
    for _, desc in ipairs(moneyFolder:GetDescendants()) do
        if desc:IsA("Decal") then
            connectDecal(desc)
        end
    end
end)

-- Connect folder events
if moneyFolder then
    local addedConn = moneyFolder.DescendantAdded:Connect(function(desc)
        if not isRunning then return end
        if desc:IsA("Decal") then
            connectDecal(desc)
        end
        task.spawn(refreshMoneyESP)
    end)
    
    local removingConn = moneyFolder.DescendantRemoving:Connect(function(desc)
        if not isRunning then return end
        if desc:IsA("Decal") then
            lastTransparency[desc] = nil
        end
        task.spawn(refreshMoneyESP)
    end)
    
    table.insert(connections, addedConn)
    table.insert(connections, removingConn)
end

-- Start systems
refreshMoneyESP()
startPositionUpdater()

-- Handle game leaving
game.Players.PlayerRemoving:Connect(function(player)
    if player == game.Players.LocalPlayer then
        cleanup()
    end
end)

-- Success notification
print("[MoneyESP] Script loaded successfully")
safeNotify("MoneyESP", "Script loaded successfully", 5)
task.wait(0.5)
safePlaySound()
