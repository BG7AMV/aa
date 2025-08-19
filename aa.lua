-- H: Aimbot Aç/Kapat (mouse üstü yoksa en yakın)
-- V: GlobalShadows Aç/Kapat
-- Ragdoll: Otomatik kapanır, bitince son hedefle devam eder.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local camera = workspace.CurrentCamera

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

-- =================== AYARLAR ===================
local CONFIG = {
    AIM_RANGE = 75,
    COLORS = {
        {name="Red",   color=Color3.fromRGB(255,0,0)},
        {name="Green", color=Color3.fromRGB(0,255,0)},
        {name="Blue",  color=Color3.fromRGB(0,0,255)},
        {name="Yellow",color=Color3.fromRGB(255,255,0)},
    },
    GUI_SIZE = UDim2.new(0, 400, 0, 260),
    GUI_POS  = UDim2.new(0, 48, 0, 80),
    PADDING  = 26,
}
-- ===============================================

local GUI_VISIBLE = true
local aimbotEnabled = false           -- Kullanıcıya bağlı açık/kapalı
local aimbotSuppressed = false        -- Ragdoll vb. durumlarda geçici kapatma
local currentAimTarget : Player? = nil
local lastLockedTarget : Player? = nil

-- Mesafe etiketi GUI şablonu
local distanceTemplate = Instance.new("BillboardGui")
distanceTemplate.Name = "DistanceGui"
distanceTemplate.Size = UDim2.new(0,120,0,30)
distanceTemplate.StudsOffset = Vector3.new(0,3,0)
distanceTemplate.AlwaysOnTop = true
local distLabelTemplate = Instance.new("TextLabel")
distLabelTemplate.Size = UDim2.new(1,0,1,0)
distLabelTemplate.BackgroundTransparency = 1
distLabelTemplate.TextColor3 = Color3.fromRGB(255,255,255)
distLabelTemplate.TextStrokeTransparency = 0
distLabelTemplate.TextStrokeColor3 = Color3.fromRGB(0,0,0)
distLabelTemplate.Font = Enum.Font.GothamBlack
distLabelTemplate.TextScaled = true
distLabelTemplate.TextSize = 18
distLabelTemplate.Parent = distanceTemplate

-- === RGB helpers ===
local function rgbColor(t)
    local r = math.sin(t*2*math.pi) * 0.5 + 0.5
    local g = math.sin(t*2*math.pi + 2) * 0.5 + 0.5
    local b = math.sin(t*2*math.pi + 4) * 0.5 + 0.5
    return Color3.new(r,g,b)
end
local function createRGBStroke(frame, thickness)
    local stroke = Instance.new("UIStroke", frame)
    stroke.Thickness = thickness or 4
    stroke.Color = Color3.fromRGB(255,0,0)
    stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    stroke.LineJoinMode = Enum.LineJoinMode.Round
    task.spawn(function()
        local t = 0
        while frame and frame.Parent do
            t = t + RunService.RenderStepped:Wait()
            stroke.Color = rgbColor((t/3)%1)
        end
    end)
    return stroke
end

local function createLabel(parent, name, size, pos, txt, textColor, font, fontSize, align, shadow)
    local lbl = Instance.new("TextLabel", parent)
    lbl.Name, lbl.Size, lbl.Position, lbl.Text, lbl.BackgroundTransparency =
        name, size, pos, txt, 1
    lbl.TextColor3, lbl.Font, lbl.TextSize, lbl.TextXAlignment =
        textColor or Color3.new(1,1,1), font or Enum.Font.Gotham, fontSize or 22, align or Enum.TextXAlignment.Left
    lbl.TextScaled = false
    lbl.ZIndex = 10
    if shadow then
        lbl.TextStrokeTransparency = 0.7
        lbl.TextStrokeColor3 = Color3.new(0,0,0)
    end
    return lbl
end

-- === GUI ===
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "BG7Modern"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.Parent = PlayerGui

