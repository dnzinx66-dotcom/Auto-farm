--[[
    AUTO FARM v30 - Volleyball Legends
    Ajuste dinâmico de PredictTime baseado no Ping.
]]

if _G.AutoFarmV18 and _G.AutoFarmV18.Stop then
    pcall(function() _G.AutoFarmV18.Stop() end)
end
pcall(function()
    local oldGui = game:GetService("Players").LocalPlayer:FindFirstChild("PlayerGui")
        and game:GetService("Players").LocalPlayer.PlayerGui:FindFirstChild("AutoFarmToggleGUI")
    if oldGui then oldGui:Destroy() end
end)

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local VirtualUser = game:GetService("VirtualUser")
local UserInputService = game:GetService("UserInputService")

local LP = Players.LocalPlayer
local PG = LP:WaitForChild("PlayerGui")

local CONFIG = {
    FlySpeed       = 120,
    SnapSpeed      = 0.6,
    SlowRadius     = 15,
    SlowSpeed      = 30,
    HitDistance    = 9,
    TapCooldown    = 0.15,
    ScanInterval   = 0.03,
    NetOffset      = 3,
    BasePredict    = 0.10, -- Base do tempo de predição (100ms)
    DiveDistance   = 25,
    DiveDeepZ      = 25,
    SpikeHeight    = 8,
}

local State = {
    modo = "OFF", 
    ultimoModo = "PERSEGUIR",
    autoJoinAtivo = false,
    modoSnap = false,
    heartbeatConn = nil,
    charConn = nil,
    meuLadoZ = nil,
    lastScan = 0,
    lastDt = tick(),
    lastTap = {},
    charAtual = nil,
    rootAtual = nil,
    emPartida = false,
    lastJoinTry = 0,
    lastJump = 0,
    pingAtual = 0,
}

local function getBola()
    local cb = Workspace:FindFirstChild("CLIENT_BALL_271")
    if cb then
        local melhor, melhorScore = nil, -1
        for _, d in ipairs(cb:GetDescendants()) do
            if d:IsA("BasePart") then
                local score = d.Size.Magnitude
                if d.Name:lower():find("ball") then score = score + 1000 end
                if score > melhorScore then melhorScore = score; melhor = d end
            end
        end
        if melhor then return melhor end
    end
    return Workspace:FindFirstChild("BallShadowIndicator")
end

local function getBotao(nome)
    local gameUI = PG:FindFirstChild("Interface") and PG.Interface:FindFirstChild("Game")
    if not gameUI then return nil end
    local bar = gameUI:FindFirstChild("InGameActionsBar")
    if not bar then return nil end
    local isMobile = UserInputService.TouchEnabled
    local container = bar:FindFirstChild(isMobile and "Mobile" or "Actions")
    if not container then container = bar:FindFirstChild("Mobile") or bar:FindFirstChild("Actions") end
    if container then
        local b = container:FindFirstChild(nome)
        if b and b:IsA("GuiButton") and b.Visible and b.AbsoluteSize.Magnitude > 0 then return b end
    end
    return nil
end

local function tap(btn, nome)
    if not btn then return end
    local now = tick()
    if State.lastTap[nome] and now - State.lastTap[nome] < CONFIG.TapCooldown then return end
    State.lastTap[nome] = now
    pcall(function()
        local pos = btn.AbsolutePosition + btn.AbsoluteSize * 0.5
        VirtualUser:CaptureController()
        VirtualUser:Button1Down(pos)
        task.wait(0.01)
        VirtualUser:Button1Up(pos)
    end)
end

