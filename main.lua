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
local LOOP_DELAY = 1.5 -- Quét siêu nhanh để liên tục cập nhật đường đi mới

local PathfindingService = game:GetService("PathfindingService")
local VirtualInputManager = game:GetService("VirtualInputManager")

local pathParameters = {
    AgentRadius = 2.0,    -- Độ rộng tối ưu để lách qua miệng hầm JJS
    AgentHeight = 5,
    AgentCanJump = true,  
}

local isMoving = false
local currentPathThread = nil -- Biến lưu trữ luồng di chuyển hiện tại để có thể hủy bỏ

local function forceToBunker()
    if isMoving then return end
    
    local character = LocalPlayer.Character
    if not character then return end
    
    local humanoid = character:WaitForChild("Humanoid", 5)
    local rootPart = character:WaitForChild("HumanoidRootPart", 5)
    
    if not humanoid or not rootPart or humanoid.Health <= 0 then return end
    
    local currentDistance = (rootPart.Position - targetPosition).Magnitude
    
    -- Nếu chưa tới hầm, tiến hành tính đường
    if currentDistance > ARRIVAL_DISTANCE then
        isMoving = true
        humanoid.WalkSpeed = NEW_WALKSPEED
        
        -- Tính toán đường đi từ vị trí HIỆN TẠI
        local path = PathfindingService:CreatePath(pathParameters)
        path:ComputeAsync(rootPart.Position, targetPosition)
        
        -- Nếu AI lỗi lưới (kẹt ngách hầm), ép chạy thẳng bứt phá
        if path.Status ~= Enum.PathStatus.Success then
            humanoid:MoveTo(targetPosition)
            humanoid.Jump = true
            task.wait(0.5)
            isMoving = false
            return
        end
        
        local waypoints = path:GetWaypoints()
        
        -- Hủy luồng Parkour cũ trước khi tạo luồng mới (Tránh bị chồng chéo phím nhảy)
        if currentPathThread then
            task.cancel(currentPathThread)
        end
        
        -- [LUỒNG PARKOUR & TỰ TÍNH LẠI ĐƯỜNG KHI KẸT]
        currentPathThread = task.spawn(function()
            local lastPosition = rootPart.Position
            local stuckCheckTime = 0
            local pathTimer = 0 -- Bộ đếm thời gian tự động làm mới đường đi
            
            while isMoving and humanoid.Health > 0 and character.Parent do
                local dist = (rootPart.Position - targetPosition).Magnitude
                if dist <= ARRIVAL_DISTANCE then break end
                
                -- Cơ chế Parkour JJS liên tục
                VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.Space, false, game)
                task.wait(0.05)
                VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.Space, false, game)
                
                -- 1. CƠ CHẾ TỰ TÍNH LẠI ĐƯỜNG ĐỊNH KỲ (Cứ sau 2.5 giây tự động vẽ lại đường mới)
                pathTimer = pathTimer + 0.05
                if pathTimer >= 2.5 then
                    warn("🕒 [AI RECALCULATE] Tu dong tinh lai duong moi de toi uu hoa...")
                    isMoving = false -- Giải phóng trạng thái di chuyển cũ để vòng lặp chính tính lại đường
                    break
                end
                
                -- 2. CƠ CHẾ TỰ TÍNH LẠI ĐƯỜNG CẤP TỐC KHI PHÁT HIỆN KẸT GỜ ĐÁ
                local currentPos = rootPart.Position
                local distanceMoved = (currentPos - lastPosition).Magnitude
                
                if distanceMoved < 0.7 then
                    stuckCheckTime = stuckCheckTime + 0.05
                    if stuckCheckTime >= 0.25 then
                        -- Phát hiện kẹt: Hất văng nhân vật ra khỏi gờ tường và xoay hướng
                        humanoid.Jump = true
                        rootPart.Velocity = rootPart.CFrame.LookVector * -12 + Vector3.new(math.random(-10, 10), 38, math.random(-10, 10))
                        task.wait(0.1)
                        rootPart.CFrame = CFrame.new(rootPart.Position, Vector3.new(targetPosition.X, rootPart.Position.Y, targetPosition.Z))
                        
                        warn("🚨 [AI RECALCULATE] Phat hien ket go da! Huy duong cu, tinh lai duong ngay!")
                        isMoving = false -- Hủy trạng thái để ép vòng lặp chính tính lại đường lập tức
                        break
                    end
                else
                    stuckCheckTime = 0
                end
                lastPosition = currentPos
            end
        end)
        
        -- Chạy theo các nút tọa độ hiện tại
        for _, waypoint in ipairs(waypoints) do
            -- Nếu trong quá trình đi, luồng Parkour ra lệnh Hủy (isMoving = false) để tính lại đường thì dừng ngay
            if not isMoving or humanoid.Health <= 0 or not character.Parent then break end
            
            if humanoid.WalkSpeed ~= NEW_WALKSPEED then
                humanoid.WalkSpeed = NEW_WALKSPEED
            end
            
            humanoid:MoveTo(waypoint.Position)
            
            -- Đợi hoàn thành nút di chuyển với tốc độ phản hồi cực cao
            local nodeDist = (rootPart.Position - waypoint.Position).Magnitude
            if nodeDist > 8 then
                humanoid.MoveToFinished:Wait(0.1)
            else
                humanoid.MoveToFinished:Wait(0.2)
            end
        end
        isMoving = false
    end
end

-- Vòng lặp Core kiểm tra và kích hoạt liên tục sau mỗi 1.5 giây
task.spawn(function()
    while true do
        pcall(forceToBunker)
        task.wait(LOOP_DELAY)
    end
end)

LocalPlayer.CharacterAdded:Connect(function(newCharacter)
    isMoving = false
    if currentPathThread then task.cancel(currentPathThread) end
    task.wait(1.2)
    pcall(forceToBunker)
end)

task.spawn(pcall, forceToBunker)

game:GetService("StarterGui"):SetCore("SendNotification", {
    Title = "JJS Parkour Script",
    Text = "Cơ chế tự tính lại đường (Recalculate) đã bật!",
    Duration = 3
})