-- Show/Hide butonu (sol kenarda)
local hideBtn = Instance.new("TextButton")
hideBtn.Name = "HideBTN"
hideBtn.Size = UDim2.new(0,70,0,38)
hideBtn.Position = UDim2.new(0,10,0.4,-19)
hideBtn.BackgroundColor3 = Color3.fromRGB(25,25,25)
hideBtn.Text = "Hide"
hideBtn.TextColor3 = Color3.new(1,1,1)
hideBtn.Font = Enum.Font.GothamBold
hideBtn.TextSize = 20
hideBtn.ZIndex = 99
hideBtn.Parent = screenGui
Instance.new("UICorner", hideBtn).CornerRadius = UDim.new(0,12)
createRGBStroke(hideBtn,3)

-- Ana Frame
local mainFrame = Instance.new("Frame")
mainFrame.Name, mainFrame.Size, mainFrame.Position =
    "MainFrame", CONFIG.GUI_SIZE, CONFIG.GUI_POS
mainFrame.BackgroundColor3 = Color3.fromRGB(32,32,45)
mainFrame.BorderSizePixel = 0
mainFrame.Visible = true
mainFrame.Active = true
mainFrame.ZIndex = 2
mainFrame.Parent = screenGui
Instance.new("UICorner", mainFrame).CornerRadius = UDim.new(0,30)
createRGBStroke(mainFrame, 6)

local function updateHideBtnText()
    hideBtn.Text = mainFrame.Visible and "Hide" or "Show"
end
hideBtn.MouseButton1Click:Connect(function()
    GUI_VISIBLE = not GUI_VISIBLE
    mainFrame.Visible = GUI_VISIBLE
    updateHideBtnText()
end)
updateHideBtnText()

-- Sürükleme (üst 52px alan)
do
    local dragging, dragStart, startPos
    mainFrame.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            local rel = Vector2.new(input.Position.X, input.Position.Y) - Vector2.new(mainFrame.AbsolutePosition.X, mainFrame.AbsolutePosition.Y)
            if rel.Y <= 52 then
                dragging = true
                dragStart = input.Position
                startPos = mainFrame.Position
                input.Changed:Connect(function()
                    if input.UserInputState == Enum.UserInputState.End then dragging = false end
                end)
            end
        end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
            local delta = input.Position - dragStart
            mainFrame.Position = UDim2.new(
                startPos.X.Scale, startPos.X.Offset + delta.X,
                startPos.Y.Scale, startPos.Y.Offset + delta.Y
            )
        end
    end)
end

-- Başlık
local title = createLabel(mainFrame, "BG7Title", UDim2.new(0, 240, 0, 50), UDim2.new(0, CONFIG.PADDING, 0, 10), "BG7 GUI (MOD)",
    Color3.new(1,1,1), Enum.Font.FredokaOne, 36, Enum.TextXAlignment.Left, true)
title.ZIndex = 10
task.spawn(function()
    local t = 0
    while title and title.Parent do
        t = t + RunService.RenderStepped:Wait()
        title.TextColor3 = rgbColor((t/3)%1)
    end
end)

local y = 70
local spacing = 48

-- Glow Renk seçici
local colorLabel = createLabel(mainFrame, "GlowColorLbl", UDim2.new(0,120,0,22), UDim2.new(0,CONFIG.PADDING,0,y), "ESP Renk:",
    Color3.fromRGB(220,220,220), Enum.Font.GothamBold, 18)
colorLabel.ZIndex = 10
local colorFrame = Instance.new("Frame", mainFrame)
colorFrame.Size = UDim2.new(0, 215, 0, 36)
colorFrame.Position = UDim2.new(0,CONFIG.PADDING+120,0,y-4)
colorFrame.BackgroundTransparency = 1
colorFrame.ZIndex = 10

