-- ==========================================
-- EZEK LOCK (v128 - 360 Graus + HP Bar no Lock)
-- ==========================================
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local pg = player:WaitForChild("PlayerGui", 10)
if not pg then return end

local gyro = nil
local hpBar = nil

pcall(function()
    if gethui then pg = gethui() 
    elseif syn and syn.protect_gui then pg = game:GetService("CoreGui") end
end)

pcall(function()
    RunService:UnbindFromRenderStep("EZEK_CAM")
    local char = player.Character
    if char then
        local h = char:FindFirstChildOfClass("Humanoid")
        local root = char:FindFirstChild("HumanoidRootPart")
        if h then h.AutoRotate = true; h.PlatformStand = false end
        if root then
            for _, v in pairs(root:GetChildren()) do
                if v:IsA("BodyGyro") or v:IsA("BodyVelocity") or v:IsA("AlignOrientation") then v:Destroy() end
            end
        end
        camera.CameraType = Enum.CameraType.Custom
        if h then camera.CameraSubject = h end
    end
end)

for _, obj in pairs(pg:GetChildren()) do
    if obj.Name:find("Ezek") or obj.Name:find("EZEK") then obj:Destroy() end
end

local ativo, alvo, espAtivo = false, nil, false
local antiStunAtivo = true
local miraPeito, pitchOffset = false, 0
local filtros = {players=true, dummies=true, monstros=true, interagiveis=true, objetos=false}
local espEl, alvosCache = {}, {}
local bLock, bEsp, bMira, bCam, bStun
local isRB, isRT, isLB, isLT = false, false, false, false
local debounceLock, debounceEsp = false, false

local VELOCIDADE_MIRA = 0.75
local FORCA_GIRO = 400000
local FOV_ANGULO = math.rad(180) -- 180 = 360 graus ao redor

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

task.spawn(function()
    while task.wait(3) do
        for _, obj in pairs(workspace:GetDescendants()) do
            if obj:IsA("Model") then checarObjeto(obj) end
        end
    end
end)

workspace.DescendantAdded:Connect(function(obj) 
    if obj:IsA("Model") then task.wait(0.5); checarObjeto(obj) end 
end)

Players.PlayerAdded:Connect(function(p)
    p.CharacterAdded:Connect(function(char) task.wait(1); checarObjeto(char) end)
end)

-- ==========================================
-- HP BAR DO ALVO DO LOCK
-- ==========================================
local function removerHPBar()
    if hpBar and hpBar.Parent then hpBar:Destroy() end
    hpBar = nil
end

local function criarHPBar(m)
    removerHPBar()
    if not m then return end
    local root = pegarParte(m)
    if not root then return end

    local bb = Instance.new("BillboardGui")
    bb.Name = "EzekTargetHP"
    bb.Adornee = root
    bb.Size = UDim2.new(0, 150, 0, 42)
    bb.StudsOffset = Vector3.new(0, 3, 0)
    bb.AlwaysOnTop = true
    bb.Parent = pg

    local nome = Instance.new("TextLabel", bb)
    nome.Name = "Nome"
    nome.Size = UDim2.new(1, 0, 0, 14)
    nome.BackgroundTransparency = 1
    nome.Text = m.Name
    nome.TextColor3 = Color3.fromRGB(0, 255, 0)
    nome.TextStrokeTransparency = 0
    nome.Font = Enum.Font.GothamBold
    nome.TextSize = 12

    local bg = Instance.new("Frame", bb)
    bg.Name = "B"
    bg.Size = UDim2.new(1, 0, 0, 10)
    bg.Position = UDim2.new(0, 0, 0, 16)
    bg.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
    bg.BorderSizePixel = 0
    Instance.new("UICorner", bg).CornerRadius = UDim.new(1, 0)

    local fill = Instance.new("Frame", bg)
    fill.Name = "F"
    fill.Size = UDim2.new(1, 0, 1, 0)
    fill.BackgroundColor3 = Color3.fromRGB(0, 200, 0)
    fill.BorderSizePixel = 0
    Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)

    local hpText = Instance.new("TextLabel", bb)
    hpText.Name = "H"
    hpText.Size = UDim2.new(1, 0, 0, 14)
    hpText.Position = UDim2.new(0, 0, 0, 27)
    hpText.BackgroundTransparency = 1
    hpText.TextColor3 = Color3.fromRGB(0, 255, 0)
    hpText.TextStrokeTransparency = 0
    hpText.Font = Enum.Font.GothamBold
    hpText.TextSize = 11

    hpBar = bb
