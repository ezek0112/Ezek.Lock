-- EZEK v16.8 (Botão de Pânico + Controles)
local ok, err = pcall(function()
    local Players = game:GetService("Players")
    local RunService = game:GetService("RunService")
    local UIS = game:GetService("UserInputService")
    local player = Players.LocalPlayer
    local camera = workspace.CurrentCamera
    local pg = player:WaitForChild("PlayerGui", 10)
    if not pg then return end

    for _, obj in pairs(pg:GetChildren()) do
        if obj.Name:find("EZEK") then obj:Destroy() end
    end
    pcall(function() RunService:UnbindFromRenderStep("EZEK_CAM") end)

    local VERSAO = "v16.8"
    local FOV_GRAUS = 120
    local ativo, alvo, espAtivo = false, nil, false
    local modoFantasma = false 
    local escondido = false -- Estado do Botão de Pânico
    local gyro, hpBar = nil, nil
    local miraPeito, pitchOffset = false, 0
    local filtros = {players=true, dummies=true, monstros=true, objetos=true}
    local espEl, alvosCache = {}, {}
    local bLock, bEsp, bMira, bCam, bFantasma
    local alvoPreview = nil

    local isRB, isRT, isLB, isLT = false, false, false, false
    local debounceLock, debounceEsp = false, false

    -- ===== FUNÇÕES =====
    local function getVida(m)
        local h = m:FindFirstChildOfClass("Humanoid")
        if h then return h.Health, h.MaxHealth end
        local hp = m:GetAttribute("Health") or m:GetAttribute("HP")
        if type(hp) == "number" then return hp, 100 end
        return nil, nil
    end
    local function temVida(m) local hp = getVida(m) return hp and hp > 0 end
    local function pegarParte(m)
        if not m then return nil end
        if m:IsA("BasePart") then return m end
        return m:FindFirstChild("Head") or m:FindFirstChild("HumanoidRootPart")
    end
    local function getTipo(m)
        if Players:GetPlayerFromCharacter(m) then return "players" end
        local n = string.lower(m.Name)
        if n:find("dummy") or n:find("training") then return "dummies" end
        if m:FindFirstChildOfClass("Humanoid") then return "monstros" end
        return "objetos"
    end

    local function atualizarCache()
        local lista, vistos = {}, {}
        for _, p in pairs(Players:GetPlayers()) do
            if p ~= player and p.Character and temVida(p.Character) then
                table.insert(lista, p.Character); vistos[p.Character] = true
            end
        end
        for _, v in pairs(workspace:GetChildren()) do
            if v:IsA("Model") and not vistos[v] and temVida(v) and pegarParte(v) then
                table.insert(lista, v); vistos[v] = true
            end
        end
        alvosCache = lista
    end

    local function acharAlvo()
        local melhor, melhorAng = nil, math.rad(FOV_GRAUS)
        local cp = camera.CFrame.Position
        local cl = camera.CFrame.LookVector
        for _, m in pairs(alvosCache) do
            if filtros[getTipo(m)] and temVida(m) then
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
        return melhor
    end

    local function criarHPBar(m)
        if hpBar and hpBar.Parent then hpBar:Destroy() end
        local root = pegarParte(m)
        if not root then return end
        local bb = Instance.new("BillboardGui", m)
        bb.Adornee = root; bb.Size = UDim2.new(0, 150, 0, 45)
        bb.StudsOffset = Vector3.new(0, 3, 0); bb.AlwaysOnTop = true
        hpBar = bb
        local nome = Instance.new("TextLabel", bb)
        nome.Size = UDim2.new(1,0,0,14); nome.BackgroundTransparency = 1; nome.Text = m.Name
        nome.TextColor3 = Color3.new(1,1,1); nome.Font = Enum.Font.GothamBold; nome.TextSize = 12
        local bg = Instance.new("Frame", bb)
        bg.Name = "B"; bg.Size = UDim2.new(1,0,0,10); bg.Position = UDim2.new(0,0,0,16)
        bg.BackgroundColor3 = Color3.fromRGB(20,20,20); bg.BorderSizePixel = 0
        Instance.new("UICorner", bg).CornerRadius = UDim.new(1,0)
        local fill = Instance.new("Frame", bg)
        fill.Name = "F"; fill.Size = UDim2.new(1,0,1,0)
        fill.BackgroundColor3 = Color3.fromRGB(0,200,0); fill.BorderSizePixel = 0
        Instance.new("UICorner", fill).CornerRadius = UDim.new(1,0)
        local hpText = Instance.new("TextLabel", bb)
        hpText.Name = "H"; hpText.Size = UDim2.new(1,0,0,14); hpText.Position = UDim2.new(0,0,0,28)
        hpText.BackgroundTransparency = 1; hpText.TextColor3 = Color3.new(1,1,1)
        hpText.Font = Enum.Font.GothamBold; hpText.TextSize = 11
    end

    local function pararLock()
        if not ativo then return end
        ativo = false; alvo = nil
        RunService:UnbindFromRenderStep("EZEK_CAM")
        if gyro then gyro:Destroy(); gyro = nil end
        if hpBar then hpBar:Destroy(); hpBar = nil end
        local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
        if h then h.AutoRotate = true; h.CameraOffset = Vector3.new(0,0,0) end
        pcall(function()
            camera.CameraType = Enum.CameraType.Custom
            if h then camera.CameraSubject = h end
        end)
    end

    local function updateCamera()
        if not alvo or not alvo.Parent or not temVida(alvo) then pararLock(); return end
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
            local lookAtCF = CFrame.lookAt(camera.CFrame.Position, miraPos)
            camera.CFrame = lookAtCF * CFrame.Angles(math.rad(pitchOffset), 0, 0)
            
            if hpBar and not escondido then
                local hp, mx = getVida(alvo)
                if hp then
                    local pct = math.clamp(hp/(mx or 100), 0, 1)
                    local f = hpBar.B and hpBar.B:FindFirstChild("F")
                    if f then
                        f.Size = UDim2.new(pct,0,1,0)
                        f.BackgroundColor3 = pct>0.6 and Color3.fromRGB(0,200,0) or (pct>0.3 and Color3.fromRGB(255,200,0) or Color3.fromRGB(255,50,50))
                    end
                end
            end
        end
    end

    local function toggleLock()
        if ativo then pararLock() else
            local t = acharAlvo()
            if not t then return end
            alvo = t; ativo = true
            criarHPBar(t)
            if escondido and hpBar then hpBar.Enabled = false end
            local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
            if root then
                if gyro then gyro:Destroy() end
                gyro = Instance.new("BodyGyro", root)
                gyro.P = 100000; gyro.D = 1000; gyro.MaxTorque = Vector3.new(math.huge, math.huge, math.huge)
            end
            RunService:UnbindFromRenderStep("EZEK_CAM")
            RunService:BindToRenderStep("EZEK_CAM", Enum.RenderPriority.Camera.Value + 1, updateCamera)
        end
    end

    -- ===== ESP =====
    local espGui = Instance.new("ScreenGui", pg)
    espGui.Name = "EZEK_ESP_Hub"; espGui.ResetOnSpawn = false; espGui.IgnoreGuiInset = true

    local previewCont = Instance.new("Frame", espGui)
    previewCont.BackgroundTransparency = 1; previewCont.Visible = false; previewCont.AnchorPoint = Vector2.new(0.5, 0.5)
    local previewStroke = Instance.new("UIStroke", previewCont)
    previewStroke.Color = Color3.fromRGB(0, 255, 0); previewStroke.Thickness = 2.5

    local timer = 0
    RunService.Heartbeat:Connect(function(dt)
        timer = timer + dt
        if timer < 0.05 then return end
        timer = 0

        local r = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
        if not r then return end
        local mp = r.Position

        if not ativo and not escondido then
            local t = acharAlvo()
            alvoPreview = t
            if alvoPreview and alvoPreview.Parent then
                local p = pegarParte(alvoPreview)
                if p then
                    local top = camera:WorldToViewportPoint(p.Position + Vector3.new(0,2.5,0))
                    local bot = camera:WorldToViewportPoint(p.Position - Vector3.new(0,2.5,0))
                    if top.Z > 0 and bot.Z > 0 then
                        local alt = math.abs(top.Y - bot.Y)
                        if alt > 5 then
                            previewCont.Visible = true
                            previewCont.Size = UDim2.new(0, alt * 0.55, 0, alt)
                            previewCont.Position = UDim2.new(0, (top.X + bot.X)/2, 0, (top.Y + bot.Y)/2)
                            previewStroke.Color = modoFantasma and Color3.fromRGB(255,255,255) or Color3.fromRGB(0,255,0)
                            previewStroke.Thickness = modoFantasma and 1 or 2.5
                        else previewCont.Visible = false end
                    else previewCont.Visible = false end
                end
            else previewCont.Visible = false end
        else
            previewCont.Visible = false
        end

        if espAtivo and not escondido then
            for m, d in pairs(espEl) do
                if not m.Parent or not temVida(m) then d.cont:Destroy(); espEl[m] = nil end
            end
            for _, m in pairs(alvosCache) do
                if filtros[getTipo(m)] and temVida(m) then
                    local p = pegarParte(m)
                    if p then
                        if not espEl[m] then
                            local cont = Instance.new("Frame", espGui)
                            cont.BackgroundTransparency = 1; cont.AnchorPoint = Vector2.new(0.5, 0.5)
                            local st = Instance.new("UIStroke", cont)
                            local nm = Instance.new("TextLabel", cont)
                            nm.BackgroundTransparency = 1; nm.Size = UDim2.new(1,0,0,14); nm.Position = UDim2.new(0,0,0,-16)
                            nm.Font = Enum.Font.GothamBold; nm.TextSize = 10; nm.TextStrokeTransparency = 0; nm.Text = m.Name
                            local hp = Instance.new("TextLabel", cont)
                            hp.BackgroundTransparency = 1; hp.Size = UDim2.new(1,0,0,14); hp.Position = UDim2.new(0,0,1,2)
                            hp.Font = Enum.Font.GothamBold; hp.TextSize = 10; hp.TextStrokeTransparency = 0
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
                                
                                if modoFantasma then
                                    d.st.Color = Color3.fromRGB(255, 255, 255)
                                    d.st.Transparency = 0.5; d.st.Thickness = 1
                                    d.nm.TextTransparency = 1; d.hp.TextTransparency = 1
                                else
                                    d.st.Color = Color3.fromRGB(0, 255, 0)
                                    d.st.Transparency = 0; d.st.Thickness = 2
                                    d.nm.TextTransparency = 0; d.hp.TextTransparency = 0
                                end
                                local hVal, hMax = getVida(m)
                                local dist = math.floor((p.Position - mp).Magnitude)
                                if hVal then d.hp.Text = string.format("%d/%d | %dm", math.floor(hVal), math.floor(hMax or 100), dist) end
                            else d.cont.Visible = false end
                        else d.cont.Visible = false end
                    end
                end
            end
        else
            for m, d in pairs(espEl) do d.cont:Destroy(); espEl[m] = nil end
        end
    end)

    task.spawn(function() while task.wait(1) do atualizarCache() end end)

    -- ===== INTERFACE =====
    local sg = Instance.new("ScreenGui", pg)
    sg.Name = "EZEK_GUI_v16"; sg.ResetOnSpawn = false
    local main = Instance.new("Frame", sg)
    main.Size = UDim2.new(0, 200, 0, 450); main.Position = UDim2.new(0, 15, 0, 60)
    main.BackgroundColor3 = Color3.fromRGB(20,20,25); main.BorderSizePixel = 0; main.Active = true
    Instance.new("UICorner", main).CornerRadius = UDim.new(0, 10)

    local topBar = Instance.new("Frame", main)
    topBar.Size = UDim2.new(1,0,0,36); topBar.BackgroundColor3 = Color3.fromRGB(30,30,40)
    Instance.new("UICorner", topBar).CornerRadius = UDim.new(0, 10)

    local title = Instance.new("TextLabel", topBar)
    title.Size = UDim2.new(1,-70,1,0); title.Position = UDim2.new(0,10,0,0)
    title.BackgroundTransparency = 1; title.Text = "🎯 EZEK "..VERSAO; title.TextColor3 = Color3.fromRGB(240,240,240)
    title.Font = Enum.Font.GothamBold; title.TextSize = 12; title.TextXAlignment = Enum.TextXAlignment.Left

    local minBtn = Instance.new("TextButton", topBar)
    minBtn.Size = UDim2.new(0,26,0,26); minBtn.Position = UDim2.new(1,-60,0,5)
    minBtn.BackgroundColor3 = Color3.fromRGB(45,45,60); minBtn.Text = "—"; minBtn.TextColor3 = Color3.new(1,1,1)
    minBtn.Font = Enum.Font.GothamBold; minBtn.TextSize = 16
    Instance.new("UICorner", minBtn).CornerRadius = UDim.new(0, 6)

    local closeBtn = Instance.new("TextButton", topBar)
    closeBtn.Size = UDim2.new(0,26,0,26); closeBtn.Position = UDim2.new(1,-30,0,5)
    closeBtn.BackgroundColor3 = Color3.fromRGB(180,50,50); closeBtn.Text = "✕"; closeBtn.TextColor3 = Color3.new(1,1,1)
    closeBtn.Font = Enum.Font.GothamBold; closeBtn.TextSize = 14
    Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(0, 6)

    local content = Instance.new("Frame", main)
    content.Size = UDim2.new(1,-10,1,-44); content.Position = UDim2.new(0,5,0,40); content.BackgroundTransparency = 1

    local statusFrame = Instance.new("Frame", content)
    statusFrame.Size = UDim2.new(1,0,0,40); statusFrame.BackgroundColor3 = Color3.fromRGB(30,30,40)
    Instance.new("UICorner", statusFrame).CornerRadius = UDim.new(0, 8)

    local statusLbl = Instance.new("TextLabel", statusFrame)
    statusLbl.Size = UDim2.new(1,-12,1,-8); statusLbl.Position = UDim2.new(0,6,0,4); statusLbl.BackgroundTransparency = 1
    statusLbl.Text = "🔓 Lock: OFF\n👁️ ESP: OFF"; statusLbl.TextColor3 = Color3.fromRGB(160,160,170)
    statusLbl.Font = Enum.Font.GothamMedium; statusLbl.TextSize = 11; statusLbl.TextXAlignment = Enum.TextXAlignment.Left; statusLbl.TextYAlignment = Enum.TextYAlignment.Top

    local function mkBtn(txt, y, cb)
        local b = Instance.new("TextButton", content)
        b.Size = UDim2.new(1,0,0,36); b.Position = UDim2.new(0,0,0,y)
        b.BackgroundColor3 = Color3.fromRGB(45,45,60); b.Text = txt; b.TextColor3 = Color3.new(1,1,1)
        b.Font = Enum.Font.GothamBold; b.TextSize = 12
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)
        b.MouseButton1Click:Connect(cb)
        return b
    end

    local function updateUI()
        bLock.Text = ativo and "🔒 LOCK: ON" or "🔓 LOCK: OFF"
        bLock.BackgroundColor3 = ativo and Color3.fromRGB(0,170,90) or Color3.fromRGB(45,45,60)
        bEsp.Text = espAtivo and "👁️ ESP: ON" or "👁️ ESP: OFF"
        bEsp.BackgroundColor3 = espAtivo and Color3.fromRGB(0,170,90) or Color3.fromRGB(45,45,60)
        statusLbl.Text = (ativo and "🔒 Lock: ON" or "🔓 Lock: OFF").."\n"..(espAtivo and "👁️ ESP: ON" or "👁️ ESP: OFF")
    end

    bLock = mkBtn("🔓 LOCK: OFF", 46, function() toggleLock(); updateUI() end)
    bEsp  = mkBtn("👁️ ESP: OFF", 86, function() espAtivo = not espAtivo; updateUI() end)
    bMira = mkBtn("🎯 MIRA: CABEÇA", 126, function() miraPeito = not miraPeito; bMira.Text = miraPeito and "🎯 MIRA: PEITO" or "🎯 MIRA: CABEÇA" end)
    bCam = mkBtn("📷 INCLINAÇÃO: 0°", 166, function() pitchOffset = pitchOffset == 0 and 10 or (pitchOffset == 10 and 20 or (pitchOffset == 20 and -10 or 0)); bCam.Text = "📷 INCLINAÇÃO: " .. tostring(pitchOffset) .. "°" end)
    bFantasma = mkBtn("👻 STREAMER: OFF", 206, function()
        modoFantasma = not modoFantasma
        bFantasma.Text = modoFantasma and "👻 STREAMER: ON" or "👻 STREAMER: OFF"
        bFantasma.BackgroundColor3 = modoFantasma and Color3.fromRGB(150,50,200) or Color3.fromRGB(45,45,60)
    end)
    bFantasma.BackgroundColor3 = Color3.fromRGB(45,45,60)

    local floatingBtn = Instance.new("TextButton", sg)
    floatingBtn.Size = UDim2.new(0, 44, 0, 44); floatingBtn.Position = UDim2.new(1, -60, 0, 20)
    floatingBtn.BackgroundColor3 = Color3.fromRGB(30,30,40); floatingBtn.Text = "🎯"; floatingBtn.TextSize = 20; floatingBtn.TextColor3 = Color3.fromRGB(0,255,255); floatingBtn.Visible = false
    Instance.new("UICorner", floatingBtn).CornerRadius = UDim.new(1,0)

    -- FUNÇÃO DE ESCONDER TUDO (PÂNICO)
    local function toggleHide()
        escondido = not escondido
        if escondido then
            main.Visible = false
            floatingBtn.Visible = false
            espGui.Enabled = false
            if hpBar then hpBar.Enabled = false end
        else
            main.Visible = true
            floatingBtn.Visible = false
            espGui.Enabled = true
            if hpBar then hpBar.Enabled = true end
        end
    end

    minBtn.MouseButton1Click:Connect(function() main.Visible = false; floatingBtn.Visible = true end)
    floatingBtn.MouseButton1Click:Connect(function() main.Visible = true; floatingBtn.Visible = false end)
    closeBtn.MouseButton1Click:Connect(function() pararLock(); for _, m in pairs(espEl) do if m.cont then m.cont:Destroy() end end; espEl = {}; sg:Destroy(); espGui:Destroy() end)

    local function drag(f, h)
        h = h or f
        local dr, ds, sp
        h.InputBegan:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then ds = i.Position; sp = f.Position; dr = true end end)
        h.InputEnded:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then dr = false end end)
        UIS.InputChanged:Connect(function(i) if dr and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then local d = i.Position - ds; f.Position = UDim2.new(sp.X.Scale, sp.X.Offset + d.X, sp.Y.Scale, sp.Y.Offset + d.Y) end end)
    end
    drag(main, topBar)

    -- ===== MAPEAMENTO DO CONTROLE =====
    UIS.InputBegan:Connect(function(input, gameProcessed)
        if gameProcessed then return end
        local key = input.KeyCode

        if key == Enum.KeyCode.ButtonR1 then
            isRB = true
            if isRT and not debounceLock then toggleLock(); updateUI(); debounceLock = true end
        elseif key == Enum.KeyCode.ButtonR2 then
            isRT = true
            if isRB and not debounceLock then toggleLock(); updateUI(); debounceLock = true end
        elseif key == Enum.KeyCode.ButtonL1 then
            isLB = 
