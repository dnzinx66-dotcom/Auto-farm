--[[
    AUTO FARM v22 - Volleyball Legends
    Hook no CreateHitbox: força a ação "Bump" no servidor.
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
local ReplicatedStorage = game:GetService("ReplicatedStorage")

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
    heartbeatConn = nil,
    charConn = nil,
    serveAtivo = false,
    meuLadoZ = nil,
    lastScan = 0,
    lastDt = tick(),
    lastTap = {},
    charAtual = nil,
    rootAtual = nil,
    ultimoBotao = "",
    timerDebug = 0,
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
    if not container then
        container = bar:FindFirstChild("Mobile") or bar:FindFirstChild("Actions")
    end
    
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
    
    State.ultimoBotao = nome
    State.timerDebug = tick() + 0.5 
    
    pcall(function()
        local pos = btn.AbsolutePosition + btn.AbsoluteSize * 0.5
        VirtualUser:CaptureController()
        VirtualUser:Button1Down(pos)
        task.wait(0.01)
        VirtualUser:Button1Up(pos)
    end)
end

-- ========== HOOK CREATEHITBOX ==========
local function hookarHitbox()
    local ok, knit = pcall(function()
        return ReplicatedStorage.Packages._Index["sleitnick_knit@1.7.0"].knit
    end)
    if not ok or not knit then return false end
    
    local BallService = knit.Services and knit.Services.BallService
    local RF = BallService and BallService:FindFirstChild("RF")
    local CreateHitbox = RF and RF:FindFirstChild("CreateHitbox")
    
    if not CreateHitbox then return false end
    
    if hookfunction then
        local old = hookfunction(CreateHitbox.InvokeServer, function(self, ...)
            local args = {...}
            local info = {}
            for i, a in ipairs(args) do
                info[i] = tostring(a)
                if type(a) == "string" and a:lower() == "set" then
                    args[i] = "Bump" -- Força Bump
                    print("[HOOK] Substituiu 'Set' por 'Bump'")
                end
            end
            print("[HOOK] CreateHitbox args:", table.concat(info, ", "))
            return old(self, table.unpack(args))
        end)
        print("[HOOK] CreateHitbox hookado com sucesso!")
        return true
    end
    return false
end
hookarHitbox()
-- ========================================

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
    if not State.ativo then return end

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

    if now - State.lastScan < CONFIG.ScanInterval then return end
    State.lastScan = now

    local paraMim = (minhaPos - bolaPos).Unit
    local aproximando = bolaVel:Dot(paraMim) > 0

    if distBola <= CONFIG.HitDistance then
        local bBump = getBotao("Bump")
        local bDive = getBotao("Dive")
        local bSet  = getBotao("Set")
        
        if bBump then 
            tap(bBump, "Bump")
        elseif bDive then 
            tap(bDive, "Dive")
        elseif bSet then 
            tap(bSet, "Set")
        end
        
    elseif aproximando and distBola <= CONFIG.HitDistance * 1.8 then
        local bBump = getBotao("Bump")
        if bBump then 
            tap(bBump, "Bump")
        end
    end
end

local function loopSaque()
    State.serveAtivo = true
    while State.ativo and State.serveAtivo do
        task.wait(0.5)
        if not State.ativo then break end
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

local function Start()
    if State.ativo then return end
    State.ativo = true
    State.lastDt = tick()
    State.meuLadoZ = nil
    State.lastTap = {}

    local char = LP.Character
    if char then resetarPersonagem(char) end

    State.charConn = LP.CharacterAdded:Connect(function(c)
        resetarPersonagem(c)
    end)

    State.heartbeatConn = RunService.Heartbeat:Connect(tickAutoFarm)
    task.spawn(loopSaque)
end

local function Stop()
    State.ativo = false
    if State.heartbeatConn then State.heartbeatConn:Disconnect(); State.heartbeatConn = nil end
    if State.charConn then State.charConn:Disconnect(); State.charConn = nil end
    State.serveAtivo = false
    if State.rootAtual then
        pcall(function() State.rootAtual.CanCollide = true end)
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

    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(0, 130, 0, 44)
    btn.Position = UDim2.new(0, 12, 0, 12)
    btn.BackgroundColor3 = Color3.fromRGB(60, 60, 60)
    btn.TextColor3 = Color3.fromRGB(255, 255, 255)
    btn.Text = "AF: OFF"
    btn.TextScaled = true
    btn.Font = Enum.Font.GothamBold
    btn.BorderSizePixel = 2
    btn.BorderColor3 = Color3.fromRGB(0, 200, 100)
    btn.Parent = sg

    local function atualizarVisual()
        if not State.ativo then
            btn.BackgroundColor3 = Color3.fromRGB(60, 60, 60)
            btn.Text = "AF: OFF"
        elseif State.timerDebug > tick() then
            btn.BackgroundColor3 = Color3.fromRGB(200, 150, 0)
            btn.Text = State.ultimoBotao
        else
            btn.BackgroundColor3 = Color3.fromRGB(0, 170, 80)
            btn.Text = "AF: ON"
        end
    end

    btn.MouseButton1Click:Connect(function()
        if State.ativo then Stop() else Start() end
    end)

    local drag = Instance.new("TextButton")
    drag.Size = UDim2.new(0, 20, 0, 20)
    drag.Position = UDim2.new(1, -22, 0, 2)
    drag.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
    drag.Text = "≡"
    drag.TextColor3 = Color3.fromRGB(200, 200, 200)
    drag.TextScaled = true
    drag.Parent = btn

    local dragging, dragStart, startPos
    drag.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = btn.Position
        end
    end)
    drag.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - dragStart
            btn.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end)

    RunService.RenderStepped:Connect(atualizarVisual)
end

criarGUI()

UserInputService.InputBegan:Connect(function(input, processado)
    if processado then return end
    if input.KeyCode == Enum.KeyCode.K then
        if State.ativo then Stop() else Start() end
    end
end)

_G.AutoFarmV18 = {
    Start = Start,
    Stop = Stop,
    State = State,
    Toggle = function()
        if State.ativo then Stop() else Start() end
    end,
}

print("[AUTO FARM v22] Hook ativado. O console vai mostrar os args do CreateHitbox.")