end

local function updateHPBar()
    if not hpBar or not hpBar.Parent or not alvo or not alvo.Parent then return end
    local root = pegarParte(alvo)
    if root then hpBar.Adornee = root end

    local hp, mx = getVida(alvo)
    if not hp then return end
    local pct = math.clamp(hp / (mx or 100), 0, 1)

    local f = hpBar:FindFirstChild("B") and hpBar.B:FindFirstChild("F")
    if f then
        f.Size = UDim2.new(pct, 0, 1, 0)
        if pct > 0.6 then
            f.BackgroundColor3 = Color3.fromRGB(0, 200, 0)
        elseif pct > 0.3 then
            f.BackgroundColor3 = Color3.fromRGB(255, 200, 0)
        else
            f.BackgroundColor3 = Color3.fromRGB(255, 50, 50)
        end
    end

    local hTxt = hpBar:FindFirstChild("H")
    if hTxt then
        local dist = math.floor((root.Position - camera.CFrame.Position).Magnitude)
        hTxt.Text = string.format("%d/%d | %dm", math.floor(hp), math.floor(mx or 100), dist)
    end
end

-- ==========================================
-- ACHAR ALVO: MAIS PROXIMO EM 360 GRAUS
-- ==========================================
local function acharAlvo()
    local melhor, melhorDist = nil, 500
    local cp = camera.CFrame.Position
    local cl = camera.CFrame.LookVector
    for m, _ in pairs(alvosCache) do
        local tipo = getTipo(m)
        if tipo == "players" or tipo == "monstros" or tipo == "dummies" then
            if filtros[tipo] and temVida(m) and m ~= player.Character then
                local parte = pegarParte(m)
                if parte then
                    local delta = parte.Position - cp
                    local dist = delta.Magnitude
                    if dist > 0.5 and dist < 500 then
                        local dir = delta.Unit
                        local ang = math.acos(math.clamp(cl:Dot(dir), -1, 1))
                        if ang <= FOV_ANGULO and dist < melhorDist then
                            melhorDist = dist
                            melhor = m
                        end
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
    removerHPBar()
    local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
    if h then h.AutoRotate = true; h.CameraOffset = Vector3.new(0,0,0) end
    pcall(function()
        camera.CameraType = Enum.CameraType.Custom
        if h then camera.CameraSubject = h end
    end)
end

local function updateCamera()
    if not ativo then return end
    
    local char = player.Character
    local h = char and char:FindFirstChildOfClass("Humanoid")
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not h or not root or h.Health <= 0 then pararLock(); return end
    
    if camera.CameraType ~= Enum.CameraType.Custom or camera.CameraSubject ~= h then return end

    if not alvo or not alvo.Parent or not temVida(alvo) then
        local novoAlvo = acharAlvo()
        if novoAlvo then 
            alvo = novoAlvo 
            criarHPBar(alvo)
        else 
            pararLock() 
            return 
        end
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
        
        local targetCF = CFrame.lookAt(camera.CFrame.Position, miraPos) * CFrame.Angles(math.rad(pitchOffset), 0, 0)
        camera.CFrame = camera.CFrame:Lerp(targetCF, VELOCIDADE_MIRA)
        
        if gyro then
            local camLook = camera.CFrame.LookVector
            local flatLook = Vector3.new(camLook.X, 0, camLook.Z)
            if flatLook.Magnitude > 0.1 then
                gyro.CFrame = CFrame.lookAt(root.Position, root.Position + flatLook.Unit)
            end
        end
    end
    updateHPBar()
end

local function toggleLock()
    if ativo then pararLock() else
        local t = acharAlvo()
        if not t then return end
        alvo = t; ativo = true
        criarHPBar(alvo)
        
        local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
        local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
        if h then h.AutoRotate = false end
        
        if root then
            if gyro then gyro:Destroy() end
            gyro = Instance.new("BodyGyro", root)
            gyro.P = 3000
            gyro.D = 500
            gyro.MaxTorque = Vector3.new(0, FORCA_GIRO, 0)
        end
        
        RunService:UnbindFromRenderStep("EZEK_CAM")
        RunService:BindToRenderStep("EZEK_CAM", Enum.RenderPriority.Camera.Value + 1, updateCamera)
    end
end