local function tentarAutoJoin()
    if not State.autoJoinAtivo or tick() - State.lastJoinTry < 2 then return end
    State.lastJoinTry = tick()
    local interfaceGui = PG:FindFirstChild("Interface")
    if not interfaceGui then return end
    local targets = {"Play", "PlayButton", "Queue", "QueueButton", "Jogar", "Entrar", "Start"}
    for _, gui in ipairs(interfaceGui:GetDescendants()) do
        if gui:IsA("GuiButton") and gui.Visible and gui.Active then
            for _, t in ipairs(targets) do
                if gui.Name:lower():find(t:lower()) or (gui:IsA("TextButton") and gui.Text:lower():find(t:lower())) then
                    local pos = gui.AbsolutePosition + gui.AbsoluteSize * 0.5
                    VirtualUser:CaptureController()
                    VirtualUser:Button1Down(pos)
                    task.wait(0.05)
                    VirtualUser:Button1Up(pos)
                    return
                end
            end
        end
    end
end

local function resetarPersonagem(char)
    State.charAtual = char
    State.rootAtual = char:WaitForChild("HumanoidRootPart", 5)
    State.meuLadoZ = nil
    State.lastTap = {}
    State.lastScan = 0
    State.lastDt = tick()
    if State.rootAtual then pcall(function() State.rootAtual.CanCollide = true end) end
end

local function tickAutoFarm()
    local emPartidaAgora = LP:GetAttribute("Gameplay_InGame") == true
    
    if emPartidaAgora ~= State.emPartida then
        State.emPartida = emPartidaAgora
        if State.emPartida then
            if State.modo == "OFF" and State.ultimoModo ~= "OFF" then MudarModo(State.ultimoModo) end
        else
            if State.modo ~= "OFF" then
                State.ultimoModo = State.modo
                MudarModo("OFF")
            end
            if State.autoJoinAtivo then task.spawn(tentarAutoJoin) end
        end
    end

    if not State.emPartida or State.modo == "OFF" then return end

    local now = tick()
    local dt = now - State.lastDt
    State.lastDt = now
    if dt > 0.5 or dt <= 0 then dt = 0.016 end

    -- Calcula o ping e ajusta o PredictTime
    local ping = LP:GetNetworkPing() -- Retorna em segundos
    State.pingAtual = ping
    local predictTime = CONFIG.BasePredict + (ping / 2) -- Metade do ping de ida e volta
    
    local char = LP.Character
    if not char then return end
    if char ~= State.charAtual then resetarPersonagem(char); return end

    local root = State.rootAtual
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not root or not root.Parent or not hum then return end

    if not State.meuLadoZ then State.meuLadoZ = root.Position.Z >= 0 and 1 or -1 end
    if root.CanCollide == false then pcall(function() root.CanCollide = true end) end

    local bola = getBola()
    if not bola then return end

    local bolaPos = bola.Position
    local bolaVel = bola.AssemblyLinearVelocity or Vector3.zero
    local predPos = bolaPos + bolaVel * predictTime

    local alvoX = predPos.X
    local alvoZ = predPos.Z
    if State.meuLadoZ == 1 then alvoZ = math.max(alvoZ, CONFIG.NetOffset)
    else alvoZ = math.min(alvoZ, -CONFIG.NetOffset) end

    local minhaPos = root.Position
    local alvoPos = Vector3.new(alvoX, minhaPos.Y, alvoZ)
    local distAlvo = (alvoPos - minhaPos).Magnitude
    local distBola = (bolaPos - minhaPos).Magnitude
    
    local bolaNoMeuLado = (bolaPos.Z >= 0 and State.meuLadoZ == 1) or (bolaPos.Z < 0 and State.meuLadoZ == -1)
    local distRede = math.abs(bolaPos.Z)

    if distAlvo > 0.5 then
        local dir = (alvoPos - minhaPos).Unit
        
        if State.modoSnap then
            local novaPos = minhaPos:Lerp(alvoPos, CONFIG.SnapSpeed)
            pcall(function() root.CFrame = CFrame.new(novaPos) * (root.CFrame - root.CFrame.Position) end)
        else
            local vel = CONFIG.FlySpeed
            if distBola < CONFIG.SlowRadius then vel = CONFIG.SlowSpeed end
            local passo = vel * dt
            if passo > distAlvo then passo = distAlvo end
            local novaPos = minhaPos + dir * passo
            pcall(function() root.CFrame = CFrame.new(novaPos) * (root.CFrame - root.CFrame.Position) end)
        end
    end

    if State.modo == "FARM" then
        if now - State.lastScan < CONFIG.ScanInterval then return end
        State.lastScan = now

        local paraMim = (minhaPos - bolaPos).Unit
        local aproximando = bolaVel:Dot(paraMim) > 0
        local fundoZ = math.abs(bolaPos.Z) > CONFIG.DiveDeepZ
        local isAtaqueRapido = aproximando and bolaVel.Magnitude > 35

        if bolaNoMeuLado and distRede < 25 and bolaPos.Y > minhaPos.Y + CONFIG.SpikeHeight then
            if now - State.lastJump > 1 and hum:GetState() == Enum.HumanoidStateType.Running then
                hum.Jump = true
                State.lastJump = now
            end
            local bSpike = getBotao("Spike")
            if bSpike then tap(bSpike, "Spike") end
        elseif (fundoZ or isAtaqueRapido) and distBola <= CONFIG.DiveDistance then
            local bDive = getBotao("Dive")
            if bDive then 
                tap(bDive, "Dive")
                local dirDive = (Vector3.new(bolaPos.X, minhaPos.Y, bolaPos.Z) - minhaPos).Unit
                pcall(function() root.CFrame = CFrame.new(minhaPos + dirDive * 15) * (root.CFrame - root.CFrame.Position) end)
            end
        elseif distBola <= CONFIG.HitDistance then
            local bBump = getBotao("Bump")
            if bBump then tap(bBump, "Bump") end
        end
    end