-- HIGHLIGHT (ESP)
local highlight = Instance.new("Highlight")
highlight.Name = "AimTargetGlow"
highlight.FillColor = CONFIG.COLORS[1].color
highlight.OutlineColor = CONFIG.COLORS[1].color
highlight.FillTransparency = 0.7
highlight.OutlineTransparency = 0.5
highlight.Parent = workspace
highlight.Enabled = false

for i, col in ipairs(CONFIG.COLORS) do
    local btn = Instance.new("TextButton", colorFrame)
    btn.Name = col.name.."Btn"
    btn.Size = UDim2.new(0,40,0,36)
    btn.Position = UDim2.new(0,(i-1)*53,0,0)
    btn.BackgroundColor3 = col.color
    btn.Text = ""
    btn.AutoButtonColor = false
    btn.ZIndex = 11
    Instance.new("UICorner", btn).CornerRadius = UDim.new(1,0)
    createRGBStroke(btn,3)
    btn.MouseButton1Click:Connect(function()
        highlight.FillColor = col.color
        highlight.OutlineColor = col.color
    end)
end
y = y + spacing

-- Menzil
local rangeLabel = createLabel(mainFrame, "RangeLabel", UDim2.new(0,128,0,28), UDim2.new(0,CONFIG.PADDING,0,y), "Menzil: "..CONFIG.AIM_RANGE,
    Color3.fromRGB(220,220,220), Enum.Font.GothamBold, 18)
rangeLabel.ZIndex = 10
local rangeInput = Instance.new("TextBox", mainFrame)
rangeInput.Size = UDim2.new(0,95,0,28)
rangeInput.Position = UDim2.new(0, CONFIG.PADDING+138, 0, y)
rangeInput.Text = ""
rangeInput.PlaceholderText = "1-2000"
rangeInput.TextScaled = true
Instance.new("UICorner", rangeInput).CornerRadius = UDim.new(0,8)
rangeInput.ZIndex = 10
rangeInput:GetPropertyChangedSignal("Text"):Connect(function()
    rangeInput.Text = rangeInput.Text:gsub("%D","")
end)
rangeInput.FocusLost:Connect(function()
    local v = tonumber(rangeInput.Text)
    if v then
        CONFIG.AIM_RANGE = math.clamp(v,1,2000)
        rangeLabel.Text = "Menzil: "..CONFIG.AIM_RANGE
    end
    rangeInput.Text = ""
end)
y = y + spacing-14

-- Kısayol bilgisi
local keyLbl = createLabel(mainFrame, "KeyInfo", UDim2.new(1, -CONFIG.PADDING*2, 0, 20), UDim2.new(0, CONFIG.PADDING, 1, -28),
    "", Color3.fromRGB(180,180,255), Enum.Font.Gotham, 16, Enum.TextXAlignment.Center)
keyLbl.ZIndex = 10

local function isRagdollState(state)
    return state == Enum.HumanoidStateType.Ragdoll
        or state == Enum.HumanoidStateType.FallingDown
        or state == Enum.HumanoidStateType.Physics
end

local function updateKeyText()
    local aimbotTxt
    if aimbotSuppressed then
        aimbotTxt = "Kapalı (Ragdoll)"
    else
        aimbotTxt = (aimbotEnabled and "Açık" or "Kapalı")
    end
    keyLbl.Text = "[H] Aimbot: " .. aimbotTxt .. " | [V] Global Shadows: " .. (Lighting.GlobalShadows and "Açık" or "Kapalı")
end
updateKeyText()

-- Yardımcı: hedef için DistanceGui hazırla
local function ensureDistanceGui(part)
    if not part then return end
    if not part:FindFirstChild("DistanceGui") then
        local g = distanceTemplate:Clone()
        g.Parent = part
    end
end