task.spawn(function()
    while task.wait(0.1) do
        if antiStunAtivo and player.Character then
            local h = player.Character:FindFirstChildOfClass("Humanoid")
            if h and h.Health > 0 then
                if h.WalkSpeed <= 0.5 then h.WalkSpeed = 16 end
                if h.JumpPower <= 0.5 then h.JumpPower = 50 end
                if h.Sit then h.Sit = false end
                if h.PlatformStand then h.PlatformStand = false end
            end
        end
    end
end)

-- ESP e Quadradinho Verde
local espGui = Instance.new("ScreenGui", pg)
espGui.Name = "Ezek_ESP_Hub"; espGui.ResetOnSpawn = false; espGui.IgnoreGuiInset = true

local previewCont = Instance.new("Frame", espGui)
previewCont.BackgroundTransparency = 1; previewCont.Visible = false; previewCont.AnchorPoint = Vector2.new(0.5, 0.5)
local previewStroke = Instance.new("UIStroke", previewCont)
previewStroke.Color = Color3.fromRGB(0, 255, 0); previewStroke.Thickness = 2

local timer = 0
RunService.Heartbeat:Connect(function(dt)
    timer = timer + dt
    if timer < 0.05 then return end
    timer = 0

    if not ativo then
        local t = acharAlvo()
        if t and t.Parent then
            local p = pegarParte(t)
            if p then
                local top = camera:WorldToViewportPoint(p.Position + Vector3.new(0,2.5,0))
                local bot = camera:WorldToViewportPoint(p.Position - Vector3.new(0,2.5,0))
                if top.Z > 0 and bot.Z > 0 then
                    local alt = math.abs(top.Y - bot.Y)
                    if alt > 5 then
                        previewCont.Visible = true
                        previewCont.Size = UDim2.new(0, alt * 0.55, 0, alt)
                        previewCont.Position = UDim2.new(0, (top.X + bot.X)/2, 0, (top.Y + bot.Y)/2)
                    else previewCont.Visible = false end
                else previewCont.Visible = false end
            end
        else previewCont.Visible = false end
    else previewCont.Visible = false end

    if espAtivo then
        for m, d in pairs(espEl) do
            if not m.Parent or not alvosCache[m] or not temVida(m) then d.cont:Destroy(); espEl[m] = nil end
        end
        for m, _ in pairs(alvosCache) do
            local tipo = getTipo(m)
            if filtros[tipo] and (temVida(m) or tipo == "interagiveis") and not m:IsDescendantOf(player.Character) then
                local p = pegarParte(m)
                if p then
                    if not espEl[m] then
                        local cont = Instance.new("Frame", espGui)
                        cont.BackgroundTransparency = 1; cont.AnchorPoint = Vector2.new(0.5, 0.5)
                        local st = Instance.new("UIStroke", cont)
                        local nm = Instance.new("TextLabel", cont)
                        nm.BackgroundTransparency = 1; nm.Size = UDim2.new(1,0,0,14); nm.Position = UDim2.new(0,0,0,-16)
                        nm.Font = Enum.Font.GothamBold; nm.TextSize = 10; nm.TextStrokeTransparency = 0; nm.Text = m.Name
                        nm.TextColor3 = Color3.fromRGB(0, 255, 0)
                        
                        local hp = Instance.new("TextLabel", cont)
                        hp.BackgroundTransparency = 1; hp.Size = UDim2.new(1,0,0,14); hp.Position = UDim2.new(0,0,1,2)
                        hp.Font = Enum.Font.GothamBold; hp.TextSize = 10; hp.TextStrokeTransparency = 0
                        hp.TextColor3 = Color3.fromRGB(0, 255, 0)
                        
                        espEl[m] = {cont=cont, st=st, nm=nm, hp=hp}
                    end
                    local d = espEl[m]
                    local top = camera:WorldToViewportPoint(p.Position + Vector3.new(0,2.5,0))
                    local bot = camera:WorldToViewportPoint(p.Position - Vector3.new(0,2.5,0))
                    if top.Z > 0 and bot.Z > 0 then
                        local alt = math.abs(top.Y - bot.Y)
                        if alt > 5 then
                            d.cont.Visible = true
                            d.cont.Size = UDim2.new(0, alt * 0.55, 0, alt)
                            d.cont.Position = UDim2.new(0, (top.X + bot.X)/2, 0, (top.Y + bot.Y)/2)
                            d.st.Color = tipo == "interagiveis" and Color3.fromRGB(0, 255, 255) or Color3.fromRGB(0, 255, 0)
                            d.st.Transparency = 0; d.st.Thickness = 2
                            
                            local hVal, hMax = getVida(m)
                            local dist = math.floor((p.Position - camera.CFrame.Position).Magnitude)
                            if hVal then d.hp.Text = string.format("%d/%d | %dm", math.floor(hVal), math.floor(hMax or 100), dist) 
                            else d.hp.Text = string.format("[OBJ] | %dm", dist) end
                        else d.cont.Visible = false end
                    else d.cont.Visible = false end
                end
            end
        end
    else
        for m, d in pairs(espEl) do d.cont:Destroy(); espEl[m] = nil end
    end
end)

