local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local LocalPlayer = Players.LocalPlayer

local Module = {}

-- Colours and fonts copied from RarelyWinUI's theme so the loader matches the rest of the UI
local T = {
    Surface = Color3.fromRGB(29, 30, 33),
    Surface3 = Color3.fromRGB(48, 49, 52),
    Stroke = Color3.fromRGB(7, 8, 9),
    Text = Color3.fromRGB(242, 243, 245),
    Muted = Color3.fromRGB(158, 160, 165),
    Accent = Color3.fromRGB(210, 212, 216),
}

local ACCENT_SHADOW = Color3.fromRGB(139, 92, 246)
local BORDER = Color3.fromRGB(88, 90, 96)
local RED, GREEN = Color3.fromRGB(255, 77, 77), Color3.fromRGB(74, 222, 128)
local STATUS = {
    success = {Icon = "circle-check", Color = GREEN},
    error = {Icon = "circle-alert", Color = RED},
    banned = {Icon = "ban", Color = RED},
    warning = {Icon = "triangle-alert", Color = Color3.fromRGB(240, 200, 110)},
    info = {Icon = "info", Color = T.Accent},
}

local ROOT_DIR = "RarelyWin"
local CACHE_DIR = ROOT_DIR .. "/cache"
local LUCIDE_URL = "https://raw.githubusercontent.com/notpoiu/lucide-roblox-direct/refs/heads/main/source.lua"
local LUCIDE_CACHE = CACHE_DIR .. "/lucide.lua"

local function ensureFolder(path)
    if not (makefolder and isfolder) then return end
    local built
    for part in string.gmatch(path, "[^/]+") do
        built = built and (built .. "/" .. part) or part
        if not isfolder(built) then pcall(makefolder, built) end
    end
end

local lucide = nil
local function getLucide()
    if lucide ~= nil then return lucide or nil end
    lucide = false
    local source
    if isfile and isfile(LUCIDE_CACHE) then
        local ok, text = pcall(readfile, LUCIDE_CACHE)
        if ok then source = text end
    end
    if not source then
        local ok, body = pcall(game.HttpGet, game, LUCIDE_URL)
        if ok and type(body) == "string" then
            source = body
            if writefile then
                ensureFolder(CACHE_DIR)
                pcall(writefile, LUCIDE_CACHE, body)
            end
        end
    end
    if source then
        local ok, module = pcall(function() return (loadstring(source))() end)
        if ok and type(module) == "table" then lucide = module end
    end
    return lucide or nil
end

local iconCache = {}
local function getIcon(name)
    if iconCache[name] then return iconCache[name] end
    local module = getLucide()
    if not module then return nil end
    local getter = module.GetAsset or module.getAsset
    if type(getter) ~= "function" then return nil end
    local ok, result = pcall(getter, name)
    if not ok then ok, result = pcall(getter, module, name) end
    local asset = result
    if type(result) == "string" then asset = {Url = result, ImageRectOffset = Vector2.zero, ImageRectSize = Vector2.zero} end
    if ok and type(asset) == "table" and type(asset.Url) == "string" then
        iconCache[name] = asset
        return asset
    end
    return nil
end

local function applyIcon(image, name)
    local asset = getIcon(name)
    if not asset then return end
    image.Image, image.ImageRectOffset, image.ImageRectSize = asset.Url, asset.ImageRectOffset, asset.ImageRectSize
end

local function create(className, props)
    local object = Instance.new(className)
    for key, value in pairs(props or {}) do object[key] = value end
    return object
end

local function tween(object, time, props, style)
    local animation = TweenService:Create(object, TweenInfo.new(time, style or Enum.EasingStyle.Quart, Enum.EasingDirection.Out), props)
    animation:Play()
    return animation
end

local function addRound(parent, radius)
    create("UICorner", {CornerRadius = UDim.new(0, radius), Parent = parent})
end

local function stroke(parent, color, thickness)
    return create("UIStroke", {Color = color, Thickness = thickness or 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = parent})
end

local function padding(parent, left, right)
    create("UIPadding", {PaddingLeft = UDim.new(0, left), PaddingRight = UDim.new(0, right or left), Parent = parent})
end

