--[[
    AUTO FARM v32 - Volleyball Legends
    MODO TURBINADO: Voa pra cima da bola, gira e spamma Set/Bump.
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
    FlySpeed       = 200, -- Velocidade da física
    SnapSpeed      = 1,   -- 1 = Cola instantaneamente
    SpamDelay      = 0.05,-- Tempo entre apertos de botão
    SpinSpeed      = 50,  -- Velocidade da rotação maluca
}

local State = {
    ativo = false,
    heartbeatConn = nil,
    charConn = nil,
    spamThread = nil,
    charAtual = nil,
    rootAtual = nil,
    spinVel = nil,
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

local function tap(btn)
    if not btn then return end
    pcall(function()
        local pos = btn.AbsolutePosition + btn.AbsoluteSize * 0.5
        VirtualUser:CaptureController()
        VirtualUser:Button1Down(pos)
        task.wait(0.01)
        VirtualUser:Button1Up(pos)
    end)
end

-- Thread de SPAM
local function loopSpam()
    while State.ativo do
        if LP:GetAttribute("Gameplay_InGame") == true then
            local bSet = getBotao("Set")
            local bBump = getBotao("Bump")
            local bSpike = getBotao("Spike") -- Tenta o Spike também, vai que cola
            
            -- Spamma tudo ao mesmo tempo que estiver visível
            if bBump then task.spawn(function() tap(bBump) end) end
            if bSet then task.spawn(function() tap(bSet) end) end
            if bSpike then task.spawn(function() tap(bSpike) end) end
        end
        task.wait(CONFIG.SpamDelay)
    end
end

local function resetarPersonagem(char)
    State.charAtual = char
    State.rootAtual = char:WaitForChild("HumanoidRootPart", 5)
    if State.rootAtual then 
        pcall(function() State.rootAtual.CanCollide = false end) 
        -- Adiciona rotação maluca (girar igual pião)
        if State.spinVel then State.spinVel:Destroy() end
        local bav = Instance.new("BodyAngularVelocity")
        bav.AngularVelocity = Vector3.new(0, CONFIG.SpinSpeed, 0)
        bav.MaxTorque = Vector3.new(1e6, 1e6, 1e6)
        bav.Parent = State.rootAtual
        State.spinVel = bav
    end
end

local function tickAutoFarm()
    if not State.ativo then return end
    if LP:GetAttribute("Gameplay_InGame") ~= true then return end

    local char = LP.Character
    if not char then return end
    if char ~= State.charAtual then resetarPersonagem(char); return end

    local root = State.rootAtual
    if not root or not root.Parent then return end

    local bola = getBola()
    if not bola then return end

    -- Voa DIRETO pra bola (sem respeitar rede ou lado)
    local bolaPos = bola.Position
    local minhaPos = root.Position
    local dist = (bolaPos - minhaPos).Magnitude

    if dist > 1 then
        local dir = (bolaPos - minhaPos).Unit
        -- Arranca na velocidade da luz
        local novaPos = minhaPos + dir * (CONFIG.FlySpeed * (1/60)) 
        pcall(function()
            -- Usa CFrame pra teleportar suavemente
            root.CFrame = CFrame.new(novaPos) * (root.CFrame - root.CFrame.Position)
        end)
    end
end

local function Start()
    if State.ativo then return end
    State.ativo = true
    
    local char = LP.Character
    if char then resetarPersonagem(char) end

    State.charConn = LP.CharacterAdded:Connect(function(c)
        resetarPersonagem(c)
    end)

    State.heartbeatConn = RunService.Heartbeat:Connect(tickAutoFarm)
    State.spamThread = task.spawn(loopSpam)
end

local function Stop()
    State.ativo = false
    if State.heartbeatConn then State.heartbeatConn:Disconnect(); State.heartbeatConn = nil end
    if State.charConn then State.charConn:Disconnect(); State.charConn = nil end
    if State.spinVel then State.spinVel:Destroy(); State.spinVel = nil end
    if State.rootAtual then pcall(function() State.rootAtual.CanCollide = true end) end
end

-- UI Simples
local sg = Instance.new("ScreenGui")
sg.Name = "AutoFarmToggleGUI"
sg.ResetOnSpawn = false
sg.Parent = PG

local btn = Instance.new("TextButton")
btn.Size = UDim2.new(0, 150, 0, 50)
btn.Position = UDim2.new(0, 20, 0, 20)
btn.BackgroundColor3 = Color3.fromRGB(150, 50, 200)
btn.Text = "MODO TURBINADO: OFF"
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
        btn.Text = "MODO TURBINADO: OFF"
        btn.BackgroundColor3 = Color3.fromRGB(150, 50, 200)
    else
        Start()
        btn.Text = "MODO TURBINADO: ON"
        btn.BackgroundColor3 = Color3.fromRGB(0, 200, 100)
    end
end)

_G.AutoFarmV18 = {
    Stop = Stop,
    State = State,
}
