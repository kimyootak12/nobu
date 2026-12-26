-- Nobulem · 인증 상태
-- 이 화면은 인증 결과를 읽어 표시합니다. 인증 여부나 만료 시각을 변경하지 않습니다.

-- BEGIN CLOCK
local function statusClock()
    local current, expiry = "checking", 0
    local lastNotice = 0
    local allowed = {checking=true, input=true, unknown=true, active=true, lifetime=true,
        expired=true, error=true, rejected=true, stopped=true}
    local function update(phase, value)
        if current == "stopped" or not allowed[phase] then return end
        local ending = 0
        if phase == "active" or phase == "expired" then
            if type(value) == "number" and value > 0 and value < 253402300800 then
                ending = math.floor(value)
            elseif phase == "active" then
                phase = "unknown"
            end
        end
        if ending ~= expiry then lastNotice = 0 end
        current, expiry = phase, ending
    end
    local function tick(now)
        local remaining, notice = 0, nil
        if current == "active" then
            remaining = math.max(0, expiry - now)
            local level = remaining == 0 and 3 or remaining <= 60 and 2 or remaining <= 600 and 1 or 0
            if level > lastNotice then
                notice = level
                lastNotice = level
            end
            if remaining == 0 then current = "expired" end
        end
        return current, expiry, remaining, notice
    end
    return update, tick
end

local function clockLabel(left)
    return string.format("%02d:%02d:%02d", math.floor(left / 3600),
        math.floor(left / 60) % 60, math.floor(left) % 60)
end
-- END CLOCK

-- BEGIN OBSERVER
local function newStatusPanel(env, notify)
    local old = env.NobulemStatusDisplayV1
    if type(old) == "function" then pcall(old) end
    local alive = true
    local view, button, dot, header, timer, detail
    local compact = false
    local feed, tick = statusClock()
    local titles = {
        checking = "인증 확인 중", input = "키 입력 대기", unknown = "상태 확인 필요",
        active = "인증됨", lifetime = "기간 제한 없음", expired = "기간 만료",
        rejected = "인증 거절", error = "확인 오류", stopped = "종료됨",
    }
    local function dispose()
        alive = false
        if env.NobulemStatusDisplayV1 == dispose then env.NobulemStatusDisplayV1 = nil end
        if view then pcall(function() view:Destroy() end) end
    end
    env.NobulemStatusDisplayV1 = dispose

    local function mount()
        local player = game:GetService("Players").LocalPlayer
        local parent = player and player:FindFirstChildOfClass("PlayerGui")
        if not parent then return end
        local function piece(kind, props, target)
            local obj = Instance.new(kind)
            for name, val in pairs(props) do obj[name] = val end
            obj.Parent = target
            return obj
        end
        local rgb = Color3.fromRGB
        view = piece("ScreenGui",{Name="NobulemKeyClock", ResetOnSpawn=false, DisplayOrder=990},parent)
        button = piece("TextButton",{
            Name="Status",Text="",AutoButtonColor=false, AnchorPoint=Vector2.new(1,0),
            Position=UDim2.new(1,-12,0,10),Size=UDim2.fromOffset(194,90),
            BackgroundColor3=rgb(17,24,36),BackgroundTransparency=0.065, BorderSizePixel=0,
        },view)
        piece("UICorner",{CornerRadius=UDim.new(0,14)},button)
        piece("UIStroke",{Color=rgb(91,119,144),Thickness=1,Transparency=.44,
            ApplyStrokeMode=Enum.ApplyStrokeMode.Border},button)
        dot = piece("Frame",{Position=UDim2.fromOffset(12,14),Size=UDim2.fromOffset(7,7),
            BackgroundColor3=rgb(138,161,188),BorderSizePixel=0},button)
        piece("UICorner",{CornerRadius=UDim.new(1,0)},dot)
        local function label(x,y,w,h,font,size,color)
            return piece("TextLabel",{BackgroundTransparency=1,Position=UDim2.fromOffset(x,y),
                Size=UDim2.fromOffset(w,h),Text="",TextSize=size,TextColor3=color,Font=font,
                TextXAlignment=Enum.TextXAlignment.Left},button)
        end
        header=label(26,6,152,22,Enum.Font.GothamMedium,12,rgb(220,230,242))
        timer=label(12,25,175,35,Enum.Font.Code,26,rgb(245,250,255))
        detail=label(13,58,178,24,Enum.Font.Gotham,12,rgb(161,180,202))
        button.Activated:Connect(function() compact = not compact end)
    end
    local function draw(phase, left)
        if not view or not view.Parent then mount() end
        if not button then return end
        local active = phase == "active"
        local urgent = phase == "expired" or phase == "rejected" or phase == "error" or (active and left <= 60)
        local color = urgent and Color3.fromRGB(255,131,122)
            or (active and left <= 600 and Color3.fromRGB(255,193,103))
            or ((active or phase == "lifetime") and Color3.fromRGB(114,230,195))
            or Color3.fromRGB(165,189,219)
        dot.BackgroundColor3 = color
        header.TextColor3 = color
        header.Text = compact and (active and clockLabel(left) or titles[phase]) or ("NOBULEM   /   " .. titles[phase])
        timer.Text = active and clockLabel(left) or (phase == "expired" and "00:00:00" or
            (phase == "lifetime" and "무기한" or "--:--:--"))
        timer.TextSize = active and left >= 360000 and 20 or 26
        detail.Text = active and "남은 시간   ·   눌러서 접기" or "눌러서 접기"
        button.Size = compact and UDim2.fromOffset(126,35) or UDim2.fromOffset(194,90)
        timer.Visible, detail.Visible = not compact, not compact
    end
    local function refresh()
        if not alive then return end
        local now = os.time()
        local phase, _, left, notice = tick(now)
        if notice then
            local message = notice == 3 and "Nobulem 이용 기간이 만료됐어요."
                or ("Nobulem 만료까지 " .. clockLabel(left) .. " 남았어요.")
            pcall(notify,message,notice == 1 and "info" or "error",9)
        end
        if phase == "stopped" then dispose() return end
        pcall(draw,phase,left)
    end
    task.spawn(function()
        while alive do
            refresh()
            task.wait(1)
        end
    end)
    return function(phase, expiry)
        if not alive then return end
        feed(phase, expiry)
        task.defer(refresh)
    end
end
-- END OBSERVER


local Translate
do
    local HttpService = game:GetService("HttpService")
    local Codes = { "en", "es", "pt-BR", "fr", "de", "it", "nl", "pl", "ru", "uk", "tr", "ar", "id", "ms", "vi", "th", "tl", "ja", "ko", "zh-CN", "zh-TW", "hi", "ro", "cs", "hu", "sv" }
    local Words, Code

    local function Load(path)
        local ok, data = pcall(function() return isfile(path) and HttpService:JSONDecode(readfile(path)) end)
        return ok and type(data) == "table" and data or nil
    end

    local function Language()
        local saved = Load("nobulem/language.json")
        if saved and saved.Auto == false then return "en" end
        if saved and table.find(Codes, saved.Language) then return saved.Language end
        local ok, locale = pcall(function() return game:GetService("LocalizationService").RobloxLocaleId end)
        locale = ok and string.lower(tostring(locale)) or "en"
        local prefix = string.match(locale, "^%a+") or "en"
        if prefix == "zh" then
            for _, tag in ipairs({ "tw", "hant", "hk" }) do
                if string.find(locale, tag, 1, true) then return "zh-TW" end
            end
            return "zh-CN"
        end
        if prefix == "pt" then return "pt-BR" end
        if prefix == "fil" then return "tl" end
        return table.find(Codes, prefix) and prefix or "en"
    end

    Translate = function(template, value)
        Code = Code or Language()
        if Code ~= "en" then
            Words = Words or Load("nobulem/translations/key-" .. Code .. ".json") or {}
            if not Words[template] and not Words.Fetched then
                local ok, data = pcall(function()
                    return HttpService:JSONDecode(game:HttpGet("https://raw.githubusercontent.com/Emplic/nobulem-v3/main/assets/lang/key-" .. Code .. ".json"))
                end)
                if ok and type(data) == "table" then Words = data end
                Words.Fetched = true
            end
        end
        local text = Code ~= "en" and type(Words[template]) == "string" and Words[template] or template
        return (string.gsub(text, "{0}", function() return tostring(value) end))
    end
end