local function label(parent, text, size, font, color)
    return create("TextLabel", {
        BackgroundTransparency = 1, BorderSizePixel = 0, Text = text or "", TextColor3 = color or T.Text,
        TextSize = size, Font = font, TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center, Parent = parent,
    })
end

local function icon(parent, name, size, color)
    local asset = getIcon(name)
    return create("ImageLabel", {
        BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromOffset(size, size),
        Image = asset and asset.Url or "", ImageRectOffset = asset and asset.ImageRectOffset or Vector2.zero,
        ImageRectSize = asset and asset.ImageRectSize or Vector2.zero, ImageColor3 = color or T.Text, Parent = parent,
    })
end

-- Drag by the handle; the target keeps its scale-based position
local function dragify(handle, target, connect)
    local dragging, dragStart, startPosition
    connect(handle.InputBegan, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging, dragStart, startPosition = true, input.Position, target.Position
        end
    end)
    connect(UserInputService.InputChanged, function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - dragStart
            target.Position = UDim2.new(startPosition.X.Scale, startPosition.X.Offset + delta.X, startPosition.Y.Scale, startPosition.Y.Offset + delta.Y)
        end
    end)
    connect(UserInputService.InputEnded, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then dragging = false end
    end)
end

-- Pills: open by growing and fading in; removal shrinks them away
local function dismissStatus(list, pill)
    for index, item in ipairs(list) do
        if item == pill then
            table.remove(list, index)
            tween(pill, .22, {Size = UDim2.new(1, 0, 0, 0)}, Enum.EasingStyle.Quint)
            task.delay(.23, function() pill:Destroy() end)
            return
        end
    end
end

