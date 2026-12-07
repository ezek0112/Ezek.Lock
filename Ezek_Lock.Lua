local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local pg = player:WaitForChild("PlayerGui", 10)
if not pg then return end

pcall(function()
    RunService:UnbindFromRenderStep("EZEK_CAM")
    local char = player.Character
    if char then
        local h = char:FindFirstChildOfClass("Humanoid")
        if h then h.AutoRotate = true; h.PlatformStand = false end
        camera.CameraType = Enum.CameraType.Custom
        if h then camera.CameraSubject = h end
    end
end)

for _, obj in pairs(pg:GetChildren()) do
    if obj.Name:find("Ezek") or obj.Name:find("EZEK") then obj:Destroy() end
end

local ativo, alvo, espAtivo = false, nil, false
local gyro = nil
local miraPeito, pitchOffset = false, 0
local alvosCache = {}
local isRB, isRT, isLB, isLT = false, false, false, false
local debounceLock, debounceEsp = false, false

local function getVida(m)
    local h = m:FindFirstChildOfClass("Humanoid")
    if h then return h.Health, h.MaxHealth end
    local hp = m:GetAttribute("Health") or m:GetAttribute("HP") or m:GetAttribute("Vida")
    if type(hp) == "number" then return hp, 100 end
    return nil, nil
end
local function temVida(m) local hp = getVida(m) return hp and hp > 0 end

local function pegarParte(m)
    if not m then return nil end
    if m:IsA("BasePart") then return m end
    return m:FindFirstChild("Head") or m:FindFirstChild("HumanoidRootPart") or m:FindFirstChildWhichIsA("BasePart")
end

local function checarObjeto(obj)
    if obj:IsA("Model") and not alvosCache[obj] and obj ~= player.Character then
        if temVida(obj) and pegarParte(obj) then alvosCache[obj] = true end
    end
end

for _, obj in pairs(workspace:GetDescendants()) do checarObjeto(obj) end
workspace.DescendantAdded:Connect(function(obj) if obj:IsA("Model") then task.wait(0.5); checarObjeto(obj) end end)

local function acharAlvo()
    local melhor, melhorAng = nil, math.rad(180)
    local cp = camera.CFrame.Position
    local cl = camera.CFrame.LookVector
    for m, _ in pairs(alvosCache) do
        if temVida(m) and m ~= player.Character and not m:IsDescendantOf(player.Character) then
            local parte = pegarParte(m)
            if parte then
                local dist = (parte.Position - cp).Magnitude
                if dist > 0.5 and dist < 500 then 
                    local ang = math.acos(math.clamp(cl:Dot((parte.Position - cp).Unit), -1, 1))
                    if ang < melhorAng then melhorAng = ang; melhor = m end
                end
            end
        end
    end
    return melhor
end

local function pararLock()
    if not ativo then return end
    ativo = false; alvo = nil
    RunService:UnbindFromRenderStep("EZEK_CAM")
    if gyro then gyro:Destroy(); gyro = nil end
    local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
    if h then h.AutoRotate = true; h.CameraOffset = Vector3.new(0,0,0) end
    pcall(function()
        camera.CameraType = Enum.CameraType.Custom
        if h then camera.CameraSubject = h end
    end)
end

local function quebrarStun()
    local char = player.Character
    if not char then return end
    local h = char:FindFirstChildOfClass("Humanoid")
    if not h then return end
    if h.Sit then h.Sit = false end
    if h.WalkSpeed < 16 then h.WalkSpeed = 16 end
    if h.JumpPower < 50 then h.JumpPower = 50 end
end

local function updateCamera()
    if not ativo or not alvo or not alvo.Parent or not temVida(alvo) then pararLock(); return end
    quebrarStun()
    local p = pegarParte(alvo)
    local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
    
    if p and root then
        local miraPos = p.Position
        if miraPeito then
            local peito = alvo:FindFirstChild("UpperTorso") or alvo:FindFirstChild("Torso")
            if peito then miraPos = peito.Position end
        else
            local cabeca = alvo:FindFirstChild("Head")
            if cabeca then miraPos = cabeca.Position end
        end
        
        local dir = (miraPos - root.Position)
        local flatDir = Vector3.new(dir.X, 0, dir.Z)
        
        local state = player.Character:FindFirstChildOfClass("Humanoid") and player.Character:FindFirstChildOfClass("Humanoid"):GetState()
        if flatDir.Magnitude > 0.1 and state ~= Enum.HumanoidStateType.Ragdoll and state ~= Enum.HumanoidStateType.Physics then
            if gyro then gyro.CFrame = CFrame.lookAt(root.Position, root.Position + flatDir.Unit) end
        end
        camera.CFrame = CFrame.lookAt(camera.CFrame.Position, miraPos) * CFrame.Angles(math.rad(pitchOffset), 0, 0)
    end
end

