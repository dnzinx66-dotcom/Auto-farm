--[[
    AUTO FARM v37 - Volleyball Legends
    Perseguição (Snap + Clamp na rede) + Ciclo de Spam traduzido do vl_farm.py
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
    SnapSpeed      = 0.6,  -- Vai colar na bola rápido igual o v29
    SlowRadius     = 15,
    SlowSpeed      = 30,
    NetOffset      = 3,    -- Trava antes da rede
    PredictTime    = 0.15,
    SpamDelay      = 0.05, -- Delay do Python (delay=0.05)
}

local State = {
    ativo = false,
    heartbeatConn = nil,
    spamThread = nil,
    charConn = nil,
    meuLadoZ = nil,
    lastDt = tick(),
    charAtual = nil,
    rootAtual = nil,
    emPartida = false,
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

local function clicarBotao(btn)
    if not btn then return end
    pcall(function()
        local pos = btn.AbsolutePosition + btn.AbsoluteSize * 0.5
        VirtualUser:CaptureController()
        VirtualUser:Button1Down(pos)
        task.wait(0.03) -- hold=0.03 do Python
        VirtualUser:Button1Up(pos)
    end)
end

-- Tradução do spam() e cycle() do vl_farm.py
local function spamLua(vezes, delay)
    for _ = 1, vezes do
        local bSet = getBotao("Set")
        local bBlock = getBotao("Block")
        -- tap("q") = Set no chão, Block no ar
        if bSet then clicarBotao(bSet) elseif bBlock then clicarBotao(bBlock) end
        task.wait(delay)
        
        -- click() = Bump no chão, ataque no ar
        local bBump = getBotao("Bump")
        if bBump then clicarBotao(bBump) end
        task.wait(delay)
    end
end

local function cycleLua()
    if not State.ativo or not State.emPartida then return end
    
    spamLua(4, CONFIG.SpamDelay)
    
    -- tap("space")
    local char = LP.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if hum then hum.Jump = true end
    task.wait(0.05)
    task.wait(0.15)
    
    spamLua(3, CONFIG.SpamDelay)
    task.wait(0.3)
end

local function resetarPersonagem(char)
    State.charAtual = char
    State.rootAtual = char:WaitForChild("HumanoidRootPart", 5)
    State.meuLadoZ = nil
    State.lastDt = tick()
    if State.rootAtual then pcall(function() State.rootAtual.CanCollide = true end) end
end

-- PARTE DE PERSEGUIR A BOLA (do v29)
local function tickPerseguir()
    if not State.ativo then return end
    State.emPartida = LP:GetAttribute("Gameplay_InGame") == true
    if not State.emPartida then return end

    local now = tick()
    local dt = now - State.lastDt
    State.lastDt = now
    if dt > 0.5 or dt <= 0 then dt = 0.016 end

    local char = LP.Character
    if not char then return end
    if char ~= State.charAtual then resetarPersonagem(char); return end

    local root = State.rootAtual
    if not root or not root.Parent then return end

    if not State.meuLadoZ then State.meuLadoZ = root.Position.Z >= 0 and 1 or -1 end
    if root.CanCollide == false then pcall(function() root.CanCollide = true end) end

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

    if distAlvo > 0.5 then
        local vel = CONFIG.FlySpeed
        if distBola < CONFIG.SlowRadius then vel = CONFIG.SlowSpeed end
        
        -- Lerp (Snap) do v29
        local novaPos = minhaPos:Lerp(alvoPos, CONFIG.SnapSpeed)
        if not State.snap then
            local dir = (alvoPos - minhaPos).Unit
            local passo = vel * dt
            if passo > distAlvo then passo = distAlvo end
            novaPos = minhaPos + dir * passo
        end
        pcall(function() root.CFrame = CFrame.new(novaPos) * (root.CFrame - root.CFrame.Position) end)
    end
end

local function Start()
    if State.ativo then return end
    State.ativo = true
    State.lastDt = tick()
    State.meuLadoZ = nil
    State.snap = true -- Ativa o Snap (Lerp) por padrão

    local char = LP.Character
    if char then resetarPersonagem(char) end

    State.charConn = LP.CharacterAdded:Connect(function(c)
        resetarPersonagem(c)
    end)

    State.heartbeatConn = RunService.Heartbeat:Connect(tickPerseguir)

    -- Thread do ciclo de spam do Python
    State.spamThread = task.spawn(function()
        while State.ativo do
            local ok, err = pcall(cycleLua)
            if not ok then task.wait(0.1) end
        end
    end)
end

local function Stop()
    State.ativo = false
    if State.heartbeatConn then State.heartbeatConn:Disconnect(); State.heartbeatConn = nil end
    if State.charConn then State.charConn:Disconnect(); State.charConn = nil end
    if State.rootAtual then pcall(function() State.rootAtual.CanCollide = true end) end
end

-- Interface simples
local sg = Instance.new("ScreenGui")
sg.Name = "AutoFarmToggleGUI"
sg.ResetOnSpawn = false
sg.IgnoreGuiInset = true
sg.Parent = PG

local btn = Instance.new("TextButton")
btn.Size = UDim2.new(0, 160, 0, 48)
btn.Position = UDim2.new(0, 20, 0, 20)
btn.BackgroundColor3 = Color3.fromRGB(150, 50, 200)
btn.Text = "FARM (PY): OFF"
btn.TextColor3 = Color3.fromRGB(255, 255, 255)
btn.Font = Enum.Font.GothamBold
btn.TextSize = 14
btn.Parent = sg

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 8)
corner.Parent = btn

btn.MouseButton1Click:Connect(function()
    if State.ativo then
        Stop()
        btn.Text = "FARM (PY): OFF"
        btn.BackgroundColor3 = Color3.fromRGB(150, 50, 200)
    else
        Start()
        btn.Text = "FARM (PY): ON"
        btn.BackgroundColor3 = Color3.fromRGB(0, 180, 90)
    end
end)

_G.AutoFarmV18 = {
    Stop = Stop,
    State = State,
}

print("[AUTO FARM v37] Perseguição (v29) + Ciclo de spam (vl_farm.py) ativados.")