end

local function MudarModo(novoModo)
    State.modo = novoModo
    if novoModo ~= "OFF" then
        State.ultimoModo = novoModo
        State.lastDt = tick()
        State.meuLadoZ = nil
        State.lastTap = {}
        local char = LP.Character
        if char then resetarPersonagem(char) end
        if not State.heartbeatConn then State.heartbeatConn = RunService.Heartbeat:Connect(tickAutoFarm) end
        if not State.charConn then State.charConn = LP.CharacterAdded:Connect(function(c) resetarPersonagem(c) end) end
    else
        if State.heartbeatConn then State.heartbeatConn:Disconnect(); State.heartbeatConn = nil end
        if State.charConn then State.charConn:Disconnect(); State.charConn = nil end
        if State.rootAtual then pcall(function() State.rootAtual.CanCollide = true end) end
    end
end

local function criarGUI()
    local old = PG:FindFirstChild("AutoFarmToggleGUI")
    if old then old:Destroy() end

    local sg = Instance.new("ScreenGui")
    sg.Name = "AutoFarmToggleGUI"
    sg.ResetOnSpawn = false
    sg.IgnoreGuiInset = true
    sg.Parent = PG

    local main = Instance.new("Frame")
    main.Size = UDim2.new(0, 190, 0, 330) -- Aumentei pra colocar o texto de ping
    main.Position = UDim2.new(0, 20, 0, 20)
    main.BackgroundColor3 = Color3.fromRGB(18, 18, 24)
    main.BackgroundTransparency = 0.1
    main.BorderSizePixel = 0
    main.Active = true
    main.Parent = sg

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 10)
    corner.Parent = main

    local stroke = Instance.new("UIStroke")
    stroke.Color = Color3.fromRGB(80, 80, 110)
    stroke.Thickness = 1.5
    stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    stroke.Parent = main

    local topBar = Instance.new("Frame")
    topBar.Size = UDim2.new(1, 0, 0, 35)
    topBar.BackgroundColor3 = Color3.fromRGB(28, 28, 38)
    topBar.BorderSizePixel = 0
    topBar.Parent = main
    local topCorner = Instance.new("UICorner")
    topCorner.CornerRadius = UDim.new(0, 10)
    topCorner.Parent = topBar
    local topFix = Instance.new("Frame")
    topFix.Size = UDim2.new(1, 0, 0, 10)
    topFix.Position = UDim2.new(0, 0, 1, -10)
    topFix.BackgroundColor3 = Color3.fromRGB(28, 28, 38)
    topFix.BorderSizePixel = 0
    topFix.Parent = topBar

    local titulo = Instance.new("TextLabel")
    titulo.Size = UDim2.new(1, -40, 1, 0)
    titulo.Position = UDim2.new(0, 15, 0, 0)
    titulo.BackgroundTransparency = 1
    titulo.Text = "VOLLEYBALL v30"
    titulo.TextColor3 = Color3.fromRGB(230, 230, 250)
    titulo.TextXAlignment = Enum.TextXAlignment.Left
    titulo.Font = Enum.Font.GothamBold
    titulo.TextSize = 13
    titulo.Parent = topBar

    local statusLabel = Instance.new("TextLabel")
    statusLabel.Size = UDim2.new(0, 50, 0, 15)
    statusLabel.Position = UDim2.new(1, -70, 0.5, -7.5)
    statusLabel.BackgroundColor3 = Color3.fromRGB(150, 50, 50)
    statusLabel.Text = "LOBBY"
    statusLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
    statusLabel.Font = Enum.Font.GothamBold
    statusLabel.TextSize = 10
    statusLabel.Parent = topBar
    local statusCorner = Instance.new("UICorner")
    statusCorner.CornerRadius = UDim.new(0, 4)
    statusCorner.Parent = statusLabel

    local btnMin = Instance.new("TextButton")
    btnMin.Size = UDim2.new(0, 20, 0, 20)
    btnMin.Position = UDim2.new(1, -25, 0, 7)
    btnMin.BackgroundColor3 = Color3.fromRGB(50, 50, 65)
    btnMin.Text = "-"
    btnMin.TextColor3 = Color3.fromRGB(200, 200, 220)
    btnMin.Font = Enum.Font.GothamBold
    btnMin.TextSize = 14
    btnMin.Parent = topBar
    local minCorner = Instance.new("UICorner")
    minCorner.CornerRadius = UDim.new(0, 4)
    minCorner.Parent = btnMin

    local content = Instance.new("Frame")
    content.Size = UDim2.new(1, -20, 1, -50)
    content.Position = UDim2.new(0, 10, 0, 42)
    content.BackgroundTransparency = 1
    content.Parent = main

    local layout = Instance.new("UIListLayout")
    layout.Padding = UDim.new(0, 6)
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Parent = content

    local function criarBotao(texto, cor, ordem)
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(1, 0, 0, 32)
        b.BackgroundColor3 = cor
        b.Text = texto
        b.TextColor3 = Color3.fromRGB(255, 255, 255)
        b.Font = Enum.Font.GothamBold
        b.TextSize = 12
        b.LayoutOrder = ordem
        b.BorderSizePixel = 0
        b.Parent = content
        local c = Instance.new("UICorner")
        c.CornerRadius = UDim.new(0, 6)
        c.Parent = b
        return b
    end

    local btnFarm = criarBotao("FARM COMPLETO", Color3.fromRGB(65, 65, 80), 1)
    local btnPerseguir = criarBotao("SÓ PERSEGUIR", Color3.fromRGB(65, 65, 80), 2)
    local btnSnap = criarBotao("MODO SNAP: OFF", Color3.fromRGB(65, 65, 80), 3)
    local btnAutoJoin = criarBotao("AUTO JOIN: OFF", Color3.fromRGB(65, 65, 80), 4)
    local btnParar = criarBotao("DESLIGAR TUDO", Color3.fromRGB(100, 45, 45), 5)
    
    local pingLabel = Instance.new("TextLabel")
    pingLabel.Size = UDim2.new(1, 0, 0, 15)
    pingLabel.BackgroundTransparency = 1
    pingLabel.Text = "Ping: 0ms | Predição: 0.00s"
    pingLabel.TextColor3 = Color3.fromRGB(150, 150, 150)
    pingLabel.Font = Enum.Font.Gotham
    pingLabel.TextSize = 10
    pingLabel.LayoutOrder = 6
    pingLabel.Parent = content

    local function atualizarCores()
        if State.modo == "FARM" then
            btnFarm.BackgroundColor3 = Color3.fromRGB(0, 160, 90)
            btnPerseguir.BackgroundColor3 = Color3.fromRGB(65, 65, 80)
        elseif State.modo == "PERSEGUIR" then
            btnFarm.BackgroundColor3 = Color3.fromRGB(65, 65, 80)
            btnPerseguir.BackgroundColor3 = Color3.fromRGB(50, 110, 220)
        else
            btnFarm.BackgroundColor3 = Color3.fromRGB(65, 65, 80)
            btnPerseguir.BackgroundColor3 = Color3.fromRGB(65, 65, 80)
        end
        
        if State.modoSnap then
            btnSnap.BackgroundColor3 = Color3.fromRGB(180, 100, 250)
            btnSnap.Text = "MODO SNAP: ON"
        else
            btnSnap.BackgroundColor3 = Color3.fromRGB(65, 65, 80)
            btnSnap.Text = "MODO SNAP: OFF"
        end
        
        if State.autoJoinAtivo then
            btnAutoJoin.BackgroundColor3 = Color3.fromRGB(200, 150, 0)
            btnAutoJoin.Text = "AUTO JOIN: ON"
        else
            btnAutoJoin.BackgroundColor3 = Color3.fromRGB(65, 65, 80)
            btnAutoJoin.Text = "AUTO JOIN: OFF"
        end
        
        if State.emPartida then
            statusLabel.Text = "EM JOGO"
            statusLabel.BackgroundColor3 = Color3.fromRGB(0, 150, 80)
        else
            statusLabel.Text = "LOBBY"
            statusLabel.BackgroundColor3 = Color3.fromRGB(150, 50, 50)
        end
        
        local pingMs = math.floor(State.pingAtual * 1000)
        local predict = CONFIG.BasePredict + (State.pingAtual / 2)
        pingLabel.Text = string.format("Ping: %dms | Predição: %.2fs", pingMs, predict)
    end

    btnFarm.MouseButton1Click:Connect(function()
        if State.modo == "FARM" then MudarModo("OFF") else MudarModo("FARM") end
        atualizarCores()
    end)
    btnPerseguir.MouseButton1Click:Connect(function()
        if State.modo == "PERSEGUIR" then MudarModo("OFF") else MudarModo("PERSEGUIR") end
        atualizarCores()
    end)
    btnSnap.MouseButton1Click:Connect(function()
        State.modoSnap = not State.modoSnap
        atualizarCores()
    end)
    btnAutoJoin.MouseButton1Click:Connect(function()
        State.autoJoinAtivo = not State.autoJoinAtivo
        if State.autoJoinAtivo and not State.emPartida then task.spawn(tentarAutoJoin) end
        atualizarCores()
    end)
    btnParar.MouseButton1Click:Connect(function()
        MudarModo("OFF")
        State.autoJoinAtivo = false
        atualizarCores()
    end)

    local minimizado = false
    btnMin.MouseButton1Click:Connect(function()
        minimizado = not minimizado
        if minimizado then
            content.Visible = false
            main.Size = UDim2.new(0, 190, 0, 35)
            btnMin.Text = "+"
            topCorner.CornerRadius = UDim.new(0, 10)
        else
            content.Visible = true
            main.Size = UDim2.new(0, 190, 0, 330)
            btnMin.Text = "-"
        end
    end)

    local dragging, dragStart, startPos
    topBar.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = main.Position
        end
    end)
    topBar.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - dragStart
            main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end)

    task.spawn(function()
        while sg.Parent do
            atualizarCores()
            task.wait(0.5)
        end
    end)
end

criarGUI()

_G.AutoFarmV18 = {
    Stop = function() MudarModo("OFF"); State.autoJoinAtivo = false end,
    State = State,
}

print("[AUTO FARM v30] Ajuste de timing dinâmico com base no Ping ativado.")