-- Mouse üstündeki oyuncuyu bul
local function getPlayerUnderMouse(maxRange)
    local mousePos = UserInputService:GetMouseLocation()
    local ray = camera:ViewportPointToRay(mousePos.X, mousePos.Y)
    local raycastParams = RaycastParams.new()
    raycastParams.FilterType = Enum.RaycastFilterType.Blacklist
    local filter = {}
    if LocalPlayer.Character then table.insert(filter, LocalPlayer.Character) end
    raycastParams.FilterDescendantsInstances = filter
    local result = workspace:Raycast(ray.Origin, ray.Direction * 1000, raycastParams)
    if result and result.Instance then
        local model = result.Instance:FindFirstAncestorOfClass("Model")
        if model and model:FindFirstChildOfClass("Humanoid") then
            local plr = Players:GetPlayerFromCharacter(model)
            if plr and plr ~= LocalPlayer then
                local myHRP = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
                local tgtHRP = model:FindFirstChild("HumanoidRootPart")
                if myHRP and tgtHRP then
                    local d = (myHRP.Position - tgtHRP.Position).Magnitude
                    if not maxRange or d <= maxRange then
                        return plr, d, tgtHRP
                    end
                end
            end
        end
    end
    return nil
end

-- En yakın oyuncuyu bul
local function getNearestPlayer(maxRange)
    local myHRP = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
    if not myHRP then return nil end
    local nearestPlr, nearestDist, nearestPart = nil, math.huge, nil
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer and plr.Character then
            local hrp = plr.Character:FindFirstChild("HumanoidRootPart")
            local hum = plr.Character:FindFirstChildOfClass("Humanoid")
            if hrp and hum and hum.Health > 0 then
                local d = (myHRP.Position - hrp.Position).Magnitude
                if d < nearestDist and (not maxRange or d <= maxRange) then
                    nearestPlr, nearestDist, nearestPart = plr, d, hrp
                end
            end
        end
    end
    if nearestPlr then
        return nearestPlr, nearestDist, nearestPart
    end
    return nil
end

-- Hedefi seç (önce mouse, yoksa en yakın)
local function selectTarget()
    local plr, dist, part = getPlayerUnderMouse(CONFIG.AIM_RANGE)
    if not plr then
        plr, dist, part = getNearestPlayer(CONFIG.AIM_RANGE)
    end
    return plr, dist, part
end

-- Ragdoll yönetimi
local function onRagdollStart(humanoid)
    if aimbotSuppressed then return end
    aimbotSuppressed = true
    -- Highlight/mesafe gizle ama hedefi hatırla
    if currentAimTarget and currentAimTarget.Character then
        local prt = currentAimTarget.Character:FindFirstChild("HumanoidRootPart")
        if prt and prt:FindFirstChild("DistanceGui") then prt.DistanceGui.Enabled = false end
    end
    highlight.Enabled = false
    highlight.Adornee = nil
    updateKeyText()
end

local function onRagdollEnd(humanoid)
    if not aimbotSuppressed then return end
    aimbotSuppressed = false
    -- Eski hedefle devam
    if not currentAimTarget and lastLockedTarget then
        currentAimTarget = lastLockedTarget
    end
    -- Distance GUI yeniden görünür olsun
    if currentAimTarget and currentAimTarget.Character then
        local tgtPart = currentAimTarget.Character:FindFirstChild("HumanoidRootPart")
        ensureDistanceGui(tgtPart)
        if tgtPart and tgtPart:FindFirstChild("DistanceGui") then
            tgtPart.DistanceGui.Enabled = true
        end
    end
    updateKeyText()
end

local function bindHumanoid(humanoid)
    -- Başlangıç state kontrolü
    if humanoid.PlatformStand or isRagdollState(humanoid:GetState()) then
        onRagdollStart(humanoid)
    else
        onRagdollEnd(humanoid)
    end

    humanoid.StateChanged:Connect(function(_, newState)
        if isRagdollState(newState) then
            onRagdollStart(humanoid)
        else
            -- GettingUp sonrası normal: PlatformStand kapandığında da çağrılır
            if not humanoid.PlatformStand then
                onRagdollEnd(humanoid)
            end
        end
    end)

    humanoid:GetPropertyChangedSignal("PlatformStand"):Connect(function()
        if humanoid.PlatformStand then
            onRagdollStart(humanoid)
        else
            -- State ragdoll değilse serbest bırak
            if not isRagdollState(humanoid:GetState()) then
                onRagdollEnd(humanoid)
            end
        end
    end)
