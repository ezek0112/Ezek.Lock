local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local pg = player:WaitForChild("PlayerGui", 10)
if not pg then return end

for _, obj in pairs(pg:GetChildren()) do
    if obj.Name:find("Ezek") or obj.Name:find("EZEK") then obj:Destroy() end
end

local ativo, alvo, espAtivo = false, nil, false
local gyro = nil
local miraPeito, pitchOffset = false, 0
local filtros = {players=true, dummies=true, monstros=true, interagiveis=true, objetos=false}
local espEl, alvosCache = {}, {}
local bLock, bEsp, bMira, bCam
local isRB, isRT, isLB, isLT = false, false, false, false
local debounceLock, debounceEsp = false, false

-- VELOCIDADE TURBO (0.75 = 2 frames, quase instantâneo mas sem dar ban)
local VELOCIDADE_MIRA = 0.75 
local FORCA_GIRO = 400000 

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
    return m:FindFirstChild("HumanoidRootPart") or m:FindFirstChild("Head") or m:FindFirstChild("UpperTorso") or m:FindFirstChild("Torso") or m.PrimaryPart
end

local function getTipo(m)
    if not m or not m:IsA("Model") then return "objetos" end
    if m == player.Character or m:IsDescendantOf(player.Character) then return "objetos" end
    if Players:GetPlayerFromCharacter(m) then return "players" end
    local n = string.lower(m.Name)
    if m:FindFirstChildOfClass("ProximityPrompt") or m:FindFirstChildOfClass("ClickDetector") then return "interagiveis" end
    if n:find("chest") or n:find("item") then return "interagiveis" end
    if n:find("dummy") then return "dummies" end
    if m:FindFirstChildOfClass("Humanoid") or m:FindFirstChild("HumanoidRootPart") then return "monstros" end
    return "objetos"
end

local function checarObjeto(obj)
    if not obj:IsA("Model") then return end
    if obj == player.Character or obj:IsDescendantOf(player.Character) then return end
    if alvosCache[obj] then return end
    local tipo = getTipo(obj)
    if tipo ~= "objetos" then alvosCache[obj] = true end
end

for _, obj in pairs(workspace:GetDescendants()) do 
    checarObjeto(obj)
end

workspace.DescendantAdded:Connect(function(obj) 
    if obj:IsA("Model") then task.wait(0.5); checarObjeto(obj) end 
end)

Players.PlayerAdded:Connect(function(p)
    p.CharacterAdded:Connect(function(char) task.wait(1); checarObjeto(char) end)
end)

local function acharAlvo()
    local melhor, melhorAng = nil, math.rad(180)
    local cp = camera.CFrame.Position
    local cl = camera.CFrame.LookVector
    
    for m, _ in pairs(alvosCache) do
        local tipo = getTipo(m)
        if tipo == "players" or tipo == "monstros" or tipo == "dummies" then
            if filtros[tipo] and temVida(m) and m ~= player.Character then
                local parte = pegarParte(m)
                if parte then
                    local dist = (parte.Position - cp).Magnitude
                    if dist > 0.5 and dist < 500 then 
                        local dir = (parte.Position - cp).Unit
                        local ang = math.acos(math.clamp(cl:Dot(dir), -1, 1))
                        if ang < melhorAng then melhorAng = ang; melhor = m end
                    end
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
    local state = h:GetState()
    if state == Enum.HumanoidStateType.FallingDown or state == Enum.HumanoidStateType.Ragdoll then
        h:ChangeState(Enum.HumanoidStateType.GettingUp)
    end
    if h.Sit then h.Sit = false end
end

local function updateCamera()
    if not ativo then return end
    
    local char = player.Character
    local h = char and char:FindFirstChildOfClass("Humanoid")
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not h or not root or h.Health <= 0 then pararLock(); return end
    
    if camera.CameraType ~= Enum.CameraType.Custom or camera.CameraSubject ~= h then
        return 
    end

    quebrarStun()

    if not alvo or not alvo.Parent or not temVida(alvo) then
        local novoAlvo = acharAlvo()
        if novoAlvo then alvo = novoAlvo else pararLock(); return end
    end
    
    local p = pegarParte(alvo)
    if p then
        local miraPos = p.Position
        if miraPeito then
            local peito = alvo:FindFirstChild("UpperTorso") or alvo:FindFirstChild("Torso")
            if peito then miraPos = peito.Position end
        else
            local cabeca = alvo:FindFirstChild("Head")
            if cabeca then miraPos = cabeca.Position end
        end
        
        -- CÂMERA TURBO (Quase Instantânea)
        local targetCF = CFrame.lookAt(camera.CFrame.Position, miraPos) * CFrame.Angles(math.rad(pitchOffset), 0, 0)
        camera.CFrame = camera.CFrame:Lerp(targetCF, VELOCIDADE_MIRA)
        
        -- BODYGYRO SHIFT LOCK (O corpo acompanha a câmera na mesma hora)
        if gyro then
            local camLook = camera.CFrame.LookVector
            local flatLook = Vector3.new(camLook.X, 0, camLook.Z)
            
            if flatLook.Magnitude > 0.1 then
                gyro.CFrame = CFrame.lookAt(root.Position, root.Position + flatLook.Unit)
            end
        end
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
            
            -- Força de Shift Lock realista
            gyro.P = 3000
            gyro.D = 500
            gyro.MaxTorque = Vector3.new(0, FORCA_GIRO, 0) 
        end
        
        RunService:UnbindFromRenderStep("EZEK_CAM")
        RunService:BindToRenderStep("EZEK_CAM", Enum.RenderPriority.Camera.Value + 1, updateCamera)
    end
