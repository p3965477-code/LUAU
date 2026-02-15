--[[
    FluentHub v2.0 - Ultimate Roblox Script
    ESP + Teleport + Player List + Combat + Movement + Visual
    Powered by Fluent UI Library
]]

-- ═══════════════════════════════════════════
-- 📦 СЕРВИСЫ
-- ═══════════════════════════════════════════
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local Camera = Workspace.CurrentCamera

local LocalPlayer = Players.LocalPlayer
local Mouse = LocalPlayer:GetMouse()

-- ═══════════════════════════════════════════
-- 📚 FLUENT UI LIBRARY
-- ═══════════════════════════════════════════
local Fluent = loadstring(game:HttpGet("https://github.com/dawid-scripts/Fluent/releases/latest/download/main.lua"))()
local SaveManager = loadstring(game:HttpGet("https://raw.githubusercontent.com/dawid-scripts/Fluent/master/Addons/SaveManager.lua"))()
local InterfaceManager = loadstring(game:HttpGet("https://raw.githubusercontent.com/dawid-scripts/Fluent/master/Addons/InterfaceManager.lua"))()

-- ═══════════════════════════════════════════
-- 🏗️ ГЛОБАЛЬНЫЕ ПЕРЕМЕННЫЕ
-- ═══════════════════════════════════════════
local Connections = {}          -- Все RBXScriptConnection хранятся здесь
local ESPObjects = {}           -- ESP Drawing объекты для каждого игрока
local Waypoints = {}            -- Сохранённые точки телепорта
local Flags = {}                -- Флаги настроек

-- Состояния функций
local States = {
    -- Combat
    GodmodeEnabled = false,
    GodmodeMethod = "Health",
    
    -- Movement
    FlyEnabled = false,
    FlySpeed = 50,
    NoclipEnabled = false,
    InfiniteJumpEnabled = false,
    
    -- Visual
    FullbrightEnabled = false,
    DefaultFOV = Camera.FieldOfView,
    
    -- ESP
    ESPEnabled = false,
    ESPBoxes = true,
    ESPNames = true,
    ESPHealth = true,
    ESPDistance = true,
    ESPTracers = false,
    ESPTeamColor = true,
    ESPColor = Color3.fromRGB(255, 0, 0),
    ESPAllyColor = Color3.fromRGB(0, 255, 0),
    ESPMaxDistance = 2000,
    ESPFontSize = 14,
    
    -- Teleport
    SelectedPlayer = nil,
    
    -- Auto Complete
    AutoCompleteEnabled = false,
    AutoCompleteMode = "Smart",
}

-- ═══════════════════════════════════════════
-- 🔧 УТИЛИТЫ
-- ═══════════════════════════════════════════

-- Безопасное получение персонажа
local function GetCharacter(player)
    player = player or LocalPlayer
    return player and player.Character
end

-- Безопасное получение HumanoidRootPart
local function GetHRP(player)
    local char = GetCharacter(player)
    return char and char:FindFirstChild("HumanoidRootPart")
end

-- Безопасное получение Humanoid
local function GetHumanoid(player)
    local char = GetCharacter(player)
    return char and char:FindFirstChildOfClass("Humanoid")
end

-- Безопасное получение Head
local function GetHead(player)
    local char = GetCharacter(player)
    return char and char:FindFirstChild("Head")
end

-- Проверка: жив ли игрок
local function IsAlive(player)
    local hum = GetHumanoid(player)
    return hum and hum.Health > 0
end

-- Расстояние между двумя игроками
local function GetDistanceTo(player)
    local myHRP = GetHRP(LocalPlayer)
    local theirHRP = GetHRP(player)
    if myHRP and theirHRP then
        return (myHRP.Position - theirHRP.Position).Magnitude
    end
    return math.huge
end

-- Получить позицию на экране
local function WorldToScreen(position)
    local screenPos, onScreen = Camera:WorldToViewportPoint(position)
    return Vector2.new(screenPos.X, screenPos.Y), onScreen, screenPos.Z
end

-- Получить список имён всех игроков (кроме себя)
local function GetPlayerNames()
    local names = {}
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then
            table.insert(names, player.Name)
        end
    end
    return names
end

-- Безопасное отключение коннекта
local function DisconnectKey(key)
    if Connections[key] then
        pcall(function()
            Connections[key]:Disconnect()
        end)
        Connections[key] = nil
    end
end