local sg = Instance.new("ScreenGui", pg)
sg.Name = "Ezek_GUI"; sg.ResetOnSpawn = false
local main = Instance.new("Frame", sg)
main.Size = UDim2.new(0, 200, 0, 480); main.Position = UDim2.new(0, 15, 0, 40)
main.BackgroundColor3 = Color3.fromRGB(20,20,25); main.BorderSizePixel = 0; main.Active = true; main.Draggable = true
Instance.new("UICorner", main).CornerRadius = UDim.new(0, 10)

local title = Instance.new("TextLabel", main)
title.Size = UDim2.new(1,-70,0,35); title.Position = UDim2.new(0,10,0,0)
title.BackgroundTransparency = 1; title.Text = "Ezek Lock v128"
title.TextColor3 = Color3.new(1,1,1); title.Font = Enum.Font.GothamBold; title.TextSize = 14
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = main

local topBar = Instance.new("Frame", main)
topBar.Size = UDim2.new(1,0,0,35); topBar.BackgroundColor3 = Color3.fromRGB(30,30,40)
topBar.ZIndex = -1
Instance.new("UICorner", topBar).CornerRadius = UDim.new(0, 10)
topBar.Parent = main

local minBtn = Instance.new("TextButton", main)
minBtn.Size = UDim2.new(0, 25, 0, 25); minBtn.Position = UDim2.new(1, -60, 0, 5)
minBtn.BackgroundColor3 = Color3.fromRGB(45,45,60); minBtn.Text = "-"; minBtn.TextColor3 = Color3.new(1,1,1)
minBtn.Font = Enum.Font.GothamBold; minBtn.TextSize = 16
Instance.new("UICorner", minBtn).CornerRadius = UDim.new(0, 6)

local closeBtn = Instance.new("TextButton", main)
closeBtn.Size = UDim2.new(0, 25, 0, 25); closeBtn.Position = UDim2.new(1, -30, 0, 5)
closeBtn.BackgroundColor3 = Color3.fromRGB(180,50,50); closeBtn.Text = "X"; closeBtn.TextColor3 = Color3.new(1,1,1)
closeBtn.Font = Enum.Font.GothamBold; closeBtn.TextSize = 14
Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(0, 6)

local credit = Instance.new("TextLabel", main)
credit.Size = UDim2.new(1, 0, 0, 20); credit.Position = UDim2.new(0, 0, 1, -25)
credit.BackgroundTransparency = 1; credit.Text = "Criado por: Ezek"
credit.TextColor3 = Color3.fromRGB(150, 150, 150); credit.Font = Enum.Font.GothamMedium; credit.TextSize = 11
credit.Parent = main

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
    bCam.Text = "INCLINACAO: " .. tostring(pitchOffset)
    bStun.Text = antiStunAtivo and "STUN EM PE: ON" or "STUN EM PE: OFF"
    bStun.BackgroundColor3 = antiStunAtivo and Color3.fromRGB(0,170,90) or Color3.fromRGB(45,45,60)
end

bLock = mkBtn("LOCK: OFF", 45, function() toggleLock(); AtualizarMenu() end)
bEsp = mkBtn("ESP: OFF", 90, function() espAtivo = not espAtivo; AtualizarMenu() end)
bMira = mkBtn("MIRA: CABECA", 135, function() miraPeito = not miraPeito; AtualizarMenu() end)
bCam = mkBtn("INCLINACAO: 0", 180, function() pitchOffset = pitchOffset == 0 and 10 or (pitchOffset == 10 and 20 or (pitchOffset == 20 and -10 or 0)); AtualizarMenu() end)

bStun = mkBtn("STUN EM PE: ON", 225, function() 
    antiStunAtivo = not antiStunAtivo
    AtualizarMenu() 
end)
bStun.BackgroundColor3 = Color3.fromRGB(0,170,90)