end

-- INTERFACE
local sg = Instance.new("ScreenGui", pg)
sg.Name = "Ezek_GUI"; sg.ResetOnSpawn = false
local main = Instance.new("Frame", sg)
main.Size = UDim2.new(0, 200, 0, 480); main.Position = UDim2.new(0, 15, 0, 40)
main.BackgroundColor3 = Color3.fromRGB(20,20,25); main.BorderSizePixel = 0; main.Active = true; main.Draggable = true
Instance.new("UICorner", main).CornerRadius = UDim.new(0, 10)

local title = Instance.new("TextLabel", main)
title.Size = UDim2.new(1,-70,0,35); title.Position = UDim2.new(0,10,0,0)
title.BackgroundTransparency = 1; title.Text = "Ezek Lock v117"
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

local function AtualizarMenu()
    bLock.Text = ativo and "LOCK: ON" or "LOCK: OFF"
    bLock.BackgroundColor3 = ativo and Color3.fromRGB(0,170,90) or Color3.fromRGB(45,45,60)
    bEsp.Text = espAtivo and "ESP: ON" or "ESP: OFF"
    bEsp.BackgroundColor3 = espAtivo and Color3.fromRGB(0,170,90) or Color3.fromRGB(45,45,60)
    bMira.Text = miraPeito and "MIRA: PEITO" or "MIRA: CABECA"
end

bLock = mkBtn("LOCK: ON", 45, function() toggleLock(); AtualizarMenu() end)
bEsp = mkBtn("ESP: OFF", 90, function() espAtivo = not espAtivo; AtualizarMenu() end)
bMira = mkBtn("MIRA: CABECA", 135, function() miraPeito = not miraPeito; AtualizarMenu() end)

-- ESP BÁSICO
local timer = 0
RunService.Heartbeat:Connect(function(dt)
    timer = timer + dt
    if timer < 0.05 then return end
    timer = 0

    if espAtivo then
        for m, d in pairs(espEl) do
            if not m.Parent or not alvosCache[m] or not temVida(m) then d:Destroy(); espEl[m] = nil end
        end
        for m, _ in pairs(alvosCache) do
            if filtros[getTipo(m)] and temVida(m) and not m:IsDescendantOf(player.Character) then
                local p = pegarParte(m)
                if p then
                    if not espEl[m] then
                        local bb = Instance.new("BillboardGui", m)
                        bb.Size = UDim2.new(0, 100, 0, 20); bb.StudsOffset = Vector3.new(0, 3, 0); bb.AlwaysOnTop = true
                        local txt = Instance.new("TextLabel", bb)
                        txt.Size = UDim2.new(1,0,1,0); txt.BackgroundTransparency = 1; txt.TextColor3 = Color3.fromRGB(0,255,0)
                        txt.Font = Enum.Font.GothamBold; txt.TextSize = 10; txt.TextStrokeTransparency = 0
                        espEl[m] = bb
                    end
                    local dist = math.floor((p.Position - camera.CFrame.Position).Magnitude)
                    espEl[m].TextLabel.Text = m.Name .. " [" .. dist .. "m]"
                end
            end
        end
    else
        for m, d in pairs(espEl) do d:Destroy(); espEl[m] = nil end
    end
end)

UIS.InputBegan:Connect(function(input, gp)
    local key = input.KeyCode
    if key == Enum.KeyCode.ButtonR1 then isRB = true; if isRT and not debounceLock then toggleLock(); AtualizarMenu(); debounceLock = true end
    elseif key == Enum.KeyCode.ButtonR2 then isRT = true; if isRB and not debounceLock then toggleLock(); AtualizarMenu(); debounceLock = true end
    elseif key == Enum.KeyCode.ButtonL1 then isLB = true; if isLT and not debounceEsp then espAtivo = not espAtivo; AtualizarMenu(); debounceEsp = true end
    elseif key == Enum.KeyCode.ButtonL2 then isLT = true; if isLB and not debounceEsp then espAtivo = not espAtivo; AtualizarMenu(); debounceEsp = true end
    end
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

print("Ezek Lock v117 (Kokusen Counter) carregado!")