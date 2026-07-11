-- MAIN SCRIPT (Upload this to GitHub/Pastebin)
if not _G.BunkerOwners then
    warn("Owner Configuration not found!")
    return
end

local Owners = _G.BunkerOwners

-- Check Whitelist / Owner
local Players = game:GetService("Players")
local LocalPlayer = Players.LocalPlayer

if Owners[LocalPlayer.UserId] or Owners[LocalPlayer.Name] then
    game:GetService("StarterGui"):SetCore("SendNotification", {
        Title = "Delta AI System",
        Text = "Owner detected. Script deactivated.",
        Duration = 5
    })
    return
end

-- Hardcoded parameters for the bunker challenge
local targetPosition = Vector3.new(136.724731, -62.792057, -207.299347)
local NEW_WALKSPEED = 40
local ARRIVAL_DISTANCE = 4
local LOOP_DELAY = 10

local PathfindingService = game:GetService("PathfindingService")
local VirtualInputManager = game:GetService("VirtualInputManager")

local pathParameters = {
    AgentRadius = 1.5,    
    AgentHeight = 5,
    AgentCanJump = true,  
}

local isMoving = false

local function forceToBunker()
    if isMoving then return end
    
    local character = LocalPlayer.Character
    if not character then return end
    
    local humanoid = character:WaitForChild("Humanoid", 3)
    local rootPart = character:WaitForChild("HumanoidRootPart", 3)
    
    if not humanoid or not rootPart or humanoid.Health <= 0 then return end
    
    local currentDistance = (rootPart.Position - targetPosition).Magnitude
    
    if currentDistance > ARRIVAL_DISTANCE then
        isMoving = true
        humanoid.WalkSpeed = NEW_WALKSPEED
        
        local path = PathfindingService:CreatePath(pathParameters)
        path:ComputeAsync(rootPart.Position, targetPosition)
        
        if path.Status == Enum.PathStatus.Success then
            local waypoints = path:GetWaypoints()
            
            game:GetService("StarterGui"):SetCore("SendNotification", {
                Title = "Delta Parkour AI",
                Text = "Clone Account Active: Moving to bunker...",
                Duration = 2
            })
            
            task.spawn(function()
                local lastPosition = rootPart.Position
                local stuckCheckTime = 0
                
                while isMoving and humanoid.Health > 0 and character.Parent do
                    local dist = (rootPart.Position - targetPosition).Magnitude
                    if dist <= ARRIVAL_DISTANCE then break end
                    
                    VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.Space, false, game)
                    task.wait(0.05)
                    VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.Space, false, game)
                    
                    local currentPos = rootPart.Position
                    local distanceMoved = (currentPos - lastPosition).Magnitude
                    
                    if distanceMoved < 0.6 then
                        stuckCheckTime = stuckCheckTime + 0.05
                        if stuckCheckTime >= 0.3 then
                            humanoid.Jump = true
                            rootPart.Velocity = rootPart.CFrame.LookVector * -10 + Vector3.new(0, 35, 0)
                            task.wait(0.1)
                            rootPart.CFrame = CFrame.new(rootPart.Position, Vector3.new(targetPosition.X, rootPart.Position.Y, targetPosition.Z))
                            stuckCheckTime = 0
                        end
                    else
                        stuckCheckTime = 0
                    end
                    lastPosition = currentPos
                end
            end)
            
            for _, waypoint in ipairs(waypoints) do
                if humanoid.Health <= 0 or not character.Parent then break end
                if humanoid.WalkSpeed ~= NEW_WALKSPEED then
                    humanoid.WalkSpeed = NEW_WALKSPEED
                end
                humanoid:MoveTo(waypoint.Position)
                humanoid.MoveToFinished:Wait(0.25)
            end
        end
        isMoving = false
    end
end

task.spawn(function()
    while true do
        pcall(forceToBunker)
        task.wait(LOOP_DELAY)
    end
end)

LocalPlayer.CharacterAdded:Connect(function(newCharacter)
    isMoving = false
    task.wait(1)
    pcall(forceToBunker)
end)

task.spawn(pcall, forceToBunker)

game:GetService("StarterGui"):SetCore("SendNotification", {
    Title = "JJS Parkour Script",
    Text = "Main Script Loaded.",
    Duration = 4
})
