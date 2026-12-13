--[[
    AUTO FARM v24 - Volleyball Legends
    UI com dois modos: Farm Completo e Só Perseguir.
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
    FlySpeed     = 80,
    SlowRadius   = 12,
    SlowSpeed    = 20,
    HitDistance  = 9,
    TapCooldown  = 0.1,
    ScanInterval = 0.03,
    NetOffset    = 3,
    PredictTime  = 0.12,
}

local State = {
    ativo = false,
    modo = "OFF", -- "OFF", "FARM", "PERSEGUIR"
    heartbeatConn = nil,
    charConn = nil,
    serveAtivo = false,
    meuLadoZ = nil,
    lastScan = 0,
    lastDt = tick(),
    lastTap = {},
    charAtual = nil,
    rootAtual = nil,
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
        if b and b:IsA("GuiButton") and b.Visible and b.AbsoluteSize.Magnitude > 0 then
            return b
        end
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

local function resetarPersonagem(char)
    State.charAtual = char
    State.rootAtual = char:WaitForChild("HumanoidRootPart", 5)
    State.meuLadoZ = nil
    State.lastTap = {}
    State.lastScan = 0
    State.lastDt = tick()
    if State.rootAtual then
        pcall(function() State.rootAtual.CanCollide = true end)
    end
end

local function tickAutoFarm()
    if State.modo == "OFF" then return end

    local now = tick()
    local dt = now - State.lastDt
    State.lastDt = now
    if dt > 0.5 or dt <= 0 then dt = 0.016 end

    local char = LP.Character
    if not char then return end
    if char ~= State.charAtual then
        resetarPersonagem(char)
        return
    end

    local root = State.rootAtual
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not root or not root.Parent or not hum then return end

    if not State.meuLadoZ then
        State.meuLadoZ = root.Position.Z >= 0 and 1 or -1
    end
    if root.CanCollide == false then
        pcall(function() root.CanCollide = true end)
    end

    local bola = getBola()
    if not bola then return end

    local bolaPos = bola.Position
    local bolaVel = bola.AssemblyLinearVelocity or Vector3.zero
    local predPos = bolaPos + bolaVel * CONFIG.PredictTime

    local alvoX = predPos.X
    local alvoZ = predPos.Z
    if State.meuLadoZ == 1 then alvoZ = math.max(alvoZ, CONFIG.NetOffset)
    else alvoZ = math.min(alvoZ, -CONFIG.NetOffset) end

    local minhaPos = root.Position
    local alvoPos = Vector3.new(alvoX, minhaPos.Y, alvoZ)
    local distAlvo = (alvoPos - minhaPos).Magnitude
    local distBola = (bolaPos - minhaPos).Magnitude

    local vel = CONFIG.FlySpeed
    if distBola < CONFIG.SlowRadius then vel = CONFIG.SlowSpeed end

    if distAlvo > 0.5 then
        local dir = (alvoPos - minhaPos).Unit
        local passo = vel * dt
        if passo > distAlvo then passo = distAlvo end
        local novaPos = minhaPos + dir * passo
        pcall(function()
            root.CFrame = CFrame.new(novaPos) * (root.CFrame - root.CFrame.Position)
        end)
    end

    if State.modo == "FARM" then
        if now - State.lastScan < CONFIG.ScanInterval then return end
        State.lastScan = now

        local paraMim = (minhaPos - bolaPos).Unit
        local aproximando = bolaVel:Dot(paraMim) > 0

        if distBola <= CONFIG.HitDistance then
            local bBump = getBotao("Bump")
            local bDive = getBotao("Dive")
            local bSet  = getBotao("Set")
            
            if bBump then tap(bBump, "Bump")
            elseif bDive then tap(bDive, "Dive")
            elseif bSet then tap(bSet, "Set") end
        elseif aproximando and distBola <= CONFIG.HitDistance * 1.8 then
            local bBump = getBotao("Bump")
            if bBump then tap(bBump, "Bump") end
        end
    end
end

local function loopSaque()
    State.serveAtivo = true
    while State.modo == "FARM" and State.serveAtivo do
        task.wait(0.5)
        if State.modo ~= "FARM" then break end
        local gameUI = PG:FindFirstChild("Interface") and PG.Interface:FindFirstChild("Game")
        local serve = gameUI and gameUI:FindFirstChild("ServeBallBtn")
        if serve and serve.Visible then
            local pos = serve.AbsolutePosition + serve.AbsoluteSize * 0.5
            pcall(function()
                VirtualUser:CaptureController()
                VirtualUser:Button1Down(pos)
                task.wait(0.02)
                VirtualUser:Button1Up(pos)
            end)
        end
    end
    State.serveAtivo = false
end

local function MudarModo(novoModo)
    State.modo = novoModo
    
    if novoModo ~= "OFF" then
        State.lastDt = tick()
        State.meuLadoZ = nil
        State.lastTap = {}
        
        local char = LP.Character
        if char then resetarPersonagem(char) end
        
        if not State.heartbeatConn then
            State.heartbeatConn = RunService.Heartbeat:Connect(tickAutoFarm)
        end
        if not State.charConn then
            State.charConn = LP.CharacterAdded:Connect(function(c)
                resetarPersonagem(c)
            end)
        end
        
        if novoModo == "FARM" and not State.serveAtivo then
            task.spawn(loopSaque)
        end
    else
        if State.heartbeatConn then State.heartbeatConn:Disconnect(); State.heartbeatConn = nil end
        if State.charConn then State.charConn:Disconnect(); State.charConn = nil end
        State.serveAtivo = false
        if State.rootAtual then
            pcall(function() State.rootAtual.CanCollide = true end)
        end
    end
end

-- ========== INTERFACE BONITA ==========
local function criarGUI()
    local old = PG:FindFirstChild("AutoFarmToggleGUI")
    if old then old:Destroy() end

    local sg = Instance.new("ScreenGui")
    sg.Name = "AutoFarmToggleGUI"
    sg.ResetOnSpawn = false
    sg.IgnoreGuiInset = true
    sg.Parent = PG

    local main = Instance.new("Frame")
    main.Size = UDim2.new(0, 180, 0, 190)
    main.Position = UDim2.new(0, 20, 0, 20)
    main.BackgroundColor3 = Color3.fromRGB(15, 15, 20)
    main.BorderSizePixel = 0
    main.Active = true
    main.Parent = sg

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 8)
    corner.Parent = main

    local stroke = Instance.new("UIStroke")
    stroke.Color = Color3.fromRGB(60, 60, 80)
    stroke.Thickness = 2
    stroke.Parent = main

    -- Barra de Título (Arrastar)
    local topBar = Instance.new("Frame")
    topBar.Size = UDim2.new(1, 0, 0, 35)
    topBar.BackgroundColor3 = Color3.fromRGB(25, 25, 35)
    topBar.BorderSizePixel = 0
    topBar.Parent = main
    
    local topCorner = Instance.new("UICorner")
    topCorner.CornerRadius = UDim.new(0, 8)
    topCorner.Parent = topBar

    local topFix = Instance.new("Frame")
    topFix.Size = UDim2.new(1, 0, 0, 10)
    topFix.Position = UDim2.new(0, 0, 1, -10)
    topFix.BackgroundColor3 = Color3.fromRGB(25, 25, 35)
    topFix.BorderSizePixel = 0
    topFix.Parent = topBar

    local titulo = Instance.new("TextLabel")
    titulo.Size = UDim2.new(1, -10, 1, 0)
    titulo.Position = UDim2.new(0, 10, 0, 0)
    titulo.BackgroundTransparency = 1
    titulo.Text = "VOLLEYBALL FARM"
    titulo.TextColor3 = Color3.fromRGB(255, 255, 255)
    titulo.TextXAlignment = Enum.TextXAlignment.Left
    titulo.Font = Enum.Font.GothamBold
    titulo.TextSize = 14
    titulo.Parent = topBar

    -- Botão Minimizar
    local btnMin = Instance.new("TextButton")
    btnMin.Size = UDim2.new(0, 20, 0, 20)
    btnMin.Position = UDim2.new(1, -25, 0, 7)
    btnMin.BackgroundColor3 = Color3.fromRGB(50, 50, 60)
    btnMin.Text = "-"
    btnMin.TextColor3 = Color3.fromRGB(200, 200, 200)
    btnMin.Font = Enum.Font.GothamBold
    btnMin.TextSize = 14
    btnMin.Parent = topBar
    
    local minCorner = Instance.new("UICorner")
    minCorner.CornerRadius = UDim.new(0, 4)
    minCorner.Parent = btnMin

    -- Conteúdo
    local content = Instance.new("Frame")
    content.Size = UDim2.new(1, -20, 1, -45)
    content.Position = UDim2.new(0, 10, 0, 40)
    content.BackgroundTransparency = 1
    content.Parent = main

    local layout = Instance.new("UIListLayout")
    layout.Padding = UDim.new(0, 8)
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Parent = content

    local function criarBotao(texto, cor, ordem)
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(1, 0, 0, 35)
        b.BackgroundColor3 = cor
        b.Text = texto
        b.TextColor3 = Color3.fromRGB(255, 255, 255)
        b.Font = Enum.Font.GothamBold
        b.TextSize = 13
        b.LayoutOrder = ordem
        b.BorderSizePixel = 0
        b.Parent = content
        
        local c = Instance.new("UICorner")
        c.CornerRadius = UDim.new(0, 6)
        c.Parent = b
        
        return b
    end

    local btnFarm = criarBotao("FARM COMPLETO", Color3.fromRGB(60, 60, 70), 1)
    local btnPerseguir = criarBotao("SÓ PERSEGUIR", Color3.fromRGB(60, 60, 70), 2)
    local btnParar = criarBotao("PARAR TUDO", Color3.fromRGB(80, 40, 40), 3)

    -- Lógica de Cores dos Botões
    local function atualizarCores()
        if State.modo == "FARM" then
            btnFarm.BackgroundColor3 = Color3.fromRGB(0, 150, 80)
            btnPerseguir.BackgroundColor3 = Color3.fromRGB(60, 60, 70)
        elseif State.modo == "PERSEGUIR" then
            btnFarm.BackgroundColor3 = Color3.fromRGB(60, 60, 70)
            btnPerseguir.BackgroundColor3 = Color3.fromRGB(50, 100, 200)
        else
            btnFarm.BackgroundColor3 = Color3.fromRGB(60, 60, 70)
            btnPerseguir.BackgroundColor3 = Color3.fromRGB(60, 60, 70)
        end
    end

    btnFarm.MouseButton1Click:Connect(function()
        if State.modo == "FARM" then MudarModo("OFF") else MudarModo("FARM") end
        atualizarCores()
    end)
    
    btnPerseguir.MouseButton1Click:Connect(function()
        if State.modo == "PERSEGUIR" then MudarModo("OFF") else MudarModo("PERSEGUIR") end
        atualizarCores()
    end)
    
    btnParar.MouseButton1Click:Connect(function()
        MudarModo("OFF")
        atualizarCores()
    end)

    -- Minimizar
    local minimizado = false
    btnMin.MouseButton1Click:Connect(function()
        minimizado = not minimizado
        if minimizado then
            content.Visible = false
            main.Size = UDim2.new(0, 180, 0, 35)
            btnMin.Text = "+"
            topCorner.CornerRadius = UDim.new(0, 8) -- volta o arredondamento completo
        else
            content.Visible = true
            main.Size = UDim2.new(0, 180, 0, 190)
            btnMin.Text = "-"
        end
    end)

    -- Arrastar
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

    return atualizarCores
end

local atualizarCores = criarGUI()

_G.AutoFarmV18 = {
    Stop = function() MudarModo("OFF"); atualizarCores() end,
    State = State,
}

print("[AUTO FARM v24] Interface carregada. Modos: Farm Completo e Só Perseguir.")
