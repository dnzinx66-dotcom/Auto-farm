--[[
    AUTO FARM v35 - Volleyball Legends
    Modo Foguete: Força o estado de Física, desliga colisão de tudo e voa.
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
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LP = Players.LocalPlayer
local PG = LP:WaitForChild("PlayerGui")

local CONFIG = {
    Speed          = 120,
    SpinSpeed      = 12, 
    SpamDelay      = 0.08,
}

local State = {
    ativo = false,
    heartbeatConn = nil,
    charConn = nil,
    spamThread = nil,
    charAtual = nil,
    rootAtual = nil,
    bv = nil,
    bav = nil,
}

local function getBola()
    local cb = Workspace:FindFirstChild("CLIENT_BALL_271")
    if cb then
        for _, d in ipairs(cb:GetDescendants()) do
            if d:IsA("BasePart") and d.Name:lower():find("ball") then return d end
        end
        for _, d in ipairs(cb:GetDescendants()) do
            if d:IsA("BasePart") then return d end
        end
    end
    return Workspace:FindFirstChild("BallShadowIndicator")
end

local function resetarPersonagem(char)
    State.charAtual = char
    State.rootAtual = char:WaitForChild("HumanoidRootPart", 5)
    local hum = char:FindFirstChildOfClass("Humanoid")
    
    if State.rootAtual and hum then 
        -- Desliga a colisão de TUDO no personagem
        for _, d in ipairs(char:GetDescendants()) do
            if d:IsA("BasePart") then
                d.CanCollide = false
            end
        end
        
        -- Muda o estado pra Física (ignora o andar normal)
        hum:ChangeState(Enum.HumanoidStateType.Physics)
        hum.PlatformStand = true
        
        if State.bv then State.bv:Destroy() end
        local bv = Instance.new("BodyVelocity")
        bv.MaxForce = Vector3.new(math.huge, math.huge, math.huge) -- Força infinita
        bv.Velocity = Vector3.zero
        bv.Parent = State.rootAtual
        State.bv = bv
        
        if State.bav then State.bav:Destroy() end
        local bav = Instance.new("BodyAngularVelocity")
        bav.AngularVelocity = Vector3.new(CONFIG.SpinSpeed, 0, 0)
        bav.MaxTorque = Vector3.new(math.huge, math.huge, math.huge)
        bav.Parent = State.rootAtual
        State.bav = bav
    end
end

local function loopSpam()
    while State.ativo do
        if LP:GetAttribute("Gameplay_InGame") == true then
            local gameUI = PG:FindFirstChild("Interface") and PG.Interface:FindFirstChild("Game")
            local bar = gameUI and gameUI:FindFirstChild("InGameActionsBar")
            local mobile = bar and bar:FindFirstChild("Mobile")
            if mobile then
                local bSet = mobile:FindFirstChild("Set")
                if bSet and bSet.Visible and bSet.AbsoluteSize.Magnitude > 0 then 
                    pcall(function()
                        local pos = bSet.AbsolutePosition + bSet.AbsoluteSize * 0.5
                        VirtualUser:CaptureController()
                        VirtualUser:Button1Down(pos)
                        task.wait(0.01)
                        VirtualUser:Button1Up(pos)
                    end)
                end
            end
        end
        task.wait(CONFIG.SpamDelay)
    end
end

local function tickAutoFarm()
    if not State.ativo then return end
    if LP:GetAttribute("Gameplay_InGame") ~= true then return end

    local char = LP.Character
    if not char then return end
    if char ~= State.charAtual then resetarPersonagem(char); return end

    local root = State.rootAtual
    if not root or not root.Parent or not State.bv then return end

    local bola = getBola()
    if not bola then return end

    local bolaPos = bola.Position
    local minhaPos = root.Position
    local dist = (bolaPos - minhaPos).Magnitude
    
    if dist > 2 then
        local dir = (bolaPos - minhaPos).Unit
        State.bv.Velocity = dir * CONFIG.Speed
    else
        State.bv.Velocity = Vector3.zero
    end
end

local function Start()
    if State.ativo then return end
    State.ativo = true
    
    local char = LP.Character
    if char then resetarPersonagem(char) end
    State.charConn = LP.CharacterAdded:Connect(function(c) resetarPersonagem(c) end)
    
    State.heartbeatConn = RunService.Heartbeat:Connect(tickAutoFarm)
    State.spamThread = task.spawn(loopSpam)
end

local function Stop()
    State.ativo = false
    if State.heartbeatConn then State.heartbeatConn:Disconnect(); State.heartbeatConn = nil end
    if State.charConn then State.charConn:Disconnect(); State.charConn = nil end
    if State.bv then State.bv:Destroy(); State.bv = nil end
    if State.bav then State.bav:Destroy(); State.bav = nil end
    
    local char = LP.Character
    if char then
        local hum = char:FindFirstChildOfClass("Humanoid")
        if hum then hum.PlatformStand = false end
        for _, d in ipairs(char:GetDescendants()) do
            if d:IsA("BasePart") then d.CanCollide = true end
        end
    end
end

-- UI
local sg = Instance.new("ScreenGui")
sg.Name = "AutoFarmToggleGUI"
sg.ResetOnSpawn = false
sg.Parent = PG

local btn = Instance.new("TextButton")
btn.Size = UDim2.new(0, 150, 0, 50)
btn.Position = UDim2.new(0, 20, 0, 20)
btn.BackgroundColor3 = Color3.fromRGB(150, 50, 200)
btn.Text = "FOGUETE: OFF"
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
        btn.Text = "FOGUETE: OFF"
        btn.BackgroundColor3 = Color3.fromRGB(150, 50, 200)
    else
        Start()
        btn.Text = "FOGUETE: ON"
        btn.BackgroundColor3 = Color3.fromRGB(0, 200, 100)
    end
end)

_G.AutoFarmV18 = {
    Stop = Stop,
    State = State,
}
