-- MAIN SCRIPT (Cập nhật đoạn này lên GitHub của bạn)
if not _G.BunkerOwners then
    warn("======== [ERROR] KHONG TIM THAY LIST OWNERS! ========")
    return
end

local Owners = _G.BunkerOwners

-- Kiểm tra whitelist tài khoản chính
local Players = game:GetService("Players")
local LocalPlayer = Players.LocalPlayer

if Owners[LocalPlayer.Name] or Owners[LocalPlayer.DisplayName] then
    game:GetService("StarterGui"):SetCore("SendNotification", {
        Title = "Delta AI System",
        Text = "Owner detected ("..LocalPlayer.Name.."). Script Tu Dong Tat!",
        Duration = 5
    })
    return
end

-- Tọa độ đích dưới hầm và cấu hình di chuyển
local targetPosition = Vector3.new(136.724731, -62.792057, -207.299347)
local NEW_WALKSPEED = 40
local ARRIVAL_DISTANCE = 5
local LOOP_DELAY = 4 -- Quét vị trí nhanh hơn để sửa lỗi đứng im

local PathfindingService = game:GetService("PathfindingService")
local VirtualInputManager = game:GetService("VirtualInputManager")

-- Tối ưu thông số để lách qua các khe hẹp quanh lối vào hầm trong JJS
local pathParameters = {
    AgentRadius = 2.2,    -- Kích thước vừa vặn để không bị vướng gờ đá lối xuống hầm
    AgentHeight = 5,
    AgentCanJump = true,  
}

local isMoving = false

local function forceToBunker()
    if isMoving then return end
    
    local character = LocalPlayer.Character
    if not character then return end
    
    local humanoid = character:WaitForChild("Humanoid", 5)
    local rootPart = character:WaitForChild("HumanoidRootPart", 5)
    
    if not humanoid or not rootPart or humanoid.Health <= 0 then return end
    
    local currentDistance = (rootPart.Position - targetPosition).Magnitude
    
    if currentDistance > ARRIVAL_DISTANCE then
        isMoving = true
        humanoid.WalkSpeed = NEW_WALKSPEED
        
        -- Tạo đường đi và tính toán lại
        local path = PathfindingService:CreatePath(pathParameters)
        path:ComputeAsync(rootPart.Position, targetPosition)
        
        -- Nếu AI báo lỗi tính đường (do đứng góc kẹt lối vào hầm), ép chạy thẳng và nhảy vọt lên
        if path.Status ~= Enum.PathStatus.Success then
            warn("Path blocked or failed! Forcing direct movement to fix pathfinding grid.")
            humanoid:MoveTo(targetPosition)
            humanoid.Jump = true
            task.wait(0.5)
            isMoving = false
            return
        end
        
        local waypoints = path:GetWaypoints()
        
        -- Luồng Parkour JJS & Chống kẹt góc/gờ đá lối vào hầm
        task.spawn(function()
            local lastPosition = rootPart.Position
            local stuckCheckTime = 0
            
            while isMoving and humanoid.Health > 0 and character.Parent do
                local dist = (rootPart.Position - targetPosition).Magnitude
                if dist <= ARRIVAL_DISTANCE then break end
                
                -- Kích hoạt cơ chế nhảy liên tục của JJS
                VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.Space, false, game)
                task.wait(0.05)
                VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.Space, false, game)
                
                local currentPos = rootPart.Position
                local distanceMoved = (currentPos - lastPosition).Magnitude
                
                -- Phát hiện nếu bị khựng lại do vướng gờ đá hoặc thành hầm
                if distanceMoved < 0.7 then
                    stuckCheckTime = stuckCheckTime + 0.05
                    if stuckCheckTime >= 0.25 then
                        humanoid.Jump = true
                        -- Lực đẩy nhảy vọt qua chướng ngại vật kết hợp dạt nhẹ ra
                        rootPart.Velocity = rootPart.CFrame.LookVector * -12 + Vector3.new(math.random(-8, 8), 38, math.random(-8, 8))
                        task.wait(0.1)
                        -- Xoay thẳng góc nhìn về phía hầm để đồng bộ hướng chạy mới
                        rootPart.CFrame = CFrame.new(rootPart.Position, Vector3.new(targetPosition.X, rootPart.Position.Y, targetPosition.Z))
                        stuckCheckTime = 0
                        break -- Thoát vòng lặp hiện tại để ép AI tính lại đường từ vị trí mới
                    end
                else
                    stuckCheckTime = 0
                end
                lastPosition = currentPos
            end
        end)
        
        -- Thực hiện di chuyển qua các nút tọa độ
        for _, waypoint in ipairs(waypoints) do
            if humanoid.Health <= 0 or not character.Parent or not isMoving then break end
            
            if humanoid.WalkSpeed ~= NEW_WALKSPEED then
                humanoid.WalkSpeed = NEW_WALKSPEED
            end
            
            humanoid:MoveTo(waypoint.Position)
            
            local nodeDist = (rootPart.Position - waypoint.Position).Magnitude
            if nodeDist > 8 then
                humanoid.MoveToFinished:Wait(0.12)
            else
                humanoid.MoveToFinished:Wait(0.25)
            end
        end
        isMoving = false
    end
end

-- Vòng lặp Core hồi sinh và kiểm tra liên tục
task.spawn(function()
    while true do
        pcall(forceToBunker)
        task.wait(LOOP_DELAY)
    end
end)

LocalPlayer.CharacterAdded:Connect(function(newCharacter)
    isMoving = false
    task.wait(1.2)
    pcall(forceToBunker)
end)

task.spawn(pcall, forceToBunker)

game:GetService("StarterGui"):SetCore("SendNotification", {
    Title = "JJS Parkour Script",
    Text = "Bunker path optimization applied!",
    Duration = 3
})
