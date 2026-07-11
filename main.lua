-- MAIN SCRIPT (Cập nhật đoạn này lên GitHub của bạn)
if not _G.BunkerOwners then
    warn("======== [ERROR] KHONG TIM THAY LIST OWNERS! ========")
    return
end

local Owners = _G.BunkerOwners

-- Kiểm tra xem có phải nick chính (Owner) không
local Players = game:GetService("Players")
local LocalPlayer = Players.LocalPlayer

-- Kiểm tra an toàn bằng cả Tên viết liền (Name) và Tên hiển thị (DisplayName)
if Owners[LocalPlayer.Name] or Owners[LocalPlayer.DisplayName] then
    game:GetService("StarterGui"):SetCore("SendNotification", {
        Title = "Delta AI System",
        Text = "Owner detected ("..LocalPlayer.Name.."). Script Tu Dong Tat!",
        Duration = 5
    })
    return
end

-- Tọa độ hầm và cấu hình mặc định
local targetPosition = Vector3.new(136.724731, -62.792057, -207.299347)
local NEW_WALKSPEED = 40
local ARRIVAL_DISTANCE = 5
local LOOP_DELAY = 5 -- Giảm xuống 5 giây để check và ép di chuyển nhanh hơn

local PathfindingService = game:GetService("PathfindingService")
local VirtualInputManager = game:GetService("VirtualInputManager")

local pathParameters = {
    AgentRadius = 2, -- Tăng nhẹ để tránh kẹt chân tường hầm    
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
    
    -- Nếu chưa đến hầm, bắt đầu ép di chuyển
    if currentDistance > ARRIVAL_DISTANCE then
        isMoving = true
        humanoid.WalkSpeed = NEW_WALKSPEED
        
        -- Tính toán đường đi
        local path = PathfindingService:CreatePath(pathParameters)
        path:ComputeAsync(rootPart.Position, targetPosition)
        
        -- Nếu tìm đường bằng AI thất bại, bật chế độ ép chạy thẳng (Brute Force) để không bị đứng im
        if path.Status ~= Enum.PathStatus.Success then
            warn("AI loi duong di, dang ep di chuyen thang huong ham!")
            humanoid:MoveTo(targetPosition)
            task.wait(1)
            isMoving = false
            return
        end
        
        local waypoints = path:GetWaypoints()
        
        -- Vòng lặp nhảy liên tục + Phá kẹt cứng
        task.spawn(function()
            local lastPosition = rootPart.Position
            local stuckCheckTime = 0
            
            while isMoving and humanoid.Health > 0 and character.Parent do
                local dist = (rootPart.Position - targetPosition).Magnitude
                if dist <= ARRIVAL_DISTANCE then break end
                
                -- Spam nút Nhảy để kích hoạt Parkour của game Jujutsu Shenanigans
                VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.Space, false, game)
                task.wait(0.05)
                VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.Space, false, game)
                
                -- Check xem acc có bị đứng im một chỗ không
                local currentPos = rootPart.Position
                local distanceMoved = (currentPos - lastPosition).Magnitude
                
                if distanceMoved < 0.5 then
                    stuckCheckTime = stuckCheckTime + 0.05
                    -- Nếu đứng im quá 0.3 giây, tự động hất văng ra ngoài để chạy tiếp
                    if stuckCheckTime >= 0.3 then
                        humanoid.Jump = true
                        rootPart.Velocity = rootPart.CFrame.LookVector * -15 + Vector3.new(math.random(-10,10), 35, math.random(-10,10))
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
        
        -- Di chuyển qua từng điểm nút
        for _, waypoint in ipairs(waypoints) do
            if humanoid.Health <= 0 or not character.Parent then break end
            if humanoid.WalkSpeed ~= NEW_WALKSPEED then
                humanoid.WalkSpeed = NEW_WALKSPEED
            end
            humanoid:MoveTo(waypoint.Position)
            
            -- Nếu điểm tiếp theo quá xa, không bắt acc phải đợi quá lâu
            local nodeDist = (rootPart.Position - waypoint.Position).Magnitude
            if nodeDist > 10 then
                humanoid.MoveToFinished:Wait(0.15)
            else
                humanoid.MoveToFinished:Wait(0.3)
            end
        end
        isMoving = false
    end
end

-- Vòng lặp chạy liên tục kiểm tra vị trí acc clone
task.spawn(function()
    while true do
        pcall(forceToBunker)
        task.wait(LOOP_DELAY)
    end
end)

LocalPlayer.CharacterAdded:Connect(function(newCharacter)
    isMoving = false
    task.wait(1.5)
    pcall(forceToBunker)
end)

task.spawn(pcall, forceToBunker)

game:GetService("StarterGui"):SetCore("SendNotification", {
    Title = "JJS Parkour Script",
    Text = "AI On/Off Engine loaded successfully!",
    Duration = 3
})