-- Безопасное отключение всех коннектов с префиксом
local function DisconnectPrefix(prefix)
    for key, conn in pairs(Connections) do
        if type(key) == "string" and key:sub(1, #prefix) == prefix then
            pcall(function() conn:Disconnect() end)
            Connections[key] = nil
        end
    end
end

-- ═══════════════════════════════════════════
-- 🖥️ СОЗДАНИЕ ОКНА
-- ═══════════════════════════════════════════
local Window = Fluent:CreateWindow({
    Title = "FluentHub v2.0",
    SubTitle = "by Developer",
    TabWidth = 160,
    Size = UDim2.fromOffset(620, 480),
    Acrylic = true,
    Theme = "Dark",
    MinimizeKey = Enum.KeyCode.LeftControl
})

-- ═══════════════════════════════════════════
-- 📑 ВКЛАДКИ
-- ═══════════════════════════════════════════
local Tabs = {
    Combat   = Window:AddTab({ Title = "⚔️ Combat",   Icon = "" }),
    Movement = Window:AddTab({ Title = "🏃 Movement", Icon = "" }),
    Visual   = Window:AddTab({ Title = "👁️ Visual",   Icon = "" }),
    ESP      = Window:AddTab({ Title = "📡 ESP",      Icon = "" }),
    Teleport = Window:AddTab({ Title = "📍 Teleport", Icon = "" }),
    Settings = Window:AddTab({ Title = "⚙️ Settings", Icon = "" }),
}


-- ╔═══════════════════════════════════════════╗
-- ║          ⚔️ COMBAT TAB                    ║
-- ╚═══════════════════════════════════════════╝

-- ═══════════════════════════════════════════
-- 🛡️ GODMODE
-- ═══════════════════════════════════════════
local function ToggleGodmode(enabled)
    States.GodmodeEnabled = enabled
    DisconnectKey("Godmode")
    
    local char = GetCharacter()
    local hum = GetHumanoid()
    if not char or not hum then return end
    
    if enabled then
        local method = States.GodmodeMethod
        
        if method == "Health" then
            -- Метод 1: Бесконечное здоровье
            Connections["Godmode"] = hum:GetPropertyChangedSignal("Health"):Connect(function()
                if States.GodmodeEnabled then
                    hum.Health = hum.MaxHealth
                end
            end)
            hum.Health = hum.MaxHealth
            
        elseif method == "ForceField" then
            -- Метод 2: ForceField
            pcall(function()
                local ff = Instance.new("ForceField")
                ff.Name = "FluentHub_FF"
                ff.Visible = false
                ff.Parent = char
            end)
            
        elseif method == "NoCollision" then
            -- Метод 3: Убираем коллизию (враги проходят сквозь)
            Connections["Godmode"] = RunService.Heartbeat:Connect(function()
                if States.GodmodeEnabled and char then
                    for _, part in ipairs(char:GetDescendants()) do
                        if part:IsA("BasePart") then
                            part.CanCollide = false
                        end
                    end
                end
            end)
        end
        
        Fluent:Notify({
            Title = "Godmode",
            Content = "Enabled (" .. method .. ")",
            Duration = 3
        })
    else
        -- Убираем ForceField если был
        pcall(function()
            local char2 = GetCharacter()
            if char2 then
                local ff = char2:FindFirstChild("FluentHub_FF")
                if ff then ff:Destroy() end
            end
        end)
        
        Fluent:Notify({
            Title = "Godmode",
            Content = "Disabled",
            Duration = 3
        })
    end
end

-- Combat UI
Tabs.Combat:AddToggle("GodmodeToggle", {
    Title = "🛡️ Godmode",
    Description = "Бессмертие (3 метода)",
    Default = false,
    Callback = function(value)
        ToggleGodmode(value)
    end
})

Tabs.Combat:AddDropdown("GodmodeMethod", {
    Title = "Метод Godmode",
    Values = {"Health", "ForceField", "NoCollision"},
    Default = "Health",
    Callback = function(value)
        States.GodmodeMethod = value
        if States.GodmodeEnabled then
            ToggleGodmode(false)
            task.wait(0.1)
            ToggleGodmode(true)
        end
    end
})


-- ╔═══════════════════════════════════════════╗
-- ║          🏃 MOVEMENT TAB                  ║
-- ╚═══════════════════════════════════════════╝

-- ═══════════════════════════════════════════
-- 🚶 WALKSPEED
-- ═══════════════════════════════════════════
Tabs.Movement:AddSlider("WalkSpeed", {
    Title = "🚶 WalkSpeed",
    Description = "Скорость ходьбы",
    Default = 16,
    Min = 0,
    Max = 500,
    Rounding = 0,
    Callback = function(value)
        pcall(function()
            local hum = GetHumanoid()
            if hum then
                hum.WalkSpeed = value
            end
        end)
    end
})

-- ═══════════════════════════════════════════
-- 🦘 JUMPPOWER
-- ═══════════════════════════════════════════
Tabs.Movement:AddSlider("JumpPower", {
    Title = "🦘 JumpPower",
    Description = "Сила прыжка",
    Default = 50,
    Min = 0,
    Max = 500,
    Rounding = 0,
    Callback = function(value)
        pcall(function()
            local hum = GetHumanoid()
            if hum then
                hum.JumpPower = value
                hum.UseJumpPower = true
            end
        end)
    end
})

-- ═══════════════════════════════════════════
-- ♾️ INFINITE JUMP
-- ═══════════════════════════════════════════
Tabs.Movement:AddToggle("InfiniteJump", {
    Title = "♾️ Infinite Jump",
    Description = "Бесконечный прыжок в воздухе",
    Default = false,
    Callback = function(value)
        States.InfiniteJumpEnabled = value
        DisconnectKey("InfiniteJump")
        
        if value then
            Connections["InfiniteJump"] = UserInputService.JumpRequest:Connect(function()
                if States.InfiniteJumpEnabled then
                    pcall(function()
                        local hum = GetHumanoid()
                        if hum then
                            hum:ChangeState(Enum.HumanoidStateType.Jumping)
                        end
                    end)
                end
            end)
        end
    end
})

-- ═══════════════════════════════════════════
-- 👻 NOCLIP
-- ═══════════════════════════════════════════
Tabs.Movement:AddToggle("NoclipToggle", {
    Title = "👻 NoClip",
    Description = "Проходить сквозь стены",
    Default = false,
    Callback = function(value)
        States.NoclipEnabled = value
        DisconnectKey("Noclip")
        
        if value then
            Connections["Noclip"] = RunService.Stepped:Connect(function()
                if States.NoclipEnabled then
                    pcall(function()
                        local char = GetCharacter()
                        if char then
                            for _, part in ipairs(char:GetDescendants()) do
                                if part:IsA("BasePart") then
                                    part.CanCollide = false
                                end
                            end
                        end
                    end)
                end
            end)
        end
    end
})

-- ═══════════════════════════════════════════
-- 🕊️ FLY
-- ═══════════════════════════════════════════
local FlyBodyGyro, FlyBodyVel

local function ToggleFly(enabled)
    States.FlyEnabled = enabled
    DisconnectKey("Fly")
    
    local hrp = GetHRP()
    local hum = GetHumanoid()
    if not hrp or not hum then return end
    
    if enabled then
        -- Создаём физические объекты для полёта
        pcall(function()
            FlyBodyGyro = Instance.new("BodyGyro")
            FlyBodyGyro.P = 9e4
            FlyBodyGyro.MaxTorque = Vector3.new(9e9, 9e9, 9e9)
            FlyBodyGyro.CFrame = hrp.CFrame
            FlyBodyGyro.Parent = hrp
            
            FlyBodyVel = Instance.new("BodyVelocity")
            FlyBodyVel.Velocity = Vector3.new(0, 0, 0)
            FlyBodyVel.MaxForce = Vector3.new(9e9, 9e9, 9e9)
            FlyBodyVel.Parent = hrp
        end)
        
        Connections["Fly"] = RunService.Heartbeat:Connect(function()
            if not States.FlyEnabled then return end
            
            pcall(function()
                local speed = States.FlySpeed
                FlyBodyGyro.CFrame = Camera.CFrame
                
                local moveDir = Vector3.new(0, 0, 0)
                
                if UserInputService:IsKeyDown(Enum.KeyCode.W) then
                    moveDir = moveDir + Camera.CFrame.LookVector
                end
                if UserInputService:IsKeyDown(Enum.KeyCode.S) then
                    moveDir = moveDir - Camera.CFrame.LookVector
                end
                if UserInputService:IsKeyDown(Enum.KeyCode.A) then
                    moveDir = moveDir - Camera.CFrame.RightVector
                end
                if UserInputService:IsKeyDown(Enum.KeyCode.D) then
                    moveDir = moveDir + Camera.CFrame.RightVector
                end
                if UserInputService:IsKeyDown(Enum.KeyCode.Space) then
                    moveDir = moveDir + Vector3.new(0, 1, 0)
                end
                if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then
                    moveDir = moveDir - Vector3.new(0, 1, 0)
                end
                
                if moveDir.Magnitude > 0 then
                    FlyBodyVel.Velocity = moveDir.Unit * speed
                else
                    FlyBodyVel.Velocity = Vector3.new(0, 0, 0)
                end
            end)
        end)
        
        Fluent:Notify({
            Title = "Fly",
            Content = "Enabled (Speed: " .. States.FlySpeed .. ")",
            Duration = 3
        })
    else
        -- Убираем физические объекты
        pcall(function()
            if FlyBodyGyro then FlyBodyGyro:Destroy() end
            if FlyBodyVel then FlyBodyVel:Destroy() end
        end)
        FlyBodyGyro = nil
        FlyBodyVel = nil
        
        Fluent:Notify({
            Title = "Fly",
            Content = "Disabled",
            Duration = 3
        })
    end
end

Tabs.Movement:AddToggle("FlyToggle", {
    Title = "🕊️ Fly",
    Description = "Полёт (WASD + Space/Shift)",
    Default = false,
    Callback = function(value)
        ToggleFly(value)
    end
})

Tabs.Movement:AddSlider("FlySpeed", {
    Title = "Fly Speed",
    Default = 50,
    Min = 10,
    Max = 500,
    Rounding = 0,
    Callback = function(value)
        States.FlySpeed = value
    end
})


-- ╔═══════════════════════════════════════════╗
-- ║          👁️ VISUAL TAB                    ║
-- ╚═══════════════════════════════════════════╝

-- ═══════════════════════════════════════════
-- 🔭 FOV CHANGER
-- ═══════════════════════════════════════════
Tabs.Visual:AddSlider("FOV", {
    Title = "🔭 Field of View",
    Description = "Угол обзора камеры",
    Default = 70,
    Min = 30,
    Max = 120,
    Rounding = 0,
    Callback = function(value)
        pcall(function()
            Camera.FieldOfView = value
        end)
    end
})

-- ═══════════════════════════════════════════
-- 💡 FULLBRIGHT
-- ═══════════════════════════════════════════
local OriginalLighting = {}

Tabs.Visual:AddToggle("Fullbright", {
    Title = "💡 Fullbright",
    Description = "Максимальная яркость",
    Default = false,
    Callback = function(value)
        States.FullbrightEnabled = value
        
        pcall(function()
            if value then
                -- Сохраняем оригинальные значения
                OriginalLighting.Brightness = Lighting.Brightness
                OriginalLighting.ClockTime = Lighting.ClockTime
                OriginalLighting.FogEnd = Lighting.FogEnd
                OriginalLighting.GlobalShadows = Lighting.GlobalShadows
                OriginalLighting.Ambient = Lighting.Ambient
                OriginalLighting.OutdoorAmbient = Lighting.OutdoorAmbient
                
                -- Применяем fullbright
                Lighting.Brightness = 2
                Lighting.ClockTime = 14
                Lighting.FogEnd = 100000
                Lighting.GlobalShadows = false
                Lighting.Ambient = Color3.fromRGB(178, 178, 178)
                Lighting.OutdoorAmbient = Color3.fromRGB(178, 178, 178)
            else
                -- Восстанавливаем
                Lighting.Brightness = OriginalLighting.Brightness or 1
                Lighting.ClockTime = OriginalLighting.ClockTime or 14
                Lighting.FogEnd = OriginalLighting.FogEnd or 100000
                Lighting.GlobalShadows = OriginalLighting.GlobalShadows ~= false
                Lighting.Ambient = OriginalLighting.Ambient or Color3.fromRGB(0, 0, 0)
                Lighting.OutdoorAmbient = OriginalLighting.OutdoorAmbient or Color3.fromRGB(128, 128, 128)
            end
        end)
    end
})

-- ═══════════════════════════════════════════
-- 🏁 AUTO COMPLETE OBBY
-- ═══════════════════════════════════════════
local function FindCheckpoints()
    local checkpoints = {}
    
    -- Ищем по распространённым именам
    local searchNames = {
        "Checkpoints", "Stages", "Obby", "Levels",
        "checkpoints", "stages", "obby", "levels"
    }
    
    for _, name in ipairs(searchNames) do
        local folder = Workspace:FindFirstChild(name, true)
        if folder then
            for _, child in ipairs(folder:GetChildren()) do
                if child:IsA("BasePart") or child:IsA("Model") then
                    local pos
                    if child:IsA("Model") then
                        local primary = child.PrimaryPart or child:FindFirstChildWhichIsA("BasePart")
                        if primary then
                            pos = primary.Position + Vector3.new(0, 5, 0)
                        end
                    else
                        pos = child.Position + Vector3.new(0, 5, 0)
                    end
                    
                    if pos then
                        -- Пытаемся извлечь номер из имени
                        local num = tonumber(child.Name:match("%d+"))
                        table.insert(checkpoints, {
                            name = child.Name,
                            position = pos,
                            order = num or #checkpoints + 1
                        })
                    end
                end
            end
            break
        end
    end
    
    -- Сортируем по порядку
    table.sort(checkpoints, function(a, b) return a.order < b.order end)
    
    return checkpoints
end

local function ToggleAutoComplete(enabled)
    States.AutoCompleteEnabled = enabled
    
    if enabled then
        task.spawn(function()
            local checkpoints = FindCheckpoints()
            
            if #checkpoints == 0 then
                Fluent:Notify({
                    Title = "Auto Complete",
                    Content = "❌ Чекпоинты не найдены!",
                    Duration = 5
                })
                States.AutoCompleteEnabled = false
                return
            end
            
            Fluent:Notify({
                Title = "Auto Complete",
                Content = "Найдено " .. #checkpoints .. " чекпоинтов. Начинаю...",
                Duration = 3
            })
            
            for i, cp in ipairs(checkpoints) do
                if not States.AutoCompleteEnabled then break end
                
                local hrp = GetHRP()
                if not hrp then break end
                
                if States.AutoCompleteMode == "Smart" then
                    -- Плавная телепортация
                    local distance = (hrp.Position - cp.position).Magnitude
                    local steps = math.max(5, math.floor(distance / 20))
                    
                    for step = 1, steps do
                        if not States.AutoCompleteEnabled then break end
                        hrp = GetHRP()
                        if not hrp then break end
                        
                        local alpha = step / steps
                        local newPos = hrp.Position:Lerp(cp.position, alpha)
                        hrp.CFrame = CFrame.new(newPos)
                        task.wait(0.05)
                    end
                else
                    -- Мгновенная телепортация
                    hrp.CFrame = CFrame.new(cp.position)
                end
                
                task.wait(0.3)
            end
            
            if States.AutoCompleteEnabled then
                Fluent:Notify({
                    Title = "Auto Complete",
                    Content = "✅ Обби пройден!",
                    Duration = 5
                })
            end
            
            States.AutoCompleteEnabled = false
        end)
    else
        Fluent:Notify({
            Title = "Auto Complete",
            Content = "Остановлен",
            Duration = 3
        })
    end
end

Tabs.Visual:AddToggle("AutoComplete", {
    Title = "🏁 Auto Complete Obby",
    Description = "Автопрохождение обби",
    Default = false,
    Callback = function(value)
        ToggleAutoComplete(value)
    end
})

Tabs.Visual:AddDropdown("AutoCompleteMode", {
    Title = "Режим прохождения",
    Values = {"Simple", "Smart"},
    Default = "Smart",
    Callback = function(value)
        States.AutoCompleteMode = value
    end
})


-- ╔═══════════════════════════════════════════════════════╗
-- ║                                                       ║
-- ║          📡 ESP TAB - ПОЛНАЯ РЕАЛИЗАЦИЯ               ║
-- ║                                                       ║
-- ╚═══════════════════════════════════════════════════════╝

--[[
    ESP использует Drawing API (доступен в большинстве executors).
    Для каждого игрока создаётся набор Drawing объектов:
    - Box (квадрат вокруг)
    - BoxOutline (обводка для контраста)
    - Name (текст с именем)
    - Distance (текст с расстоянием)
    - HealthBarBG (фон полоски здоровья)
    - HealthBar (полоска здоровья)
    - Tracer (линия от низа экрана к игроку)
]]

-- ═══════════════════════════════════════════
-- 🎨 СОЗДАНИЕ ESP ОБЪЕКТОВ ДЛЯ ИГРОКА
-- ═══════════════════════════════════════════
local function CreateESPForPlayer(player)
    -- Не создаём ESP для себя
    if player == LocalPlayer then return end
    
    -- Если уже есть - удаляем старые
    if ESPObjects[player] then
        RemoveESPForPlayer(player)
    end
    
    local esp = {}
    
    -- Box (рамка)
    esp.Box = Drawing.new("Square")
    esp.Box.Thickness = 1
    esp.Box.Filled = false
    esp.Box.Visible = false
    esp.Box.ZIndex = 3
    
    -- Box Outline (обводка для лучшей видимости)
    esp.BoxOutline = Drawing.new("Square")
    esp.BoxOutline.Thickness = 3
    esp.BoxOutline.Filled = false
    esp.BoxOutline.Color = Color3.new(0, 0, 0)
    esp.BoxOutline.Visible = false
    esp.BoxOutline.ZIndex = 2
    
    -- Name (имя игрока)
    esp.Name = Drawing.new("Text")
    esp.Name.Size = States.ESPFontSize
    esp.Name.Center = true
    esp.Name.Outline = true
    esp.Name.OutlineColor = Color3.new(0, 0, 0)
    esp.Name.Font = Drawing.Fonts.Plex
    esp.Name.Visible = false
    esp.Name.ZIndex = 4
    
    -- Distance (расстояние)
    esp.Distance = Drawing.new("Text")
    esp.Distance.Size = States.ESPFontSize - 2
    esp.Distance.Center = true
    esp.Distance.Outline = true
    esp.Distance.OutlineColor = Color3.new(0, 0, 0)
    esp.Distance.Font = Drawing.Fonts.Plex
    esp.Distance.Visible = false
    esp.Distance.ZIndex = 4
    
    -- Health Bar Background (фон)
    esp.HealthBarBG = Drawing.new("Line")
    esp.HealthBarBG.Thickness = 4
    esp.HealthBarBG.Color = Color3.new(0, 0, 0)
    esp.HealthBarBG.Visible = false
    esp.HealthBarBG.ZIndex = 2
    
    -- Health Bar (полоска здоровья)
    esp.HealthBar = Drawing.new("Line")
    esp.HealthBar.Thickness = 2
    esp.HealthBar.Visible = false
    esp.HealthBar.ZIndex = 3
    
    -- Health Text (% здоровья)
    esp.HealthText = Drawing.new("Text")
    esp.HealthText.Size = 11
    esp.HealthText.Center = false
    esp.HealthText.Outline = true
    esp.HealthText.OutlineColor = Color3.new(0, 0, 0)
    esp.HealthText.Font = Drawing.Fonts.Plex
    esp.HealthText.Visible = false
    esp.HealthText.ZIndex = 4
    
    -- Tracer (линия к игроку)
    esp.Tracer = Drawing.new("Line")
    esp.Tracer.Thickness = 1
    esp.Tracer.Visible = false
    esp.Tracer.ZIndex = 1
    
    ESPObjects[player] = esp
end

-- ═══════════════════════════════════════════
-- 🗑️ УДАЛЕНИЕ ESP ОБЪЕКТОВ ИГРОКА
-- ═══════════════════════════════════════════
function RemoveESPForPlayer(player)
    local esp = ESPObjects[player]
    if esp then
        for _, obj in pairs(esp) do
            pcall(function()
                obj:Remove()
            end)
        end
        ESPObjects[player] = nil
    end
end

-- ═══════════════════════════════════════════
-- 🎨 ОПРЕДЕЛЕНИЕ ЦВЕТА ESP
-- ═══════════════════════════════════════════
local function GetESPColor(player)
    if States.ESPTeamColor and player.Team and LocalPlayer.Team then
        if player.Team == LocalPlayer.Team then
            return States.ESPAllyColor
        else
            return States.ESPColor
        end
    end
    return States.ESPColor
end

-- ═══════════════════════════════════════════
-- 🔄 ОБНОВЛЕНИЕ ESP (вызывается каждый кадр)
-- ═══════════════════════════════════════════
local function UpdateESP()
    for player, esp in pairs(ESPObjects) do
        -- Проверяем валидность
        local success = pcall(function()
            -- Игрок ушёл или нет персонажа
            if not player or not player.Parent then
                RemoveESPForPlayer(player)
                return
            end
            
            local char = GetCharacter(player)
            local hrp = GetHRP(player)
            local hum = GetHumanoid(player)
            local head = GetHead(player)
            
            -- Скрываем если нет данных или ESP выключен
            if not States.ESPEnabled or not char or not hrp or not hum or not head or hum.Health <= 0 then
                for _, obj in pairs(esp) do
                    obj.Visible = false
                end
                return
            end
            
            -- Проверяем расстояние
            local distance = GetDistanceTo(player)
            if distance > States.ESPMaxDistance then
                for _, obj in pairs(esp) do
                    obj.Visible = false
                end
                return
            end
            
            -- Получаем позицию на экране
            local headScreenPos, headOnScreen = WorldToScreen(head.Position + Vector3.new(0, 1, 0))
            local rootScreenPos, rootOnScreen = WorldToScreen(hrp.Position)
            local feetScreenPos = WorldToScreen(hrp.Position - Vector3.new(0, 3, 0))
            
            if not headOnScreen and not rootOnScreen then
                for _, obj in pairs(esp) do
                    obj.Visible = false
                end
                return
            end
            
            local color = GetESPColor(player)
            
            -- ══ BOX ══
            -- Высота бокса рассчитывается от головы до ног
            local boxHeight = math.abs(headScreenPos.Y - feetScreenPos.Y)
            local boxWidth = boxHeight * 0.6 -- Пропорция тела
            local boxPos = Vector2.new(
                rootScreenPos.X - boxWidth / 2,
                headScreenPos.Y
            )
            
            if States.ESPBoxes then
                esp.Box.Position = boxPos
                esp.Box.Size = Vector2.new(boxWidth, boxHeight)
                esp.Box.Color = color
                esp.Box.Visible = headOnScreen
                
                esp.BoxOutline.Position = boxPos
                esp.BoxOutline.Size = Vector2.new(boxWidth, boxHeight)
                esp.BoxOutline.Visible = headOnScreen
            else
                esp.Box.Visible = false
                esp.BoxOutline.Visible = false
            end
            
            -- ══ NAME ══
            if States.ESPNames then
                esp.Name.Text = player.DisplayName or player.Name
                esp.Name.Position = Vector2.new(rootScreenPos.X, headScreenPos.Y - 18)
                esp.Name.Color = color
                esp.Name.Size = States.ESPFontSize
                esp.Name.Visible = headOnScreen
            else
                esp.Name.Visible = false
            end
            
            -- ══ DISTANCE ══
            if States.ESPDistance then
                esp.Distance.Text = string.format("[%d m]", math.floor(distance))
                esp.Distance.Position = Vector2.new(rootScreenPos.X, feetScreenPos.Y + 2)
                esp.Distance.Color = color
                esp.Distance.Visible = headOnScreen
            else
                esp.Distance.Visible = false
            end
            
            -- ══ HEALTH BAR ══
            if States.ESPHealth then
                local healthPercent = math.clamp(hum.Health / hum.MaxHealth, 0, 1)
                local barHeight = boxHeight
                local barX = boxPos.X - 6
                
                -- Цвет от красного к зелёному
                local healthColor = Color3.fromRGB(
                    255 * (1 - healthPercent),
                    255 * healthPercent,
                    0
                )
                
                -- Фон
                esp.HealthBarBG.From = Vector2.new(barX, headScreenPos.Y)
                esp.HealthBarBG.To = Vector2.new(barX, feetScreenPos.Y)
                esp.HealthBarBG.Visible = headOnScreen
                
                -- Полоска здоровья (снизу вверх)
                local barTop = headScreenPos.Y + barHeight * (1 - healthPercent)
                esp.HealthBar.From = Vector2.new(barX, barTop)
                esp.HealthBar.To = Vector2.new(barX, feetScreenPos.Y)
                esp.HealthBar.Color = healthColor
                esp.HealthBar.Visible = headOnScreen
                
                -- Текст здоровья (показываем только если не 100%)
                if healthPercent < 1 then
                    esp.HealthText.Text = string.format("%d%%", math.floor(healthPercent * 100))
                    esp.HealthText.Position = Vector2.new(barX - 20, barTop - 6)
                    esp.HealthText.Color = healthColor
                    esp.HealthText.Visible = headOnScreen
                else
                    esp.HealthText.Visible = false
                end
            else
                esp.HealthBarBG.Visible = false
                esp.HealthBar.Visible = false
                esp.HealthText.Visible = false
            end
            
            -- ══ TRACER ══
            if States.ESPTracers then
                local screenSize = Camera.ViewportSize
                esp.Tracer.From = Vector2.new(screenSize.X / 2, screenSize.Y)
                esp.Tracer.To = Vector2.new(rootScreenPos.X, feetScreenPos.Y)
                esp.Tracer.Color = color
                esp.Tracer.Visible = headOnScreen
            else
                esp.Tracer.Visible = false
            end
        end)
        
        -- Если произошла ошибка - скрываем
        if not success then
            pcall(function()
                for _, obj in pairs(esp) do
                    obj.Visible = false
                end
            end)
        end
    end
end

-- ═══════════════════════════════════════════
-- 🚀 ИНИЦИАЛИЗАЦИЯ ESP СИСТЕМЫ
-- ═══════════════════════════════════════════
local function InitializeESP()
    -- Создаём ESP для всех текущих игроков
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then
            CreateESPForPlayer(player)
        end
    end
    
    -- Новые игроки
    Connections["ESP_PlayerAdded"] = Players.PlayerAdded:Connect(function(player)
        CreateESPForPlayer(player)
    end)
    
    -- Ушедшие игроки
    Connections["ESP_PlayerRemoving"] = Players.PlayerRemoving:Connect(function(player)
        RemoveESPForPlayer(player)
    end)
    
    -- Главный цикл обновления ESP
    Connections["ESP_Update"] = RunService.RenderStepped:Connect(function()
        if States.ESPEnabled then
            UpdateESP()
        end
    end)
end

local function CleanupESP()
    -- Отключаем все коннекты ESP
    DisconnectPrefix("ESP_")
    
    -- Удаляем все Drawing объекты
    for player, _ in pairs(ESPObjects) do
        RemoveESPForPlayer(player)
    end
    ESPObjects = {}
end

local function ToggleESP(enabled)
    States.ESPEnabled = enabled
    
    if enabled then
        InitializeESP()
        Fluent:Notify({
            Title = "ESP",
            Content = "✅ ESP включён",
            Duration = 3
        })
    else
        -- Скрываем все объекты, но не удаляем сразу
        for _, esp in pairs(ESPObjects) do
            pcall(function()
                for _, obj in pairs(esp) do
                    obj.Visible = false
                end
            end)
        end
        CleanupESP()
        Fluent:Notify({
            Title = "ESP",
            Content = "❌ ESP выключён",
            Duration = 3
        })
    end
end

-- ═══════════════════════════════════════════
-- 📡 ESP UI ЭЛЕМЕНТЫ
-- ═══════════════════════════════════════════

Tabs.ESP:AddParagraph({
    Title = "📡 Extra Sensory Perception",
    Content = "Видеть игроков через стены и объекты."
})

Tabs.ESP:AddToggle("ESPToggle", {
    Title = "📡 ESP Enabled",
    Description = "Включить/выключить ESP",
    Default = false,
    Callback = function(value)
        ToggleESP(value)
    end
})

Tabs.ESP:AddToggle("ESPBoxes", {
    Title = "📦 Boxes",
    Description = "Рамки вокруг игроков",
    Default = true,
    Callback = function(value)
        States.ESPBoxes = value
    end
})

Tabs.ESP:AddToggle("ESPNames", {
    Title = "📝 Names",
    Description = "Имена над головой",
    Default = true,
    Callback = function(value)
        States.ESPNames = value
    end
})

Tabs.ESP:AddToggle("ESPHealthBars", {
    Title = "❤️ Health Bars",
    Description = "Полоски здоровья",
    Default = true,
    Callback = function(value)
        States.ESPHealth = value
    end
})

Tabs.ESP:AddToggle("ESPDistanceText", {
    Title = "📏 Distance",
    Description = "Показывать расстояние",
    Default = true,
    Callback = function(value)
        States.ESPDistance = value
    end
})

Tabs.ESP:AddToggle("ESPTracers", {
    Title = "📐 Tracers",
    Description = "Линии к игрокам",
    Default = false,
    Callback = function(value)
        States.ESPTracers = value
    end
})

Tabs.ESP:AddToggle("ESPTeamColor", {
    Title = "🏳️ Team Colors",
    Description = "Разные цвета для союзников/врагов",
    Default = true,
    Callback = function(value)
        States.ESPTeamColor = value
    end
})

-- ═══ НАСТРОЙКИ ЦВЕТОВ ESP ═══

Tabs.ESP:AddParagraph({
    Title = "🎨 Цвета",
    Content = "Настройка цветов ESP"
})

Tabs.ESP:AddColorpicker("ESPEnemyColor", {
    Title = "Цвет врагов",
    Default = Color3.fromRGB(255, 0, 0),
    Callback = function(value)
        States.ESPColor = value
    end
})

Tabs.ESP:AddColorpicker("ESPAllyColor", {
    Title = "Цвет союзников",
    Default = Color3.fromRGB(0, 255, 0),
    Callback = function(value)
        States.ESPAllyColor = value
    end
})

Tabs.ESP:AddSlider("ESPMaxDistance", {
    Title = "📏 Макс. дистанция",
    Description = "Максимальная дальность ESP",
    Default = 2000,
    Min = 100,
    Max = 5000,
    Rounding = 0,
    Callback = function(value)
        States.ESPMaxDistance = value
    end
})

Tabs.ESP:AddSlider("ESPFontSize", {
    Title = "🔤 Размер текста",
    Default = 14,
    Min = 10,
    Max = 24,
    Rounding = 0,
    Callback = function(value)
        States.ESPFontSize = value
    end
})


-- ╔═══════════════════════════════════════════════════════╗
-- ║                                                       ║
-- ║          📍 TELEPORT TAB                              ║
-- ║                                                       ║
-- ╚═══════════════════════════════════════════════════════╝

-- ═══════════════════════════════════════════
-- 🎯 ТЕЛЕПОРТ К ИГРОКУ
-- ═══════════════════════════════════════════

Tabs.Teleport:AddParagraph({
    Title = "🎯 Телепорт к игрокам",
    Content = "Выберите игрока и телепортируйтесь к нему."
})

-- Dropdown с игроками (динамический)
local PlayerDropdown = Tabs.Teleport:AddDropdown("TeleportPlayer", {
    Title = "Выберите игрока",
    Values = GetPlayerNames(),
    Default = nil,
    Callback = function(value)
        States.SelectedPlayer = value
    end
})

-- Кнопка обновления списка
Tabs.Teleport:AddButton({
    Title = "🔄 Обновить список игроков",
    Description = "Обновить dropdown с актуальными игроками",
    Callback = function()
        local names = GetPlayerNames()
        PlayerDropdown:SetValues(names)
        Fluent:Notify({
            Title = "Teleport",
            Content = "Список обновлён. Игроков: " .. #names,
            Duration = 3
        })
    end
})

-- Кнопка телепорта к игроку
Tabs.Teleport:AddButton({
    Title = "🎯 Телепорт к игроку",
    Description = "Телепортироваться к выбранному игроку",
    Callback = function()
        if not States.SelectedPlayer then
            Fluent:Notify({
                Title = "Teleport",
                Content = "❌ Выберите игрока!",
                Duration = 3
            })
            return
        end
        
        local targetPlayer = Players:FindFirstChild(States.SelectedPlayer)
        if not targetPlayer then
            Fluent:Notify({
                Title = "Teleport",
                Content = "❌ Игрок не найден!",
                Duration = 3
            })
            return
        end
        
        local myHRP = GetHRP()
        local theirHRP = GetHRP(targetPlayer)
        
        if not myHRP or not theirHRP then
            Fluent:Notify({
                Title = "Teleport",
                Content = "❌ Персонаж не найден!",
                Duration = 3
            })
            return
        end
        
        pcall(function()
            myHRP.CFrame = theirHRP.CFrame + Vector3.new(0, 3, 0)
        end)
        
        Fluent:Notify({
            Title = "Teleport",
            Content = "✅ Телепортирован к " .. States.SelectedPlayer,
            Duration = 3
        })
    end
})

-- ═══════════════════════════════════════════
-- 🔁 НЕПРЕРЫВНЫЙ ТЕЛЕПОРТ К ИГРОКУ
-- ═══════════════════════════════════════════

Tabs.Teleport:AddToggle("LoopTeleport", {
    Title = "🔁 Loop Teleport",
    Description = "Постоянно телепортироваться к игроку",
    Default = false,
    Callback = function(value)
        DisconnectKey("LoopTeleport")
        
        if value then
            if not States.SelectedPlayer then
                Fluent:Notify({
                    Title = "Teleport",
                    Content = "❌ Сначала выберите игрока!",
                    Duration = 3
                })
                return
            end
            
            Connections["LoopTeleport"] = RunService.Heartbeat:Connect(function()
                pcall(function()
                    local target = Players:FindFirstChild(States.SelectedPlayer)
                    if target then
                        local myHRP = GetHRP()
                        local theirHRP = GetHRP(target)
                        if myHRP and theirHRP then
                            myHRP.CFrame = theirHRP.CFrame + Vector3.new(0, 0, 3)
                        end
                    end
                end)
            end)
            
            Fluent:Notify({
                Title = "Teleport",
                Content = "🔁 Loop Teleport к " .. States.SelectedPlayer,
                Duration = 3
            })
        end
    end
})

-- ═══════════════════════════════════════════
-- 📌 WAYPOINTS (сохранённые точки)
-- ═══════════════════════════════════════════

Tabs.Teleport:AddParagraph({
    Title = "📌 Waypoints",
    Content = "Сохраняйте точки и телепортируйтесь к ним."
})

local WaypointNameInput = ""
local WaypointDropdown

Tabs.Teleport:AddInput("WaypointName", {
    Title = "Название Waypoint",
    Default = "",
    Placeholder = "Введите имя...",
    Numeric = false,
    Callback = function(value)
        WaypointNameInput = value
    end
})

Tabs.Teleport:AddButton({
    Title = "💾 Сохранить Waypoint",
    Description = "Сохранить текущую позицию",
    Callback = function()
        local hrp = GetHRP()
        if not hrp then
            Fluent:Notify({
                Title = "Waypoints",
                Content = "❌ Персонаж не найден!",
                Duration = 3
            })
            return
        end
        
        local name = WaypointNameInput
        if name == "" then
            name = "Waypoint_" .. #Waypoints + 1
        end
        
        -- Проверяем дубликат
        for _, wp in ipairs(Waypoints) do
            if wp.name == name then
                Fluent:Notify({
                    Title = "Waypoints",
                    Content = "❌ Waypoint с таким именем уже существует!",
                    Duration = 3
                })
                return
            end
        end
        
        local pos = hrp.Position
        table.insert(Waypoints, {
            name = name,
            position = pos
        })
        
        -- Обновляем dropdown
        local wpNames = {}
        for _, wp in ipairs(Waypoints) do
            table.insert(wpNames, wp.name)
        end
        
        if WaypointDropdown then
            WaypointDropdown:SetValues(wpNames)
        end
        
        Fluent:Notify({
            Title = "Waypoints",
            Content = string.format("✅ Сохранён: %s (%.0f, %.0f, %.0f)", 
                name, pos.X, pos.Y, pos.Z),
            Duration = 5
        })
    end
})

local SelectedWaypoint = ""

WaypointDropdown = Tabs.Teleport:AddDropdown("WaypointSelect", {
    Title = "Выберите Waypoint",
    Values = {},
    Default = nil,
    Callback = function(value)
        SelectedWaypoint = value
    end
})

Tabs.Teleport:AddButton({
    Title = "🎯 Телепорт к Waypoint",
    Description = "Телепортироваться к выбранной точке",
    Callback = function()
        if SelectedWaypoint == "" then
            Fluent:Notify({
                Title = "Waypoints",
                Content = "❌ Выберите waypoint!",
                Duration = 3
            })
            return
        end
        
        local hrp = GetHRP()
        if not hrp then return end
        
        for _, wp in ipairs(Waypoints) do
            if wp.name == SelectedWaypoint then
                pcall(function()
                    hrp.CFrame = CFrame.new(wp.position + Vector3.new(0, 3, 0))
                end)
                Fluent:Notify({
                    Title = "Waypoints",
                    Content = "✅ Телепортирован к " .. wp.name,
                    Duration = 3
                })
                return
            end
        end
    end
})

Tabs.Teleport:AddButton({
    Title = "🗑️ Удалить Waypoint",
    Description = "Удалить выбранный waypoint",
    Callback = function()
        if SelectedWaypoint == "" then return end
        
        for i, wp in ipairs(Waypoints) do
            if wp.name == SelectedWaypoint then
                table.remove(Waypoints, i)
                break
            end
        end
        
        local wpNames = {}
        for _, wp in ipairs(Waypoints) do
            table.insert(wpNames, wp.name)
        end
        WaypointDropdown:SetValues(wpNames)
        SelectedWaypoint = ""
        
        Fluent:Notify({
            Title = "Waypoints",
            Content = "🗑️ Waypoint удалён",
            Duration = 3
        })
    end
})

-- ═══════════════════════════════════════════
-- 📐 ТЕЛЕПОРТ НА КООРДИНАТЫ
-- ═══════════════════════════════════════════

Tabs.Teleport:AddParagraph({
    Title = "📐 Координаты",
    Content = "Телепорт на точные координаты X, Y, Z."
})

local TeleportCoords = { X = 0, Y = 100, Z = 0 }

Tabs.Teleport:AddInput("TeleportX", {
    Title = "X координата",
    Default = "0",
    Placeholder = "X...",
    Numeric = true,
    Callback = function(value)
        TeleportCoords.X = tonumber(value) or 0
    end
})

Tabs.Teleport:AddInput("TeleportY", {
    Title = "Y координата",
    Default = "100",
    Placeholder = "Y...",
    Numeric = true,
    Callback = function(value)
        TeleportCoords.Y = tonumber(value) or 100
    end
})

Tabs.Teleport:AddInput("TeleportZ", {
    Title = "Z координата",
    Default = "0",
    Placeholder = "Z...",
    Numeric = true,
    Callback = function(value)
        TeleportCoords.Z = tonumber(value) or 0
    end
})

Tabs.Teleport:AddButton({
    Title = "🚀 Телепорт на координаты",
    Description = "Телепортироваться на X, Y, Z",
    Callback = function()
        local hrp = GetHRP()
        if not hrp then
            Fluent:Notify({
                Title = "Teleport",
                Content = "❌ Персонаж не найден!",
                Duration = 3
            })
            return
        end
        
        pcall(function()
            hrp.CFrame = CFrame.new(TeleportCoords.X, TeleportCoords.Y, TeleportCoords.Z)
        end)
        
        Fluent:Notify({
            Title = "Teleport",
            Content = string.format("✅ Телепортирован на (%.0f, %.0f, %.0f)", 
                TeleportCoords.X, TeleportCoords.Y, TeleportCoords.Z),
            Duration = 3
        })
    end
})

-- ═══════════════════════════════════════════
-- 🧲 ТЕЛЕПОРТ ВСЕХ К СЕБЕ (серверный)
-- ═══════════════════════════════════════════

Tabs.Teleport:AddParagraph({
    Title = "⚠️ Экспериментальное",
    Content = "Функции которые могут не работать из-за серверных ограничений."
})

Tabs.Teleport:AddButton({
    Title = "🧲 Bring All Players",
    Description = "Попытка телепортировать всех к себе (client-side)",
    Callback = function()
        local myHRP = GetHRP()
        if not myHRP then return end
        
        local count = 0
        for _, player in ipairs(Players:GetPlayers()) do
            if player ~= LocalPlayer then
                pcall(function()
                    local theirHRP = GetHRP(player)
                    if theirHRP then
                        theirHRP.CFrame = myHRP.CFrame + Vector3.new(math.random(-5, 5), 0, math.random(-5, 5))
                        count = count + 1
                    end
                end)
            end
        end
        
        Fluent:Notify({
            Title = "Bring All",
            Content = "Попытка: " .. count .. " игроков (client-side, может не работать)",
            Duration = 5
        })
    end
})

-- ═══════════════════════════════════════════
-- 👁️ SPECTATE (наблюдение за игроком)
-- ═══════════════════════════════════════════

Tabs.Teleport:AddToggle("SpectateToggle", {
    Title = "👁️ Spectate Player",
    Description = "Наблюдение за выбранным игроком",
    Default = false,
    Callback = function(value)
        if value then
            if not States.SelectedPlayer then
                Fluent:Notify({
                    Title = "Spectate",
                    Content = "❌ Выберите игрока!",
                    Duration = 3
                })
                return
            end
            
            local target = Players:FindFirstChild(States.SelectedPlayer)
            if target and target.Character then
                pcall(function()
                    local targetHum = target.Character:FindFirstChildOfClass("Humanoid")
                    if targetHum then
                        Camera.CameraSubject = targetHum
                        Fluent:Notify({
                            Title = "Spectate",
                            Content = "👁️ Наблюдение за " .. target.Name,
                            Duration = 3
                        })
                    end
                end)
            end
        else
            -- Возвращаем камеру на себя
            pcall(function()
                local myHum = GetHumanoid()
                if myHum then
                    Camera.CameraSubject = myHum
                end
            end)
            Fluent:Notify({
                Title = "Spectate",
                Content = "Камера возвращена",
                Duration = 3
            })
        end
    end
})


-- ╔═══════════════════════════════════════════╗
-- ║          ⚙️ SETTINGS TAB                  ║
-- ╚═══════════════════════════════════════════╝

Tabs.Settings:AddParagraph({
    Title = "FluentHub v2.0",
    Content = "Universal Roblox Script\nESP • Teleport • Combat • Movement • Visual"
})

-- ═══════════════════════════════════════════
-- 🔴 PANIC BUTTON (выключить всё)
-- ═══════════════════════════════════════════
Tabs.Settings:AddButton({
    Title = "🔴 PANIC - Выключить всё",
    Description = "Мгновенно отключить все функции",
    Callback = function()
        -- Отключаем все стейты
        States.GodmodeEnabled = false
        States.FlyEnabled = false
        States.NoclipEnabled = false
        States.InfiniteJumpEnabled = false
        States.FullbrightEnabled = false
        States.ESPEnabled = false
        States.AutoCompleteEnabled = false
        
        -- Отключаем Fly
        pcall(function()
            if FlyBodyGyro then FlyBodyGyro:Destroy() end
            if FlyBodyVel then FlyBodyVel:Destroy() end
        end)
        FlyBodyGyro = nil
        FlyBodyVel = nil
        
        -- Убираем ForceField
        pcall(function()
            local char = GetCharacter()
            if char then
                local ff = char:FindFirstChild("FluentHub_FF")
                if ff then ff:Destroy() end
            end
        end)
        
        -- Очищаем ESP
        CleanupESP()
        
        -- Восстанавливаем освещение
        pcall(function()
            if OriginalLighting.Brightness then
                Lighting.Brightness = OriginalLighting.Brightness
                Lighting.ClockTime = OriginalLighting.ClockTime
                Lighting.FogEnd = OriginalLighting.FogEnd
                Lighting.GlobalShadows = OriginalLighting.GlobalShadows
                Lighting.Ambient = OriginalLighting.Ambient
                Lighting.OutdoorAmbient = OriginalLighting.OutdoorAmbient
            end
        end)
        
        -- Восстанавливаем камеру
        pcall(function()
            Camera.FieldOfView = States.DefaultFOV
            local myHum = GetHumanoid()
            if myHum then
                Camera.CameraSubject = myHum
            end
        end)
        
        -- Восстанавливаем скорость
        pcall(function()
            local hum = GetHumanoid()
            if hum then
                hum.WalkSpeed = 16
                hum.JumpPower = 50
            end
        end)
        
        -- Отключаем все коннекты
        for key, conn in pairs(Connections) do
            pcall(function()
                conn:Disconnect()
            end)
        end
        Connections = {}
        
        Fluent:Notify({
            Title = "🔴 PANIC",
            Content = "Все функции отключены!",
            Duration = 5
        })
    end
})

-- ═══════════════════════════════════════════
-- 💀 DESTROY GUI
-- ═══════════════════════════════════════════
Tabs.Settings:AddButton({
    Title = "💀 Destroy GUI",
    Description = "Полностью удалить интерфейс",
    Callback = function()
        -- Сначала Panic
        States.ESPEnabled = false
        CleanupESP()
        
        for key, conn in pairs(Connections) do
            pcall(function() conn:Disconnect() end)
        end
        Connections = {}
        
        pcall(function()
            if FlyBodyGyro then FlyBodyGyro:Destroy() end
            if FlyBodyVel then FlyBodyVel:Destroy() end
        end)
        
        Fluent:Destroy()
    end
})

-- ═══════════════════════════════════════════
-- 📊 ИНФОРМАЦИЯ
-- ═══════════════════════════════════════════
Tabs.Settings:AddParagraph({
    Title = "📊 Информация",
    Content = "Game: " .. game.PlaceId .. "\n" ..
              "Player: " .. LocalPlayer.Name .. "\n" ..
              "Display: " .. LocalPlayer.DisplayName
})

-- ═══════════════════════════════════════════
-- 💾 SAVE/LOAD MANAGER
-- ═══════════════════════════════════════════
SaveManager:SetLibrary(Fluent)
InterfaceManager:SetLibrary(Fluent)
SaveManager:SetFolder("FluentHub")
InterfaceManager:SetFolder("FluentHub")
SaveManager:IgnoreThemeSettings()

InterfaceManager:BuildInterfaceSection(Tabs.Settings)
SaveManager:BuildConfigSection(Tabs.Settings)


-- ╔═══════════════════════════════════════════╗
-- ║     🔄 РЕСПАВН ХЭНДЛЕР                    ║
-- ╚═══════════════════════════════════════════╝

-- При респавне персонажа - переподключаем функции
LocalPlayer.CharacterAdded:Connect(function(char)
    task.wait(1) -- Ждём загрузки персонажа
    
    -- Переподключаем Godmode
    if States.GodmodeEnabled then
        task.spawn(function()
            task.wait(0.5)
            ToggleGodmode(true)
        end)
    end
    
    -- Переподключаем Fly
    if States.FlyEnabled then
        task.spawn(function()
            task.wait(0.5)
            ToggleFly(true)
        end)
    end
    
    -- Применяем WalkSpeed/JumpPower
    task.spawn(function()
        task.wait(0.5)
        local hum = GetHumanoid()
        if hum then
            -- Здесь можно восстановить значения из Flags
        end
    end)
end)

-- ═══════════════════════════════════════════
-- ✅ ФИНАЛЬНАЯ ИНИЦИАЛИЗАЦИЯ
-- ═══════════════════════════════════════════

-- Автоматическое обновление списка игроков
task.spawn(function()
    while task.wait(30) do
        -- Тихо обновляем список каждые 30 секунд
        pcall(function()
            PlayerDropdown:SetValues(GetPlayerNames())
        end)
    end
end)

-- Загружаем сохранённые настройки
SaveManager:LoadAutoloadConfig()

-- Выбираем вкладку по умолчанию
Window:SelectTab(1)

-- Стартовое уведомление
Fluent:Notify({
    Title = "FluentHub v2.0",
    Content = "Скрипт загружен успешно!\n" ..
              "⚔️ Combat | 🏃 Movement | 👁️ Visual\n" ..
              "📡 ESP | 📍 Teleport | ⚙️ Settings",
    Duration = 8
})

print("═══════════════════════════════════════")
print("  FluentHub v2.0 - Loaded Successfully")
print("  Tabs: Combat, Movement, Visual,")
print("        ESP, Teleport, Settings")
print("═══════════════════════════════════════")