local Notify
do
    local TweenService = game:GetService("TweenService")
    local Players = game:GetService("Players")
    local Fast = TweenInfo.new(0.24, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
    local Colors = { success = Color3.fromRGB(112, 205, 132), error = Color3.fromRGB(235, 104, 104), info = Color3.fromRGB(159, 109, 255) }
    local Gui, Area
    local Stack = {}

    local function EnsureGui()
        if Gui and Gui.Parent then return end
        Gui = Instance.new("ScreenGui")
        Gui.Name = "NobulemLoaderNotifications"
        Gui.IgnoreGuiInset = true
        Gui.ResetOnSpawn = false
        Gui.DisplayOrder = 1000
        local placed = false
        if type(gethui) == "function" then placed = pcall(function() Gui.Parent = gethui() end) and Gui.Parent ~= nil end
        if not placed then placed = pcall(function() Gui.Parent = game:GetService("CoreGui") end) and Gui.Parent ~= nil end
        if not placed then Gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui", 10) end
        Area = Instance.new("Frame")
        Area.BackgroundTransparency = 1
        Area.Position = UDim2.fromOffset(16, 16)
        Area.Size = UDim2.fromOffset(600, 600)
        Area.Parent = Gui
    end

    local function Restack()
        local y = 0
        for index = #Stack, 1, -1 do
            local item = Stack[index]
            TweenService:Create(item.Frame, Fast, { Position = UDim2.fromOffset(0, y) }):Play()
            y += item.Height + 8
        end
    end

    local Icons = {
        success = { { "f", 2, 8.4, 6.2, 2, 45 }, { "f", 5.2, 6.8, 10, 2, -45 } },
        error = { { "f", 1, 1, 14, 14 }, { "h", 7, 3.6, 2, 6 }, { "h", 7, 10.8, 2, 2 } },
        info = { { "f", 1, 1, 14, 14 }, { "h", 7, 6.6, 2, 6 }, { "h", 7, 3.4, 2, 2 } },
    }

    local function Push(text, kind, color, duration)
        EnsureGui()
        local frame = Instance.new("Frame")
        frame.BackgroundColor3 = Color3.fromRGB(16, 16, 18)
        frame.BorderSizePixel = 0
        frame.Size = UDim2.fromOffset(60, 28)
        frame.Position = UDim2.fromOffset(-36, 0)
        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(0, 6)
        corner.Parent = frame
        local stroke = Instance.new("UIStroke")
        stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
        stroke.Color = Color3.fromRGB(44, 42, 52)
        stroke.Parent = frame
        local icon = Instance.new("Frame")
        icon.BackgroundTransparency = 1
        icon.Position = UDim2.fromOffset(8, 7)
        icon.Size = UDim2.fromOffset(14, 14)
        icon.Parent = frame
        local parts = {}
        for _, part in ipairs(Icons[kind] or Icons.info) do
            local piece = Instance.new("Frame")
            piece.BorderSizePixel = 0
            piece.BackgroundColor3 = part[1] == "h" and frame.BackgroundColor3 or color
            piece.Position = UDim2.fromScale(part[2] / 16, part[3] / 16)
            piece.Size = UDim2.fromScale(part[4] / 16, part[5] / 16)
            piece.Rotation = part[6] or 0
            local round = Instance.new("UICorner")
            round.CornerRadius = UDim.new(0.5, 0)
            round.Parent = piece
            piece.Parent = icon
            table.insert(parts, piece)
        end
        local label = Instance.new("TextLabel")
        label.BackgroundTransparency = 1
        label.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
        label.TextSize = 13
        label.TextColor3 = Color3.fromRGB(234, 232, 244)
        label.TextXAlignment = Enum.TextXAlignment.Left
        label.TextYAlignment = Enum.TextYAlignment.Top
        label.TextWrapped = true
        label.Position = UDim2.fromOffset(28, 8)
        label.Size = UDim2.fromOffset(560, 2000)
        label.Text = text
        label.Parent = frame
        local item = { Frame = frame, Height = 28 }
        local function fit()
            local lines = math.max(math.ceil(label.TextBounds.Y), 14)
            local height = math.max(28, lines + 14)
            item.Height = height
            frame.Size = UDim2.fromOffset(math.min(math.ceil(label.TextBounds.X), 560) + 38, height)
            label.Position = UDim2.fromOffset(28, math.floor((height - lines) / 2))
            if table.find(Stack, item) then Restack() end
        end
        label:GetPropertyChangedSignal("TextBounds"):Connect(fit)
        fit()
        frame.Parent = Area
        table.insert(Stack, 1, item)
        Restack()
        task.delay(duration, function()
            local index = table.find(Stack, item)
            if index then table.remove(Stack, index) end
            TweenService:Create(frame, Fast, { Position = UDim2.fromOffset(-36, frame.Position.Y.Offset), BackgroundTransparency = 1 }):Play()
            TweenService:Create(label, Fast, { TextTransparency = 1 }):Play()
            for _, piece in ipairs(parts) do
                TweenService:Create(piece, Fast, { BackgroundTransparency = 1 }):Play()
            end
            TweenService:Create(stroke, Fast, { Transparency = 1 }):Play()
            Restack()
            task.delay(0.3, function()
                frame:Destroy()
                if #Stack == 0 and Gui then
                    Gui:Destroy()
                    Gui, Area = nil, nil
                end
            end)
        end)
    end

    Notify = function(text, kind, duration)
        pcall(Push, tostring(text), kind, Colors[kind] or Colors.info, duration or 6)
    end
end

local function ShowMaintenance(name)
    local TweenService = game:GetService("TweenService")
    local Players = game:GetService("Players")
    local RunService = game:GetService("RunService")
    local RGB, Offset, Dim2 = Color3.fromRGB, UDim2.fromOffset, UDim2.new
    local floor, round = math.floor, math.round
    local FULL = 99
    local okDate, now = pcall(os.date, "*t")
    local christmas = okDate and type(now) == "table" and now.month == 12
    local Theme = christmas and {
        Background = RGB(13, 13, 14), Tab = RGB(9, 9, 10), Outline = RGB(40, 40, 44), Inline = RGB(21, 21, 23),
        Text = RGB(238, 238, 242), InactiveText = RGB(122, 122, 130), Accent = RGB(255, 46, 151), Element = RGB(22, 22, 24),
        Gradient = RGB(170, 170, 176), HoveredElement = RGB(40, 40, 44),
    } or {
        Background = RGB(16, 16, 18), Tab = RGB(12, 11, 14), Outline = RGB(44, 42, 52), Inline = RGB(24, 24, 29),
        Text = RGB(234, 232, 244), InactiveText = RGB(118, 114, 134), Accent = RGB(159, 109, 255), Element = RGB(24, 23, 31),
        Gradient = RGB(166, 164, 175), HoveredElement = RGB(38, 36, 48),
    }
    local Fast = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
    local Smooth = TweenInfo.new(0.24, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
    local W, H = 360, 203

    local function New(class, props, parent)
        local inst = Instance.new(class)
        if inst:IsA("GuiObject") then
            inst.BorderSizePixel = 0
            inst.BackgroundTransparency = 1
        end
        if class == "TextButton" then
            inst.AutoButtonColor = false
            inst.Text = ""
        end
        if class == "TextLabel" then
            inst.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", props.Weight or Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
            inst.TextXAlignment = Enum.TextXAlignment.Left
            inst.TextYAlignment = Enum.TextYAlignment.Top
        end
        for key, value in props do
            if key == "Bg" then
                inst.BackgroundColor3 = value
                inst.BackgroundTransparency = 0
            elseif key == "Radius" then
                local corner = Instance.new("UICorner")
                corner.CornerRadius = value >= FULL and UDim.new(0.5, 0) or UDim.new(0, value)
                corner.Parent = inst
            elseif key == "Border" then
                local stroke = Instance.new("UIStroke")
                stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
                stroke.Color = value
                stroke.Parent = inst
            elseif key ~= "Weight" then
                inst[key] = value
            end
        end
        if parent then inst.Parent = parent end
        return inst
    end

    local function Label(parent, value, x, y, rowH, size, color, weight, align, right)
        return New("TextLabel", {
            Text = string.lower(value), TextColor3 = color, TextSize = size + 1, Weight = weight,
            TextXAlignment = align or Enum.TextXAlignment.Left,
            Position = Offset(x, y + math.ceil((rowH - round(size * 0.7)) / 2 - round(size * 0.16))),
            Size = Dim2(1, -x - (right or 0), 0, rowH),
        }, parent)
    end

    local function Hover(button, base)
        local over = false
        local function paint(color) TweenService:Create(button, Fast, { BackgroundColor3 = color }):Play() end
        button.MouseEnter:Connect(function() over = true paint(Theme.HoveredElement) end)
        button.MouseLeave:Connect(function() over = false paint(base) end)
        button.MouseButton1Down:Connect(function() paint(Theme.Inline) end)
        button.MouseButton1Up:Connect(function() paint(over and Theme.HoveredElement or base) end)
    end

    local gui = New("ScreenGui", { Name = "Blossom", IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = 100000, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
    local placed = false
    if type(gethui) == "function" then placed = pcall(function() gui.Parent = gethui() end) and gui.Parent ~= nil end
    if not placed then placed = pcall(function() gui.Parent = game:GetService("CoreGui") end) and gui.Parent ~= nil end
    if not placed then gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui", 10) end

    local shade = New("TextButton", { Modal = true, BackgroundColor3 = RGB(0, 0, 0), Size = UDim2.fromScale(1, 1) }, gui)
    local holder = New("Frame", { Name = "Window", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = Offset(W, H), ZIndex = 10 }, gui)
    local scale = New("UIScale", {}, holder)
    local function fit()
        local size = gui.AbsoluteSize
        if size.X <= 0 then return 1 end
        return math.clamp(math.min((size.X - 24) / W, (size.Y - 80) / H, 2), 0.5, 2)
    end
    scale.Scale = fit() * 0.97
    local root = New("Frame", { Bg = Theme.Background, Active = true, Size = Dim2(1, 0, 1, 0), Radius = 6, Border = Theme.Outline }, holder)
    pcall(function()
        local shadow = Instance.new("UIShadow")
        shadow.BlurRadius = UDim.new(0, 10)
        shadow.Spread = Offset(0, 0)
        shadow.Transparency = 0.3
        shadow.Color = RGB(0, 0, 0)
        shadow.Parent = root
    end)

    local logo = New("ImageLabel", { Image = "rbxassetid://138831083704120", Position = Offset(12, 9), Size = Offset(26, 26) }, root)
    if christmas then
        pcall(function()
            local path = "nobulem_assets/nobulem-christmas-v1.png"
            if isfile(path) then logo.Image = (getcustomasset or getsynasset)(path) end
        end)
    end
    Label(root, "nobulem.wtf", 46, 0, 44, 16, Theme.Text, Enum.FontWeight.Bold)
    local cross = New("TextButton", { Bg = Theme.Inline, Position = Offset(W - 36, 9), Size = Offset(26, 26), Radius = 5, Border = Theme.Outline }, root)
    for _, angle in { 45, -45 } do
        New("Frame", { Bg = Theme.InactiveText, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = Offset(9, 1), Rotation = angle }, cross)
    end
    Hover(cross, Theme.Inline)
    New("Frame", { Bg = Theme.Outline, Position = Offset(0, 44), Size = Dim2(1, 0, 0, 1) }, root)

    local content = New("Frame", { Bg = Theme.Tab, Position = Offset(0, 45), Size = Dim2(1, 0, 1, -45), Radius = 6 }, root)
    New("Frame", { Bg = Theme.Tab, Size = Dim2(1, 0, 0, 12) }, content)
    local section = New("Frame", { Position = Offset(10, 10), Size = Dim2(1, -20, 1, -20) }, content)
    local icon = New("Frame", { Size = Offset(16, 16) }, section)
    New("Frame", { Bg = Theme.InactiveText, Position = Offset(1, 1), Size = Offset(14, 14), Radius = FULL }, icon)
    New("Frame", { Bg = Theme.Tab, Position = Offset(7, 4), Size = Offset(2, 5), Radius = FULL }, icon)
    New("Frame", { Bg = Theme.Tab, Position = Offset(7, 10), Size = Offset(2, 2), Radius = FULL }, icon)
    Label(section, name, 27, 0, 16, 12, Theme.InactiveText)
    local card = New("Frame", { Bg = Theme.Inline, Position = Offset(1, 25), Size = Dim2(1, -2, 1, -26), Radius = 4, Border = Theme.Outline }, section)
    Label(card, Translate("Under maintenance"), 9, 10, 28, 26, Theme.Accent, Enum.FontWeight.Bold, Enum.TextXAlignment.Center, 9)
    Label(card, Translate("Please don't run older copies until it's back."), 9, 43, 16, 12, Theme.InactiveText, nil, Enum.TextXAlignment.Center, 9)
    local close = New("TextButton", { Bg = Theme.Element, Position = Offset(9, 74), Size = Dim2(1, -18, 0, 26), Radius = 3, Border = Theme.Outline }, card)
    New("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Theme.Gradient) }, close)
    Label(close, Translate("Close"), 6, 0, 26, 13, Theme.Text, nil, Enum.TextXAlignment.Center, 6)
    Hover(close, Theme.Element)

    local snowing
    if christmas then
        local snow = New("Frame", { Name = "Snow", Size = Dim2(1, 0, 1, 0), ClipsDescendants = true, ZIndex = 8 }, root)
        local rng, flakes = Random.new(), {}
        for _ = 1, 24 do
            local size = rng:NextInteger(1, 3)
            table.insert(flakes, {
                Frame = New("Frame", { Bg = Color3.new(1, 1, 1), Size = Offset(size, size), Radius = FULL, ZIndex = 8 }, snow),
                X = rng:NextNumber(), Y = rng:NextNumber(-20, H), Speed = 12 + size * 6, Sway = rng:NextNumber(3, 9), Rate = rng:NextNumber(0.6, 1.6), Phase = rng:NextNumber(0, math.pi * 2),
            })
        end
        for _, flake in flakes do flake.Frame.BackgroundTransparency = 0.35 + rng:NextNumber(0, 0.4) end
        snowing = RunService.RenderStepped:Connect(function(dt)
            for _, flake in flakes do
                flake.Y += flake.Speed * dt
                flake.Phase += flake.Rate * dt
                if flake.Y > H + 6 then flake.X, flake.Y = rng:NextNumber(), -6 end
                flake.Frame.Position = Offset(floor(flake.X * W + math.sin(flake.Phase) * flake.Sway), floor(flake.Y))
            end
        end)
    end
    gui.Destroying:Connect(function() if snowing then snowing:Disconnect() end end)
    gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function() scale.Scale = fit() end)
    close.Activated:Connect(function() gui:Destroy() end)
    cross.Activated:Connect(function() gui:Destroy() end)
    TweenService:Create(shade, Smooth, { BackgroundTransparency = 0.35 }):Play()
    TweenService:Create(scale, Smooth, { Scale = fit() }):Play()
    return gui
end

local LoaderEnv = (type(getgenv) == "function" and getgenv()) or shared

local function FindProvidedKey()
    local function Clean(value)
        if type(value) ~= "string" then return nil end
        local cleaned = value:gsub("%s", "")
        return #cleaned > 0 and cleaned or nil
    end
    local key = Clean(script_key)
    if key then return key end
    for level = 1, 3 do
        local ok, env = pcall(getfenv, level)
        if ok and type(env) == "table" then
            local okKey, value = pcall(function() return env.script_key end)
            key = okKey and Clean(value)
            if key then return key end
        end
    end
    return Clean(LoaderEnv.script_key)
        or Clean(_G and _G.script_key)
        or Clean(type(shared) == "table" and shared.script_key or nil)
end

local ProvidedScriptKey = FindProvidedKey()
local previousStart = LoaderEnv.nobulem_loader_started
if type(previousStart) == "number" and os.clock() - previousStart < 15 then
    return
end
LoaderEnv.nobulem_loader_started = os.clock()


local LuarmorScriptIds = {
    WarTycoon = "450d986ceeb9678f3455712371a99053",
    BloxFruits = "443bb156072c62a1b2f84b7b353547bb",
    Wanted = "b59527dfe5520d0cd523a37e7ddf2b47",
    BloxFruitsWanted = "185ed36aa2d9c5e6e7e910f805761af8",
    UrbanReload = "40c127c6813852ae8c544277c726345d",
    ProjectSlayers = "87e8b11127b9704a640347ccd6c6c033",
    Hypershot = "df41b2339aac3a6c2e5b10079fd0a0f7",
    AnimeAdventuresShinobiOrigins = "0b56692bb50ccec6b0163d71bfb7dcb2",
    HypershotRivals = "8b838f74ee38005fcef5ecec8aea09e8",
    AOTR = "a63c0c5667d3bff2e6b5416d51e03769",
    AOTRCalamity = "da01dec9cac401326760fe98ae018f7c",
    ABizarreRun = "1beffe3e89f9490b79c1f8d37520d1ee",
    EleonsABizarreRun = "28b33ccfb135112b030c0ff27e07bc50",
    UrbanReloadPhantomForces = "d04464072cea6785328c3a54b72998ee",
    Nights99 = "5f6e43e55f49da0e5488283804c5e97b",
    BloxNG = "fd3ae3fc30a4b504a9e4fd003e680638",
    VoxSeas = "c6babdd7e383c3a8c682860d0949f378",
    DandysWorld = "644062c908b8938baeed4b4475e244e5",
    RagdollSoccer = "f1b0ee66f27e3a388688c3f069ded352",
    Fisch = "87217dca71aa4ee51f5f977113815ac6",
    BeeSwarm = "548c8e94838fad97c4350e3a4eb112e3",
    BeeSwarmAnimePixelLegends = "7643ef7b971919576fa4a5cdf578110c",
    RestaurantTycoon3BarberEmpire = "97e975ce4e83110947ebf4c59b916a38",
    MM2AdoptMe = "d1abdbcebb05df0469ab9182365a85a5",
    SnipeForAnimals = "bb3ec6a7fc67589734b5e3042a2bd688",
    RenpoSnipeForAnimals = "c06486184415460d74ad8b96e6f748c2",
    BloxNGJailbird = "20d788d4aa0c65de6bb753ac91ec9645",
    MurderersVsSheriffsRagdollSoccer = "9bd2951bfda55427d054c59520c76a78",
    DrivingEmpireRobRaidDandysWorld = "ba0b568629b4297916d3342141c41be4",
    LinkStartVoxSeas = "400dd19aff8c647a5464a71e5857c6ea",
    FearlessContract99Nights = "c159009cb01859336275b5cd6017ffc1",
}
local LuarmorAdUrls = {
    Linkvertise = "https://ads.luarmor.net/get_key?for=Linkvertise-WNOSNrUbmMHZ",
    LootLabs = "https://ads.luarmor.net/get_key?for=Lootlabs-uWczMBbSTANN",
    Linkvertise24h = "https://ads.luarmor.net/get_key?for=Linkvertise_2-KLYIoYnluHnT",
}

for name, id in pairs(getgenv().NobulemLuarmorScriptIds or {}) do LuarmorScriptIds[name] = id end
for name, url in pairs(getgenv().NobulemLuarmorAdUrls or {}) do LuarmorAdUrls[name] = url end

local AnimeAdventuresShinobiOriginsScriptId = LuarmorScriptIds.AnimeAdventuresShinobiOrigins or ""
local BloxFruitsWantedScriptId = LuarmorScriptIds.BloxFruitsWanted or ""
local HypershotRivalsScriptId = LuarmorScriptIds.HypershotRivals or ""
local EleonsABizarreRunScriptId = LuarmorScriptIds.EleonsABizarreRun or ""
local UrbanReloadPhantomForcesScriptId = LuarmorScriptIds.UrbanReloadPhantomForces or ""
local RestaurantTycoon3BarberEmpireScriptId = LuarmorScriptIds.RestaurantTycoon3BarberEmpire or ""
local MM2AdoptMeScriptId = LuarmorScriptIds.MM2AdoptMe or ""
local RenpoSnipeForAnimalsScriptId = LuarmorScriptIds.RenpoSnipeForAnimals or ""
local BeeSwarmAnimePixelLegendsScriptId = LuarmorScriptIds.BeeSwarmAnimePixelLegends or LuarmorScriptIds.BeeSwarm or ""
local BloxNGJailbirdScriptId = LuarmorScriptIds.BloxNGJailbird or ""
local DrivingEmpireRobRaidDandysWorldScriptId = LuarmorScriptIds.DrivingEmpireRobRaidDandysWorld or ""
local LinkStartVoxSeasScriptId = LuarmorScriptIds.LinkStartVoxSeas or ""
local MurderersVsSheriffsRagdollSoccerScriptId = LuarmorScriptIds.MurderersVsSheriffsRagdollSoccer or ""
local AOTRCalamityScriptId = LuarmorScriptIds.AOTRCalamity or LuarmorScriptIds.AOTR or ""
local FearlessContract99NightsScriptId = LuarmorScriptIds.FearlessContract99Nights or ""

local Games = {
    {
        PlaceIds        = { 126053292546368 },
        SubplaceRoots   = { 126053292546368 },
        UniverseId      = 10768266283,
        GameName        = "Fearless Contract",
        SaveFile        = "nobulem_key.txt",
        LuarmorScriptId = FearlessContract99NightsScriptId,
        GetKeyUrl       = LuarmorAdUrls.FearlessContract99Nights or LuarmorAdUrls.Default or "",
    },
    {
        PlaceIds        = { 83784149502814 },
        SubplaceRoots   = { 83784149502814 },
        UniverseId      = 10770604649,
        GameName        = "BloxNG",
        SaveFile        = "nobulem_key.txt",
        LuarmorScriptId = BloxNGJailbirdScriptId ~= "" and BloxNGJailbirdScriptId or LuarmorScriptIds.BloxNG or "",
        GetKeyUrl       = LuarmorAdUrls.BloxNG or LuarmorAdUrls.Default or "",
    },
    {
        PlaceIds        = { 14772802900, 14939963714 },
        SubplaceRoots   = { 14772802900 },
        UniverseId      = 5091490171,
        GameName        = "Jailbird",
        SaveFile        = "nobulem_key.txt",
        LuarmorScriptId = BloxNGJailbirdScriptId,
        GetKeyUrl       = LuarmorAdUrls.Jailbird or LuarmorAdUrls.Default or "",
    },
    {
        PlaceIds        = { 79546208627805, 126371807511901, 126509999114328 },
        SubplaceRoots   = { 79546208627805 },
        UniverseId      = 7326934954,
        GameName        = "99 Nights in the Forest",
        SaveFile        = "nobulem_key.txt",
        LuarmorScriptId = FearlessContract99NightsScriptId ~= "" and FearlessContract99NightsScriptId or LuarmorScriptIds.Nights99 or "",
        GetKeyUrl       = LuarmorAdUrls.Nights99 or LuarmorAdUrls.Default or "",
    },
    {
        PlaceIds        = {
            13379208636, 13379349730, 13904207646, 14012874501, 14638336319, 14916516914, 14932214603,
            15030367419, 15220308770, 15374465998, 15824912319, 17688739434, 112374853034490, 126678335159530,
        },
        SubplaceRoots   = { 13379208636 },
        UniverseId      = 4658598196,
        GameName        = "Attack on Titan Revolution",
        SaveFile        = "nobulem_key.txt",
        LuarmorScriptId = AOTRCalamityScriptId,
        GetKeyUrl       = LuarmorAdUrls.AOTR or LuarmorAdUrls.Default or "",
    },
    {
        PlaceIds        = { 92364864530407, 113191753203169 },
        SubplaceRoots   = { 92364864530407 },
        UniverseId      = 10771959469,
        GameName        = "Calamity",
        SaveFile        = "nobulem_key.txt",
        LuarmorScriptId = AOTRCalamityScriptId,
        GetKeyUrl       = LuarmorAdUrls.Calamity or LuarmorAdUrls.Default or "",
    },
    {
        PlaceIds        = { 4639625707, 6856061811, 17267897726, 18161998932, 116355587227251 },
        UniverseId      = 1526814825,
        GameName        = "War Tycoon",
        SaveFile        = "nobulem_key.txt",
        LuarmorScriptId = LuarmorScriptIds.WarTycoon or "",
        GetKeyUrl       = LuarmorAdUrls.WarTycoon or LuarmorAdUrls.Default or "",
    },
    {
        PlaceIds        = { 2753915549, 4442272183, 7449423635 },
        SubplaceRoots   = { 2753915549 },
        UniverseId      = 994732206,
        GameName        = "Blox Fruits",
        SaveFile        = "nobulem_key.txt",
        LuarmorScriptId = BloxFruitsWantedScriptId ~= "" and BloxFruitsWantedScriptId or LuarmorScriptIds.BloxFruits or "",
        GetKeyUrl       = LuarmorAdUrls.BloxFruitsWanted or LuarmorAdUrls.BloxFruits or LuarmorAdUrls.Default or "",
    },
    {
        PlaceIds        = { 14438406081 },
        UniverseId      = 4987856151,
        GameName        = "Wanted",
        SaveFile        = "nobulem_key.txt",
        LuarmorScriptId = BloxFruitsWantedScriptId ~= "" and BloxFruitsWantedScriptId or LuarmorScriptIds.Wanted or "",
        GetKeyUrl       = LuarmorAdUrls.BloxFruitsWanted or LuarmorAdUrls.Wanted or LuarmorAdUrls.Default or "",
    },
    {
        PlaceIds        = { 84448037861644 },
        UniverseId      = 10769552054,
        GameName        = "Urban Reload",
        SaveFile        = "nobulem_key.txt",
        LuarmorScriptId = UrbanReloadPhantomForcesScriptId ~= "" and UrbanReloadPhantomForcesScriptId or LuarmorScriptIds.UrbanReload or "",
        GetKeyUrl       = LuarmorAdUrls.UrbanReloadPhantomForces or LuarmorAdUrls.UrbanReload or LuarmorAdUrls.Default or "",
    },
    {
        PlaceIds        = { 292439477 },
        UniverseId      = 113491250,
        GameName        = "Phantom Forces",
        SaveFile        = "nobulem_key.txt",
        LuarmorScriptId = UrbanReloadPhantomForcesScriptId,
        GetKeyUrl       = LuarmorAdUrls.UrbanReloadPhantomForces or LuarmorAdUrls.PhantomForces or LuarmorAdUrls.Default or "",
    },
    {
        PlaceIds        = { 8304191830, 8349889591, 10098525303, 14229762361, 14229839966, 14918509670 },
        SubplaceRoots   = { 8304191830 },
        UniverseId      = 3183403065,
        GameName        = "Anime Adventures",
        SaveFile        = "nobulem_key.txt",
        LuarmorScriptId = AnimeAdventuresShinobiOriginsScriptId,
        GetKeyUrl       = LuarmorAdUrls.AnimeAdventuresShinobiOrigins or LuarmorAdUrls.AnimeAdventures or LuarmorAdUrls.Default or "",
    },
    {
        PlaceIds        = { 134359460940511 },
        UniverseId      = 10773435967,
        GameName        = "Shinobi Origins",
        SaveFile        = "nobulem_key.txt",
        LuarmorScriptId = AnimeAdventuresShinobiOriginsScriptId,
        GetKeyUrl       = LuarmorAdUrls.AnimeAdventuresShinobiOrigins or LuarmorAdUrls.ShinobiOrigins or LuarmorAdUrls.Default or "",
    },
    {
        PlaceIds        = {
            136406881576517, 13883059853, 11468075017, 5956785391, 9627847912, 75556147183481,
            16205713724, 17047024836, 109676363279588, 130395143593224, 76545296926496,
        },
        UniverseId      = 5595353122,
        GameName        = "Project Slayers 2",
        SaveFile        = "nobulem_key.txt",
        LuarmorScriptId = LuarmorScriptIds.ProjectSlayers or "",
        GetKeyUrl       = LuarmorAdUrls.ProjectSlayers or LuarmorAdUrls.Default or "",
    },
    {
        PlaceIds        = {
            86696142930150, 100040622766961, 108428559529058, 17516596118, 92980558919575, 97804379417079,
            105357751512007, 110169684430399, 122181485177067, 128220027114734, 131008473296170, 134474332601640,
        },
        UniverseId      = 5995470825,
        GameName        = "Hypershot",
        SaveFile        = "nobulem_key.txt",
        LuarmorScriptId = HypershotRivalsScriptId ~= "" and HypershotRivalsScriptId or LuarmorScriptIds.Hypershot or "",
        GetKeyUrl       = LuarmorAdUrls.HypershotRivals or LuarmorAdUrls.Hypershot or LuarmorAdUrls.Default or "",
    },
    {
        PlaceIds        = { 17625359962, 18126510175, 71874690745115, 117398147513099, 129604661913557, 133215910299950 },
        UniverseId      = 6035872082,
        GameName        = "Rivals",
        SaveFile        = "nobulem_key.txt",
        LuarmorScriptId = HypershotRivalsScriptId,
        GetKeyUrl       = LuarmorAdUrls.HypershotRivals or LuarmorAdUrls.Rivals or LuarmorAdUrls.Default or "",
    },
    {
        PlaceIds        = { 108055619068945 },
        UniverseId      = 9867225552,
        GameName        = "A Bizarre Run",
        SaveFile        = "nobulem_key.txt",
        LuarmorScriptId = EleonsABizarreRunScriptId ~= "" and EleonsABizarreRunScriptId or LuarmorScriptIds.ABizarreRun or "",
        GetKeyUrl       = LuarmorAdUrls.ABizarreRun or LuarmorAdUrls.Default or "",
    },
    {
        PlaceIds        = { 135338626509366, 128481325622882 },
        UniverseId      = 10066492989,
        GameName        = "Eleons",
        SaveFile        = "nobulem_key.txt",
        LuarmorScriptId = EleonsABizarreRunScriptId,
        GetKeyUrl       = LuarmorAdUrls.Eleons or LuarmorAdUrls.Default or "",
    },
    {
        PlaceIds        = { 104067066727140 },
        SubplaceRoots   = { 104067066727140 },
        UniverseId      = 7174773198,
        GameName        = "Vox Seas",
        SaveFile        = "nobulem_key.txt",
        LuarmorScriptId = LinkStartVoxSeasScriptId ~= "" and LinkStartVoxSeasScriptId or LuarmorScriptIds.VoxSeas or "",
        GetKeyUrl       = LuarmorAdUrls.VoxSeas or LuarmorAdUrls.Default or "",
    },
    {
        PlaceIds        = { 16116270224, 16552821455 },
        SubplaceRoots   = { 16116270224 },
        UniverseId      = 5569032992,
        GameName        = "Dandy's World",
        SaveFile        = "nobulem_key.txt",
        LuarmorScriptId = DrivingEmpireRobRaidDandysWorldScriptId ~= "" and DrivingEmpireRobRaidDandysWorldScriptId or LuarmorScriptIds.DandysWorld or "",
        GetKeyUrl       = LuarmorAdUrls.DandysWorld or LuarmorAdUrls.Default or "",
    },
    {
        PlaceIds        = { 106931373443671, 76989843787467, 134415766792804 },
        SubplaceRoots   = { 106931373443671 },
        UniverseId      = 10770730129,
        GameName        = "Ragdoll Soccer",
        PlaceNames      = {
            [76989843787467]  = "Ragdoll Soccer (8v8)",
            [134415766792804] = "Ragdoll Soccer (Private Servers)",
        },
        SaveFile        = "nobulem_key.txt",
        LuarmorScriptId = MurderersVsSheriffsRagdollSoccerScriptId ~= "" and MurderersVsSheriffsRagdollSoccerScriptId or LuarmorScriptIds.RagdollSoccer or "",
        GetKeyUrl       = LuarmorAdUrls.RagdollSoccer or LuarmorAdUrls.Default or "",
    },
    {
        PlaceIds        = { 135856908115931, 124848751642883, 92876937625630 },
        SubplaceRoots   = { 135856908115931 },
        UniverseId      = 7219654364,
        GameName        = "Murderers VS Sheriffs",
        SaveFile        = "nobulem_key.txt",
        LuarmorScriptId = MurderersVsSheriffsRagdollSoccerScriptId,
        GetKeyUrl       = LuarmorAdUrls.MurderersVsSheriffs or LuarmorAdUrls.Default or "",
    },
    {
        PlaceIds        = { 126607615038559, 79696697291467, 95274786237968, 79592993776638, 111863299469979 },
        UniverseId      = 10773025436,
        GameName        = "Link Start",
        SaveFile        = "nobulem_key.txt",
        LuarmorScriptId = LinkStartVoxSeasScriptId,
        GetKeyUrl       = LuarmorAdUrls.LinkStart or LuarmorAdUrls.Default or "",
    },
    {
        PlaceIds        = { 3351674303, 5918142776, 12633767856, 71775212858107, 99421106727783, 126851911577827 },
        SubplaceRoots   = { 3351674303 },
        UniverseId      = 1202096104,
        GameName        = "Driving Empire",
        SaveFile        = "nobulem_key.txt",
        LuarmorScriptId = DrivingEmpireRobRaidDandysWorldScriptId,
        GetKeyUrl       = LuarmorAdUrls.DrivingEmpire or LuarmorAdUrls.Default or "",
    },
    {
        PlaceIds        = { 79696372128307, 102410986889999, 87822890065772 },
        UniverseId      = 10778606050,
        GameName        = "Rob Raid",
        PlaceNames      = {
            [79696372128307]  = "Rob Raid (Bay Shores)",
            [102410986889999] = "Rob Raid (Dustys)",
            [87822890065772]  = "Rob Raid (JAIL)",
        },
        SaveFile        = "nobulem_key.txt",
        LuarmorScriptId = DrivingEmpireRobRaidDandysWorldScriptId,
        GetKeyUrl       = LuarmorAdUrls.RobRaid or LuarmorAdUrls.Default or "",
    },
    {
        PlaceIds        = {
            16732694052, 17800150007, 70451556031302, 72907489978215, 85537329004957,
            99519129453387, 105044186406168, 106011698424775, 112780263016678, 131716211654599,
        },
        SubplaceRoots   = { 16732694052 },
        UniverseId      = 5750914919,
        GameName        = "Fisch",
        PlaceNames      = {
            [72907489978215]  = "Fisch (Second Sea)",
            [70451556031302]  = "Fisch (Deep Sea)",
            [106011698424775] = "Fisch (Deep Sea)",
            [85537329004957]  = "Fisch (Back In Time)",
            [99519129453387]  = "Fisch (Trade Plaza)",
            [112780263016678] = "Fisch (AFK Mine)",
        },
        SaveFile        = "nobulem_key.txt",
        LuarmorScriptId = LuarmorScriptIds.Fisch or "",
        GetKeyUrl       = LuarmorAdUrls.Fisch or LuarmorAdUrls.Default or "",
    },
    {
        PlaceIds        = { 1537690962, 15579077077, 17579225831, 17579226768, 137594107439804 },
        SubplaceRoots   = { 1537690962 },
        UniverseId      = 601130232,
        GameName        = "Bee Swarm Simulator",
        PlaceNames      = {
            [15579077077]     = "Bee Swarm Simulator (Hive Hub)",
            [17579225831]     = "Bee Swarm Simulator (Retro Swarm Challenge)",
            [17579226768]     = "Bee Swarm Simulator (Retro Swarm Lobby)",
            [137594107439804] = "Bee Swarm Simulator (Test Place)",
        },
        SaveFile        = "nobulem_key.txt",
        LuarmorScriptId = BeeSwarmAnimePixelLegendsScriptId,
        GetKeyUrl       = LuarmorAdUrls.BeeSwarm or LuarmorAdUrls.Default or "",
    },
    {
        PlaceIds        = { 127888232241302 },
        SubplaceRoots   = { 127888232241302 },
        UniverseId      = 10774764208,
        GameName        = "Anime Pixel Legends",
        SaveFile        = "nobulem_key.txt",
        LuarmorScriptId = BeeSwarmAnimePixelLegendsScriptId,
        GetKeyUrl       = LuarmorAdUrls.AnimePixelLegends or LuarmorAdUrls.Default or "",
    },
    {
        PlaceIds        = { 127962920034579 },
        SubplaceRoots   = { 127962920034579 },
        UniverseId      = 10781882949,
        GameName        = "The Bleak",
        SaveFile        = "nobulem_key.txt",
        LuarmorScriptId = BeeSwarmAnimePixelLegendsScriptId,
        GetKeyUrl       = LuarmorAdUrls.TheBleak or LuarmorAdUrls.Default or "",
    },
    {
        PlaceIds        = { 119048529960596, 99889627739043 },
        SubplaceRoots   = { 119048529960596 },
        UniverseId      = 7094518649,
        GameName        = "Restaurant Tycoon 3",
        PlaceNames      = {
            [99889627739043] = "Restaurant Tycoon 3 (Testing World)",
        },
        SaveFile        = "nobulem_key.txt",
        LuarmorScriptId = RestaurantTycoon3BarberEmpireScriptId,
        GetKeyUrl       = LuarmorAdUrls.RestaurantTycoon3BarberEmpire or LuarmorAdUrls.RestaurantTycoon3 or LuarmorAdUrls.Default or "",
    },
    {
        PlaceIds        = { 129516203408961 },
        SubplaceRoots   = { 129516203408961 },
        UniverseId      = 10773971368,
        GameName        = "Barber Empire",
        SaveFile        = "nobulem_key.txt",
        LuarmorScriptId = RestaurantTycoon3BarberEmpireScriptId,
        GetKeyUrl       = LuarmorAdUrls.RestaurantTycoon3BarberEmpire or LuarmorAdUrls.BarberEmpire or LuarmorAdUrls.Default or "",
    },
    {
        PlaceIds        = { 142823291 },
        SubplaceRoots   = { 142823291 },
        UniverseId      = 66654135,
        GameName        = "Murder Mystery 2",
        SaveFile        = "nobulem_key.txt",
        LuarmorScriptId = MM2AdoptMeScriptId,
        GetKeyUrl       = LuarmorAdUrls.MM2AdoptMe or LuarmorAdUrls.MM2 or LuarmorAdUrls.Default or "",
    },
    {
        PlaceIds        = { 920587237 },
        SubplaceRoots   = { 920587237 },
        UniverseId      = 383310974,
        GameName        = "Adopt Me!",
        SaveFile        = "nobulem_key.txt",
        LuarmorScriptId = MM2AdoptMeScriptId,
        GetKeyUrl       = LuarmorAdUrls.MM2AdoptMe or LuarmorAdUrls.AdoptMe or LuarmorAdUrls.Default or "",
    },
    {
        PlaceIds        = { 125149437999491 },
        SubplaceRoots   = { 125149437999491 },
        UniverseId      = 10775229467,
        GameName        = "RoSiege",
        SaveFile        = "nobulem_key.txt",
        LuarmorScriptId = MM2AdoptMeScriptId,
        GetKeyUrl       = LuarmorAdUrls.MM2AdoptMe or LuarmorAdUrls.RoSiege or LuarmorAdUrls.Default or "",
    },
    {
        PlaceIds        = { 134649509355224 },
        SubplaceRoots   = { 134649509355224 },
        UniverseId      = 10776692342,
        GameName        = "Snipe For Animals",
        SaveFile        = "nobulem_key.txt",
        LuarmorScriptId = RenpoSnipeForAnimalsScriptId,
        GetKeyUrl       = LuarmorAdUrls.RenpoSnipeForAnimals or LuarmorAdUrls.SnipeForAnimals or LuarmorAdUrls.Default or "",
    },
    {
        PlaceIds        = { 128197406771552, 135410338240390 },
        SubplaceRoots   = { 128197406771552 },
        UniverseId      = 10712893823,
        GameName        = "RENPO",
        PlaceNames      = {
            [135410338240390] = "RENPO (Run)",
        },
        SaveFile        = "nobulem_key.txt",
        LuarmorScriptId = RenpoSnipeForAnimalsScriptId,
        GetKeyUrl       = LuarmorAdUrls.RenpoSnipeForAnimals or LuarmorAdUrls.Renpo or LuarmorAdUrls.Default or "",
    },
}

local HttpService = game:GetService("HttpService")

local function FetchSubplaceIds(rootPlaceId)
    local okU, uniBody = pcall(function()
        return game:HttpGet(("https://apis.roblox.com/universes/v1/places/%d/universe"):format(rootPlaceId))
    end)
    if not okU then return {} end
    local okD, uniData = pcall(function() return HttpService:JSONDecode(uniBody) end)
    if not okD or type(uniData) ~= "table" or not uniData.universeId then return {} end

    local ids = {}
    local cursor = nil
    repeat
        local url = ("https://develop.roblox.com/v1/universes/%d/places?sortOrder=Asc&limit=100"):format(uniData.universeId)
        if cursor then url = url .. "&cursor=" .. cursor end
        local okP, body = pcall(function() return game:HttpGet(url) end)
        if not okP then break end
        local okJ, decoded = pcall(function() return HttpService:JSONDecode(body) end)
        if not okJ or type(decoded) ~= "table" then break end
        for _, place in ipairs(decoded.data or {}) do
            table.insert(ids, place.id)
        end
        cursor = decoded.nextPageCursor
    until not cursor or cursor == ""
    return ids
end

local SubplaceCache = {}

local function ResolveGame(placeId)
    for _, entry in ipairs(Games) do
        if placeId == game.PlaceId and entry.UniverseId and entry.UniverseId == game.GameId then
            return entry
        end
        for _, id in ipairs(entry.PlaceIds) do
            if id == placeId then return entry end
        end
    end
    for _, entry in ipairs(Games) do
        local roots = entry.SubplaceRoots or { entry.PlaceIds[1] }
        for _, rootId in ipairs(roots) do
            if rootId then
                if not SubplaceCache[rootId] then
                    SubplaceCache[rootId] = FetchSubplaceIds(rootId)
                end
                for _, id in ipairs(SubplaceCache[rootId]) do
                    if id == placeId then return entry end
                end
            end
        end
    end
    return nil
end

local cfg = ResolveGame(game.PlaceId)
if not cfg then
    Notify(Translate("nobulem.wtf doesn't support this game yet."), "error", 10)
    getgenv().nobulem_loader_started = nil
    return
end

local ResolvedName = (cfg.PlaceNames and cfg.PlaceNames[game.PlaceId]) or cfg.GameName

if cfg.Maintenance then
    Notify(Translate("{0} is under maintenance. Try again later.", ResolvedName), "error", 20)
    local previous = LoaderEnv.nobulem_maintenance_gui
    if typeof(previous) == "Instance" then pcall(function() previous:Destroy() end) end
    local shown, gui = pcall(ShowMaintenance, ResolvedName)
    LoaderEnv.nobulem_maintenance_gui = shown and gui or nil
    LoaderEnv.nobulem_loader_started = nil
    return
end

if cfg.LobbyPlaceIds and table.find(cfg.LobbyPlaceIds, game.PlaceId) then
    Notify(Translate("You're in the lobby. Join a game, then execute again."), "info", 10)
    getgenv().nobulem_loader_started = nil
    return
end

local scriptId = LuarmorScriptIds[game.PlaceId] or cfg.LuarmorScriptId
if type(scriptId) ~= "string" or #scriptId ~= 32 or not scriptId:match("^[0-9a-fA-F]+$") then
    Notify(Translate("{0} isn't set up on Luarmor yet.", ResolvedName), "error", 10)
    getgenv().nobulem_loader_started = nil
    return
end

if cfg.Discontinued then
    Notify(Translate("{0} is discontinued for now. Try again later.", ResolvedName), "error", 10)
    getgenv().nobulem_loader_started = nil
    return
end

getgenv().NobulemLoaderConfig = {
    PlaceId         = game.PlaceId,
    GameName        = ResolvedName,
    SaveFile        = cfg.SaveFile,
    LuarmorScriptId = scriptId,
    ScriptKey       = ProvidedScriptKey,
    GetKeyUrl       = cfg.GetKeyUrl,
    LinkvertiseUrl  = LuarmorAdUrls.Linkvertise,
    Linkvertise12hUrl = LuarmorAdUrls.Linkvertise12h or LuarmorAdUrls.Linkvertise,
    Linkvertise24hUrl = LuarmorAdUrls.Linkvertise24h,
    LootLabsUrl     = LuarmorAdUrls.LootLabs,
}

-- The key UI is bundled to keep validation and notification events on the same revision.
-- Emplic/nobulem-v3 · 884be2f9d · original key verification and SDK calls retained.
local displayOK, display = pcall(newStatusPanel, LoaderEnv, Notify)
local function RecordStatus(phase, expiry)
    if displayOK then pcall(display, phase, expiry) end
end
local DisplayNotice = Notify
local function OpenBundledKeyWindow(...)
repeat task.wait() until game:IsLoaded()

local PassedLoaderConfig = ...
local LoaderConfig =
    (type(PassedLoaderConfig) == "table" and PassedLoaderConfig)
    or (getgenv and getgenv().NobulemLoaderConfig)
    or (_G and _G.NobulemLoaderConfig)
    or (type(shared) == "table" and shared.NobulemLoaderConfig)
    or {}

local cloneref = cloneref or function(instance) return instance end
local function Service(name)
    local service = game:GetService(name)
    local ok, ref = pcall(cloneref, service)
    return ok and ref or service
end

local CoreGui = Service("CoreGui")
local HttpService = Service("HttpService")
local Players = Service("Players")
local TweenService = Service("TweenService")
local UserInputService = Service("UserInputService")
local RunService = Service("RunService")

local getgenv = getgenv or function() return shared end
local setclipboard = setclipboard or toclipboard or (syn and syn.write_clipboard) or nil
local protectgui = protectgui or (syn and syn.protect_gui) or function() end
local gethui = gethui or function() return CoreGui end

local LocalPlayer = Players.LocalPlayer or Players.PlayerAdded:Wait()
local IsMobile = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local PreviewMode = LoaderConfig.Preview == true
local IsPhone = UserInputService.TouchEnabled and not UserInputService.MouseEnabled

local GameName = tostring(LoaderConfig.GameName or "this game")
local RawScriptId = LoaderConfig.LuarmorScriptId and tostring(LoaderConfig.LuarmorScriptId) or ""

local InvalidScriptId = not PreviewMode and (#RawScriptId ~= 32 or not RawScriptId:match("^[0-9a-fA-F]+$"))

local config = {
    Title = "nobulem.wtf",
    Folder = "nobulem",
    KeyFile = "key.txt",
    LegacyFile = LoaderConfig.SaveFile or "nobulem_key.txt",
    LuarmorScriptId = RawScriptId,
    LuarmorSdkUrl = "https://sdkapi-public.luarmor.net/library.lua",
    Links = {
        [12] = {
            { Name = "Linkvertise", Url = LoaderConfig.Linkvertise12hUrl or LoaderConfig.LinkvertiseUrl or LoaderConfig.GetKeyUrl
                or "https://ads.luarmor.net/get_key?for=Linkvertise-WNOSNrUbmMHZ" },
            { Name = "Lootlabs", Url = (type(LoaderConfig.LootLabsUrl) == "string" and LoaderConfig.LootLabsUrl ~= "" and LoaderConfig.LootLabsUrl)
                or "https://ads.luarmor.net/get_key?for=Lootlabs-uWczMBbSTANN" },
        },
        [24] = {
            { Name = "Linkvertise", Url = LoaderConfig.Linkvertise24hUrl
                or "https://ads.luarmor.net/get_key?for=Linkvertise_2-KLYIoYnluHnT" },
        },
    },
    Logo = "rbxassetid://138831083704120",
    DiscordInvite = "https://discord.gg/mugcSRnpuG",
    BuyUrl = "https://nobulem.com/pricing/",
    ExecutorsUrl = "https://nobulem.com/executors",
    UnsupportedExecutors = { "solara", "velocity", "xeno", "yub", "jjsploit", "wrd", "wearedevs" },
    MalwareExecutors = { "jjsploit", "wrd", "wearedevs" },
    LifetimePrice = "$19.99",
    MonthlyPrice = "$9.99",
    Sale = { Code = "XMAS", Label = "-10%", Ends = 1798459200, LifetimePrice = "$17.99", MonthlyPrice = "$8.99" },
    MinutesPerCheckpoint = 3,
    PreloadNudgeSeconds = 3.5,
    UpsellSeconds = 8,
    LifetimeThreshold = 3 * 86400,
    ShowPremiumPopup = LoaderConfig.ShowPremiumPopup ~= false,
}

local Sale = os.time() < config.Sale.Ends and config.Sale or nil
if Sale then
    Sale.OldPrice = config.LifetimePrice
    config.LifetimePrice, config.MonthlyPrice = Sale.LifetimePrice, Sale.MonthlyPrice
end

local IsChristmas = (function()
    local ok, now = pcall(os.date, "*t")
    return ok and type(now) == "table" and now.month == 12
end)()
local CHRISTMAS_LOGO_URL = "https://raw.githubusercontent.com/Emplic/nobulem-v3/main/assets/nobulem-christmas.png"
local CHRISTMAS_LOGO_FILE = "nobulem_assets/nobulem-christmas-v1.png"
local ChristmasLogoAsset

local function LoadChristmasLogo(onReady)
    if not IsChristmas then return nil end
    if ChristmasLogoAsset then return ChristmasLogoAsset end
    local loader = getcustomasset or getsynasset
    if typeof(loader) ~= "function" or typeof(isfile) ~= "function" or typeof(writefile) ~= "function" then return nil end
    local function asset()
        local ok, id = pcall(loader, CHRISTMAS_LOGO_FILE)
        ChristmasLogoAsset = ok and type(id) == "string" and id ~= "" and id or nil
        return ChristmasLogoAsset
    end
    local ok, cached = pcall(isfile, CHRISTMAS_LOGO_FILE)
    if ok and cached then return asset() end
    local save = writefile
    task.spawn(function()
        local fetched, body = pcall(function() return game:HttpGet(CHRISTMAS_LOGO_URL) end)
        if not fetched or type(body) ~= "string" or string.sub(body, 2, 4) ~= "PNG" then return end
        pcall(function()
            if typeof(isfolder) == "function" and typeof(makefolder) == "function" and not isfolder("nobulem_assets") then makefolder("nobulem_assets") end
        end)
        if not pcall(save, CHRISTMAS_LOGO_FILE, body) then return end
        if asset() and onReady then onReady(ChristmasLogoAsset) end
    end)
    return nil
end

local writefile = not PreviewMode and writefile or nil
local delfile = not PreviewMode and delfile or nil

local function EnsureFolder()
    if not (isfolder and makefolder) then return false end
    if isfolder(config.Folder) then return true end
    return (pcall(makefolder, config.Folder))
end

local function KeyPath()
    return config.Folder .. "/" .. config.KeyFile
end

local function StatsPath()
    return config.Folder .. "/usage.json"
end

local function ReadText(path)
    if not (isfile and readfile) then return nil end
    local okExists, exists = pcall(isfile, path)
    if not okExists or not exists then return nil end
    local ok, data = pcall(readfile, path)
    if ok and type(data) == "string" then return data end
    return nil
end

local function IsSilent()
    if PreviewMode and LoaderConfig.PreviewSilent ~= nil then return LoaderConfig.PreviewSilent == true end
    if writefile or PreviewMode then return ReadText(config.Folder .. "/silent.txt") == "1" end
    return getgenv().NobulemSilentExecute == true
end

local Lang = {
    File = config.Folder .. "/language.json",
    Url = "https://raw.githubusercontent.com/Emplic/nobulem-v3/main/assets/lang/key-",
    Code = "en", Auto = true, Words = {}, Bound = {},
    List = {
        { "en", "English" }, { "es", "Español" }, { "pt-BR", "Português" }, { "fr", "Français" }, { "de", "Deutsch" }, { "it", "Italiano" },
        { "nl", "Nederlands" }, { "pl", "Polski" }, { "ru", "Русский" }, { "uk", "Українська" }, { "tr", "Türkçe" }, { "ar", "العربية" },
        { "id", "Indonesia" }, { "ms", "Melayu" }, { "vi", "Tiếng Việt" }, { "th", "ไทย" }, { "tl", "Filipino" }, { "ja", "日本語" },
        { "ko", "한국어" }, { "zh-CN", "简体中文" }, { "zh-TW", "繁體中文" }, { "hi", "हिन्दी" }, { "ro", "Română" }, { "cs", "Čeština" },
        { "hu", "Magyar" }, { "sv", "Svenska" },
    },
}

local function L(template, ...)
    return { Template = template, Args = { ... } }
end

function Lang.Render(value)
    if type(value) ~= "table" then return tostring(value) end
    local template = Lang.Auto and Lang.Words[value.Template] or value.Template
    return (string.gsub(template, "{(%d+)}", function(index)
        local argument = value.Args[tonumber(index) + 1]
        return argument ~= nil and Lang.Render(argument) or ""
    end))
end

function Lang.Put(instance, value, prop)
    prop = prop or "Text"
    local bound = Lang.Bound[instance]
    if not bound then
        bound = {}
        Lang.Bound[instance] = bound
        instance.Destroying:Once(function() Lang.Bound[instance] = nil end)
    end
    bound[prop] = value
    instance[prop] = Lang.Render(value)
end

function Lang.Apply()
    for instance, bound in Lang.Bound do
        for prop, value in bound do instance[prop] = Lang.Render(value) end
    end
    if Lang.Changed then Lang.Changed() end
end

function Lang.Decode(text)
    local ok, data = pcall(function() return text and HttpService:JSONDecode(text) end)
    return ok and type(data) == "table" and data or nil
end

function Lang.Known(code)
    for _, entry in Lang.List do
        if entry[1] == code then return true end
    end
    return false
end

function Lang.Detect()
    local ok, locale = pcall(function() return Service("LocalizationService").RobloxLocaleId end)
    locale = ok and string.lower(tostring(locale)) or "en"
    local prefix = string.match(locale, "^%a+") or "en"
    if prefix == "zh" then
        for _, tag in { "tw", "hant", "hk" } do
            if string.find(locale, tag, 1, true) then return "zh-TW" end
        end
        return "zh-CN"
    end
    if prefix == "pt" then return "pt-BR" end
    if prefix == "fil" then return "tl" end
    return Lang.Known(prefix) and prefix or "en"
end

function Lang.Accept(code, text)
    local data = Lang.Decode(text)
    if not data or code ~= Lang.Code then return false end
    Lang.Words = data
    Lang.Apply()
    return true
end

function Lang.Load()
    local code = Lang.Code
    Lang.Words = {}
    if code == "en" or not Lang.Auto then
        Lang.Apply()
        return
    end
    local path = config.Folder .. "/translations/key-" .. code .. ".json"
    local cached = ReadText(path)
    if not Lang.Accept(code, cached) then Lang.Apply() end
    task.spawn(function()
        local ok, body = pcall(function() return game:HttpGet(Lang.Url .. code .. ".json") end)
        if not ok or body == cached or not Lang.Accept(code, body) then return end
        if not writefile or not EnsureFolder() then return end
        pcall(function()
            if not isfolder(config.Folder .. "/translations") then makefolder(config.Folder .. "/translations") end
            writefile(path, body)
        end)
    end)
end

function Lang.Configure(code, auto)
    Lang.Code, Lang.Auto = code, auto
    if writefile and EnsureFolder() then
        pcall(function() writefile(Lang.File, HttpService:JSONEncode({ Language = code, Auto = auto })) end)
    end
    Lang.Load()
end

do
    local saved = Lang.Decode(ReadText(Lang.File))
    Lang.Code = saved and Lang.Known(saved.Language) and saved.Language or Lang.Detect()
    Lang.Auto = not saved or saved.Auto ~= false
    if PreviewMode and LoaderConfig.PreviewLanguage then Lang.Code, Lang.Auto = LoaderConfig.PreviewLanguage, true end
    Lang.Load()
end

local function ReadKey(path)
    local data = ReadText(path)
    if not data then return nil end
    local cleaned = data:gsub("%s", "")
    return #cleaned > 0 and cleaned or nil
end

local function LegacyKeyPaths()
    local paths = {
        config.Folder .. "/key_" .. config.LuarmorScriptId .. ".txt",
        config.LegacyFile,
    }
    if listfiles and isfolder and isfolder(config.Folder) then
        local ok, files = pcall(listfiles, config.Folder)
        if ok and type(files) == "table" then
            for _, entry in files do
                if type(entry) == "string" then
                    local normalized = entry:gsub("\\", "/")
                    if normalized:match("/key_[^/]*%.txt$") then
                        table.insert(paths, normalized)
                    end
                end
            end
        end
    end
    return paths
end

local function SaveKey(key)
    if PreviewMode then return end
    if not (writefile and readfile and isfile) then
        DisplayNotice("로컬 파일을 사용할 수 없어 다음 실행 때 키를 다시 입력해야 해요.", "info", 8)
        return
    end
    local ok, saved = pcall(function()
        local path = EnsureFolder() and KeyPath() or config.LegacyFile
        if ReadKey(path) == key then return true end
        writefile(path, key)
        return ReadKey(path) == key
    end)
    if not ok or not saved then
        DisplayNotice("인증 키를 기기에 저장하지 못했어요. 다음 실행 때 다시 확인해 주세요.", "error", 8)
    end
end

local function LoadSavedKey()
    if PreviewMode then return LoaderConfig.PreviewSavedKey end
    local key = ReadKey(KeyPath())
    if key then return key end
    for _, path in LegacyKeyPaths() do
        local legacy = ReadKey(path)
        if legacy then
            return legacy
        end
    end
    return nil
end

local function ForgetSavedKey(rejectedKey)
    if not (isfile and delfile) then return end
    for _, path in { KeyPath(), table.unpack(LegacyKeyPaths()) } do
        if ReadKey(path) == rejectedKey then pcall(delfile, path) end
    end
end

local Stats = { checkpoints = 0, lastKey = 0, keyId = "", keyFirstSeen = 0 }

do
    local raw = ReadText(StatsPath())
    local ok, decoded = pcall(function() return raw and HttpService:JSONDecode(raw) end)
    if ok and type(decoded) == "table" then
        Stats.checkpoints = tonumber(decoded.checkpoints) or 0
        Stats.lastKey = tonumber(decoded.lastKey) or 0
        Stats.keyId = tostring(decoded.keyId or "")
        Stats.keyFirstSeen = tonumber(decoded.keyFirstSeen) or 0
        Stats.lifetimeKey = type(decoded.lifetimeKey) == "string" and decoded.lifetimeKey or nil
    end
end

local function SaveStats()
    if not writefile or not EnsureFolder() then return end
    local ok, encoded = pcall(HttpService.JSONEncode, HttpService, Stats)
    if ok then pcall(writefile, StatsPath(), encoded) end
end

local function HashKey(key)
    local total = 7
    for i = 1, #key do
        total = (total * 31 + key:byte(i)) % 2147483647
    end
    return tostring(total) .. "-" .. tostring(#key)
end

local function NoteKeyInUse(key)
    local id = HashKey(key)
    if Stats.keyId == id then return false end
    Stats.keyId = id
    Stats.keyFirstSeen = os.time()
    SaveStats()
    return true
end

local function CountCheckpoint()
    Stats.checkpoints += 1
    Stats.lastKey = os.time()
    SaveStats()
end

local function IsLifetimeKey(key, expiresAt, neverExpires)
    if neverExpires then return true end
    if expiresAt and expiresAt > os.time() then
        return expiresAt - os.time() > config.LifetimeThreshold
    end
    if Stats.keyId ~= HashKey(key) or Stats.keyFirstSeen <= 0 then return false end
    return os.time() - Stats.keyFirstSeen >= config.LifetimeThreshold
end

local function UsageLine()
    local count = Stats.checkpoints
    if count <= 0 then return L("Lifetime members never see this screen.") end
    if count == 1 then return L("You've unlocked 1 free key on this device.") end
    return L("You've unlocked {0} free keys here - about {1} minutes of links.", count, count * config.MinutesPerCheckpoint)
end

local function FormatDuration(seconds)
    seconds = math.max(0, math.floor(seconds))
    local days = seconds // 86400
    local hours = (seconds % 86400) // 3600
    local minutes = (seconds % 3600) // 60
    if days > 0 then return ("%dd %dh"):format(days, hours) end
    if hours > 0 then return ("%dh %dm"):format(hours, minutes) end
    return ("%dm"):format(math.max(1, minutes))
end

local function IsValidKeyFormat(key)
    return type(key) == "string" and #key == 32 and key:match("^%a+$") ~= nil
end

local function ExtractKey(text)
    text = tostring(text or "")
    for run in text:gmatch("%a+") do
        if #run == 32 then return run end
    end
    return (text:gsub("%s", ""))
end

local function SetKeyGlobals(key)
    _G.ScriptKey = key
    _G.script_key = key
    local env = getgenv()
    env.ScriptKey = key
    env.script_key = key
    env.Key = key
end

local function ClearKeyGlobals()
    SetKeyGlobals(nil)
end

local KeyMessages = {
    KEY_EXPIRED = { L("This key has expired. Grab a fresh one above."), "dead" },
    KEY_BANNED = { L("This key has been banned."), "dead" },
    KEY_HWID_LOCKED = { L("HWID doesn't match this key. Reset your HWID in the get-script channel on the Discord."), "rejected" },
    KEY_INCORRECT = { L("Key not found - make sure you copied all of it."), "rejected" },
    KEY_INVALID = { L("Key not found - make sure you copied all of it."), "rejected" },
    SCRIPT_ID_INCORRECT = { L("{0} is not set up on Luarmor yet.", GameName), "error" },
    SCRIPT_ID_INVALID = { L("{0} is not set up on Luarmor yet.", GameName), "error" },
}

local CachedSdk = nil
local function GetSdk()
    if CachedSdk then return CachedSdk end
    local source = game:HttpGet(config.LuarmorSdkUrl)
    local chunk, compileErr = loadstring(source)
    if not chunk then error("SDK compile: " .. tostring(compileErr), 0) end
    local sdk = chunk()
    if type(sdk) ~= "table" or type(sdk.check_key) ~= "function" then
        error("SDK returned an invalid value", 0)
    end
    sdk.script_id = config.LuarmorScriptId
    CachedSdk = sdk
    return sdk
end

local function CheckOnce(key)
    if PreviewMode then
        task.wait(0.9)
        if key == string.rep("A", 32) then
            return { ok = true, sdk = { load_script = function() end },
                expiresAt = os.time() + 11 * 3600 + 42 * 60 }
        end
        return { ok = false, kind = "rejected", message = KeyMessages.KEY_INCORRECT[1] }
    end

    local sdkOk, sdk = pcall(GetSdk)
    if not sdkOk then
        return { ok = false, kind = "transient", message = L("Couldn't reach Luarmor. Check your connection and try again.") }
    end
    local checkOk, result = pcall(sdk.check_key, key)
    if not checkOk or type(result) ~= "table" or result.code == nil then
        return { ok = false, kind = "transient", message = L("Luarmor didn't answer properly. Try again in a moment.") }
    end

    local code = tostring(result.code)
    if code == "KEY_VALID" then
        local data = type(result.data) == "table" and result.data or {}
        local expiresAt = tonumber(data.auth_expire)
        if expiresAt and expiresAt > 1e11 then expiresAt //= 1000 end
        local neverExpires = expiresAt ~= nil and expiresAt <= 0
        if neverExpires then expiresAt = nil end
        local executions = tonumber(data.total_executions) or 0
        return { ok = true, sdk = sdk, expiresAt = expiresAt, neverExpires = neverExpires, executions = executions }
    end
    if code == "INVALID_EXECUTOR" then
        return { ok = true, sdk = sdk, unverified = true }
    end

    local known = KeyMessages[code]
    if known then
        return { ok = false, kind = known[2], message = known[1], code = code }
    end
    return {
        ok = false, kind = "transient", code = code,
        message = L("Luarmor couldn't verify right now ({0}).", tostring(result.message or code)),
    }
end

local function CheckKey(key)
    RecordStatus("checking")
    local result
    for attempt = 1, 3 do
        result = CheckOnce(key)
        if result.ok or result.kind ~= "transient" then break end
        if attempt < 3 then task.wait(1.25 * attempt) end
    end
    if result.ok and not result.unverified and not PreviewMode then
        -- A missing expiry is not evidence of a lifetime license.
        RecordStatus("active", result.expiresAt)
    elseif result.ok then
        RecordStatus("unknown")
    elseif result.code == "KEY_EXPIRED" then
        RecordStatus("expired")
    elseif result.kind == "rejected" or result.kind == "dead" then
        RecordStatus("rejected")
    else
        RecordStatus("error")
    end
    return result
end

local function GetExecutorName()
    if PreviewMode and type(LoaderConfig.PreviewExecutor) == "string" then return LoaderConfig.PreviewExecutor end
    local ok, name, version = pcall(function()
        if not identifyexecutor then return "Unknown" end
        local n, v = identifyexecutor()
        if type(n) == "table" then return n[1], n[2] end
        return n, v
    end)
    if not ok or not name then return "Unknown" end
    return tostring(name), version and tostring(version) or nil
end

local UnsupportedName = (function()
    local name = GetExecutorName()
    local lower = name:lower()
    for _, bad in config.UnsupportedExecutors do
        if lower:find(bad, 1, true) then return name end
    end
    return nil
end)()

local UnsupportedMalware = (function()
    if not UnsupportedName then return false end
    local lower = UnsupportedName:lower()
    for _, bad in config.MalwareExecutors do
        if lower:find(bad, 1, true) then return true end
    end
    return false
end)()

local function GetDeviceType()
    if IsMobile then return "Mobile" end
    if UserInputService.GamepadEnabled and not UserInputService.KeyboardEnabled then return "Console" end
    return "PC"
end

local function GetHWID()
    local ok, id = pcall(function()
        return game:GetService("RbxAnalyticsService"):GetClientId()
    end)
    return ok and id and tostring(id) or tostring(LocalPlayer.UserId)
end

local GuiService = Service("GuiService")

local RGB = Color3.fromRGB
local Offset = UDim2.fromOffset
local Dim2 = UDim2.new
local floor, round = math.floor, math.round
local FULL = 99
local FONT_FAMILY = "rbxasset://fonts/families/BuilderSans.json"
local FONT_BOOST = 1

local Theme = {
    Background = RGB(16, 16, 18),
    Tab = RGB(12, 11, 14),
    Outline = RGB(44, 42, 52),
    Inline = RGB(24, 24, 29),
    Text = RGB(234, 232, 244),
    InactiveText = RGB(118, 114, 134),
    Accent = RGB(159, 109, 255),
    Element = RGB(24, 23, 31),
    Gradient = RGB(166, 164, 175),
    Shadow = RGB(0, 0, 0),
    HoveredElement = RGB(38, 36, 48),
    Success = RGB(112, 205, 132),
    Error = RGB(235, 104, 104),
    Warning = RGB(236, 190, 92),
}

if IsChristmas then
    Theme.Background = RGB(13, 13, 14)
    Theme.Tab = RGB(9, 9, 10)
    Theme.Outline = RGB(40, 40, 44)
    Theme.Inline = RGB(21, 21, 23)
    Theme.Text = RGB(238, 238, 242)
    Theme.InactiveText = RGB(122, 122, 130)
    Theme.Accent = RGB(255, 46, 151)
    Theme.Element = RGB(22, 22, 24)
    Theme.Gradient = RGB(170, 170, 176)
    Theme.HoveredElement = RGB(40, 40, 44)
end

local M = {
    Pad = 10, Gap = 6, SectionGap = 10,
    Radius = 3, CardRadius = 4, PillRadius = 5, FloatRadius = 6, WindowRadius = 6,
    TopBarH = 44, Row = 16, HeaderH = 24, InputH = 26, ButtonH = 28,
}

local COLUMN_W = 232
local WINDOW_W, WINDOW_H = COLUMN_W * 2 + M.Pad * 3, 400

local Fast = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local Smooth = TweenInfo.new(0.24, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
local Soft = TweenInfo.new(0.34, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)

local function Tween(instance, info, props)
    local tween = TweenService:Create(instance, info, props)
    tween:Play()
    return tween
end

local function FontOf(weight)
    return Font.new(FONT_FAMILY, weight or Enum.FontWeight.SemiBold, Enum.FontStyle.Normal)
end

local function Hex(color)
    return "#" .. color:ToHex()
end

local TextClasses = { TextLabel = true, TextButton = true, TextBox = true }

local function New(className, props, parent)
    local instance = Instance.new(className)
    if instance:IsA("GuiObject") then
        instance.BorderSizePixel = 0
        instance.BackgroundTransparency = 1
    end
    if className == "TextButton" then
        instance.AutoButtonColor = false
        instance.Text = ""
    end
    if TextClasses[className] then
        instance.FontFace = FontOf()
        instance.TextSize = 13
        instance.TextColor3 = Theme.Text
        instance.TextXAlignment = Enum.TextXAlignment.Left
        instance.TextYAlignment = Enum.TextYAlignment.Top
    end
    local radius, border
    for key, value in props or {} do
        if key == "Bg" then
            instance.BackgroundColor3 = Theme[value]
            if props.BackgroundTransparency == nil then instance.BackgroundTransparency = 0 end
        elseif key == "Fg" then
            instance.TextColor3 = Theme[value]
        elseif key == "Radius" then
            radius = value
        elseif key == "Border" then
            border = value
        elseif key == "Weight" then
            instance.FontFace = FontOf(value)
        elseif (key == "Text" or key == "PlaceholderText") and type(value) == "table" then
            Lang.Put(instance, value, key)
        else
            instance[key] = value
        end
    end
    if TextClasses[className] then instance.TextSize += FONT_BOOST end
    if radius then
        local corner = Instance.new("UICorner")
        corner.CornerRadius = radius >= FULL and UDim.new(0.5, 0) or UDim.new(0, radius)
        corner.Parent = instance
    end
    if border then
        local stroke = Instance.new("UIStroke")
        stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
        stroke.Thickness = 1
        stroke.Color = typeof(border) == "Color3" and border or Theme[border]
        stroke.Parent = instance
    end
    if parent then instance.Parent = parent end
    return instance
end

local function CapOffset(rowH, size)
    local capHeight = round(size * 0.7)
    return math.ceil((rowH - capHeight) / 2 - round(size * 0.16))
end

local function Text(parent, o)
    local size, rowH, x = o.TextSize or 12, o.RowH or M.Row, o.X or 0
    return New("TextLabel", {
        Fg = o.Fg or "Text",
        Text = o.Text or "",
        TextSize = size,
        Weight = o.Weight,
        TextTruncate = o.Truncate,
        RichText = o.Rich or false,
        TextXAlignment = o.Align or Enum.TextXAlignment.Left,
        ZIndex = o.ZIndex or 1,
        Position = Offset(x, (o.Y or 0) + CapOffset(rowH, size)),
        Size = o.W and Offset(o.W, rowH) or Dim2(1, -x - (o.Right or 0), 0, rowH),
    }, parent)
end

local function Gradient(instance)
    local gradient = Instance.new("UIGradient")
    gradient.Rotation = 90
    gradient.Color = ColorSequence.new(Color3.new(1, 1, 1), Theme.Gradient)
    gradient.Parent = instance
    return gradient
end

local ShadowsAvailable = not IsPhone and pcall(function() Instance.new("UIShadow"):Destroy() end)

local function AddShadow(instance)
    if not ShadowsAvailable then return end
    pcall(function()
        local shadow = Instance.new("UIShadow")
        shadow.BlurRadius = UDim.new(0, 10)
        shadow.Spread = Offset(0, 0)
        shadow.Transparency = 0.3
        shadow.Color = Theme.Shadow
        shadow.Parent = instance
    end)
end

local Icons = {
    cube = {
        { "f", 4, 1.1, 8, 13.8, 0, 0 }, { "f", 4, 1.1, 8, 13.8, 0, 60 }, { "f", 4, 1.1, 8, 13.8, 0, 120 },
        { "h", 7.5, 8, 1, 6.6, 0, 0 }, { "h", 4.6, 2.6, 1, 6.8, 0, 120 }, { "h", 10.4, 2.6, 1, 6.8, 0, 60 },
    },
    key = {
        { "f", 1, 8.5, 7, 7, FULL }, { "f", 6.2, 5, 9, 2.2, 0.6, -45 }, { "f", 11.2, 4.6, 3.4, 2, 0.4, 45 },
        { "h", 3.1, 10.6, 2.8, 2.8, FULL },
    },
    user = { { "f", 5, 1, 6, 6, FULL }, { "f", 2.5, 8.5, 11, 6.5, 3 } },
    check = { { "f", 2, 8.4, 6.2, 2, FULL, 45 }, { "f", 5.2, 6.8, 10, 2, FULL, -45 } },
    cross = { { "f", 1.5, 7, 13, 2, FULL, 45 }, { "f", 1.5, 7, 13, 2, FULL, -45 } },
    alert = { { "f", 1, 1, 14, 14, FULL }, { "h", 7, 3.6, 2, 6, FULL }, { "h", 7, 10.8, 2, 2, FULL } },
    info = { { "f", 1, 1, 14, 14, FULL }, { "h", 7, 6.6, 2, 6, FULL }, { "h", 7, 3.4, 2, 2, FULL } },
    gem = { { "f", 3.2, 3.2, 9.6, 9.6, 1.5, 45 }, { "h", 5.6, 5.6, 4.8, 4.8, 0.8, 45 } },
    file = {
        { "f", 3, 1, 10, 14, 1.5 }, { "h", 10.6, -0.8, 4.2, 4.2, 0, 45 }, { "h", 5.5, 7.5, 5, 1.1, 0 },
        { "h", 5.5, 10.3, 5, 1.1, 0 },
    },
    globe = {
        { "f", 1, 1, 14, 14, FULL }, { "h", 3, 3.2, 4.4, 3, FULL, -20 }, { "h", 8.2, 8, 4.6, 3.8, FULL, 20 },
        { "h", 9.8, 2.8, 2.6, 2, FULL }, { "h", 3.4, 9.6, 2.6, 2.6, FULL },
    },
    gear = {
        { "f", 6.5, 0.8, 3, 14.4, 0.6, 0 }, { "f", 6.5, 0.8, 3, 14.4, 0.6, 45 }, { "f", 6.5, 0.8, 3, 14.4, 0.6, 90 },
        { "f", 6.5, 0.8, 3, 14.4, 0.6, 135 }, { "f", 2.6, 2.6, 10.8, 10.8, FULL }, { "h", 5.6, 5.6, 4.8, 4.8, FULL },
    },
}

local LucideLib
do
    local env = getgenv and getgenv() or _G
    if type(env.NobulemLucide) == "table" then
        LucideLib = env.NobulemLucide
    elseif not IsPhone then
        local ok, lib = pcall(function()
            return loadstring(game:HttpGet("https://raw.githubusercontent.com/notpoiu/lucide-roblox-direct/refs/heads/main/source.lua"))()
        end)
        if ok and type(lib) == "table" and type(lib.GetAsset) == "function" then
            LucideLib = lib
            env.NobulemLucide = lib
        end
    end
end

local LucideNames = {
    key = "key",
    check = "circle-check",
    cross = "x",
    alert = "triangle-alert",
    info = "info",
    gem = "gem",
    globe = "globe",
    user = "user",
    file = "file-text",
    gear = "settings",
    cube = "box",
    tick = "check",
}

Icons.tick = Icons.check

local function LucideData(name)
    if not LucideLib then return nil end
    local ok, data = pcall(LucideLib.GetAsset, LucideNames[name] or name)
    if ok and type(data) == "table" and data.Url then return data end
    return nil
end

local function MakeIcon(parent, name, size, color, hole, props)
    props = props or {}
    local root = New("Frame", {
        Name = "Icon",
        Size = Offset(size, size),
        Position = props.Position or Offset(0, 0),
        AnchorPoint = props.AnchorPoint or Vector2.zero,
        ZIndex = props.ZIndex or 1,
    }, parent)
    local sprite = LucideData(name)
    if sprite then
        local image = New("ImageLabel", {
            Size = UDim2.fromScale(1, 1),
            Image = sprite.Url,
            ImageRectOffset = sprite.ImageRectOffset,
            ImageRectSize = sprite.ImageRectSize,
            ImageColor3 = color,
            ZIndex = props.ZIndex or 1,
        }, root)
        local lucideIcon = { Root = root }
        function lucideIcon.Set(newColor, _, instant)
            if instant then image.ImageColor3 = newColor else Tween(image, Fast, { ImageColor3 = newColor }) end
        end
        return lucideIcon
    end
    local fills, holes = {}, {}
    local scale = size / 16
    for _, part in Icons[name] or Icons.cube do
        local kind, x, y, w, h, radius, rotation = table.unpack(part, 1, 7)
        local frame = New("Frame", {
            Position = UDim2.fromScale(x / 16, y / 16),
            Size = UDim2.fromScale(w / 16, h / 16),
            Rotation = rotation or 0,
            BackgroundTransparency = 0,
            BackgroundColor3 = kind == "h" and hole or color,
            ZIndex = props.ZIndex or 1,
            Radius = radius and radius > 0 and (radius >= FULL and FULL or math.max(1, round(radius * scale))) or nil,
        }, root)
        table.insert(kind == "h" and holes or fills, frame)
    end
    local icon = { Root = root }
    function icon.Set(newColor, newHole, instant)
        for _, frame in fills do
            if instant then frame.BackgroundColor3 = newColor else Tween(frame, Fast, { BackgroundColor3 = newColor }) end
        end
        if newHole then
            for _, frame in holes do
                if instant then frame.BackgroundColor3 = newHole else Tween(frame, Fast, { BackgroundColor3 = newHole }) end
            end
        end
    end
    return icon
end

local function CaptureFade(root)
    local entries = {}
    local function add(instance, prop)
        local base = instance[prop]
        if base < 1 then table.insert(entries, { instance, prop, base }) end
    end
    local function visit(instance)
        if instance:IsA("GuiObject") then
            if instance ~= root and (not instance.Visible or instance:GetAttribute("NoFade")) then return end
            add(instance, "BackgroundTransparency")
            if TextClasses[instance.ClassName] then add(instance, "TextTransparency") end
            if instance:IsA("ImageLabel") then add(instance, "ImageTransparency") end
        elseif instance:IsA("UIStroke") or instance.ClassName == "UIShadow" then
            add(instance, "Transparency")
        end
        for _, child in instance:GetChildren() do visit(child) end
    end
    visit(root)
    return entries
end

local function Fade(root, show, info, done)
    if IsPhone then
        root.Visible = show
        if done then task.defer(done) end
        return
    end
    local entries = CaptureFade(root)
    local driver = Instance.new("NumberValue")
    local function apply(alpha)
        for _, entry in entries do
            entry[1][entry[2]] = 1 - (1 - entry[3]) * alpha
        end
    end
    driver.Value = show and 0 or 1
    apply(driver.Value)
    if show then root.Visible = true end
    driver.Changed:Connect(apply)
    local tween = TweenService:Create(driver, info, { Value = show and 1 or 0 })
    tween.Completed:Connect(function()
        if not show then root.Visible = false end
        apply(1)
        driver:Destroy()
        if done then done() end
    end)
    tween:Play()
end

local function ParentGui(gui)
    local placed = pcall(function()
        pcall(protectgui, gui)
        gui.Parent = gethui()
    end)
    if not (placed and gui.Parent) then
        placed = pcall(function() gui.Parent = CoreGui end)
    end
    if not (placed and gui.Parent) then
        gui.Parent = LocalPlayer:WaitForChild("PlayerGui", math.huge)
    end
end

do
    local cleanup = getgenv().NobulemKeySystemCleanup
    getgenv().NobulemKeySystemCleanup = nil
    if type(cleanup) == "function" then pcall(cleanup) end
end

for _, name in { "NobulemKeySystem", "NobulemKeyNotifications", "NobulemLoaderStatus", "ObsidianKeySystem", "ObsidianKeyNotification" } do
    local hiddenOk, hidden = pcall(gethui)
    for _, parent in { CoreGui, hiddenOk and hidden or nil } do
        pcall(function()
            local existing = parent:FindFirstChild(name)
            if existing then existing:Destroy() end
        end)
    end
end

local NotifyGui, NotifyArea = nil, nil
local NotifyStack = {}
local NotifyMaxW = 560
local NotifyColors = { success = Theme.Success, error = Theme.Error, info = Theme.Accent, warning = Theme.Warning }
local NotifyIcons = { success = "check", error = "alert", info = "info", warning = "alert" }

local function EnsureNotifyGui()
    if NotifyGui and NotifyGui.Parent then return end
    NotifyGui = New("ScreenGui", {
        Name = "NobulemKeyNotifications",
        DisplayOrder = 1000,
        IgnoreGuiInset = true,
        ResetOnSpawn = false,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    })
    ParentGui(NotifyGui)
    local screenWidth = NotifyGui.AbsoluteSize.X
    if screenWidth <= 0 then
        local camera = workspace.CurrentCamera
        screenWidth = camera and camera.ViewportSize.X or 0
    end
    if screenWidth > 0 then NotifyMaxW = math.clamp(floor(screenWidth) - 70, 160, 560) end
    NotifyArea = New("Frame", { Name = "Notifications", Position = Offset(16, 16), Size = Offset(NotifyMaxW + 40, 600), ZIndex = 50 }, NotifyGui)
end

local function Restack()
    local y = 0
    for index = #NotifyStack, 1, -1 do
        local item = NotifyStack[index]
        if not item.Placed then
            item.Placed = true
            item.Frame.Position = Offset(-36, y)
        end
        Tween(item.Frame, Smooth, { Position = Offset(0, y) })
        y += item.Height + 8
    end
end

local function PushNotification(text, kind, duration)
    EnsureNotifyGui()
    local frame = New("Frame", {
        Bg = "Background",
        Size = Offset(60, 28),
        Radius = M.FloatRadius,
        Border = "Outline",
        Visible = false,
        ZIndex = 50,
    }, NotifyArea)
    MakeIcon(frame, NotifyIcons[kind] or "check", 14, NotifyColors[kind] or Theme.Success, Theme.Background, { Position = Offset(8, 7), ZIndex = 50 })
    local label = Text(frame, { Text = text, TextSize = 12, X = 28, RowH = 28, W = NotifyMaxW, ZIndex = 50 })
    label.TextWrapped = true
    label.TextYAlignment = Enum.TextYAlignment.Top
    label.Size = Offset(NotifyMaxW, 2000)

    local entry = { Frame = frame, Height = 28 }
    local function fit()
        local lines = math.max(math.ceil(label.TextBounds.Y), 14)
        local height = math.max(28, lines + 14)
        entry.Height = height
        frame.Size = Offset(math.min(math.ceil(label.TextBounds.X), NotifyMaxW) + 38, height)
        label.Position = Offset(28, math.floor((height - lines) / 2))
        if table.find(NotifyStack, entry) then Restack() end
    end
    label:GetPropertyChangedSignal("TextBounds"):Connect(fit)
    fit()

    table.insert(NotifyStack, 1, entry)
    function entry.Dismiss()
        if entry.Gone then return end
        entry.Gone = true
        local index = table.find(NotifyStack, entry)
        if index then table.remove(NotifyStack, index) end
        Tween(frame, Smooth, { Position = Offset(-36, frame.Position.Y.Offset) })
        Fade(frame, false, Fast, function()
            frame:Destroy()
            if #NotifyStack == 0 then
                task.delay(0.5, function()
                    if #NotifyStack == 0 and NotifyGui then
                        NotifyGui:Destroy()
                        NotifyGui, NotifyArea = nil, nil
                    end
                end)
            end
        end)
        Restack()
    end
    Restack()
    Fade(frame, true, Smooth)
    if #NotifyStack > 6 then NotifyStack[#NotifyStack].Dismiss() end
    task.delay(duration or 4, entry.Dismiss)
    return entry
end

local function Notify(text, kind, duration)
    pcall(PushNotification, text, kind or "info", duration)
end

if InvalidScriptId then
    RecordStatus("error")
    Notify(L("{0} isn't set up on Luarmor yet, so no key can work here.", GameName), "error", 10)
    return
end

local function CopyText(value, message)
    if setclipboard and pcall(setclipboard, value) then
        Notify(message, "success", 4)
        return true
    end
    Notify(L("Your executor can't copy. Here it is: {0}", value), "info", 12)
    return false
end

local function CopyCheckout()
    local message = L("Checkout link copied. Paste it in your browser.")
    CopyText(config.BuyUrl, Sale and L("{0} {1}", message, Sale.Code .. " = " .. Sale.Label) or message)
end

local Gui = nil

local function EnsureGui()
    if Gui and Gui.Parent then return Gui end
    Gui = New("ScreenGui", {
        Name = "NobulemKeySystem",
        DisplayOrder = 999,
        IgnoreGuiInset = true,
        ResetOnSpawn = false,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    })
    ParentGui(Gui)
    return Gui
end

local function DestroyGui()
    if Gui then pcall(Gui.Destroy, Gui) end
    Gui = nil
end

local function IsClick(input)
    return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end

local function MousePos()
    local location = UserInputService:GetMouseLocation()
    if Gui then return location + Gui.AbsolutePosition end
    return location
end

local function Inside(frame, point)
    local position, size = frame.AbsolutePosition, frame.AbsoluteSize
    return point.X >= position.X and point.X <= position.X + size.X and point.Y >= position.Y and point.Y <= position.Y + size.Y
end

local function IsShown(instance)
    local node = instance
    while node and node:IsA("GuiObject") do
        if not node.Visible then return false end
        node = node.Parent
    end
    return true
end

local Controls = {}

local function RegisterControl(instance)
    Controls[instance] = true
    instance.Destroying:Once(function() Controls[instance] = nil end)
end

local function OverControl(point)
    for control in Controls do
        if control.Parent and IsShown(control) and Inside(control, point) then return true end
    end
    return false
end

local function Button(parent, opts)
    local primary = opts.Primary == true
    local button = New("TextButton", {
        Bg = "Element",
        Size = opts.Size or Dim2(1, 0, 0, M.ButtonH),
        LayoutOrder = opts.Order or 0,
        Radius = M.Radius,
        Border = primary and "Accent" or "Outline",
    }, parent)
    Gradient(button)
    RegisterControl(button)
    local label = New("TextLabel", {
        Fg = primary and "Accent" or "Text",
        Text = opts.Text or "",
        TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Center,
        TextTruncate = Enum.TextTruncate.AtEnd,
        Position = Offset(6, CapOffset(M.ButtonH - 2, 13)),
        Size = Dim2(1, -12, 0, M.ButtonH - 2),
    }, button)

    local enabled, hovered, pressed = true, false, false
    local function Paint()
        local color = Theme.Element
        if enabled and pressed then
            color = Theme.Inline
        elseif enabled and hovered then
            color = Theme.HoveredElement
        end
        Tween(button, Fast, { BackgroundColor3 = color })
        Tween(label, Fast, { TextTransparency = enabled and 0 or 0.5 })
    end
    button.MouseEnter:Connect(function() hovered = true; Paint() end)
    button.MouseLeave:Connect(function() hovered, pressed = false, false; Paint() end)
    button.MouseButton1Down:Connect(function() pressed = true; Paint() end)
    button.MouseButton1Up:Connect(function() pressed = false; Paint() end)

    local controller = { Instance = button, Label = label }
    function controller.SetText(text) Lang.Put(label, text) end
    function controller.SetEnabled(state)
        enabled = state
        Paint()
    end
    function controller.OnClick(callback)
        button.Activated:Connect(function()
            if enabled then callback() end
        end)
    end
    if opts.Callback then controller.OnClick(opts.Callback) end
    return controller
end

local function ButtonRow(parent, order)
    local row = New("Frame", {
        Size = Dim2(1, 0, 0, M.ButtonH),
        LayoutOrder = order,
    }, parent)
    local layout = New("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        HorizontalFlex = Enum.UIFlexAlignment.Fill,
        Padding = UDim.new(0, M.Gap),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, row)
    return row, layout
end

local function Row(parent, order, height)
    local row, layout = ButtonRow(parent, order)
    layout:Destroy()
    row.Size = Dim2(1, 0, 0, height or M.Row)
    return row
end

local function Paragraph(parent, order, text, color)
    return New("TextLabel", {
        AutomaticSize = Enum.AutomaticSize.Y,
        Size = Dim2(1, 0, 0, 0),
        LayoutOrder = order,
        Text = text,
        TextSize = 12,
        TextColor3 = color or Theme.InactiveText,
        TextWrapped = true,
        RichText = true,
        LineHeight = 1.1,
    }, parent)
end

local function MakeColumn(page, index)
    local column = New("Frame", {
        Position = Offset(M.Pad + (index - 1) * (COLUMN_W + M.Pad), 0),
        Size = Dim2(0, COLUMN_W, 1, 0),
    }, page)
    New("UIListLayout", { Padding = UDim.new(0, M.SectionGap), SortOrder = Enum.SortOrder.LayoutOrder }, column)
    return column
end

local SectionCount = 0

local function Section(column, name, icon, tint)
    SectionCount += 1
    local root = New("Frame", {
        AutomaticSize = Enum.AutomaticSize.Y,
        Size = Dim2(1, 0, 0, 0),
        LayoutOrder = SectionCount,
    }, column)
    local header = New("Frame", { Size = Dim2(1, 0, 0, M.HeaderH - 8) }, root)
    MakeIcon(header, icon, 16, tint or Theme.InactiveText, Theme.Tab)
    local nameLabel = Text(header, { Text = name, X = 27, Fg = "InactiveText", Right = 60, Truncate = Enum.TextTruncate.AtEnd })
    if tint then nameLabel.TextColor3 = tint end
    local aside = Text(header, { Text = "", Fg = "InactiveText", TextSize = 11, Align = Enum.TextXAlignment.Right })
    local card = New("Frame", {
        Bg = "Inline",
        AutomaticSize = Enum.AutomaticSize.Y,
        Position = Offset(1, M.HeaderH + 1),
        Size = Dim2(1, -2, 0, 0),
        Radius = M.CardRadius,
        Border = tint or "Outline",
    }, root)
    New("UIPadding", {
        PaddingTop = UDim.new(0, 9),
        PaddingBottom = UDim.new(0, 9),
        PaddingLeft = UDim.new(0, M.Pad - 1),
        PaddingRight = UDim.new(0, M.Pad - 1),
    }, card)
    New("UIListLayout", { Padding = UDim.new(0, M.Gap), SortOrder = Enum.SortOrder.LayoutOrder }, card)
    local section = { Root = root, Card = card, Aside = aside, Count = 0 }
    function section.Order()
        section.Count += 1
        return section.Count
    end
    return section
end

local function InfoRow(section, name, value)
    local row = Row(section.Card, section.Order())
    Text(row, { Text = name, Fg = "Text", Right = 90, Truncate = Enum.TextTruncate.AtEnd })
    return Text(row, { Text = value, Fg = "InactiveText", TextSize = 12, X = 70, Align = Enum.TextXAlignment.Right, Truncate = Enum.TextTruncate.AtEnd })
end

local function CheckRow(section, text)
    local row = Row(section.Card, section.Order())
    MakeIcon(row, "tick", 12, Theme.Success, Theme.Inline, { Position = Offset(0, 2) })
    Text(row, { Text = text, X = 20, TextSize = 12, Truncate = Enum.TextTruncate.AtEnd })
end

local Window = nil
local State = { busy = false, accepted = false }

local OpenWindow

local function PublishKeyInfo(key, result)
    local env = getgenv()
    local info = { Lifetime = false, ExpiresAt = type(result) == "table" and result.expiresAt or nil }
    env.NobulemKeyInfo = info
    if info.ExpiresAt or type(result) ~= "table" or not result.neverExpires or PreviewMode then return info end
    local id = HashKey(key)
    if (result.executions or 0) > 0 or Stats.lifetimeKey == id then
        info.Lifetime = true
        RecordStatus("lifetime")
        return info
    end
    task.spawn(function()
        local waited = 0
        while not info.Started and waited < 30 do
            waited += task.wait(0.25)
        end
        for attempt = 1, 6 do
            task.wait(attempt == 1 and 0.5 or 3)
            if env.NobulemKeyInfo ~= info then return end
            local again = CheckOnce(key)
            if env.NobulemKeyInfo ~= info then return end
            if again.ok and again.expiresAt then
                info.ExpiresAt = again.expiresAt
                RecordStatus("active", info.ExpiresAt)
                return
            end
            if again.ok and again.neverExpires then
                info.Lifetime = true
                RecordStatus("lifetime")
                Stats.lifetimeKey = id
                SaveStats()
                return
            end
        end
    end)
    return info
end

local function StartScript(key, sdk, result)
    SetKeyGlobals(key)
    local keyInfo = PublishKeyInfo(key, result)
    local function Run()
        DestroyGui()
        getgenv().NobulemKeySystemClosed = true
        task.wait()
        sdk.script_id = config.LuarmorScriptId
        local ok, err
        for attempt = 1, 4 do
            ok, err = pcall(sdk.load_script)
            if ok or getgenv().NobulemKeySystemClosed ~= true then break end
            if attempt < 4 then task.wait(attempt * 2) end
        end
        keyInfo.Started = true
        if not ok then
            ClearKeyGlobals()
            getgenv().NobulemKeyInfo = nil
            RecordStatus("error")
            State.accepted = false
            OpenWindow({ Prefill = key, Status = { "error", L("The script failed to start ({0}). Press Unlock to try again.", tostring(err)) } })
        end
    end
    if Window then
        Window.Close(Run)
    else
        Run()
    end
end

function OpenWindow(opts)
    opts = opts or {}
    if Window then Window.Destroy() end
    EnsureGui()
    getgenv().NobulemKeySystemClosed = false
    State.busy = false

    local connections = {}
    local function Track(connection)
        table.insert(connections, connection)
        return connection
    end

    local holder = New("Frame", {
        Name = "Window",
        AnchorPoint = Vector2.new(0.5, 0.5),
        Size = Offset(WINDOW_W, WINDOW_H),
        ZIndex = 10,
        Visible = false,
    }, Gui)
    local scale = New("UIScale", { Scale = 0.97 })
    local root = New("Frame", {
        Bg = "Background",
        Active = true,
        Size = Dim2(1, 0, 1, 0),
        Radius = M.WindowRadius,
        Border = "Outline",
    }, holder)
    AddShadow(root)

    local fit, moved, opening, closing = 1, false, true, false
    local Relayout
    local liftedFrom, typing = nil, false
    local function Fit()
        if typing then return end
        local size = Gui and Gui.AbsoluteSize
        if not size or size.X <= 0 then return end
        local inset = GuiService:GetGuiInset().Y
        fit = math.clamp(math.min((size.X - 24) / WINDOW_W, (size.Y - inset - 16) / WINDOW_H, 1), 0.5, 1)
        if not moved then
            local middle = (size.Y + (fit < 1 and inset or 0)) / 2
            if IsPhone and size.Y > size.X then
                local top = inset + 8
                middle = math.max(top + WINDOW_H * fit / 2, (top + size.Y / 2) / 2)
            end
            holder.Position = Offset(floor(size.X / 2), floor(middle))
        end
        if not opening and not closing then
            if math.abs(scale.Scale - fit) > 0.001 then scale.Scale = fit end
            local parent = fit < 1 and holder or nil
            if scale.Parent ~= parent then scale.Parent = parent end
        end
    end
    Fit()
    Track(Gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
        Fit()
        if Relayout then Relayout() end
    end))

    local header = New("Frame", { Size = Dim2(1, 0, 0, M.TopBarH) }, root)
    local logoImage = New("ImageLabel", {
        Image = config.Logo,
        Position = Offset(M.Pad + 2, floor((M.TopBarH - 26) / 2)),
        Size = Offset(26, 26),
    }, header)
    local christmasLogo = LoadChristmasLogo(function(asset)
        if logoImage.Parent then logoImage.Image = asset end
    end)
    if christmasLogo then logoImage.Image = christmasLogo end
    local titleX = M.Pad + 2 + 26 + 8
    local title = Text(header, { Text = config.Title, TextSize = 16, Weight = Enum.FontWeight.Bold, X = titleX, RowH = M.TopBarH, W = 120 })
    Track(title:GetPropertyChangedSignal("TextBounds"):Connect(function()
        title.Size = Offset(math.ceil(title.TextBounds.X) + 1, M.TopBarH)
    end))
    title.Size = Offset(math.ceil(title.TextBounds.X) + 1, M.TopBarH)

    local closeSize = 26
    local closeButton = New("TextButton", {
        Bg = "Inline",
        AnchorPoint = Vector2.new(1, 0),
        Position = Dim2(1, -M.Pad, 0, floor((M.TopBarH - closeSize) / 2)),
        Size = Offset(closeSize, closeSize),
        Radius = M.PillRadius,
        Border = "Outline",
    }, header)
    RegisterControl(closeButton)
    local closeIcon = MakeIcon(closeButton, "cross", 10, Theme.InactiveText, Theme.Inline, { Position = Offset(8, 8) })
    closeButton.MouseEnter:Connect(function()
        Tween(closeButton, Fast, { BackgroundColor3 = Theme.HoveredElement })
        closeIcon.Set(Theme.Text, nil)
    end)
    closeButton.MouseLeave:Connect(function()
        Tween(closeButton, Fast, { BackgroundColor3 = Theme.Inline })
        closeIcon.Set(Theme.InactiveText, nil)
    end)

    Text(header, {
        Text = GameName,
        Fg = "InactiveText",
        TextSize = 12,
        X = titleX + 140,
        Right = M.Pad + closeSize + 78,
        RowH = M.TopBarH,
        Align = Enum.TextXAlignment.Right,
        Truncate = Enum.TextTruncate.AtEnd,
    })

    New("Frame", { Bg = "Outline", Position = Offset(0, M.TopBarH), Size = Dim2(1, 0, 0, 1) }, root)
    local content = New("Frame", {
        Bg = "Tab",
        Position = Offset(0, M.TopBarH + 1),
        Size = Dim2(1, 0, 1, -(M.TopBarH + 1)),
        Radius = M.WindowRadius,
    }, root)
    New("Frame", { Name = "CornerPatch", Bg = "Tab", Size = Dim2(1, 0, 0, 12) }, content)

    do
        local rowH, shown = IsPhone and 30 or 24, IsPhone and 6 or 8
        local popupW = 236
        local pill = New("TextButton", {
            Bg = "Inline",
            AnchorPoint = Vector2.new(1, 0),
            Position = Dim2(1, -(M.Pad + closeSize + M.Gap), 0, floor((M.TopBarH - closeSize) / 2)),
            Size = Offset(62, closeSize),
            Radius = M.PillRadius,
            Border = "Outline",
        }, header)
        RegisterControl(pill)
        MakeIcon(pill, "globe", 12, Theme.InactiveText, Theme.Inline, { Position = Offset(7, 7) })
        local pillLabel = Text(pill, { Text = Lang.Code, TextSize = 11, X = 24, RowH = closeSize - 1, Right = 4, Truncate = Enum.TextTruncate.AtEnd })
        pill.MouseEnter:Connect(function() Tween(pill, Fast, { BackgroundColor3 = Theme.HoveredElement }) end)
        pill.MouseLeave:Connect(function() Tween(pill, Fast, { BackgroundColor3 = Theme.Inline }) end)

        local popup = New("TextButton", {
            Bg = "Background",
            AnchorPoint = Vector2.new(1, 0),
            Position = Dim2(1, -(M.Pad + closeSize + M.Gap), 0, M.TopBarH - 4),
            Size = Offset(popupW, 36 + rowH * shown + 5),
            Radius = M.PillRadius,
            Border = "Outline",
            ZIndex = 20,
            Visible = false,
        }, root)
        RegisterControl(popup)
        local toggle = New("TextButton", { Size = Dim2(1, 0, 0, 34), ZIndex = 21 }, popup)
        local toggleLabel = Text(toggle, { Text = L("Auto-translate everything"), X = 10, Right = 46, RowH = 34, ZIndex = 21, Truncate = Enum.TextTruncate.AtEnd })
        local track = New("Frame", {
            Bg = "Element",
            AnchorPoint = Vector2.new(1, 0),
            Position = Dim2(1, -10, 0, 10),
            Size = Offset(26, 14),
            Radius = FULL,
            Border = "Outline",
            ZIndex = 21,
        }, toggle)
        local knob = New("Frame", { Bg = "Text", Position = Offset(2, 2), Size = Offset(10, 10), Radius = FULL, ZIndex = 22 }, track)
        New("Frame", { Bg = "Outline", Position = Offset(0, 34), Size = Dim2(1, 0, 0, 1), ZIndex = 21 }, popup)
        local list = New("ScrollingFrame", {
            Position = Offset(4, 38),
            Size = Dim2(1, -8, 0, rowH * shown),
            CanvasSize = Offset(0, rowH * #Lang.List),
            ScrollBarThickness = 2,
            ScrollBarImageColor3 = Theme.Outline,
            ScrollingDirection = Enum.ScrollingDirection.Y,
            ZIndex = 21,
        }, popup)
        local rows = {}

        local function Paint()
            pillLabel.Text = Lang.Code
            Tween(track, Fast, { BackgroundColor3 = Lang.Auto and Theme.Accent or Theme.Element })
            Tween(knob, Fast, { Position = Offset(Lang.Auto and 14 or 2, 2), BackgroundColor3 = Lang.Auto and Theme.Text or Theme.InactiveText })
            Tween(toggleLabel, Fast, { TextColor3 = Lang.Auto and Theme.Text or Theme.InactiveText })
            for code, row in rows do
                local selected = code == Lang.Code
                row.Button.BackgroundTransparency = selected and 0 or 1
                for _, label in row.Labels do label.TextColor3 = selected and Theme.Text or Theme.InactiveText end
            end
        end

        for index, entry in Lang.List do
            local row = New("TextButton", {
                Bg = "Inline",
                BackgroundTransparency = 1,
                Position = Offset(0, (index - 1) * rowH),
                Size = Dim2(1, -4, 0, rowH),
                Radius = M.Radius,
                ZIndex = 21,
            }, list)
            rows[entry[1]] = { Button = row, Labels = {
                Text(row, { Text = entry[1], X = 8, W = 46, RowH = rowH, ZIndex = 22 }),
                Text(row, { Text = entry[2], X = 56, Right = 4, RowH = rowH, ZIndex = 22, Truncate = Enum.TextTruncate.AtEnd }),
            } }
            row.MouseEnter:Connect(function() row.BackgroundTransparency = 0 end)
            row.MouseLeave:Connect(function() row.BackgroundTransparency = entry[1] == Lang.Code and 0 or 1 end)
            row.Activated:Connect(function()
                popup.Visible = false
                Lang.Configure(entry[1], Lang.Auto)
                Paint()
            end)
        end
        toggle.Activated:Connect(function()
            Lang.Configure(Lang.Code, not Lang.Auto)
            Paint()
        end)
        pill.Activated:Connect(function()
            popup.Visible = not popup.Visible
            if not popup.Visible then return end
            for index, entry in Lang.List do
                if entry[1] == Lang.Code then list.CanvasPosition = Vector2.new(0, math.max(0, (index - shown / 2) * rowH)) end
            end
        end)
        Track(UserInputService.InputBegan:Connect(function(pressed)
            if not popup.Visible or not IsClick(pressed) then return end
            local point = pressed.UserInputType == Enum.UserInputType.Touch and Vector2.new(pressed.Position.X, pressed.Position.Y) or MousePos()
            if not Inside(popup, point) and not Inside(pill, point) then popup.Visible = false end
        end))
        Paint()
    end

    local function NewPage(visible, single)
        local page = New("Frame", {
            Position = Offset(0, M.Pad),
            Size = Dim2(1, 0, 1, -M.Pad * 2),
            Visible = visible,
        }, content)
        if single then
            local column = MakeColumn(page, 1)
            column.Size = Dim2(1, -M.Pad * 2, 1, 0)
            return page, { column }
        end
        return page, { MakeColumn(page, 1), MakeColumn(page, 2) }
    end

    local mainPage, columns = NewPage(true)
    local banner = UnsupportedName and New("Frame", {
        AutomaticSize = Enum.AutomaticSize.Y,
        Position = Offset(M.Pad, 0),
        Size = Dim2(1, -M.Pad * 2, 0, 0),
    }, mainPage)
    if banner then New("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }, banner) end

    local layouts = {}
    local minimumHeight, passes, queued = 0, 0, false
    local function Resize()
        local tallest = 0
        for _, layout in layouts do
            if layout.Parent and layout.Parent.Parent and layout.Parent.Parent.Visible then
                tallest = math.max(tallest, layout.AbsoluteContentSize.Y)
            end
        end
        local factor = holder.AbsoluteSize.Y > 0 and holder.Size.Y.Offset > 0 and holder.AbsoluteSize.Y / holder.Size.Y.Offset or 1
        local height = math.ceil(tallest / math.max(factor, 0.01))
        local top = 0
        if banner and mainPage.Visible then
            top = math.ceil(banner.AbsoluteSize.Y / math.max(factor, 0.01)) + M.SectionGap
            for _, column in columns do
                column.Position = Offset(column.Position.X.Offset, top)
                column.Size = Dim2(0, COLUMN_W, 1, -top)
            end
        end
        local target = M.TopBarH + 1 + M.Pad * 2 + top + height
        target += target % 2
        target = math.max(target, minimumHeight)
        if height > 0 then minimumHeight = target end
        if target ~= WINDOW_H and height > 0 then
            WINDOW_H = target
            holder.Size = Offset(WINDOW_W, WINDOW_H)
            Fit()
        end
    end
    local function QueueResize()
        if queued or passes >= 6 or typing then return end
        queued = true
        task.delay(0, function()
            queued = false
            if closing or not holder.Parent then return end
            passes += 1
            Resize()
        end)
    end
    Relayout = function()
        minimumHeight, passes = 0, 0
        QueueResize()
    end
    Lang.Changed = function()
        if holder.Parent and not closing then Relayout() end
    end
    local function WatchColumns(list)
        for _, column in list do
            local layout = column:FindFirstChildOfClass("UIListLayout")
            table.insert(layouts, layout)
            Track(layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(QueueResize))
        end
    end
    WatchColumns(columns)
    if banner then Track(banner:GetPropertyChangedSignal("AbsoluteSize"):Connect(QueueResize)) end

    local getKey = Section(columns[1], L("Get a key"), "key")
    Paragraph(getKey.Card, getKey.Order(), L("Pick a length, copy a link and open it in your browser. Your key shows up at the end."))

    local hours = 12
    local segment = New("Frame", {
        Bg = "Element",
        Size = Dim2(1, 0, 0, M.InputH),
        Radius = M.Radius,
        Border = "Outline",
        LayoutOrder = getKey.Order(),
    }, getKey.Card)
    Gradient(segment)
    local segmentIndicator = New("Frame", {
        Bg = "Inline",
        Position = Offset(2, 2),
        Size = Dim2(0.5, -4, 1, -4),
        Radius = M.Radius,
        Border = "Outline",
    }, segment)
    local segmentLabels = {}
    local providerHolder = New("Frame", {
        AutomaticSize = Enum.AutomaticSize.Y,
        Size = Dim2(1, 0, 0, 0),
        LayoutOrder = getKey.Order(),
    }, getKey.Card)
    New("UIListLayout", { Padding = UDim.new(0, M.Gap), SortOrder = Enum.SortOrder.LayoutOrder }, providerHolder)

    local SetStatus
    local providerButtons = {}

    local function RenderProviders()
        for _, existing in providerButtons do existing.Instance:Destroy() end
        table.clear(providerButtons)
        for index, provider in config.Links[hours] do
            local button = Button(providerHolder, { Text = L("Copy {0} link", provider.Name), Order = index })
            button.OnClick(function()
                if type(provider.Url) ~= "string" or not provider.Url:match("^https://") then
                    Notify(L("This key link isn't set up yet."), "error")
                    return
                end
                CopyText(provider.Url, L("{0} link copied. Open it in your browser.", provider.Name))
                SetStatus("info", L("Finish the {0} steps, then paste your key below.", provider.Name))
            end)
            table.insert(providerButtons, button)
        end
        Lang.Put(getKey.Aside, L("{0} hours", hours))
        Relayout()
    end

    local function SelectHours(value)
        hours = value
        Tween(segmentIndicator, Soft, { Position = value == 12 and Offset(2, 2) or Dim2(0.5, 2, 0, 2) })
        for option, label in segmentLabels do
            Tween(label, Fast, { TextColor3 = option == value and Theme.Text or Theme.InactiveText })
        end
        RenderProviders()
    end

    for index, value in { 12, 24 } do
        local option = New("TextButton", {
            Position = UDim2.fromScale((index - 1) * 0.5, 0),
            Size = UDim2.fromScale(0.5, 1),
            ZIndex = 2,
        }, segment)
        RegisterControl(option)
        segmentLabels[value] = New("TextLabel", {
            Fg = value == hours and "Text" or "InactiveText",
            Text = L("{0} hours", value),
            TextSize = 13,
            TextXAlignment = Enum.TextXAlignment.Center,
            Position = Offset(0, CapOffset(M.InputH - 2, 13)),
            Size = Dim2(1, 0, 0, M.InputH - 2),
            ZIndex = 2,
        }, option)
        option.Activated:Connect(function() SelectHours(value) end)
    end
    RenderProviders()

    local redeem = Section(columns[1], L("Redeem"), "check")
    local field = New("Frame", {
        Bg = "Element",
        Size = Dim2(1, 0, 0, M.InputH),
        Radius = M.Radius,
        Border = "Outline",
        LayoutOrder = redeem.Order(),
    }, redeem.Card)
    Gradient(field)
    local fieldStroke = field:FindFirstChildOfClass("UIStroke")
    local fieldHit = New("TextButton", {
        Size = Dim2(1, 0, 1, 0),
        ZIndex = 1,
    }, field)
    RegisterControl(fieldHit)
    local input = New("TextBox", {
        ZIndex = 2,
        Fg = "Text",
        PlaceholderText = L("Paste your key..."),
        PlaceholderColor3 = Theme.InactiveText,
        Text = "",
        TextSize = 13,
        Position = Offset(7, CapOffset(M.InputH - 2, 13)),
        Size = Dim2(1, -14, 0, 18),
        ClearTextOnFocus = false,
        ClipsDescendants = true,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, field)
    RegisterControl(input)
    fieldHit.Activated:Connect(function()
        if input.TextEditable and not input:IsFocused() then input:CaptureFocus() end
    end)

    local actionRow = ButtonRow(redeem.Card, redeem.Order())
    local unlock = Button(actionRow, { Text = L("Unlock"), Order = 1, Size = UDim2.fromScale(0, 1), Primary = true })
    local statusLabel = Paragraph(redeem.Card, redeem.Order(), "")

    if banner then
        local warn = Section(banner, L("Unsupported executor"), "alert", Theme.Warning)
        local warnRow = New("Frame", {
            AutomaticSize = Enum.AutomaticSize.Y,
            Size = Dim2(1, 0, 0, M.ButtonH),
            LayoutOrder = warn.Order(),
        }, warn.Card)
        local warnText = Paragraph(warnRow, 0,
            UnsupportedMalware
                and L("{0} is not supported and is malware. Change your executor now. Get a safe, supported executor at {1}.",
                    ("<font color=\"%s\">%s</font>"):format(Hex(Theme.Text), UnsupportedName), ("<font color=\"%s\">nobulem.com/executors</font>"):format(Hex(Theme.Warning)))
                or L("{0} isn't supported, so the script may break or not load at all. Get a supported executor at {1}.",
                    ("<font color=\"%s\">%s</font>"):format(Hex(Theme.Text), UnsupportedName), ("<font color=\"%s\">nobulem.com/executors</font>"):format(Hex(Theme.Warning))))
        warnText.Size = Dim2(1, -150, 0, 0)
        local copyLink = Button(warnRow, {
            Text = L("Copy link"),
            Size = Offset(130, M.ButtonH),
            Callback = function() CopyText(config.ExecutorsUrl, L("Executors link copied. Open it in your browser.")) end,
        })
        copyLink.Instance.AnchorPoint = Vector2.new(1, 0.5)
        copyLink.Instance.Position = Dim2(1, 0, 0.5, 0)
    end

    local lifetime = Section(columns[2], L("Lifetime"), "gem")
    Lang.Put(lifetime.Aside, L("skip the links"))
    local priceRow = Row(lifetime.Card, lifetime.Order(), 24)
    Text(priceRow, {
        Text = Sale and ("%s <font size=\"13\" color=\"%s\"><s>%s</s></font>"):format(config.LifetimePrice, Hex(Theme.InactiveText), Sale.OldPrice)
            or L("{0}{1}{2}", config.LifetimePrice .. (" <font size=\"12\" color=\"%s\">"):format(Hex(Theme.InactiveText)), L("one time"), "</font>"),
        TextSize = 20,
        Weight = Enum.FontWeight.Bold,
        RowH = 24,
        Rich = true,
    })
    if Sale then
        local codePill = New("TextButton", {
            BackgroundColor3 = Theme.Accent,
            BackgroundTransparency = 0,
            AnchorPoint = Vector2.new(1, 0),
            Position = Dim2(1, 0, 0, 1),
            Size = Offset(86, 22),
            Radius = M.PillRadius,
        }, priceRow)
        RegisterControl(codePill)
        Text(codePill, {
            Text = Sale.Code .. " " .. Sale.Label,
            TextSize = 12,
            Weight = Enum.FontWeight.Bold,
            RowH = 22,
            Align = Enum.TextXAlignment.Center,
        })
        codePill.Activated:Connect(function() CopyText(Sale.Code, L("Code {0} copied. Enter it at checkout.", Sale.Code)) end)
    end
    CheckRow(lifetime, L("No keys or links, ever"))
    CheckRow(lifetime, L("Every current and future script"))
    CheckRow(lifetime, L("Priority updates and support"))
    Paragraph(lifetime.Card, lifetime.Order(),
        L("{0} {1}", L("Premium starts at {0} for one month.", ("<font color=\"%s\">%s</font>"):format(Hex(Theme.Text), config.MonthlyPrice)), UsageLine()))
    local buyRow = ButtonRow(lifetime.Card, lifetime.Order())
    Button(buyRow, { Text = L("Checkout"), Order = 1, Size = UDim2.fromScale(0, 1), Primary = true, Callback = CopyCheckout })
    Button(buyRow, {
        Text = L("All plans"),
        Order = 2,
        Size = UDim2.fromScale(0, 1),
        Callback = function() CopyText(config.BuyUrl, L("Pricing link copied. Paste it in your browser.")) end,
    })

    local support = Section(columns[2], L("Support"), "globe")
    local executorName, executorVersion = GetExecutorName()
    local known = executorName ~= "Unknown"
    local statusColor = UnsupportedName and Theme.Warning or (known and Theme.Success or Theme.InactiveText)
    Lang.Put(support.Aside, UnsupportedName and L("unsupported") or (known and L("supported") or ""))
    support.Aside.TextColor3 = statusColor
    local setupRow = Row(support.Card, support.Order(), 22)
    New("Frame", { BackgroundColor3 = statusColor, BackgroundTransparency = 0, Position = Offset(1, 8), Size = Offset(6, 6), Radius = FULL }, setupRow)
    Text(setupRow, {
        Text = executorVersion and ("%s <font color=\"%s\">v%s</font>"):format(executorName, Hex(Theme.InactiveText), (executorVersion:gsub("^[vV]", ""))) or executorName,
        X = 14,
        Right = 70,
        RowH = 22,
        Rich = true,
        Truncate = Enum.TextTruncate.AtEnd,
    })
    local devicePill = New("Frame", {
        Bg = "Element",
        AnchorPoint = Vector2.new(1, 0),
        Position = Dim2(1, 0, 0, 1),
        Size = Offset(40, 20),
        Radius = M.PillRadius,
        Border = "Outline",
    }, setupRow)
    local deviceLabel = Text(devicePill, {
        Text = L(GetDeviceType()),
        Fg = "InactiveText",
        TextSize = 11,
        RowH = 20,
        Align = Enum.TextXAlignment.Center,
    })
    local function FitPill() devicePill.Size = Offset(math.ceil(deviceLabel.TextBounds.X) + 16, 20) end
    Track(deviceLabel:GetPropertyChangedSignal("TextBounds"):Connect(FitPill))
    FitPill()
    local supportRow = ButtonRow(support.Card, support.Order())
    Button(supportRow, {
        Text = "Discord",
        Order = 1,
        Size = UDim2.fromScale(0, 1),
        Callback = function() CopyText(config.DiscordInvite, L("Discord invite copied.")) end,
    })
    Button(supportRow, {
        Text = L("Copy HWID"),
        Order = 2,
        Size = UDim2.fromScale(0, 1),
        Callback = function() CopyText(GetHWID(), L("HWID copied. Send it to support for a key reset.")) end,
    })

    local statusKind, statusKey = "idle", nil
    local focused = false
    local StatusColors = { idle = Theme.InactiveText, info = Theme.InactiveText, loading = Theme.Warning, success = Theme.Success, error = Theme.Error }

    local function PaintField()
        local color = Theme.Outline
        if statusKind == "error" or statusKind == "success" then
            color = StatusColors[statusKind]
        elseif focused then
            color = Theme.Accent
        end
        Tween(fieldStroke, Fast, { Color = color })
    end

    SetStatus = function(kind, text)
        statusKind = kind
        statusKey = ExtractKey(input.Text)
        local previous = statusLabel.Text
        Lang.Put(statusLabel, text)
        if statusLabel.Text ~= previous then Relayout() end
        Tween(statusLabel, Fast, { TextColor3 = StatusColors[kind] or Theme.InactiveText })
        PaintField()
    end

    local function UpdateCounter()
        local letters = select(2, ExtractKey(input.Text):gsub("%a", ""))
        local valid = IsValidKeyFormat(ExtractKey(input.Text))
        redeem.Aside.Text = ("%d / 32"):format(math.min(letters, 99))
        redeem.Aside.TextColor3 = valid and Theme.Success or (letters > 32 and Theme.Error or Theme.InactiveText)
    end

    local function SetBusy(busy)
        State.busy = busy
        unlock.SetEnabled(not busy)
        input.TextEditable = not busy
        unlock.SetText(busy and L("Checking...") or L("Unlock"))
    end

    local function Lift()
        if not typing or closing or not holder.Parent then return end
        if not UserInputService.OnScreenKeyboardVisible then return end
        local keyboardTop = UserInputService.OnScreenKeyboardPosition.Y
        if keyboardTop <= 0 then return end
        local fieldTop = field.AbsolutePosition.Y - Gui.AbsolutePosition.Y
        local overlap = fieldTop + field.AbsoluteSize.Y + 20 - keyboardTop
        local shift = math.min(overlap, fieldTop - 8)
        if shift < 1 then return end
        liftedFrom = liftedFrom or holder.Position
        holder.Position -= Offset(0, math.ceil(shift))
    end

    local liftQueued = false
    local function QueueLift()
        if not typing or liftQueued then return end
        liftQueued = true
        task.delay(0.15, function()
            liftQueued = false
            Lift()
        end)
    end

    local lowerToken = 0
    local function BeginTyping()
        lowerToken += 1
        if not IsPhone or closing then return end
        typing = true
        QueueLift()
    end

    local function EndTyping()
        if not typing then return end
        lowerToken += 1
        local token = lowerToken
        task.spawn(function()
            local deadline = os.clock() + 3
            repeat
                task.wait(0.35)
                if token ~= lowerToken or closing or not holder.Parent then return end
            until not UserInputService.OnScreenKeyboardVisible or os.clock() > deadline
            typing = false
            if liftedFrom then holder.Position = liftedFrom end
            liftedFrom = nil
            Fit()
            Relayout()
        end)
    end

    Track(UserInputService:GetPropertyChangedSignal("OnScreenKeyboardVisible"):Connect(QueueLift))
    Track(UserInputService:GetPropertyChangedSignal("OnScreenKeyboardPosition"):Connect(QueueLift))

    local function Shake()
        if IsPhone then return end
        local base = holder.Position
        task.spawn(function()
            for _, offset in { 8, -7, 5, -3, 0 } do
                Tween(holder, TweenInfo.new(0.05), { Position = base + Offset(offset, 0) }).Completed:Wait()
            end
        end)
    end

    Track(root.InputBegan:Connect(function(dragStart)
        if not IsClick(dragStart) then return end
        local touch = dragStart.UserInputType == Enum.UserInputType.Touch
        local function Point()
            if touch then return Vector2.new(dragStart.Position.X, dragStart.Position.Y) end
            return MousePos()
        end
        local start = Point()
        if OverControl(start) or input:IsFocused() then return end
        local origin = holder.Position
        local threshold = touch and 8 or 1
        local dragging = false
        local step, ended
        step = Track(RunService.RenderStepped:Connect(function()
            local delta = Point() - start
            if not dragging then
                if delta.Magnitude < threshold then return end
                dragging = true
                liftedFrom = nil
            end
            moved = true
            local screen = Gui and Gui.AbsoluteSize or Vector2.new(1920, 1080)
            local half = holder.AbsoluteSize / 2
            local x = math.clamp(origin.X.Offset + delta.X, 60 - half.X, screen.X - 60 + half.X)
            local y = math.clamp(origin.Y.Offset + delta.Y, half.Y, math.max(half.Y, screen.Y - 30 + half.Y))
            holder.Position = Offset(round(x), round(y))
        end))
        ended = Track(UserInputService.InputEnded:Connect(function(released)
            if IsClick(released) then
                step:Disconnect()
                ended:Disconnect()
            end
        end))
    end))

    local controller = {}

    local function Destroy()
        for _, connection in connections do
            pcall(function() connection:Disconnect() end)
        end
        table.clear(connections)
        if holder.Parent then holder:Destroy() end
        if Window == controller then Window = nil end
        if getgenv().NobulemKeySystemCleanup == Destroy then getgenv().NobulemKeySystemCleanup = nil end
    end
    getgenv().NobulemKeySystemCleanup = Destroy

    function controller.Close(callback)
        if closing then return end
        closing = true
        scale.Parent = holder
        Tween(scale, Fast, { Scale = fit * 0.97 })
        Fade(holder, false, Fast, function()
            Destroy()
            if callback then callback() end
        end)
    end

    function controller.ShowSuccess(details)
        closeButton.Visible = false
        local page, successColumns = NewPage(false, true)
        WatchColumns(successColumns)
        local done = Section(successColumns[1], L("Unlocked"), "check")
        local headline = Row(done.Card, done.Order(), 22)
        Text(headline, { Text = L("You're in."), TextSize = 18, Weight = Enum.FontWeight.Bold, RowH = 22 })
        local detail = L("Starting {0} now.", GameName)
        if details.ExpiresAt then
            detail = L("{0} {1}", detail, L("Your key is good for another {0}.", ("<font color=\"%s\">%s</font>"):format(
                Hex(Theme.Text), FormatDuration(details.ExpiresAt - os.time()))))
        end
        Paragraph(done.Card, done.Order(), detail)

        mainPage.Visible = false
        page.Visible = true
        page.Position = Offset(0, M.Pad + 10)
        Tween(page, Soft, { Position = Offset(0, M.Pad) })
        Relayout()

        local finished = false
        local function Continue()
            if finished then return end
            finished = true
            details.OnContinue()
        end

        if details.Lifetime or not config.ShowPremiumPopup then
            task.delay(1.1, Continue)
            return
        end

        local upsell = Section(successColumns[1], L("Make this your last key"), "gem")
        Paragraph(upsell.Card, upsell.Order(),
            L("Free keys run out. Lifetime is {0}, paid once: no links, every script, forever.",
                ("<font color=\"%s\">%s</font>"):format(Hex(Theme.Text), config.LifetimePrice .. (Sale and " (" .. Sale.Code .. " " .. Sale.Label .. ")" or ""))))
        local buttons = ButtonRow(upsell.Card, upsell.Order())
        local buy = Button(buttons, { Text = L("Go keyless"), Order = 1, Size = UDim2.fromScale(0, 1), Primary = true })
        local skip = Button(buttons, { Text = L("Continue"), Order = 2, Size = UDim2.fromScale(0, 1) })
        local track = New("Frame", {
            Bg = "Element",
            Size = Dim2(1, 0, 0, 3),
            Radius = FULL,
            LayoutOrder = upsell.Order(),
        }, upsell.Card)
        local bar = New("Frame", { Bg = "Accent", Size = Dim2(1, 0, 1, 0), Radius = FULL }, track)
        Tween(bar, TweenInfo.new(config.UpsellSeconds, Enum.EasingStyle.Linear), { Size = Dim2(0, 0, 1, 0) })

        buy.OnClick(function()
            CopyCheckout()
            Continue()
        end)
        skip.OnClick(Continue)
        task.spawn(function()
            for remaining = config.UpsellSeconds, 1, -1 do
                if finished then return end
                skip.SetText(L("Continue ({0})", remaining))
                task.wait(1)
            end
            Continue()
        end)
    end

    controller.Destroy = Destroy
    controller.SetStatus = SetStatus
    controller.SetBusy = SetBusy
    controller.Shake = Shake
    controller.Input = input
    Window = controller

    local function Submit(raw)
        if State.busy or State.accepted then return end
        local key = ExtractKey(raw)
        if key == "" then
            SetStatus("error", L("Paste your key first."))
            Shake()
            return
        end
        if not IsValidKeyFormat(key) then
            SetStatus("error", L("That doesn't look like a key. Keys are exactly 32 letters."))
            Shake()
            return
        end
        if input.Text ~= key then input.Text = key end
        SetBusy(true)
        SetStatus("loading", L("Checking your key..."))
        task.spawn(function()
            local result = CheckKey(key)
            if Window ~= controller then return end
            if not result.ok then
                SetBusy(false)
                ClearKeyGlobals()
                if result.kind == "dead" then ForgetSavedKey(key) end
                SetStatus("error", result.message)
                Notify(result.message, "error", 5)
                Shake()
                return
            end

            State.accepted = true
            SetBusy(false)
            if input:IsFocused() then input:ReleaseFocus() end
            SetStatus("success", L("Key accepted."))
            Notify(L("Key accepted."), "success", 3)
            if result.unverified then
                StartScript(key, result.sdk, result)
                return
            end
            SaveKey(key)
            local isLifetime = IsLifetimeKey(key, result.expiresAt, result.neverExpires)
            if NoteKeyInUse(key) and not isLifetime then CountCheckpoint() end
            task.wait(0.35)
            if Window ~= controller then return end
            controller.ShowSuccess({
                Lifetime = isLifetime,
                ExpiresAt = result.expiresAt,
                OnContinue = function() StartScript(key, result.sdk, result) end,
            })
        end)
    end

    closeButton.Activated:Connect(function()
        controller.Close(function()
            if not State.accepted then
                DestroyGui()
                ClearKeyGlobals()
                getgenv().NobulemKeySystemClosed = true
                getgenv().nobulem_loader_started = nil
                RecordStatus("stopped")
            end
        end)
    end)

    unlock.OnClick(function() Submit(input.Text) end)

    local idleText = L("Paste a key and press Unlock.")
    local lastAuto = nil
    Track(input:GetPropertyChangedSignal("Text"):Connect(function()
        UpdateCounter()
        if State.busy then return end
        local key = ExtractKey(input.Text)
        if statusKind == "error" and key ~= statusKey then SetStatus("idle", idleText) end
        if IsValidKeyFormat(key) and key ~= lastAuto then
            lastAuto = key
            task.delay(0.25, function()
                if Window == controller and ExtractKey(input.Text) == key then Submit(key) end
            end)
        end
    end))
    Track(input.Focused:Connect(function()
        focused = true
        PaintField()
        BeginTyping()
    end))
    Track(input.FocusLost:Connect(function(enter)
        focused = false
        EndTyping()
        PaintField()
        if enter then Submit(input.Text) end
    end))

    SetStatus("idle", idleText)
    if opts.Prefill then
        lastAuto = ExtractKey(opts.Prefill)
        input.Text = opts.Prefill
    end
    UpdateCounter()
    if opts.Status then SetStatus(opts.Status[1], opts.Status[2]) end

    if IsChristmas and not IsPhone then
        local snow = New("Frame", { Name = "Snow", Size = Dim2(1, 0, 1, 0), ClipsDescendants = true, ZIndex = 8 }, root)
        snow:SetAttribute("NoFade", true)
        local rng = Random.new()
        local flakes = {}
        for _ = 1, 40 do
            local size = rng:NextInteger(2, 5)
            local frame = New("Frame", { Size = Offset(size, size), Radius = FULL, ZIndex = 8 }, snow)
            frame.BackgroundColor3 = Color3.new(1, 1, 1)
            frame.BackgroundTransparency = 1
            table.insert(flakes, {
                Frame = frame, X = rng:NextNumber(), Y = rng:NextNumber(-20, WINDOW_H),
                Speed = 14 + size * 7 + rng:NextNumber(0, 10), Sway = rng:NextNumber(4, 14), Rate = rng:NextNumber(0.6, 1.6),
                Phase = rng:NextNumber(0, math.pi * 2), Base = 0.25 + (5 - size) * 0.1 + rng:NextNumber(0, 0.15),
            })
        end
        local alpha = 0
        Track(RunService.RenderStepped:Connect(function(dt)
            alpha = math.clamp(alpha + (closing and -dt * 8 or dt * 4), 0, 1)
            local area = snow.AbsoluteSize
            if area.X <= 0 then return end
            local height = area.Y / (holder:FindFirstChildOfClass("UIScale") and holder:FindFirstChildOfClass("UIScale").Scale or 1)
            local width = area.X / (area.Y / height)
            for _, flake in flakes do
                flake.Y += flake.Speed * dt
                flake.Phase += flake.Rate * dt
                if flake.Y > height + 6 then
                    flake.Y = -6
                    flake.X = rng:NextNumber()
                end
                flake.Frame.Position = Offset(round(flake.X * width + math.sin(flake.Phase) * flake.Sway), round(flake.Y))
                flake.Frame.BackgroundTransparency = 1 - (1 - flake.Base) * alpha
            end
        end))

        local decor = New("Frame", { Name = "Decor", Size = Dim2(1, 0, 1, 0), ZIndex = 2 }, holder)
        local drifts = {}
        for index, side in { { X = 0, Offset = 12, Bumps = { 7, 15, 20, 14, 17, 9, 4 } }, { X = 1, Offset = -146, Bumps = { 4, 10, 16, 13, 21, 15, 7 } } } do
            local clip = New("Frame", { Position = Dim2(side.X, side.Offset, 0, -22), Size = Offset(134, 23), ClipsDescendants = true }, decor)
            local drift = New("Frame", { Position = Offset(0, 23), Size = Dim2(1, 0, 1, 0) }, clip)
            for layer, color in { RGB(255, 255, 255), RGB(198, 212, 236) } do
                for bump, height in side.Bumps do
                    local lift = layer == 1 and height or height * 0.4
                    New("Frame", {
                        BackgroundColor3 = color, BackgroundTransparency = 0, AnchorPoint = Vector2.new(0.5, 0), Radius = FULL, ZIndex = layer,
                        Position = Offset(19 + (bump - 1) * 16, round(23 - lift)), Size = Offset(38, 38),
                    }, drift)
                end
            end
            drifts[index] = drift
        end
        local unit, sag, wire = 96, 11, RGB(74, 74, 82)
        local colors = { RGB(240, 70, 78), RGB(56, 186, 122), RGB(255, 201, 71), RGB(84, 148, 255) }
        local lights = New("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = Dim2(0.5, 0, 1, 0), Size = Dim2(1, -8, 0, 26), ClipsDescendants = true }, decor)
        local bulbs = {}
        local function Drop(t) return 1 + 4 * sag * t * (1 - t) end
        local count = math.ceil((WINDOW_W - 8) / unit)
        for index = 1, count do
            local strand = New("Frame", { Position = Offset(round((WINDOW_W - 8 - count * unit) / 2) + (index - 1) * unit, 0), Size = Offset(unit, 26) }, lights)
            for segment = 1, 6 do
                local from, to = (segment - 1) / 6, segment / 6
                local rise, run = Drop(to) - Drop(from), unit / 6
                New("Frame", {
                    BackgroundColor3 = wire, BackgroundTransparency = 0, AnchorPoint = Vector2.new(0.5, 0.5), Rotation = math.deg(math.atan2(rise, run)),
                    Position = Offset((from + to) / 2 * unit, (Drop(from) + Drop(to)) / 2), Size = Offset(math.sqrt(rise * rise + run * run) + 0.6, 1),
                }, strand)
            end
            for slot = 1, 3 do
                local t = (slot - 0.5) / 3
                local x, y = round(t * unit), round(Drop(t))
                local color = colors[((index - 1) * 3 + slot - 1) % #colors + 1]
                New("Frame", { BackgroundColor3 = wire, BackgroundTransparency = 0, Position = Offset(x - 2, y), Size = Offset(4, 3), ZIndex = 2 }, strand)
                local bulb = New("Frame", { BackgroundColor3 = color, BackgroundTransparency = 0, Position = Offset(x - 3, y + 2), Size = Offset(6, 9), Radius = FULL, ZIndex = 3 }, strand)
                table.insert(bulbs, { Frame = bulb, Color = color, Dim = color:Lerp(Color3.new(0, 0, 0), 0.68), Phase = (index * 3 + slot) * 1.9 })
            end
        end
        local clock, due, settled = 0, 0, 0
        Track(RunService.RenderStepped:Connect(function(dt)
            clock += dt
            if settled < 1 then
                settled = math.min(settled + dt / 12, 1)
                for _, drift in drifts do drift.Position = Offset(0, round(23 * (1 - settled) ^ 2)) end
            end
            if clock < due then return end
            due = clock + 0.08
            for _, bulb in bulbs do
                bulb.Frame.BackgroundColor3 = bulb.Dim:Lerp(bulb.Color, math.clamp(0.62 + math.sin(clock * 2.1 + bulb.Phase) * 0.6, 0, 1))
            end
        end))
    end

    scale.Scale = fit * 0.97
    scale.Parent = holder
    Tween(scale, Smooth, { Scale = fit }).Completed:Connect(function()
        opening = false
        if not closing then
            scale.Scale = fit
            scale.Parent = fit < 1 and holder or nil
            Relayout()
        end
    end)
    Fade(holder, true, Smooth)
    return controller
end

local function ProvidedKey()
    local env = getgenv()
    for _, value in { LoaderConfig.ScriptKey, env.script_key, _G.script_key } do
        if type(value) == "string" then
            local key = ExtractKey(value)
            if key ~= "" then return key end
        end
    end
    return nil
end

local Silent = IsSilent()

if UnsupportedName and not Silent then
    if UnsupportedMalware then
        Notify(L("{0} is not supported and is malware. Change your executor now: {1}", UnsupportedName, "nobulem.com/executors"), "warning", 20)
    else
        Notify(L("{0} isn't supported. Get a supported executor at {1}", UnsupportedName, "nobulem.com/executors"), "warning", 12)
    end
end

local providedKey = ProvidedKey()
local savedKey = LoadSavedKey()
local candidates = {}
if providedKey and IsValidKeyFormat(providedKey) then table.insert(candidates, providedKey) end
if savedKey and IsValidKeyFormat(savedKey) and savedKey ~= providedKey then table.insert(candidates, savedKey) end

if #candidates == 0 then RecordStatus("input") end
local lastFailure = nil
for _, key in candidates do
    local isSaved = key == savedKey
    local result = CheckKey(key)
    if result.ok and result.unverified then
        State.accepted = true
        StartScript(key, result.sdk, result)
        return
    end
    if result.ok then
        State.accepted = true
        SaveKey(key)
        local isLifetime = IsLifetimeKey(key, result.expiresAt, result.neverExpires)
        if NoteKeyInUse(key) and not isSaved and not isLifetime then CountCheckpoint() end
        if not Silent then
            Notify(isSaved and L("Welcome back. Starting {0}.", GameName) or L("Key accepted. Starting {0}.", GameName), "success", 4)
        end
        if config.ShowPremiumPopup and not isLifetime and not Silent then
            Notify(L("Skip keys: Lifetime is {0} once at {1}", config.LifetimePrice .. (Sale and " (" .. Sale.Code .. " " .. Sale.Label .. ")" or ""), "nobulem.com"), "info", 6)
        end
        StartScript(key, result.sdk, result)
        return
    end

    ClearKeyGlobals()
    if result.kind == "dead" and isSaved then ForgetSavedKey(key) end
    if not lastFailure then lastFailure = { key = key, result = result } end
end

if lastFailure then
    local result = lastFailure.result
    if result.kind == "dead" then
        OpenWindow({ Status = { "error", result.message } })
    elseif result.kind == "transient" then
        OpenWindow({ Prefill = lastFailure.key, Status = { "error", L("{0} {1}", result.message, L("Press Unlock to retry.")) } })
    else
        OpenWindow({ Prefill = lastFailure.key, Status = { "error", result.message } })
    end
elseif providedKey then
    OpenWindow({ Prefill = providedKey, Status = { "error", L("That doesn't look like a key. Keys are exactly 32 letters.") } })
else
    OpenWindow()
end

end

local ok = pcall(OpenBundledKeyWindow, getgenv().NobulemLoaderConfig)
getgenv().nobulem_loader_started = nil
if not ok then
    RecordStatus("error")
    Notify("인증 창을 열지 못했어요. 연결을 확인한 뒤 다시 시도해 주세요.", "error", 12)
    getgenv().NobulemLoaderConfig = nil
end