function Module.Create(options)
    options = options or {}
    local width = options.Width or 440
    -- Discord row is shown only when a link is given and ShowDiscord is not false
    local showDiscord = options.ShowDiscord ~= false and (options.DiscordLink or "") ~= ""
    local cardHeight = 204 + (showDiscord and 44 or 0)
    local statusDuration = options.StatusDuration
    if statusDuration == nil then statusDuration = 4 end
    local loader = {
        Busy = false, Closed = false, Statuses = {}, StatusOrder = 0,
        MaxStatuses = options.MaxStatuses or 3, StatusDuration = statusDuration,
    }
    local connections = {}
    local function connect(signal, callback)
        table.insert(connections, signal:Connect(callback))
    end

    local parent = options.Parent
    if not parent then
        local ok, hui = pcall(function() return gethui and gethui() end)
        parent = (ok and hui) or game:GetService("CoreGui")
    end
    local gui = create("ScreenGui", {
        Name = options.Name or ("RarelyWinLoader_" .. HttpService:GenerateGUID(false)),
        ResetOnSpawn = false, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    })
    pcall(function() gui.Parent = parent end)
    if not gui.Parent and LocalPlayer then gui.Parent = LocalPlayer:WaitForChild("PlayerGui") end
    loader.Gui = gui

    -- The holder keeps the card centred; status pills grow downward below it, so the card never moves
    local holder = create("Frame", {
        Name = "LoaderHolder", AnchorPoint = Vector2.new(.5, 0), BackgroundTransparency = 1,
        Position = UDim2.new(.5, 0, .5, -math.floor(cardHeight / 2)), Size = UDim2.fromOffset(width, 0),
        AutomaticSize = Enum.AutomaticSize.Y, Parent = gui,
    })
    create("UIListLayout", {Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder, Parent = holder})
    local holderScale = create("UIScale", {Scale = .94, Parent = holder})

    local card = create("CanvasGroup", {
        Name = "Card", BackgroundColor3 = T.Surface, BorderSizePixel = 0, GroupTransparency = 1,
        Size = UDim2.fromOffset(width, cardHeight), LayoutOrder = 1, Parent = holder,
    })
    addRound(card, 15); stroke(card, T.Stroke, 2)

    local titleHolder = create("Frame", {BackgroundTransparency = 1, Position = UDim2.fromOffset(22, 12), Size = UDim2.fromOffset(width - 44, 58), Parent = card})
    local titleShadow = label(titleHolder, "RARELYWIN", 56, Enum.Font.GothamBlack, ACCENT_SHADOW)
    titleShadow.Position = UDim2.fromOffset(-3, 3); titleShadow.Size = UDim2.fromScale(1, 1); titleShadow.TextScaled = true
    create("UITextSizeConstraint", {MinTextSize = 12, MaxTextSize = 56, Parent = titleShadow})
    local titleFront = label(titleHolder, "RARELYWIN", 56, Enum.Font.GothamBlack, T.Text)
    titleFront.Size = UDim2.fromScale(1, 1); titleFront.TextScaled = true
    create("UITextSizeConstraint", {MinTextSize = 12, MaxTextSize = 56, Parent = titleFront})

    local subtitle = label(card, options.Subtitle or "LOADER", 20, Enum.Font.GothamBold, T.Text)
    subtitle.Position = UDim2.fromOffset(24, 70); subtitle.Size = UDim2.fromOffset(width - 48, 24)

    local keyBox = create("TextBox", {
        PlaceholderText = options.Placeholder or "RW_KEY_111...", PlaceholderColor3 = T.Muted,
        Text = "", ClearTextOnFocus = false, TextColor3 = T.Text, TextSize = 17, Font = Enum.Font.GothamBold,
        TextXAlignment = Enum.TextXAlignment.Left, BackgroundColor3 = Color3.fromRGB(17, 17, 19), BorderSizePixel = 0,
        Position = UDim2.fromOffset(20, 106), Size = UDim2.fromOffset(width - 40, 34), Parent = card,
    })
    addRound(keyBox, 8); stroke(keyBox, BORDER, 1); padding(keyBox, 12)

    local gap = 10
    local checkWidth = math.floor((width - 40 - gap) * .64)
    local function actionButton(iconName, text, x, buttonWidth)
        local button = create("TextButton", {
            Text = "", AutoButtonColor = false, BackgroundColor3 = T.Surface3, BorderSizePixel = 0,
            Position = UDim2.fromOffset(x, 152), Size = UDim2.fromOffset(buttonWidth, 34), Parent = card,
        })
        addRound(button, 9); stroke(button, BORDER, 1)
        -- icon and caption share a centred row, so the group stays centred whatever the button width
        local content = create("Frame", {
            BackgroundTransparency = 1, AnchorPoint = Vector2.new(.5, .5), Position = UDim2.fromScale(.5, .5),
            Size = UDim2.fromOffset(0, 34), AutomaticSize = Enum.AutomaticSize.X, Parent = button,
        })
        create("UIListLayout", {
            FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8),
            VerticalAlignment = Enum.VerticalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder, Parent = content,
        })
        local image = icon(content, iconName, 18, T.Text); image.LayoutOrder = 1
        local caption = label(content, text, 17, Enum.Font.GothamBold, T.Text)
        caption.LayoutOrder = 2; caption.Size = UDim2.fromOffset(0, 34); caption.AutomaticSize = Enum.AutomaticSize.X
        connect(button.MouseEnter, function() tween(button, .12, {BackgroundColor3 = Color3.fromRGB(62, 63, 67)}) end)
        connect(button.MouseLeave, function() tween(button, .12, {BackgroundColor3 = T.Surface3}) end)
        return button, image
    end
    local checkButton, checkIcon = actionButton("shield-check", "Check key", 20, checkWidth)
    local getButton = actionButton("key-round", "Get key", 20 + checkWidth + gap, width - 40 - checkWidth - gap)

    local discordButton
    if showDiscord then
        discordButton = actionButton("message-circle", "Discord", 20, width - 40)
        discordButton.Position = UDim2.fromOffset(20, 196)
        connect(discordButton.MouseButton1Click, function()
            local copied = pcall(setclipboard, options.DiscordLink)
            loader:Status("info", copied and "Discord link copied." or ("Discord: " .. options.DiscordLink))
        end)
    end

    local statusList = create("Frame", {
        Name = "Statuses", BackgroundTransparency = 1, AutomaticSize = Enum.AutomaticSize.Y,
        Size = UDim2.fromOffset(width, 0), LayoutOrder = 2, Parent = holder,
    })
    create("UIListLayout", {Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = statusList})

    -- duration: seconds before the pill removes itself; nil uses StatusDuration, false keeps it until newer ones push it out
    function loader:Status(kind, message, duration)
        if duration == nil then duration = self.StatusDuration end
        local style = STATUS[string.lower(tostring(kind or "info"))] or STATUS.info
        self.StatusOrder += 1
        local pill = create("Frame", {
            Name = "Status", BackgroundColor3 = Color3.fromRGB(12, 13, 16), BackgroundTransparency = .25, BorderSizePixel = 0,
            ClipsDescendants = true, LayoutOrder = self.StatusOrder, Size = UDim2.new(1, 0, 0, 0), Parent = statusList,
        })
        addRound(pill, 17); stroke(pill, BORDER, 1)
        local image = icon(pill, style.Icon, 18, style.Color)
        image.AnchorPoint = Vector2.new(0, .5); image.Position = UDim2.new(0, 14, .5, 0); image.ImageTransparency = 1
        local text = label(pill, tostring(message or ""), 16, Enum.Font.GothamBold, T.Text)
        text.Position = UDim2.fromOffset(42, 0); text.Size = UDim2.new(1, -54, 1, 0)
        text.TextTruncate = Enum.TextTruncate.AtEnd; text.TextTransparency = 1
        tween(pill, .24, {Size = UDim2.new(1, 0, 0, 34)}, Enum.EasingStyle.Quint)
        tween(image, .24, {ImageTransparency = 0})
        tween(text, .24, {TextTransparency = 0})
        table.insert(self.Statuses, pill)
        while #self.Statuses > self.MaxStatuses do dismissStatus(self.Statuses, self.Statuses[1]) end
        if duration and duration > 0 then task.delay(duration, dismissStatus, self.Statuses, pill) end
        return pill
    end

    local spinId, spinTween = 0, nil
    function loader:SetBusy(busy)
        self.Busy = busy == true
        keyBox.TextEditable = not self.Busy
        checkButton.Active = not self.Busy
        spinId += 1
        local id = spinId
        if spinTween then spinTween:Cancel(); spinTween = nil end
        checkIcon.Rotation = 0
        if not self.Busy then
            applyIcon(checkIcon, "shield-check")
            return
        end
        applyIcon(checkIcon, "loader-circle")
        task.spawn(function()
            while self.Busy and spinId == id and not self.Closed do
                checkIcon.Rotation = 0
                spinTween = tween(checkIcon, .9, {Rotation = 360}, Enum.EasingStyle.Linear)
                task.wait(.9)
            end
        end)
    end

    function loader:GetKey()
        return (keyBox.Text:match("^%s*(.-)%s*$"))
    end

    local function submit()
        if loader.Busy or loader.Closed then return end
        local key = loader:GetKey()
        if key == "" then return loader:Status("warning", "Enter a key first.", 4) end
        loader:SetBusy(true)
        task.spawn(function()
            local ok, kind, message = true, nil, nil
            if type(options.OnCheck) == "function" then ok, kind, message = pcall(options.OnCheck, key) end
            if loader.Closed then return end
            loader:SetBusy(false)
            if not ok then
                warn("[RarelyWinLoader] " .. tostring(kind))
                return loader:Status("error", "Could not check the key.")
            end
            if kind then loader:Status(kind, message) end
        end)
    end

    function loader:Close()
        if self.Closed then return end
        self.Closed = true
        for _, connection in ipairs(connections) do connection:Disconnect() end
        table.clear(connections)
        tween(card, .2, {GroupTransparency = 1}, Enum.EasingStyle.Quint)
        tween(holderScale, .2, {Scale = .94}, Enum.EasingStyle.Quint)
        task.delay(.22, function() gui:Destroy() end)
    end

    connect(checkButton.MouseButton1Click, submit)
    connect(getButton.MouseButton1Click, function()
        if type(options.OnGetKey) == "function" then
            local ok, err = pcall(options.OnGetKey)
            if not ok then warn("[RarelyWinLoader] " .. tostring(err)) end
        end
    end)
    connect(keyBox.FocusLost, function(enterPressed) if enterPressed then submit() end end)
    dragify(card, holder, connect)

    tween(card, .22, {GroupTransparency = 0})
    tween(holderScale, .22, {Scale = 1}, Enum.EasingStyle.Back)

    loader.KeyBox, loader.CheckButton, loader.GetKeyButton = keyBox, checkButton, getButton
    loader.DiscordButton = discordButton
    return loader
end

return Module