end

local function onCharacterAdded(char)
    local hum = char:WaitForChild("Humanoid", 5)
    if hum then
        bindHumanoid(hum)
    end
end

if LocalPlayer.Character then onCharacterAdded(LocalPlayer.Character) end
LocalPlayer.CharacterAdded:Connect(onCharacterAdded)

-- H tuşu: Aimbot toggle & hedef seç
UserInputService.InputBegan:Connect(function(input, gp)
    if gp then return end
    if input.KeyCode == Enum.KeyCode.H then
        if aimbotSuppressed then return end -- Ragdoll iken kullanıcı açıp kapatamasın
        aimbotEnabled = not aimbotEnabled
        if aimbotEnabled then
            local plr, d, part = selectTarget()
            currentAimTarget = plr
            lastLockedTarget = plr
            if currentAimTarget and part then
                ensureDistanceGui(part)
            end
        else
            -- Kapatırken temizle (hedefi hatırlamak istemiyoruz)
            if currentAimTarget and currentAimTarget.Character then
                local prt = currentAimTarget.Character:FindFirstChild("HumanoidRootPart")
                if prt and prt:FindFirstChild("DistanceGui") then prt.DistanceGui:Destroy() end
            end
            currentAimTarget = nil
            lastLockedTarget = nil
            highlight.Enabled = false
            highlight.Adornee = nil
        end
        updateKeyText()
    elseif input.KeyCode == Enum.KeyCode.V then
        Lighting.GlobalShadows = not Lighting.GlobalShadows
        updateKeyText()
    end
end)

-- === ANA DÖNGÜ ===
RunService.RenderStepped:Connect(function()
    mainFrame.Visible = GUI_VISIBLE
    hideBtn.Text = mainFrame.Visible and "Hide" or "Show"

    -- Ragdoll veya kullanıcı kapatmışsa çalıştırma
    if aimbotSuppressed or not aimbotEnabled then return end

    local char = LocalPlayer.Character
    local humanoid = char and char:FindFirstChild("Humanoid")
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not (humanoid and hrp) then return end

    -- Geçerli hedefi doğrula
    local tgt = currentAimTarget
    if not tgt or not tgt.Character then
        highlight.Enabled = false
        highlight.Adornee = nil
        return
    end
    local tgtHum = tgt.Character:FindFirstChildOfClass("Humanoid")
    local tgtPart = tgt.Character:FindFirstChild("HumanoidRootPart")
    if not (tgtHum and tgtPart) or tgtHum.Health <= 0 then
        -- hedef geçersizleşti, kullanıcı tekrar H basmalı
        if tgtPart and tgtPart:FindFirstChild("DistanceGui") then tgtPart.DistanceGui:Destroy() end
        currentAimTarget = nil
        highlight.Enabled = false
        highlight.Adornee = nil
        return
    end

    -- Karakteri hedefe doğru döndür
    local back = tgtPart.Position - tgtPart.CFrame.LookVector * 2
    local dir = (Vector3.new(back.X, hrp.Position.Y, back.Z) - hrp.Position)
    if dir.Magnitude > 0 then
        hrp.CFrame = CFrame.new(hrp.Position, hrp.Position + dir.Unit)
    end

    -- Glow
    highlight.Adornee = tgt.Character
    highlight.Enabled = true

    -- MESAFE LABEL
    ensureDistanceGui(tgtPart)
    local lbl = tgtPart.DistanceGui:FindFirstChildOfClass("TextLabel")
    if lbl then
        local d = math.floor((hrp.Position - tgtPart.Position).Magnitude)
        lbl.Text = tostring(d) .. "m"
        lbl.TextSize = math.clamp(18 + (d / CONFIG.AIM_RANGE) * 12, 18, 32)
    end
end)