local fTit = Instance.new("TextLabel", main)
fTit.Size = UDim2.new(1,-20,0,20); fTit.Position = UDim2.new(0,10,0,270)
fTit.BackgroundTransparency = 1; fTit.Text = "FILTROS DO ESP"
fTit.TextColor3 = Color3.fromRGB(160,160,170); fTit.Font = Enum.Font.GothamBold; fTit.TextSize = 11
fTit.TextXAlignment = Enum.TextXAlignment.Left
fTit.Parent = main

local function mkCheck(txt, chave, y)
    local cf = Instance.new("Frame", main)
    cf.Size = UDim2.new(1,-20,0,25); cf.Position = UDim2.new(0,10,0,y); cf.BackgroundTransparency = 1
    local box = Instance.new("TextButton", cf)
    box.Size = UDim2.new(0,20,0,20); box.Position = UDim2.new(0,0,0,2)
    box.BackgroundColor3 = filtros[chave] and Color3.fromRGB(0,170,90) or Color3.fromRGB(60,60,75)
    box.Text = filtros[chave] and "X" or ""; box.TextColor3 = Color3.new(1,1,1); box.Font = Enum.Font.GothamBold; box.TextSize = 12
    Instance.new("UICorner", box).CornerRadius = UDim.new(0, 4)
    local lb = Instance.new("TextLabel", cf)
    lb.Size = UDim2.new(1,-26,1,0); lb.Position = UDim2.new(0,26,0,0); lb.BackgroundTransparency = 1; lb.Text = txt
    lb.TextColor3 = Color3.new(1,1,1); lb.Font = Enum.Font.GothamMedium; lb.TextSize = 12; lb.TextXAlignment = Enum.TextXAlignment.Left
    box.MouseButton1Click:Connect(function()
        filtros[chave] = not filtros[chave]
        box.BackgroundColor3 = filtros[chave] and Color3.fromRGB(0,170,90) or Color3.fromRGB(60,60,75)
        box.Text = filtros[chave] and "X" or ""
    end)
end

mkCheck("Players", "players", 295)
mkCheck("Monstros/NPCs", "monstros", 325)
mkCheck("Dummies", "dummies", 355)
mkCheck("Baus/Itens", "interagiveis", 385)

local floatingBtn = Instance.new("TextButton", sg)
floatingBtn.Size = UDim2.new(0, 45, 0, 45); floatingBtn.Position = UDim2.new(1, -70, 0, 20)
floatingBtn.BackgroundColor3 = Color3.fromRGB(30,30,40); floatingBtn.Text = "Ezek"; floatingBtn.TextColor3 = Color3.fromRGB(0,255,255)
floatingBtn.Font = Enum.Font.GothamBold; floatingBtn.TextSize = 12
floatingBtn.Visible = false
Instance.new("UICorner", floatingBtn).CornerRadius = UDim.new(1,0)

minBtn.MouseButton1Click:Connect(function() main.Visible = false; floatingBtn.Visible = true end)
floatingBtn.MouseButton1Click:Connect(function() main.Visible = true; floatingBtn.Visible = false end)
closeBtn.MouseButton1Click:Connect(function()
    pararLock()
    for _, m in pairs(espEl) do if m.cont then m.cont:Destroy() end end
    espEl = {}
    if previewCont then previewCont:Destroy() end
    sg:Destroy()
    espGui:Destroy()
end)

UIS.InputBegan:Connect(function(input, gp)
    local key = input.KeyCode
    if key == Enum.KeyCode.ButtonR1 then isRB = true; if isRT and not debounceLock then toggleLock(); AtualizarMenu(); debounceLock = true end
    elseif key == Enum.KeyCode.ButtonR2 then isRT = true; if isRB and not debounceLock then toggleLock(); AtualizarMenu(); debounceLock = true end
    elseif key == Enum.KeyCode.ButtonL1 then isLB = true; if isLT and not debounceEsp then espAtivo = not espAtivo; AtualizarMenu(); debounceEsp = true end
    elseif key == Enum.KeyCode.ButtonL2 then isLT = true; if isLB and not debounceEsp then espAtivo = not espAtivo; AtualizarMenu(); debounceEsp = true end
    elseif key == Enum.KeyCode.DPadRight then if isRB then pitchOffset = pitchOffset == 0 and 10 or (pitchOffset == 10 and 20 or (pitchOffset == 20 and -10 or 0)); AtualizarMenu() end
    elseif key == Enum.KeyCode.DPadDown then if isRB then miraPeito = not miraPeito; AtualizarMenu() end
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

print("Ezek Lock v128 (360 + HPBar no Lock) carregado!")