local function toggleLock()
    if ativo then pararLock() else
        local t = acharAlvo()
        if not t then return end
        alvo = t; ativo = true
        local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
        local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
        if h then h.AutoRotate = false end
        
        if root then
            if gyro then gyro:Destroy() end
            gyro = Instance.new("BodyGyro", root)
            gyro.P = 100000; gyro.D = 1000; gyro.MaxTorque = Vector3.new(math.huge, math.huge, math.huge)
        end
        RunService:UnbindFromRenderStep("EZEK_CAM")
        RunService:BindToRenderStep("EZEK_CAM", Enum.RenderPriority.Camera.Value + 1, updateCamera)
    end
end

local sg = Instance.new("ScreenGui", pg)
sg.Name = "Ezek_GUI"; sg.ResetOnSpawn = false
local main = Instance.new("Frame", sg)
main.Size = UDim2.new(0, 200, 0, 320); main.Position = UDim2.new(0, 15, 0, 60)
main.BackgroundColor3 = Color3.fromRGB(20,20,25); main.BorderSizePixel = 0; main.Active = true; main.Draggable = true
Instance.new("UICorner", main).CornerRadius = UDim.new(0, 10)

local title = Instance.new("TextLabel", main)
title.Size = UDim2.new(1,-60,0,35); title.Position = UDim2.new(0,10,0,0)
title.BackgroundTransparency = 1; title.Text = "Ezek LITE v18.8"
title.TextColor3 = Color3.new(1,1,1); title.Font = Enum.Font.GothamBold; title.TextSize = 14
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = main

local function mkBtn(txt, y, cb)
    local b = Instance.new("TextButton", main)
    b.Size = UDim2.new(1,-20,0,35); b.Position = UDim2.new(0,10,0,y)
    b.BackgroundColor3 = Color3.fromRGB(45,45,60); b.Text = txt; b.TextColor3 = Color3.new(1,1,1)
    b.Font = Enum.Font.GothamBold; b.TextSize = 12
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
    b.MouseButton1Click:Connect(cb)
    return b
end

local bLock = mkBtn("LOCK: OFF", 45, function()
    toggleLock()
    bLock.Text = ativo and "LOCK: ON" or "LOCK: OFF"
    bLock.BackgroundColor3 = ativo and Color3.fromRGB(0,170,90) or Color3.fromRGB(45,45,60)
end)

local bEsp = mkBtn("ESP: OFF", 90, function()
    espAtivo = not espAtivo
    bEsp.Text = espAtivo and "ESP: ON" or "ESP: OFF"
    bEsp.BackgroundColor3 = espAtivo and Color3.fromRGB(0,170,90) or Color3.fromRGB(45,45,60)
end)

local bMira = mkBtn("MIRA: CABECA", 135, function()
    miraPeito = not miraPeito
    bMira.Text = miraPeito and "MIRA: PEITO" or "MIRA: CABECA"
end)

local bCam = mkBtn("INCLINACAO: 0", 180, function()
    pitchOffset = pitchOffset == 0 and 10 or (pitchOffset == 10 and 20 or (pitchOffset == 20 and -10 or 0))
    bCam.Text = "INCLINACAO: " .. tostring(pitchOffset)
end)

UIS.InputBegan:Connect(function(input, gp)
    local key = input.KeyCode
    if key == Enum.KeyCode.ButtonR1 then isRB = true; if isRT and not debounceLock then toggleLock(); debounceLock = true end
    elseif key == Enum.KeyCode.ButtonR2 then isRT = true; if isRB and not debounceLock then toggleLock(); debounceLock = true end
    elseif key == Enum.KeyCode.ButtonL1 then isLB = true; if isLT and not debounceEsp then espAtivo = not espAtivo; debounceEsp = true end
    elseif key == Enum.KeyCode.ButtonL2 then isLT = true; if isLB and not debounceEsp then espAtivo = not espAtivo; debounceEsp = true end
    elseif key == Enum.KeyCode.DPadRight then if isRB then pitchOffset = pitchOffset == 0 and 10 or (pitchOffset == 10 and 20 or (pitchOffset == 20 and -10 or 0)); bCam.Text = "INCLINACAO: " .. tostring(pitchOffset) end
    elseif key == Enum.KeyCode.DPadDown then if isRB then miraPeito = not miraPeito; bMira.Text = miraPeito and "MIRA: PEITO" or "MIRA: CABECA" end end
end)

UIS.InputEnded:Connect(function(input)
    local key = input.KeyCode
    if key == Enum.KeyCode.ButtonR1 then isRB = false end
    if key == Enum.KeyCode.ButtonR2 then isRT = false end
    if key == Enum.KeyCode.ButtonL1 then isLB = false end
    if key == Enum.KeyCode.ButtonL2 then isLT = false end
    if not isRB and not isRT then debounceLock = false end
    if not isLB and not isLT then debounceEsp = false end
end)

print("Ezek LITE v18.8 carregado!")
