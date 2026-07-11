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

-- Cấu hình tọa độ hầm và di chuyển
local targetPosition = Vector3.new(136.724731, -62.792057, -207.299347)
local NEW_WALKSPEED = 40
local ARRIVAL_DISTANCE = 5
local LOOP_DELAY = 1.5 
local MAX_TIME_TO_REACH = 90 -- 1 phút 30 giây (90 giây) tự động Reset nếu chưa tới hầm

local PathfindingService = game:GetService("PathfindingService")
local VirtualInputManager = game:GetService("VirtualInputManager")

local pathParameters = {
    AgentRadius = 2.0,    
    AgentHeight = 5,
    AgentCanJump = true,  
}

local isMoving = false
local currentPathThread = nil 
local globalTimeoutThread = nil -- Luồng quản lý thời gian Reset tự động

local function forceToBunker()
    if isMoving then return end
    
    local character = LocalPlayer.Character
    if not character then return end
    
    local humanoid = character:WaitForChild("Humanoid", 5)
    local rootPart = character:WaitForChild("HumanoidRootPart", 5)
    
    if not humanoid or not rootPart or humanoid.Health <= 0 then return end
    
    local currentDistance = (rootPart.Position - targetPosition).Magnitude
    
    -- Nếu chưa tới hầm, tiến hành chạy AI
    if currentDistance > ARRIVAL_DISTANCE then
        isMoving = true
        humanoid.WalkSpeed = NEW_WALKSPEED
        
        -- [CƠ CHẾ TIMEOUT 1P30S] Nếu sau 90 giây vẫn ở trạng thái di chuyển (chưa tới đích) -> Tự sát để reset
        if not globalTimeoutThread then
            globalTimeoutThread = task.spawn(function()
                task.wait(MAX_TIME_TO_REACH)
                if isMoving and character.Parent and humanoid.Health > 0 then
                    local checkDist = (rootPart.Position - targetPosition).Magnitude
                    if checkDist > ARRIVAL_DISTANCE then
                        warn("⏳ [AI TIMEOUT] Quá 1 phút 30 giây chưa tới hầm. Tiến hành tự Reset nhân vật!")
                        game:GetService("StarterGui"):SetCore("SendNotification", {
                            Title = "Delta AI Timeout",
                            Text = "Quá 1p30s chưa tới hầm, đang tự động Reset...",
                            Duration = 4
                        })
                        humanoid.Health = 0 -- Ép nhân vật tự Reset (Oẳng)
                    end
                end
                globalTimeoutThread = nil
            end)
        end
        
        -- Tính toán đường đi
        local path = PathfindingService:CreatePath(pathParameters)
        path:ComputeAsync(rootPart.Position, targetPosition)
        
        if path.Status ~= Enum.PathStatus.Success then
            humanoid:MoveTo(targetPosition)
            humanoid.Jump = true
            task.wait(0.5)
            isMoving = false
            return
        end
        
        local waypoints = path:GetWaypoints()
        
        if currentPathThread then
            task.cancel(currentPathThread)
        end
        
        -- Luồng Parkour JJS + Tính lại đường khi kẹt gờ đá
        currentPathThread = task.spawn(function()
            local lastPosition = rootPart.Position
            local stuckCheckTime = 0
            local pathTimer = 0 
            
            while isMoving and humanoid.Health > 0 and character.Parent do
                local dist = (rootPart.Position - targetPosition).Magnitude
                if dist <= ARRIVAL_DISTANCE then 
                    -- Đã tới hầm an toàn -> Hủy bỏ luồng đếm ngược Reset
                    if globalTimeoutThread then
                        task.cancel(globalTimeoutThread)
                        globalTimeoutThread = nil
                    end
                    break 
                end
                
                -- Nhảy Parkour JJS liên tục
                VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.Space, false, game)
                task.wait(0.05)
                VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.Space, false, game)
                
                -- Tự động tính lại đường đi sau mỗi 2.5 giây để tối ưu
                pathTimer = pathTimer + 0.05
                if pathTimer >= 2.5 then
                    isMoving = false 
                    break
                end
                
                -- Tính lại đường cấp tốc nếu kẹt cứng gờ đá
                local currentPos = rootPart.Position
                local distanceMoved = (currentPos - lastPosition).Magnitude
                
                if distanceMoved < 0.7 then
                    stuckCheckTime = stuckCheckTime + 0.05
                    if stuckCheckTime >= 0.25 then
                        humanoid.Jump = true
                        rootPart.Velocity = rootPart.CFrame.LookVector * -12 + Vector3.new(math.random(-10, 10), 38, math.random(-10, 10))
                        task.wait(0.1)
                        rootPart.CFrame = CFrame.new(rootPart.Position, Vector3.new(targetPosition.X, rootPart.Position.Y, targetPosition.Z))
                        stuckCheckTime = 0
                        isMoving = false 
                        break
                    end
                else
                    stuckCheckTime = 0
                end
                lastPosition = currentPos
            end
        end)
        
        -- Chạy theo các nút tọa độ
        for _, waypoint in ipairs(waypoints) do
            if not isMoving or humanoid.Health <= 0 or not character.Parent then break end
            
            if humanoid.WalkSpeed ~= NEW_WALKSPEED then
                humanoid.WalkSpeed = NEW_WALKSPEED
            end
            
            humanoid:MoveTo(waypoint.Position)
            
            local nodeDist = (rootPart.Position - waypoint.Position).Magnitude
            if nodeDist > 8 then
                humanoid.MoveToFinished:Wait(0.1)
            else
                humanoid.MoveToFinished:Wait(0.2)
            end
        end
        isMoving = false
    else
        -- Nếu đã đứng sẵn ở hầm từ trước, xóa luồng đếm ngược nếu có
        if globalTimeoutThread then
            task.cancel(globalTimeoutThread)
            globalTimeoutThread = nil
        end
    end
end

-- Vòng lặp Core quét liên tục
task.spawn(function()
    while true do
        pcall(forceToBunker)
        task.wait(LOOP_DELAY)
    end
end)

-- Khi nhân vật chết hoặc hồi sinh
LocalPlayer.CharacterAdded:Connect(function(newCharacter)
    isMoving = false
    if currentPathThread then task.cancel(currentPathThread) end
    if globalTimeoutThread then task.cancel(globalTimeoutThread) end
    globalTimeoutThread = nil
    task.wait(1.2)
    pcall(forceToBunker)
end)

task.spawn(pcall, forceToBunker)

game:GetService("StarterGui"):SetCore("SendNotification", {
    Title = "JJS Parkour Script",
    Text = "Cơ chế tự động Reset sau 1p30s đã kích hoạt!",
    Duration = 3
})
