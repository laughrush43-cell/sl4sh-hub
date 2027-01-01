--[[
    Obdurate  •  UItemplate-style compact client hub for UzbekHaven RP
    client-only. no server changes, only the game's own remotes / prompts.

    tabs (in order):
      PLAYER   - profile first (nickname/bio), walk speed, noclip, fly, teleport
      HOUSE    - remote plot claim / door toggle / house delete
      CARS     - garage spawn / despawn + speed boost (GarageRequest)
      ITEMS    - instant pick with dual rotating 3D viewports per item
      PIANO    - sit at the world piano and auto-play custom note sheets
      SETTINGS - theme / font family / UI transparency / background / keybind

    toggle: G  •  drag: header  •  icon sidebar  •  portrait book layout

    Script-only tab icon config: T.config.tabIcons (below).
    Use type = "text" for a glyph/emoji, or type = "image" with an asset id.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- wipe a previous run
if getgenv().__Obdurate and getgenv().__Obdurate.destroy then
    pcall(getgenv().__Obdurate.destroy)
end
local old = playerGui:FindFirstChild("sl4sh")
if old then old:Destroy() end

-- The Cars slider owns vehicle tuning. Stop an old standalone speed script
-- if it is still running so the two systems cannot stack multipliers.
do
    local oldCarSpeed = getgenv().__malibuSpeedControl
    if oldCarSpeed and oldCarSpeed.stop then
        pcall(oldCarSpeed.stop)
    end
end

--------------------------------------------------------------------------------
-- theme
--------------------------------------------------------------------------------

local T = {
    -- Neutral graphite surfaces with a restrained creamy-blue accent.
    bg0          = Color3.fromRGB(14, 14, 15),
    bg1          = Color3.fromRGB(17, 18, 20),
    surface      = Color3.fromRGB(20, 21, 23),
    surfaceAlt   = Color3.fromRGB(28, 30, 33),
    ice          = Color3.fromRGB(158, 190, 204),
    ice2         = Color3.fromRGB(211, 222, 225),
    text         = Color3.fromRGB(205, 211, 214),
    muted        = Color3.fromRGB(126, 133, 139),
    danger       = Color3.fromRGB(190, 103, 111),
    success      = Color3.fromRGB(118, 171, 148),
    gold         = Color3.fromRGB(190, 163, 117),
    stroke       = Color3.fromRGB(43, 46, 50),

    ink          = Color3.fromRGB(10, 12, 14),
    toastSurface = Color3.fromRGB(19, 20, 22),
    toastBottom  = Color3.fromRGB(15, 16, 18),
    notifyInfo   = Color3.fromRGB(158, 190, 204),
    notifyGood   = Color3.fromRGB(118, 171, 148),
    notifyBad    = Color3.fromRGB(190, 103, 111),
    notifyWarn   = Color3.fromRGB(190, 163, 117),
    notifyMuted  = Color3.fromRGB(160, 168, 172),
}

-- Developer config. Edit this table in the script; it is not exposed in the UI.
-- type = "text":  icon is rendered as a TextLabel glyph/emoji.
-- type = "image": icon is rendered as an ImageLabel; icon is the asset id.
T.config = {
    uiKey = Enum.KeyCode.G,
    tabIcons = {
        -- One monochrome glyph set for every tab, tinted from the active theme
        -- (ice when selected, muted otherwise). No mismatched third-party art.
        items      = { type = "text", icon = "▦" }, -- inventory
        house      = { type = "text", icon = "⌂" }, -- house
        cars       = { type = "text", icon = "◇" }, -- vehicles
        player     = { type = "text", icon = "◉" }, -- player tools
        piano      = { type = "text", icon = "♪" }, -- piano
        appearance = { type = "text", icon = "✦" }, -- settings
    },
}

-- UItemplate uses the compact monospace Code font throughout.
local FONT      = Enum.Font.Code
local FONT_BOLD = Enum.Font.Code
local FONT_MED  = Enum.Font.Code

-- Font families exposed in SETTINGS. Every text object carries an
-- ObdurateFontRole attribute (regular / bold / medium) so changing the family
-- can update labels, buttons, and textboxes that already exist.
local FONT_PRESETS = {
    Code = {
        label = "CODE",
        regular = Enum.Font.Code,
        bold = Enum.Font.Code,
        medium = Enum.Font.Code,
    },
    Gotham = {
        label = "GOTHAM",
        regular = Enum.Font.Gotham,
        bold = Enum.Font.GothamBold,
        medium = Enum.Font.GothamMedium,
    },
    Source = {
        label = "SOURCE",
        regular = Enum.Font.SourceSans,
        bold = Enum.Font.SourceSansBold,
        medium = Enum.Font.SourceSansSemibold,
    },
    Fredoka = {
        label = "FREDOKA",
        regular = Enum.Font.FredokaOne,
        bold = Enum.Font.FredokaOne,
        medium = Enum.Font.FredokaOne,
    },
    Bangers = {
        label = "BANGERS",
        regular = Enum.Font.Bangers,
        bold = Enum.Font.Bangers,
        medium = Enum.Font.Bangers,
    },
    SciFi = {
        label = "SCIFI",
        regular = Enum.Font.SciFi,
        bold = Enum.Font.SciFi,
        medium = Enum.Font.SciFi,
    },
}
local FONT_NAMES = { "Code", "Gotham", "Source", "Fredoka", "Bangers", "SciFi" }
local activeFont = FONT_PRESETS.Code

local function fontForRole(role)
    if role == "bold" then return activeFont.bold end
    if role == "medium" then return activeFont.medium end
    return activeFont.regular
end

local fast   = TweenInfo.new(0.20, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local smooth = TweenInfo.new(0.20, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local libraryNotifyPop = TweenInfo.new(0.50, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

local function corner(obj, r)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, math.min(r or 3, 3))
    c.Parent = obj
    return c
end

local function stroke(obj, color, thickness, transparency)
    local s = Instance.new("UIStroke")
    s.Color = color or T.stroke
    s.Thickness = thickness or 1
    s.Transparency = transparency == nil and 0.25 or transparency
    s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    s.LineJoinMode = Enum.LineJoinMode.Round
    s.Parent = obj
    return s
end

local function gradient(obj, c0, c1, rot)
    local base = obj.BackgroundColor3
    local top = c0 or base:Lerp(T.ice2, 0.035)
    local bottom = c1 or base:Lerp(T.bg0, 0.075)
    local g = Instance.new("UIGradient")
    g.Color = ColorSequence.new(top, bottom)
    g.Rotation = rot or 90
    g.Parent = obj
    return g
end

local function cardSurface(obj, radius, accent)
    local accentColor = accent or T.ice
    obj.BackgroundColor3 = T.surface
    obj.BackgroundTransparency = 0
    obj.BorderSizePixel = 0
    obj.Active = true
    corner(obj, radius or 8)
    local edge = stroke(obj, T.stroke, 1, 0.18)

    local accentRail = Instance.new("Frame")
    accentRail.Name = "CardAccent"
    accentRail.BackgroundColor3 = accentColor
    accentRail.BackgroundTransparency = 0.10
    accentRail.BorderSizePixel = 0
    accentRail.Position = UDim2.fromOffset(0, 8)
    accentRail.Size = UDim2.new(0, 3, 1, -16)
    accentRail.ZIndex = (obj.ZIndex or 1) + 1
    accentRail.Parent = obj
    corner(accentRail, 2)

    local highlight = Instance.new("Frame")
    highlight.Name = "CardTopHighlight"
    highlight.BackgroundColor3 = T.ice2
    highlight.BackgroundTransparency = 0.91
    highlight.BorderSizePixel = 0
    highlight.Position = UDim2.fromOffset(8, 0)
    highlight.Size = UDim2.new(1, -16, 0, 1)
    highlight.ZIndex = (obj.ZIndex or 1) + 1
    highlight.Parent = obj

    local base = obj.BackgroundColor3
    obj.MouseEnter:Connect(function()
        if not obj.Parent then return end
        TweenService:Create(obj, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
            BackgroundColor3 = T.surfaceAlt,
        }):Play()
        TweenService:Create(edge, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
            Color = accentColor,
            Transparency = 0.04,
        }):Play()
        TweenService:Create(accentRail, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
            BackgroundTransparency = 0,
        }):Play()
    end)
    obj.MouseLeave:Connect(function()
        if not obj.Parent then return end
        TweenService:Create(obj, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
            BackgroundColor3 = base,
        }):Play()
        TweenService:Create(edge, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
            Color = T.stroke,
            Transparency = 0.18,
        }):Play()
        TweenService:Create(accentRail, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
            BackgroundTransparency = 0.10,
        }):Play()
    end)
    return edge
end

local function pad(obj, l, r, t, b)
    local p = Instance.new("UIPadding")
    p.PaddingLeft = UDim.new(0, l or 0)
    p.PaddingRight = UDim.new(0, r or l or 0)
    p.PaddingTop = UDim.new(0, t or 0)
    p.PaddingBottom = UDim.new(0, b or t or 0)
    p.Parent = obj
    return p
end

local function label(parent, props)
    local l = Instance.new("TextLabel")
    l.BackgroundTransparency = 1
    l.Text = props.text or ""
    l.TextColor3 = props.color or T.text
    l.TextSize = props.size or 14
    local role = props.fontRole or (props.bold and "bold" or "regular")
    l:SetAttribute("ObdurateFontRole", role)
    l.Font = props.font or fontForRole(role)
    l.TextXAlignment = props.x or Enum.TextXAlignment.Left
    l.TextYAlignment = props.y or Enum.TextYAlignment.Center
    l.TextTruncate = props.truncate and Enum.TextTruncate.AtEnd or Enum.TextTruncate.None
    l.TextWrapped = props.wrap or false
    l.RichText = props.rich or false
    l.Size = props.sz or UDim2.new(1, 0, 0, 18)
    l.Position = props.pos or UDim2.new()
    l.AnchorPoint = props.anchor or Vector2.new()
    l.Parent = parent
    return l
end

--------------------------------------------------------------------------------
-- readable color pairing
-- Every button chooses a foreground with strong contrast against its fill.
--------------------------------------------------------------------------------

local function channelLuminance(v)
    if v <= 0.04045 then return v / 12.92 end
    return ((v + 0.055) / 1.055) ^ 2.4
end

local function relativeLuminance(color)
    return 0.2126 * channelLuminance(color.R)
        + 0.7152 * channelLuminance(color.G)
        + 0.0722 * channelLuminance(color.B)
end

local function contrastRatio(a, b)
    local la, lb = relativeLuminance(a), relativeLuminance(b)
    local lighter, darker = math.max(la, lb), math.min(la, lb)
    return (lighter + 0.05) / (darker + 0.05)
end

local function readableTextColor(background, preferred)
    -- Keep fallbacks inside the theme palette. Pure black/white are not theme
    -- roles, so applyTheme cannot remap them and button text would stay on the
    -- previous theme until a hover recalculated it.
    local candidates = { preferred, T.text, T.ink }
    local best = T.text
    local bestRatio = 0
    for _, candidate in ipairs(candidates) do
        if candidate then
            local ratio = contrastRatio(background, candidate)
            if ratio > bestRatio then
                bestRatio = ratio
                best = candidate
            end
        end
    end
    return best
end

local function notificationAccent(color)
    if color == T.success then return T.notifyGood end
    if color == T.danger then return T.notifyBad end
    if color == T.gold then return T.notifyWarn end
    if color == T.muted then return T.notifyMuted end
    return T.notifyInfo
end

--------------------------------------------------------------------------------
-- library-style interactions
-- Reference behavior: short Quad/Out tweens, 0.2s tab transitions, and no
-- button scaling/bounce. Existing button callbacks and game systems stay intact.
--------------------------------------------------------------------------------

local springByButton = {}
local springShutdownFlag = false
local springTouchEndConnection

local function libraryTween(obj, props, duration, style, direction)
    if not obj or not obj.Parent then return nil end
    local tween = TweenService:Create(
        obj,
        TweenInfo.new(
            duration or 0.20,
            style or Enum.EasingStyle.Quad,
            direction or Enum.EasingDirection.Out
        ),
        props
    )
    tween:Play()
    return tween
end

local function buttonBaseColor(b)
    return b:GetAttribute("BaseColor") or b.BackgroundColor3
end

local function buttonBaseTransparency(b)
    local value = b:GetAttribute("BaseTransparency")
    if value == nil then return b.BackgroundTransparency end
    return value
end

local function applyLibraryButtonState(b, rec, state)
    if not b or not b.Parent or not rec or rec.dead then return end

    rec.state = state
    local baseColor = buttonBaseColor(b)
    local baseTransparency = buttonBaseTransparency(b)
    local baseStrokeColor = b:GetAttribute("BaseStrokeColor") or (rec.stroke and rec.stroke.Color) or T.ice
    local baseStrokeTransparency = b:GetAttribute("BaseStrokeTransparency")
    if baseStrokeTransparency == nil then
        baseStrokeTransparency = rec.stroke and rec.stroke.Transparency or 0.5
    end
    local baseStrokeThickness = b:GetAttribute("BaseStrokeThickness")
    if baseStrokeThickness == nil then
        baseStrokeThickness = rec.stroke and rec.stroke.Thickness or 1
    end

    local background = baseColor
    local backgroundTransparency = baseTransparency
    local strokeColor = baseStrokeColor
    local strokeTransparency = baseStrokeTransparency
    local strokeThickness = baseStrokeThickness
    local baseText = b:GetAttribute("BaseTextColor") or b.TextColor3
    local duration = 0.20

    local isLightFill = relativeLuminance(baseColor) > 0.52
    if state == "hover" then
        background = isLightFill and baseColor:Lerp(T.ink, 0.075) or baseColor:Lerp(T.ice, 0.22)
        backgroundTransparency = math.max(0, baseTransparency - 0.025)
        strokeColor = baseStrokeColor:Lerp(T.ice, 0.34)
        strokeTransparency = math.max(0.06, baseStrokeTransparency - 0.20)
        strokeThickness = baseStrokeThickness + 0.20
    elseif state == "press" then
        background = isLightFill and baseColor:Lerp(T.ink, 0.13) or baseColor:Lerp(T.ice, 0.30)
        backgroundTransparency = math.max(0, baseTransparency - 0.04)
        strokeColor = baseStrokeColor:Lerp(T.ice, 0.46)
        strokeTransparency = math.max(0.04, baseStrokeTransparency - 0.26)
        strokeThickness = baseStrokeThickness + 0.30
        duration = 0.10
    end

    local readableText = readableTextColor(background, baseText)

    libraryTween(b, {
        BackgroundColor3 = background,
        BackgroundTransparency = backgroundTransparency,
        TextColor3 = readableText,
    }, duration)

    if rec.stroke and rec.stroke.Parent then
        libraryTween(rec.stroke, {
            Color = strokeColor,
            Transparency = strokeTransparency,
            Thickness = strokeThickness,
        }, duration)
    end
end

local function premiumResetAll()
    for b, rec in pairs(springByButton) do
        if not rec.dead then
            rec.hovering = false
            rec.pressed = false
            rec.touchInput = nil
            applyLibraryButtonState(b, rec, "normal")
        end
    end
end

local function springShutdown()
    springShutdownFlag = true
    if springTouchEndConnection then
        springTouchEndConnection:Disconnect()
        springTouchEndConnection = nil
    end
    for b, rec in pairs(springByButton) do
        rec.dead = true
        for _, connection in ipairs(rec.connections or {}) do
            if connection.Connected then connection:Disconnect() end
        end
        springByButton[b] = nil
    end
end

local function premiumBindButton(b, kind)
    local existing = springByButton[b]
    if existing then return existing end
    if springShutdownFlag or not b or not b.Parent then return nil end

    kind = kind or b:GetAttribute("WinterKind") or "secondary"
    b:SetAttribute("WinterKind", kind)
    b.AutoButtonColor = false

    local st = b:FindFirstChildOfClass("UIStroke")
    if not st then st = stroke(b, T.ice, 1, 0.55) end

    if b:GetAttribute("BaseColor") == nil then
        b:SetAttribute("BaseColor", b.BackgroundColor3)
    end
    if b:GetAttribute("BaseTransparency") == nil then
        b:SetAttribute("BaseTransparency", b.BackgroundTransparency)
    end
    if b:GetAttribute("BaseTextColor") == nil then
        b:SetAttribute("BaseTextColor", b.TextColor3)
    end
    if b:GetAttribute("BaseStrokeColor") == nil then
        b:SetAttribute("BaseStrokeColor", st.Color)
    end
    if b:GetAttribute("BaseStrokeTransparency") == nil then
        b:SetAttribute("BaseStrokeTransparency", st.Transparency)
    end
    if b:GetAttribute("BaseStrokeThickness") == nil then
        b:SetAttribute("BaseStrokeThickness", st.Thickness)
    end

    local rec = {
        button = b,
        stroke = st,
        kind = kind,
        hovering = false,
        pressed = false,
        state = "normal",
        dead = false,
        connections = {},
    }
    springByButton[b] = rec

    local function bind(signal, callback)
        rec.connections[#rec.connections + 1] = signal:Connect(callback)
    end

    bind(b.MouseEnter, function()
        rec.hovering = true
        if rec.pressed then return end
        applyLibraryButtonState(b, rec, "hover")
    end)

    bind(b.MouseLeave, function()
        rec.hovering = false
        if rec.pressed then return end
        applyLibraryButtonState(b, rec, "normal")
    end)

    bind(b.MouseButton1Down, function()
        rec.pressed = true
        applyLibraryButtonState(b, rec, "press")
    end)

    bind(b.MouseButton1Up, function()
        rec.pressed = false
        applyLibraryButtonState(b, rec, rec.hovering and "hover" or "normal")
    end)

    bind(b.InputBegan, function(input)
        if input.UserInputType == Enum.UserInputType.Touch then
            rec.touchInput = input
            rec.pressed = true
            applyLibraryButtonState(b, rec, "press")
        end
    end)

    bind(b.InputEnded, function(input)
        if input.UserInputType == Enum.UserInputType.Touch then
            if rec.touchInput == input then rec.touchInput = nil end
            rec.pressed = false
            applyLibraryButtonState(b, rec, rec.hovering and "hover" or "normal")
        end
    end)

    bind(b.Destroying, function()
        for _, connection in ipairs(rec.connections) do
            if connection.Connected then connection:Disconnect() end
        end
        rec.dead = true
        springByButton[b] = nil
    end)

    return rec
end

local function pressFx(b)
    return premiumBindButton(b, b:GetAttribute("WinterKind") or "secondary")
end

-- Safety net: a touch ending outside its originating button still restores it.
springTouchEndConnection = UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType ~= Enum.UserInputType.Touch then return end
    for b, rec in pairs(springByButton) do
        if rec.touchInput == input then
            rec.touchInput = nil
            rec.pressed = false
            applyLibraryButtonState(b, rec, rec.hovering and "hover" or "normal")
        end
    end
end)

-- fade a freshly built row (and its texts / strokes) in, smoothly
local function fadeInTree(obj, duration, delay)
    local info = TweenInfo.new(duration or 0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, delay or 0)
    local base = obj.BackgroundTransparency
    if base < 1 then
        obj.BackgroundTransparency = 1
        TweenService:Create(obj, info, { BackgroundTransparency = base }):Play()
    end
    for _, d in ipairs(obj:GetDescendants()) do
        if d:IsA("TextLabel") or d:IsA("TextButton") or d:IsA("TextBox") then
            local bt = d.TextTransparency
            if bt < 1 then
                d.TextTransparency = 1
                TweenService:Create(d, info, { TextTransparency = bt }):Play()
            end
            if d:IsA("TextButton") then
                local bb = d.BackgroundTransparency
                if bb < 1 then
                    d.BackgroundTransparency = 1
                    TweenService:Create(d, info, { BackgroundTransparency = bb }):Play()
                end
            end
        elseif d:IsA("ImageLabel") or d:IsA("ImageButton") then
            local bi = d.ImageTransparency
            if bi < 1 then
                d.ImageTransparency = 1
                TweenService:Create(d, info, { ImageTransparency = bi }):Play()
            end
        elseif d:IsA("UIStroke") then
            local bs = d.Transparency
            if bs < 1 then
                d.Transparency = 1
                TweenService:Create(d, info, { Transparency = bs }):Play()
            end
        end
    end
end

--------------------------------------------------------------------------------
-- window shell
--------------------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "sl4sh"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 9999
gui.Parent = playerGui

local W, H = 620, 660

local root = Instance.new("Frame")
root.Name = "Window"
root.AnchorPoint = Vector2.new(0.5, 0.5)
root.Position = UDim2.fromScale(0.5, 0.5)
root.Size = UDim2.fromOffset(W, H)
root.BackgroundColor3 = T.bg0
root.BackgroundTransparency = 0
root.BorderSizePixel = 0
root.ClipsDescendants = true
root.Visible = false
root.Parent = gui
corner(root, 3)
local rootStrokeInner = stroke(root, T.stroke, 1, 0.10)
root.BackgroundColor3 = T.bg0

local scale = Instance.new("UIScale")
scale.Parent = root

local fitBase = 1
local scaleAnimating = false

local function fitScale()
    local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1920, 1080)
    local fitX = math.min(1, math.max(0.52, (vp.X - 32) / W))
    local fitY = math.min(1, math.max(0.52, (vp.Y - 56) / H))
    fitBase = math.min(1, fitX, fitY)
    if not scaleAnimating then
        scale.Scale = fitBase
    end
end
fitScale()

-- Flat edge treatment, matching the reference library (no continuous glow loops).
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
    if workspace.CurrentCamera then
        workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fitScale)
        fitScale()
    end
end)

-- content host
local contentHost = Instance.new("Frame")
contentHost.Name = "Host"
contentHost.BackgroundTransparency = 1
contentHost.Size = UDim2.fromScale(1, 1)
contentHost.ZIndex = 2
contentHost.Parent = root

--------------------------------------------------------------------------------
-- full-screen transition cover
-- A smooth 0.5-1s curtain for teleports, house actions and the first open.
--------------------------------------------------------------------------------

local transitionSeq = 0
local transitionBusy = false
local transitionOverlay = Instance.new("TextButton")
transitionOverlay.Name = "TransitionCover"
transitionOverlay.AnchorPoint = Vector2.new(0.5, 0.5)
transitionOverlay.Position = UDim2.fromScale(0.5, 0.5)
transitionOverlay.Size = UDim2.new(1, 0, 1, 0)
transitionOverlay.BackgroundColor3 = T.bg0
transitionOverlay.BackgroundTransparency = 1
transitionOverlay.BorderSizePixel = 0
transitionOverlay.Text = ""
transitionOverlay.AutoButtonColor = false
transitionOverlay.Active = true
transitionOverlay.Selectable = false
transitionOverlay.Visible = false
transitionOverlay.ZIndex = 10000
transitionOverlay.BackgroundColor3 = Color3.new(0, 0, 0)
transitionOverlay:SetAttribute("ObdurateIgnoreTheme", true)
transitionOverlay.Parent = gui
local transitionGradient = gradient(transitionOverlay, T.bg1, T.bg0, 90)
transitionGradient.Color = ColorSequence.new(Color3.new(0, 0, 0), Color3.new(0, 0, 0))
transitionGradient:SetAttribute("ObdurateIgnoreTheme", true)

local transitionTitle = label(transitionOverlay, {
    text = "OBDURATE",
    color = T.ice2,
    size = 13,
    font = FONT_BOLD,
    x = Enum.TextXAlignment.Center,
    pos = UDim2.new(0, 0, 0.5, -18),
    sz = UDim2.new(1, 0, 18, 0),
})
transitionTitle.ZIndex = 10001
transitionTitle.TextTransparency = 1
transitionTitle.TextColor3 = Color3.fromRGB(214, 228, 235)
transitionTitle:SetAttribute("ObdurateIgnoreTheme", true)

local transitionSub = label(transitionOverlay, {
    text = "",
    color = T.muted,
    size = 8,
    font = FONT,
    x = Enum.TextXAlignment.Center,
    pos = UDim2.new(0, 0, 0.5, 2),
    sz = UDim2.new(1, 0, 14, 0),
})
transitionSub.ZIndex = 10001
transitionSub.TextTransparency = 1
transitionSub.TextColor3 = Color3.fromRGB(132, 143, 151)
transitionSub:SetAttribute("ObdurateIgnoreTheme", true)

local transitionRail = Instance.new("Frame")
transitionRail.Name = "TransitionRail"
transitionRail.AnchorPoint = Vector2.new(0.5, 0.5)
transitionRail.Position = UDim2.new(0.5, 0, 0.5, 28)
transitionRail.Size = UDim2.fromOffset(72, 1)
transitionRail.BackgroundColor3 = T.ice
transitionRail.BackgroundTransparency = 1
transitionRail.BorderSizePixel = 0
transitionRail.BackgroundColor3 = Color3.fromRGB(158, 190, 204)
transitionRail.ZIndex = 10001
transitionRail:SetAttribute("ObdurateIgnoreTheme", true)
transitionRail.Parent = transitionOverlay

local function runTransition(title, subtitle, action, hold)
    transitionSeq += 1
    local seq = transitionSeq
    transitionBusy = true

    transitionOverlay.Visible = true
    transitionOverlay.Position = UDim2.fromScale(0.5, 0.5)
    transitionOverlay.BackgroundTransparency = 1
    -- Keep the initial-load fade on the old theme palette; only the
    -- teleport/house wipe uses the fixed black frame.
    transitionOverlay.BackgroundColor3 = T.bg0
    transitionGradient.Color = ColorSequence.new(T.bg1, T.bg0)
    transitionTitle.TextColor3 = T.ice2
    transitionSub.TextColor3 = T.muted
    transitionRail.BackgroundColor3 = T.ice
    transitionTitle.Text = tostring(title or "OBDURATE")
    transitionSub.Text = tostring(subtitle or "")
    transitionTitle.TextTransparency = 1
    transitionSub.TextTransparency = 1
    transitionRail.BackgroundTransparency = 1

    local info = TweenInfo.new(0.26, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
    TweenService:Create(transitionOverlay, info, { BackgroundTransparency = 0.015 }):Play()
    TweenService:Create(transitionTitle, info, { TextTransparency = 0 }):Play()
    TweenService:Create(transitionSub, info, { TextTransparency = 0.12 }):Play()
    TweenService:Create(transitionRail, info, { BackgroundTransparency = 0.05 }):Play()
    task.wait(0.27)
    if seq ~= transitionSeq then return end

    if action then
        local ok, err = pcall(action)
        if not ok then
            print("[sl4sh] transition action error: " .. tostring(err))
        end
    end
    if hold and hold > 0 then
        task.wait(hold)
    end
    if seq ~= transitionSeq then return end

    local outInfo = TweenInfo.new(0.30, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
    TweenService:Create(transitionOverlay, outInfo, { BackgroundTransparency = 1 }):Play()
    TweenService:Create(transitionTitle, outInfo, { TextTransparency = 1 }):Play()
    TweenService:Create(transitionSub, outInfo, { TextTransparency = 1 }):Play()
    TweenService:Create(transitionRail, outInfo, { BackgroundTransparency = 1 }):Play()
    task.wait(0.31)
    if seq == transitionSeq then
        transitionOverlay.Visible = false
        transitionBusy = false
    end
end

-- Cartoony horizontal wipe used by teleport / house actions. The cover comes
-- in fast and settles at the centre, then leaves fast on the right. Quad
-- Out/In gives the "slow in the middle" motion without a linear slide.
local function runCartoonTransition(title, subtitle, action, hold)
    transitionSeq += 1
    local seq = transitionSeq
    transitionBusy = true

    transitionOverlay.Visible = true
    transitionOverlay.Position = UDim2.fromScale(-0.5, 0.5)
    transitionOverlay.BackgroundColor3 = Color3.new(0, 0, 0)
    transitionGradient.Color = ColorSequence.new(Color3.new(0, 0, 0), Color3.new(0, 0, 0))
    transitionOverlay.BackgroundTransparency = 0
    transitionTitle.TextColor3 = Color3.fromRGB(214, 228, 235)
    transitionSub.TextColor3 = Color3.fromRGB(132, 143, 151)
    transitionRail.BackgroundColor3 = Color3.fromRGB(158, 190, 204)
    transitionTitle.Text = tostring(title or "OBDURATE")
    transitionSub.Text = tostring(subtitle or "")
    transitionTitle.TextTransparency = 0
    transitionSub.TextTransparency = 0.12
    transitionRail.BackgroundTransparency = 0.05

    TweenService:Create(
        transitionOverlay,
        TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
        { Position = UDim2.fromScale(0.5, 0.5) }
    ):Play()
    task.wait(0.23)
    if seq ~= transitionSeq then return end

    if action then
        local ok, err = pcall(action)
        if not ok then
            print("[sl4sh] transition action error: " .. tostring(err))
        end
    end
    if hold and hold > 0 then
        task.wait(hold)
    end
    if seq ~= transitionSeq then return end

    TweenService:Create(
        transitionOverlay,
        TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
        { Position = UDim2.fromScale(1.5, 0.5) }
    ):Play()
    task.wait(0.25)
    if seq == transitionSeq then
        transitionOverlay.Visible = false
        transitionOverlay.Position = UDim2.fromScale(0.5, 0.5)
        transitionBusy = false
    end
end

--------------------------------------------------------------------------------
-- Window resizing: narrow edge grips + a bottom-right corner grip.
--------------------------------------------------------------------------------

local resizing = false
local resizeMode = nil
local resizeStartPointer = nil
local resizeStartW, resizeStartH = W, H
local resizeStartScale = 1

local function finishResize()
    resizing = false
    resizeMode = nil
    resizeStartPointer = nil
end

local function beginResize(input, mode)
    if input.UserInputType ~= Enum.UserInputType.MouseButton1
        and input.UserInputType ~= Enum.UserInputType.Touch then
        return
    end
    resizing = true
    resizeMode = mode
    resizeStartPointer = input.Position
    resizeStartW, resizeStartH = W, H
    resizeStartScale = math.max(scale.Scale, 0.01)
end

local function makeResizeGrip(name, position, size, mode, text)
    local grip = Instance.new("TextButton")
    grip.Name = name
    grip.BackgroundColor3 = T.surfaceAlt
    grip.BackgroundTransparency = 0.38
    grip.BorderSizePixel = 0
    grip.Text = text or ""
    grip.TextColor3 = T.muted
    grip.TextSize = 10
    grip.Font = FONT
    grip.AutoButtonColor = false
    grip.Position = position
    grip.Size = size
    grip.ZIndex = 90
    grip.Parent = root
    corner(grip, 2)
    local edge = stroke(grip, T.stroke, 1, 0.24)

    grip.MouseEnter:Connect(function()
        TweenService:Create(grip, fast, { BackgroundTransparency = 0.08 }):Play()
        TweenService:Create(edge, fast, { Color = T.ice, Transparency = 0.02 }):Play()
    end)
    grip.MouseLeave:Connect(function()
        if not resizing then
            TweenService:Create(grip, fast, { BackgroundTransparency = 0.38 }):Play()
            TweenService:Create(edge, fast, { Color = T.stroke, Transparency = 0.24 }):Play()
        end
    end)
    grip.InputBegan:Connect(function(input)
        beginResize(input, mode)
    end)
    return grip
end

makeResizeGrip("ResizeRight", UDim2.new(1, -10, 0.5, -27), UDim2.fromOffset(10, 54), "x", "⋮")
makeResizeGrip("ResizeBottom", UDim2.new(0.5, -27, 1, -10), UDim2.fromOffset(54, 10), "y", "···")
makeResizeGrip("ResizeCorner", UDim2.new(1, -19, 1, -19), UDim2.fromOffset(18, 18), "xy", "◢")

UserInputService.InputChanged:Connect(function(input)
    if not resizing then return end
    if input.UserInputType ~= Enum.UserInputType.MouseMovement
        and input.UserInputType ~= Enum.UserInputType.Touch then
        return
    end

    local delta = input.Position - resizeStartPointer
    local nextW, nextH = resizeStartW, resizeStartH
    if resizeMode == "x" or resizeMode == "xy" then
        nextW = resizeStartW + delta.X / resizeStartScale
    end
    if resizeMode == "y" or resizeMode == "xy" then
        nextH = resizeStartH + delta.Y / resizeStartScale
    end

    local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize
        or Vector2.new(1920, 1080)
    local maxW = math.max(560, math.min(900, (vp.X - 32) / resizeStartScale))
    local maxH = math.max(600, math.min(900, (vp.Y - 48) / resizeStartScale))
    W = math.floor(math.clamp(nextW, 560, maxW))
    H = math.floor(math.clamp(nextH, 600, maxH))
    root.Size = UDim2.fromOffset(W, H)
    fitScale()
end)

UserInputService.InputEnded:Connect(function(input)
    if not resizing then return end
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        finishResize()
    end
end)

--------------------------------------------------------------------------------
-- header
--------------------------------------------------------------------------------

local header = Instance.new("Frame")
header.Name = "Header"
header.BackgroundColor3 = T.bg0
header.BorderSizePixel = 0
header.Size = UDim2.new(1, 0, 0, 30)
header.ZIndex = 6
header.Parent = contentHost

local headerLine = Instance.new("Frame")
headerLine.BackgroundColor3 = T.stroke
headerLine.BorderSizePixel = 0
headerLine.Position = UDim2.new(0, 0, 1, -1)
headerLine.Size = UDim2.new(1, 0, 0, 1)
headerLine.ZIndex = 7
headerLine.Parent = header

local logoDisc = Instance.new("Frame")
logoDisc.Name = "LogoDisc"
logoDisc.BackgroundColor3 = T.surfaceAlt
logoDisc.BorderSizePixel = 0
logoDisc.Position = UDim2.fromOffset(7, 5)
logoDisc.Size = UDim2.fromOffset(20, 20)
logoDisc.ZIndex = 7
logoDisc.Parent = header
corner(logoDisc, 2)
stroke(logoDisc, T.stroke, 1, 0.1)

local logo = Instance.new("TextLabel")
logo.BackgroundTransparency = 1
logo.Text = "c"
logo.TextColor3 = T.ice
logo.TextSize = 13
logo.Font = FONT_BOLD
logo.AnchorPoint = Vector2.new(0.5, 0.5)
logo.Position = UDim2.fromScale(0.5, 0.5)
logo.Size = UDim2.fromScale(1, 1)
logo.ZIndex = 8
logo.Parent = logoDisc

local title = label(header, {
    text = "sl4sh",
    color = T.text,
    size = 13,
    font = FONT_BOLD,
    pos = UDim2.fromOffset(34, 0),
    sz = UDim2.fromOffset(150, 30),
})
title.ZIndex = 7

local subtitle = label(header, {
    text = "UZBEKHAVEN RP  /  CLIENT HUB",
    color = T.muted,
    size = 8,
    font = FONT,
    pos = UDim2.fromOffset(180, 0),
    sz = UDim2.fromOffset(220, 30),
})
subtitle.ZIndex = 7

local function headerButton(text, xoff, color)
    local b = Instance.new("TextButton")
    b.BackgroundColor3 = T.surfaceAlt
    b.BorderSizePixel = 0
    b.Text = text
    b.TextColor3 = readableTextColor(T.surfaceAlt, color or T.text)
    b.TextSize = 12
    b.Font = FONT_BOLD
    b.AutoButtonColor = false
    b.Position = UDim2.new(1, xoff, 0, 4)
    b.Size = UDim2.fromOffset(22, 22)
    b.ZIndex = 8
    b.Parent = header
    corner(b, 2)
    local st = stroke(b, T.stroke, 1, 0.12)
    b:SetAttribute("WinterKind", "icon")
    b:SetAttribute("BaseColor", b.BackgroundColor3)
    b:SetAttribute("BaseTransparency", b.BackgroundTransparency)
    b:SetAttribute("BaseTextColor", b.TextColor3)
    b:SetAttribute("BaseStrokeColor", st.Color)
    b:SetAttribute("BaseStrokeTransparency", st.Transparency)
    b:SetAttribute("BaseStrokeThickness", st.Thickness)
    pressFx(b)
    return b
end

local headerStatus = Instance.new("Frame")
headerStatus.Name = "ClientStatus"
headerStatus.BackgroundColor3 = T.surface
headerStatus.BorderSizePixel = 0
headerStatus.Position = UDim2.new(1, -134, 0, 5)
headerStatus.Size = UDim2.fromOffset(78, 20)
headerStatus.ZIndex = 7
headerStatus.Parent = header
corner(headerStatus, 2)
stroke(headerStatus, T.stroke, 1, 0.12)
local liveDot = Instance.new("Frame")
liveDot.BackgroundColor3 = T.success
liveDot.BorderSizePixel = 0
liveDot.Position = UDim2.fromOffset(7, 7)
liveDot.Size = UDim2.fromOffset(5, 5)
liveDot.ZIndex = 8
liveDot.Parent = headerStatus
corner(liveDot, 3)
local liveText = label(headerStatus, {
    text = "READY",
    color = T.text,
    size = 8,
    font = FONT,
    pos = UDim2.fromOffset(17, 0),
    sz = UDim2.new(1, -19, 1, 0),
})
liveText.ZIndex = 8

local minimizeBtn = headerButton("_", -51)
local closeBtn = headerButton("x", -25, T.text)

--------------------------------------------------------------------------------
-- drag
--------------------------------------------------------------------------------

local windowDragActive = false
local windowPositionTween = nil

do
    -- Drag is tracked in screen pixels and converted to GUI offset space using
    -- the ScreenGui's absolute position. With IgnoreGuiInset = true the GUI
    -- origin sits under the topbar (e.g. Y = -58), so writing the raw
    -- AbsolutePosition back into Position used to make the window jump up by
    -- the inset on the first touch frame. The target is also eased each frame
    -- so touch delta noise does not shake the window.
    local dragging = false
    local dragInputType = nil
    local dragStartPointer = nil
    local dragStartCenter = nil
    local dragTargetCenter = nil
    local dragCurrentCenter = nil
    local dragRenderConnection = nil

    local function applyRootCenter(center)
        local guiAbs = gui.AbsolutePosition
        root.Position = UDim2.fromOffset(center.X - guiAbs.X, center.Y - guiAbs.Y)
    end

    local function stopDragging()
        dragging = false
        windowDragActive = false
        dragInputType = nil
        dragStartPointer = nil
        dragStartCenter = nil
        dragTargetCenter = nil
        dragCurrentCenter = nil
        if dragRenderConnection then
            dragRenderConnection:Disconnect()
            dragRenderConnection = nil
        end
    end

    local function begin(input)
        if dragging then return end
        if input.UserInputType ~= Enum.UserInputType.MouseButton1
            and input.UserInputType ~= Enum.UserInputType.Touch then
            return
        end

        -- Do not start a drag over the minimize / close controls.
        local localX = input.Position.X - root.AbsolutePosition.X
        if localX >= root.AbsoluteSize.X - 58 then return end

        dragging = true
        windowDragActive = true
        if windowPositionTween then
            pcall(function()
                windowPositionTween:Cancel()
            end)
            windowPositionTween = nil
        end

        dragInputType = input.UserInputType
        dragStartPointer = Vector2.new(input.Position.X, input.Position.Y)
        local startCenter = Vector2.new(
            root.AbsolutePosition.X + root.AbsoluteSize.X * 0.5,
            root.AbsolutePosition.Y + root.AbsoluteSize.Y * 0.5
        )
        dragStartCenter = startCenter
        dragTargetCenter = startCenter
        dragCurrentCenter = startCenter

        if dragRenderConnection then dragRenderConnection:Disconnect() end
        dragRenderConnection = RunService.RenderStepped:Connect(function(dt)
            if not dragging or not dragTargetCenter or not dragCurrentCenter then return end
            -- Frame-rate independent exponential follow: tight enough to feel
            -- 1:1, smooth enough to remove touch delta noise.
            local alpha = 1 - math.exp(-math.max(dt, 0) * 34)
            local nx = dragCurrentCenter.X + (dragTargetCenter.X - dragCurrentCenter.X) * alpha
            local ny = dragCurrentCenter.Y + (dragTargetCenter.Y - dragCurrentCenter.Y) * alpha
            if math.abs(dragTargetCenter.X - nx) < 0.35 then nx = dragTargetCenter.X end
            if math.abs(dragTargetCenter.Y - ny) < 0.35 then ny = dragTargetCenter.Y end
            dragCurrentCenter = Vector2.new(nx, ny)
            applyRootCenter(dragCurrentCenter)
        end)
    end

    header.InputBegan:Connect(begin)
    logo.InputBegan:Connect(begin)
    title.InputBegan:Connect(begin)

    UserInputService.InputChanged:Connect(function(input)
        if not dragging then return end
        local validMouseMove = dragInputType == Enum.UserInputType.MouseButton1
            and input.UserInputType == Enum.UserInputType.MouseMovement
        local validTouchMove = dragInputType == Enum.UserInputType.Touch
            and input.UserInputType == Enum.UserInputType.Touch
        if not validMouseMove and not validTouchMove then return end

        local pointer = Vector2.new(input.Position.X, input.Position.Y)
        local delta = pointer - dragStartPointer
        local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize
            or Vector2.new(1920, 1080)
        local halfW = root.AbsoluteSize.X * 0.5
        local halfH = root.AbsoluteSize.Y * 0.5
        local minX, maxX = halfW + 8, vp.X - halfW - 8
        local minY, maxY = halfH + 8, vp.Y - halfH - 8
        if maxX < minX then minX, maxX = vp.X * 0.5, vp.X * 0.5 end
        if maxY < minY then minY, maxY = vp.Y * 0.5, vp.Y * 0.5 end

        dragTargetCenter = Vector2.new(
            math.clamp(dragStartCenter.X + delta.X, minX, maxX),
            math.clamp(dragStartCenter.Y + delta.Y, minY, maxY)
        )
    end)

    UserInputService.InputEnded:Connect(function(input)
        if dragInputType == Enum.UserInputType.MouseButton1
            and input.UserInputType == Enum.UserInputType.MouseButton1 then
            stopDragging()
        elseif dragInputType == Enum.UserInputType.Touch
            and input.UserInputType == Enum.UserInputType.Touch then
            stopDragging()
        end
    end)
end

--------------------------------------------------------------------------------
-- No winter particles: the hub follows the clean, flat UItemplate look.

--------------------------------------------------------------------------------
-- Template-style book navigation: slim vertical icon rail + two-column pages
--------------------------------------------------------------------------------

local rail = Instance.new("Frame")
rail.Name = "Sidebar"
rail.BackgroundColor3 = T.bg1
rail.BorderSizePixel = 0
rail.Position = UDim2.fromOffset(0, 30)
rail.Size = UDim2.new(0, 60, 1, -50)
rail.ZIndex = 5
rail.Parent = contentHost

local railLine = Instance.new("Frame")
railLine.BackgroundColor3 = T.stroke
railLine.BorderSizePixel = 0
railLine.Position = UDim2.new(1, -1, 0, 0)
railLine.Size = UDim2.new(0, 1, 1, 0)
railLine.ZIndex = 6
railLine.Parent = rail

local railMarker = Instance.new("Frame")
railMarker.Name = "ActiveMarker"
railMarker.BackgroundColor3 = T.ice
railMarker.BorderSizePixel = 0
railMarker.Position = UDim2.fromOffset(3, 22)
railMarker.Size = UDim2.fromOffset(2, 25)
railMarker.Visible = false
railMarker.ZIndex = 9
railMarker.Parent = rail

local pages = Instance.new("Frame")
pages.Name = "Pages"
pages.BackgroundTransparency = 1
pages.Position = UDim2.fromOffset(60, 30)
pages.Size = UDim2.new(1, -60, 1, -50)
pages.ClipsDescendants = true
pages.ZIndex = 4
pages.Parent = contentHost

local footer = Instance.new("Frame")
footer.Name = "Footer"
footer.BackgroundColor3 = T.bg1
footer.BorderSizePixel = 0
footer.Position = UDim2.new(0, 60, 1, -20)
footer.Size = UDim2.new(1, -60, 0, 20)
footer.ZIndex = 7
footer.Parent = contentHost
local footerLine = Instance.new("Frame")
footerLine.BackgroundColor3 = T.stroke
footerLine.BorderSizePixel = 0
footerLine.Size = UDim2.new(1, 0, 0, 1)
footerLine.ZIndex = 8
footerLine.Parent = footer

local statusLabel = label(footer, {
    text = "sl4sh ready  •  " .. T.config.uiKey.Name,
    color = T.muted,
    size = 9,
    font = FONT,
    pos = UDim2.fromOffset(9, 1),
    sz = UDim2.new(1, -18, 1, -1),
    truncate = true,
})
statusLabel.ZIndex = 8

local toastHost = Instance.new("Frame")
toastHost.Name = "Toasts"
toastHost.BackgroundTransparency = 1
toastHost.AnchorPoint = Vector2.new(1, 0)
toastHost.Position = UDim2.new(1, -12, 0, 40)
toastHost.Size = UDim2.fromOffset(248, 10)
toastHost.AutomaticSize = Enum.AutomaticSize.Y
toastHost.ZIndex = 20
toastHost.Parent = contentHost

local toastLayout = Instance.new("UIListLayout")
toastLayout.Padding = UDim.new(0, 5)
toastLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
toastLayout.SortOrder = Enum.SortOrder.LayoutOrder
toastLayout.Parent = toastHost

local function pushToast(text, color)
    local accentColor = notificationAccent(color)
    local statusName = "INFO"
    if color == T.success then
        statusName = "SUCCESS"
    elseif color == T.danger then
        statusName = "ERROR"
    elseif color == T.gold then
        statusName = "NOTICE"
    elseif color == T.muted then
        statusName = "STATUS"
    end

    local t = Instance.new("Frame")
    t.Name = "Toast"
    t.BackgroundColor3 = T.toastSurface
    t.BackgroundTransparency = 0
    t.BorderSizePixel = 0
    t.Size = UDim2.fromOffset(270, 56)
    t.ZIndex = 21
    t.Parent = toastHost
    corner(t, 8)
    stroke(t, accentColor, 1.2, 0.14)

    local accent = Instance.new("Frame")
    accent.Name = "AccentRail"
    accent.BackgroundColor3 = accentColor
    accent.BorderSizePixel = 0
    accent.Position = UDim2.fromOffset(0, 8)
    accent.Size = UDim2.new(0, 3, 1, -16)
    accent.ZIndex = 22
    accent.Parent = t
    corner(accent, 2)

    local dot = Instance.new("Frame")
    dot.BackgroundColor3 = accentColor
    dot.BorderSizePixel = 0
    dot.Position = UDim2.fromOffset(12, 8)
    dot.Size = UDim2.fromOffset(5, 5)
    dot.ZIndex = 23
    dot.Parent = t
    corner(dot, 3)

    local heading = label(t, {
        text = statusName,
        color = accentColor,
        size = 9,
        font = FONT_BOLD,
        pos = UDim2.fromOffset(24, 6),
        sz = UDim2.new(1, -36, 0, 14),
    })
    heading.ZIndex = 23

    local body = label(t, {
        text = tostring(text),
        color = T.text,
        size = 10,
        font = FONT_MED,
        pos = UDim2.fromOffset(13, 24),
        sz = UDim2.new(1, -26, 0, 27),
        wrap = true,
        y = Enum.TextYAlignment.Top,
    })
    body.TextWrapped = true
    body.ZIndex = 23

    t.LayoutOrder = math.floor(os.clock() * 1000)
    local pop = Instance.new("UIScale")
    pop.Scale = 0.92
    pop.Parent = t
    TweenService:Create(pop, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()

    task.delay(3.1, function()
        if not t or not t.Parent then return end
        local outInfo = TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
        TweenService:Create(pop, outInfo, { Scale = 0.94 }):Play()
        TweenService:Create(t, outInfo, { BackgroundTransparency = 1 }):Play()
        TweenService:Create(heading, outInfo, { TextTransparency = 1 }):Play()
        TweenService:Create(body, outInfo, { TextTransparency = 1 }):Play()
        TweenService:Create(accent, outInfo, { BackgroundTransparency = 1 }):Play()
        TweenService:Create(dot, outInfo, { BackgroundTransparency = 1 }):Play()
        local edge = t:FindFirstChildOfClass("UIStroke")
        if edge then TweenService:Create(edge, outInfo, { Transparency = 1 }):Play() end
        task.delay(0.18, function()
            if t and t.Parent then t:Destroy() end
        end)
    end)
end

local function setStatus(text, color)
    statusLabel.Text = ">  " .. text
    statusLabel.TextColor3 = readableTextColor(footer.BackgroundColor3, color or T.muted)
end

local function log(text, color)
    setStatus(text, color)
    pushToast(text, color)
end

--------------------------------------------------------------------------------
-- generic widgets
--------------------------------------------------------------------------------

local function button(parent, props)
    local b = Instance.new("TextButton")
    b.BackgroundColor3 = props.color or T.surfaceAlt
    b.BackgroundTransparency = props.transparency == nil and 0 or props.transparency
    b.BorderSizePixel = 0
    b.Text = props.text or ""
    b.TextColor3 = readableTextColor(b.BackgroundColor3, props.textColor or T.text)
    b.TextSize = props.textSize or 11
    local fontRole = props.fontRole or "bold"
    b:SetAttribute("ObdurateFontRole", fontRole)
    b.Font = props.font or fontForRole(fontRole)
    b.AutoButtonColor = false
    b.Size = props.sz or UDim2.fromOffset(90, 28)
    b.Position = props.pos or UDim2.new()
    b.AnchorPoint = props.anchor or Vector2.new()
    b.ZIndex = props.z or 6
    b.Parent = parent
    corner(b, props.corner or 7)
    b.TextWrapped = false
    b.TextTruncate = Enum.TextTruncate.AtEnd
    b:SetAttribute("BaseColor", b.BackgroundColor3)
    b:SetAttribute("BaseTransparency", b.BackgroundTransparency)
    b:SetAttribute("BaseTextColor", b.TextColor3)
    b:SetAttribute("BaseStroke", props.strokeColor or T.stroke)
    local st = stroke(b, props.strokeColor or T.stroke, 1, props.strokeColor and 0.16 or 0.26)

    local kind = props.kind
    if not kind then
        local txt = tostring(b.Text or "")
        if txt ~= "" and #txt <= 2 and not txt:match("[%a%d]") then
            kind = "icon"
        else
            kind = relativeLuminance(b.BackgroundColor3) > 0.52 and "primary" or "secondary"
        end
    end
    b:SetAttribute("WinterKind", kind)
    st.Color = props.strokeColor or T.stroke
    b:SetAttribute("BaseStrokeColor", st.Color)
    b:SetAttribute("BaseStrokeTransparency", st.Transparency)
    b:SetAttribute("BaseStrokeThickness", st.Thickness)
    if not props.noPress then pressFx(b) end
    return b
end

local function chipRow(parent, items, onPick)
    local row = Instance.new("Frame")
    row.BackgroundTransparency = 1
    local chipWidth, chipHeight, gap = 68, 28, 8
    row.Size = UDim2.fromOffset(#items * chipWidth + math.max(0, #items - 1) * gap, chipHeight)
    row.Parent = parent

    local chips = {}
    for i, item in ipairs(items) do
        local c = button(row, {
            text = item,
            sz = UDim2.fromOffset(chipWidth, chipHeight),
            pos = UDim2.fromOffset((i - 1) * (chipWidth + gap), 0),
            color = T.surface,
            strokeColor = T.ice,
            textSize = 11,
            corner = 9,
        })
        c.MouseButton1Click:Connect(function()
            for _, other in ipairs(chips) do
                other:SetAttribute("BaseColor", T.surface)
                other:SetAttribute("BaseTextColor", T.text)
                other.BackgroundColor3 = T.surface
                other.TextColor3 = T.text
            end
            c:SetAttribute("BaseColor", T.ice)
            c:SetAttribute("BaseTextColor", T.ink)
            c.BackgroundColor3 = T.ice
            c.TextColor3 = T.ink
            onPick(item)
        end)
        chips[i] = c
    end
    return chips
end

local function scrollList(parent, pos, size)
    local s = Instance.new("ScrollingFrame")
    s.BackgroundTransparency = 1
    s.BorderSizePixel = 0
    s.ScrollBarThickness = 4
    s.ScrollBarImageColor3 = T.ice
    s.ScrollBarImageTransparency = 0.12
    s.ScrollingDirection = Enum.ScrollingDirection.Y
    s.ElasticBehavior = Enum.ElasticBehavior.WhenScrollable
    s.ClipsDescendants = true
    s.Position = pos
    s.Size = size
    s.CanvasSize = UDim2.new()
    s.AutomaticCanvasSize = Enum.AutomaticSize.Y
    s.ZIndex = 5
    s.Parent = parent
    local l = Instance.new("UIListLayout")
    l.Padding = UDim.new(0, 7)
    l.SortOrder = Enum.SortOrder.LayoutOrder
    l.Parent = s
    -- Keep cards away from the clipping edge and reserve a clean gutter for the scrollbar.
    pad(s, 9, 16, 8, 9)
    return s, l
end

local function page(name)
    local p = Instance.new("CanvasGroup")
    p.Name = name
    p.BackgroundTransparency = 1
    p.BorderSizePixel = 0
    p.Size = UDim2.fromScale(1, 1)
    p.Visible = false
    p.GroupTransparency = 0
    p.ZIndex = 4
    p.Parent = pages
    return p
end

local function pageTitle(parent, text, hint)
    label(parent, {
        text = text,
        color = T.text,
        size = 13,
        font = FONT_BOLD,
        bold = true,
        pos = UDim2.fromOffset(15, 9),
        sz = UDim2.fromOffset(330, 18),
    })
    if hint then
        label(parent, {
            text = hint,
            color = T.muted,
            size = 9,
            font = FONT,
            pos = UDim2.fromOffset(16, 28),
            sz = UDim2.new(1, -32, 0, 13),
            truncate = true,
        })
    end
    local underline = Instance.new("Frame")
    underline.Name = "TitleAccent"
    underline.BackgroundColor3 = T.ice
    underline.BorderSizePixel = 0
    underline.Position = UDim2.fromOffset(16, 45)
    underline.Size = UDim2.fromOffset(26, 1)
    underline.ZIndex = 5
    underline.Parent = parent
    corner(underline, 2)
end

local groupCollapseControls = {}

local function libraryGroup(parent, titleText, pos, size, opts)
    opts = opts or {}
    local group = Instance.new("Frame")
    group.Name = titleText:gsub("%s+", "") .. "Group"
    group.Position = pos
    group.Size = size
    group.BackgroundColor3 = T.bg1
    group.BackgroundTransparency = 0
    group.BorderSizePixel = 0
    group.ClipsDescendants = true
    group.ZIndex = 4
    group.Parent = parent
    corner(group, 2)
    stroke(group, T.stroke, 1, 0.12)

    local top = Instance.new("Frame")
    top.Name = "GroupHeader"
    top.Position = UDim2.new(0, 1, 0, 1)
    top.Size = UDim2.new(1, -2, 0, 29)
    top.BackgroundColor3 = T.surfaceAlt
    top.BackgroundTransparency = 0
    top.BorderSizePixel = 0
    top.ZIndex = 5
    top.Parent = group
    corner(top, 2)
    local cover = Instance.new("Frame")
    cover.BackgroundColor3 = T.surfaceAlt
    cover.BorderSizePixel = 0
    cover.Position = UDim2.new(0, 0, 1, -6)
    cover.Size = UDim2.new(1, 0, 0, 6)
    cover.ZIndex = 5
    cover.Parent = top

    local titleX = 13
    if opts.icon and opts.icon ~= "" then
        local glyph = label(top, {
            text = opts.icon,
            color = T.ice,
            size = 11,
            font = FONT_BOLD,
            bold = true,
            pos = UDim2.fromOffset(11, 0),
            sz = UDim2.fromOffset(15, 29),
        })
        glyph.ZIndex = 6
        titleX = 29
    end

    local hasSummary = opts.summary ~= nil
    local reservedRight = 30 + (hasSummary and 118 or 0)
    local title = label(top, {
        text = titleText,
        color = T.ice2,
        size = 10,
        font = FONT_BOLD,
        bold = true,
        pos = UDim2.fromOffset(titleX, 0),
        sz = UDim2.new(1, -(titleX + reservedRight), 1, 0),
        truncate = true,
    })
    title.ZIndex = 6

    local summary
    if hasSummary then
        summary = label(top, {
            text = tostring(opts.summary or ""),
            color = T.muted,
            size = 8,
            font = FONT,
            x = Enum.TextXAlignment.Right,
            pos = UDim2.new(1, -148, 0, 0),
            sz = UDim2.fromOffset(118, 29),
            truncate = true,
        })
        summary.Name = "GroupSummary"
        summary.ZIndex = 6
    end

    local headerRule = Instance.new("Frame")
    headerRule.Name = "HeaderRule"
    headerRule.BackgroundColor3 = T.stroke
    headerRule.BackgroundTransparency = 0.20
    headerRule.BorderSizePixel = 0
    headerRule.Position = UDim2.new(0, 0, 1, -1)
    headerRule.Size = UDim2.new(1, 0, 0, 1)
    headerRule.ZIndex = 6
    headerRule.Parent = top

    local collapseBtn
    if opts.noCollapse ~= true then
        collapseBtn = button(top, {
            text = "▾",
            sz = UDim2.fromOffset(22, 22),
            pos = UDim2.new(1, -24, 0, 3),
            color = T.surfaceAlt,
            strokeColor = T.stroke,
            textColor = T.muted,
            textSize = 10,
            corner = 2,
            z = 7,
            kind = "icon",
        })
        collapseBtn.Name = "GroupCollapse"
        collapseBtn.ZIndex = 7
    end

    local state = {
        expandedSize = opts.expandedHeight
            and UDim2.new(size.X.Scale, size.X.Offset, 0, opts.expandedHeight)
            or size,
        fixedExpandedHeight = opts.expandedHeight,
        collapsed = false,
        hidden = {},
        onToggle = opts.onToggle,
    }

    local function setCollapsed(collapsed)
        collapsed = collapsed == true
        if state.collapsed == collapsed then return end
        state.collapsed = collapsed
        if collapsed then
            if not state.fixedExpandedHeight then
                state.expandedSize = group.Size
            end
            state.hidden = {}
            for _, child in ipairs(group:GetChildren()) do
                if child ~= top and child:IsA("GuiObject") then
                    state.hidden[child] = child.Visible
                    child.Visible = false
                end
            end
            local current = group.Size
            group.Size = UDim2.new(current.X.Scale, current.X.Offset, 0, 31)
        else
            group.Size = state.fixedExpandedHeight
                and UDim2.new(state.expandedSize.X.Scale, state.expandedSize.X.Offset, 0, state.fixedExpandedHeight)
                or state.expandedSize
            for child, wasVisible in pairs(state.hidden) do
                if child.Parent == group then
                    child.Visible = wasVisible
                end
            end
            state.hidden = {}
        end
        if collapseBtn then
            collapseBtn.Text = collapsed and "▸" or "▾"
        end
        group:SetAttribute("ObdurateCollapsed", collapsed)
        if state.onToggle then
            task.defer(state.onToggle, not collapsed)
        end
    end

    group.ChildAdded:Connect(function(child)
        if state.collapsed and child ~= top and child:IsA("GuiObject") then
            if state.hidden[child] == nil then
                state.hidden[child] = child.Visible
            end
            child.Visible = false
        end
    end)

    if collapseBtn then
        collapseBtn.MouseButton1Click:Connect(function()
            setCollapsed(not state.collapsed)
        end)
    end

    groupCollapseControls[group] = {
        setCollapsed = setCollapsed,
        toggle = function() setCollapsed(not state.collapsed) end,
        isCollapsed = function() return state.collapsed end,
        setSummary = function(text)
            if summary then summary.Text = tostring(text or "") end
        end,
    }

    -- Flow cards (Player page) start compact; their parent uses UIListLayout so
    -- the list reflows automatically when a card opens or closes.
    if opts.defaultCollapsed == true then
        state.collapsed = true
        group.Size = UDim2.new(size.X.Scale, size.X.Offset, 0, 31)
        if collapseBtn then collapseBtn.Text = "▸" end
        group:SetAttribute("ObdurateCollapsed", true)
    end

    return group
end

--------------------------------------------------------------------------------
-- game handles
--------------------------------------------------------------------------------

local function findRemote(folder, name)
    local f = ReplicatedStorage:FindFirstChild(folder)
    if not f then return nil end
    return f:FindFirstChild(name)
end

local remotes = {
    phone        = findRemote("Remotes", "PhoneProfileRemote"),
    backpack     = findRemote("Remotes", "BackpackToggleTool"),
    garage       = findRemote("Remotes", "GarageRequest"),
    houseSpawn   = ReplicatedStorage:FindFirstChild("HouseSystem") and ReplicatedStorage.HouseSystem:FindFirstChild("Remotes") and ReplicatedStorage.HouseSystem.Remotes:FindFirstChild("RequestSpawnHouse"),
    houseAction  = ReplicatedStorage:FindFirstChild("HouseSystem") and ReplicatedStorage.HouseSystem:FindFirstChild("Remotes") and ReplicatedStorage.HouseSystem.Remotes:FindFirstChild("RequestHouseAction"),
    phoneHouse   = ReplicatedStorage:FindFirstChild("HouseSystem") and ReplicatedStorage.HouseSystem:FindFirstChild("Remotes") and ReplicatedStorage.HouseSystem.Remotes:FindFirstChild("HousePhoneRemote"),
    houseTeleport= ReplicatedStorage:FindFirstChild("HouseSystem") and ReplicatedStorage.HouseSystem:FindFirstChild("Remotes") and ReplicatedStorage.HouseSystem.Remotes:FindFirstChild("TeleportToHousePlot"),
    openPlot     = ReplicatedStorage:FindFirstChild("HouseSystem") and ReplicatedStorage.HouseSystem:FindFirstChild("Remotes") and ReplicatedStorage.HouseSystem.Remotes:FindFirstChild("OpenPlotGui"),
    gamepass     = findRemote("Remotes", "GetGamepassOwnership"),
}

local function safeSignal(signal, ...)
    local ok = pcall(function(...)
        firesignal(signal, ...)
    end, ...)
    return ok
end

--------------------------------------------------------------------------------
-- forward declarations (filled in once the pages exist)
--------------------------------------------------------------------------------

local buildPlots
local buildItems
local carsRefresh

--------------------------------------------------------------------------------
-- items tab
--------------------------------------------------------------------------------

local itemsPage = page("Items")
pageTitle(itemsPage, "ITEMS", "bir bosishda item tanlash")
local itemsGroup = libraryGroup(itemsPage, "INVENTORY", UDim2.fromOffset(14, 55), UDim2.new(1, -28, 1, -69))
local itemsList, itemsLayout = scrollList(itemsGroup, UDim2.fromOffset(8, 34), UDim2.new(1, -16, 1, -42))

local itemsCache = {}
local equippedSet = {}

local function catalogButtons()
    local bp = playerGui:FindFirstChild("BackpackUI")
    local main = bp and bp:FindFirstChild("MainFrame")
    local list = main and main:FindFirstChild("ToolList")
    if not list then return {} end
    local out = {}
    for _, c in ipairs(list:GetChildren()) do
        if c:IsA("GuiButton") then out[#out + 1] = c end
    end
    return out
end

local function ownedTools()
    local out = {}
    local bp = player:FindFirstChildOfClass("Backpack")
    if bp then
        for _, t in ipairs(bp:GetChildren()) do
            if t:IsA("Tool") then out[t.Name] = "backpack" end
        end
    end
    local ch = player.Character
    if ch then
        for _, t in ipairs(ch:GetChildren()) do
            if t:IsA("Tool") then out[t.Name] = "hands" end
        end
    end
    return out
end

local function equipToolByName(name)
    local ch = player.Character
    local hum = ch and ch:FindFirstChildOfClass("Humanoid")
    if not hum then return false, "personaj topilmadi" end
    local bp = player:FindFirstChildOfClass("Backpack")
    local tool = bp and bp:FindFirstChild(name)
    if not tool then return false, "item sumkada yo'q" end
    local ok = pcall(function() hum:EquipTool(tool) end)
    return ok, ok and "qo'lga olindi" or "equip xatosi"
end

local function findOwnedTool(name)
    local ch = player.Character
    if ch then
        local t = ch:FindFirstChild(name)
        if t and t:IsA("Tool") then return t, "hands" end
    end
    local bp = player:FindFirstChildOfClass("Backpack")
    local t = bp and bp:FindFirstChild(name)
    if t and t:IsA("Tool") then return t, "backpack" end
    return nil
end

local takeAllBusy = false
local takeAllItems

--------------------------------------------------------------------------------
-- Item previews: every row gets a front ViewportFrame with the live item model
-- plus a black back ViewportFrame copy rotating at exactly the same speed.
-- The black copy is slightly larger, which leaves a dark 3D rim around the
-- normal item instead of a flat icon.
--------------------------------------------------------------------------------

local inventoryPreviewRows = {}
local inventorySpinConnection = nil
local INVENTORY_SPIN_SPEED = 0.55 -- radians / second, intentionally slow

local function previewSourceFor(name, catalogByName)
    local btn = catalogByName and catalogByName[name]
    if btn then
        local icon = btn:FindFirstChild("Icon", true)
        local world = icon and icon:FindFirstChildOfClass("WorldModel")
        local preview = world and world:FindFirstChild("PreviewModel")
        if preview and preview:IsA("Model") then
            return preview
        end
    end
    local tool = findOwnedTool(name)
    return tool
end

local function makeViewportCamera(viewport, center, extent)
    local camera = Instance.new("Camera")
    camera.Name = "PreviewCamera"
    camera.FieldOfView = 28
    camera.CFrame = CFrame.lookAt(
        center + Vector3.new(extent * 0.85, extent * 0.48, extent * 1.75),
        center
    )
    camera.Parent = viewport
    viewport.CurrentCamera = camera
    return camera
end

local function sanitizePreview(model, black)
    for _, d in ipairs(model:GetDescendants()) do
        if d:IsA("BasePart") then
            d.Anchored = true
            d.CanCollide = false
            d.CanTouch = false
            d.CanQuery = false
            d.Massless = true
            if black then
                d.Color = Color3.new(0, 0, 0)
                d.Material = Enum.Material.SmoothPlastic
                d.Transparency = 0
                if d:IsA("MeshPart") then d.TextureID = "" end
            end
        elseif d:IsA("SpecialMesh") then
            if black then d.TextureId = "" end
        elseif d:IsA("Decal") or d:IsA("Texture")
            or d:IsA("SurfaceAppearance") or d:IsA("SurfaceGui")
            or d:IsA("BillboardGui") or d:IsA("ParticleEmitter")
            or d:IsA("Beam") or d:IsA("Trail") or d:IsA("Fire")
            or d:IsA("Smoke") or d:IsA("Sparkles") or d:IsA("Light")
            or d:IsA("Sound") or d:IsA("Script") or d:IsA("LocalScript")
            or d:IsA("ModuleScript") or d:IsA("Animation")
            or d:IsA("AnimationController") or d:IsA("Camera")
            or d:IsA("ClickDetector")
        then
            d:Destroy()
        end
    end
end

local function makeItemPreview(row, name, catalogByName)
    local holder = Instance.new("Frame")
    holder.Name = "Preview"
    holder.BackgroundColor3 = T.bg0
    holder.BackgroundTransparency = 0.08
    holder.BorderSizePixel = 0
    holder.Position = UDim2.fromOffset(8, 8)
    holder.Size = UDim2.fromOffset(56, 56)
    holder.ClipsDescendants = true
    holder.ZIndex = 6
    holder.Parent = row
    corner(holder, 4)
    stroke(holder, T.stroke, 1, 0.14)

    local backViewport = Instance.new("ViewportFrame")
    backViewport.Name = "BackViewport"
    backViewport.BackgroundColor3 = Color3.new(0, 0, 0)
    backViewport.BackgroundTransparency = 1
    backViewport.BorderSizePixel = 0
    backViewport.Size = UDim2.fromScale(1, 1)
    backViewport.ZIndex = 6
    backViewport.Ambient = Color3.fromRGB(20, 20, 20)
    backViewport.LightColor = Color3.fromRGB(255, 255, 255)
    backViewport.LightDirection = Vector3.new(-1, -1, -1)
    backViewport.Parent = holder

    local frontViewport = Instance.new("ViewportFrame")
    frontViewport.Name = "FrontViewport"
    frontViewport.BackgroundColor3 = Color3.new(0, 0, 0)
    frontViewport.BackgroundTransparency = 1
    frontViewport.BorderSizePixel = 0
    frontViewport.Size = UDim2.fromScale(1, 1)
    frontViewport.ZIndex = 7
    frontViewport.Ambient = Color3.fromRGB(145, 145, 145)
    frontViewport.LightColor = Color3.fromRGB(255, 255, 255)
    frontViewport.LightDirection = Vector3.new(-1, -1, -1)
    frontViewport.Parent = holder

    local source = previewSourceFor(name, catalogByName)
    if not source then
        local question = label(holder, {
            text = "?",
            color = T.muted,
            size = 18,
            font = FONT_BOLD,
            x = Enum.TextXAlignment.Center,
            y = Enum.TextYAlignment.Center,
            sz = UDim2.fromScale(1, 1),
        })
        question.ZIndex = 8
        return holder
    end

    local frontWorld = Instance.new("WorldModel")
    frontWorld.Name = "FrontWorld"
    frontWorld.Parent = frontViewport
    local backWorld = Instance.new("WorldModel")
    backWorld.Name = "BackWorld"
    backWorld.Parent = backViewport

    local frontModel = source:Clone()
    frontModel.Name = "PreviewModel"
    sanitizePreview(frontModel, false)
    frontModel.Parent = frontWorld

    local backModel = source:Clone()
    backModel.Name = "PreviewModelBlack"
    sanitizePreview(backModel, true)
    backModel.Parent = backWorld

    local boxCF, boxSize = frontModel:GetBoundingBox()
    frontModel:PivotTo(CFrame.new(boxCF.Position))
    local frontPivot = frontModel:GetPivot()
    local extent = math.max(boxSize.X, boxSize.Y, boxSize.Z, 0.5)

    -- Scale the black copy just enough to show as a rim behind the item.
    pcall(function() backModel:ScaleTo(1.12) end)
    backModel:PivotTo(frontPivot)
    local backPivot = backModel:GetPivot()

    makeViewportCamera(frontViewport, frontPivot.Position, extent)
    makeViewportCamera(backViewport, frontPivot.Position, extent)

    table.insert(inventoryPreviewRows, {
        front = frontModel,
        back = backModel,
        frontPivot = frontPivot,
        backPivot = backPivot,
    })
    return holder
end

local function ensureInventorySpin()
    if inventorySpinConnection then return end
    inventorySpinConnection = RunService.RenderStepped:Connect(function()
        if not itemsPage.Visible then return end
        local angle = os.clock() * INVENTORY_SPIN_SPEED
        for i = #inventoryPreviewRows, 1, -1 do
            local rec = inventoryPreviewRows[i]
            if not rec.front.Parent or not rec.back.Parent then
                table.remove(inventoryPreviewRows, i)
            else
                local spin = CFrame.Angles(0, angle, 0)
                rec.front:PivotTo(rec.frontPivot * spin)
                rec.back:PivotTo(rec.backPivot * spin)
            end
        end
    end)
end
ensureInventorySpin()

local function pickItem(name)
    -- 1. game's own catalog button (client -> server, the supported path)
    local btn = nil
    for _, b in ipairs(catalogButtons()) do
        if b.Name == name then btn = b break end
    end
    if btn then
        safeSignal(btn.Activated)
        -- equip as soon as the tool arrives instead of waiting a fixed time
        local tool, where
        local t0 = os.clock()
        repeat
            tool, where = findOwnedTool(name)
            if tool then break end
            task.wait(0.03)
        until os.clock() - t0 > 0.9
        if tool then
            if where == "backpack" then
                local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
                if hum then pcall(function() hum:EquipTool(tool) end) end
            end
            if not takeAllBusy then
                log(name .. "  qo'lga olindi", T.success)
            end
        else
            if not takeAllBusy then
                log(name .. "  olindi", T.success)
            end
        end
        if not takeAllBusy then
            task.delay(0.35, function() if buildItems then buildItems() end end)
        end
        return true
    end

    -- 2. already owned -> just equip
    local ok, msg = equipToolByName(name)
    if ok then
        if not takeAllBusy then
            log(name .. "  qo'lga olindi", T.success)
            task.delay(0.6, function() if buildItems then buildItems() end end)
        end
        return true
    end
    if not takeAllBusy then
        log(name .. "  topilmadi", T.danger)
    end
    return false
end

buildItems = function()
    for _, c in ipairs(itemsList:GetChildren()) do
        if c:IsA("GuiObject") then c:Destroy() end
    end
    itemsList.CanvasPosition = Vector2.new()
    local returnVal
    local owned = ownedTools()
    local seen = {}
    local order = 0

    local catalog = catalogButtons()
    local catalogByName = {}
    for _, btn in ipairs(catalog) do
        if not catalogByName[btn.Name] then
            catalogByName[btn.Name] = btn
        end
    end

    local function row(name, state)
        order = order + 1
        local r = Instance.new("Frame")
        r.BackgroundColor3 = T.surface
        r.BackgroundTransparency = 0.015
        r.BorderSizePixel = 0
        r.Size = UDim2.new(1, -4, 0, 72)
        r.LayoutOrder = order
        r.ZIndex = 5
        r.ClipsDescendants = true
        r.Parent = itemsList
        cardSurface(r, 8, state == "hands" and T.success or T.ice)

        makeItemPreview(r, name, catalogByName)

        local nameLabel = label(r, {
            text = name,
            color = T.text,
            size = 12,
            font = FONT_BOLD,
            bold = true,
            pos = UDim2.fromOffset(72, 9),
            sz = UDim2.new(1, -164, 0, 18),
            truncate = true,
        })
        nameLabel.ZIndex = 8

        local st = state == "hands" and "QO'LDA" or (state == "backpack" and "SUMKADA" or "")
        if st ~= "" then
            local stateLabel = label(r, {
                text = st,
                color = state == "hands" and T.success or T.muted,
                size = 8,
                font = FONT,
                pos = UDim2.fromOffset(72, 31),
                sz = UDim2.new(1, -164, 0, 14),
                truncate = true,
            })
            stateLabel.ZIndex = 8
        end

        local b = button(r, {
            text = state == "hands" and "✓" or "OLISH",
            sz = UDim2.fromOffset(68, 26),
            pos = UDim2.new(1, -10, 0.5, 0),
            anchor = Vector2.new(1, 0.5),
            color = state == "hands" and T.success or T.ice2,
            textColor = T.bg0,
            textSize = 11,
            font = FONT_BOLD,
            corner = 3,
            kind = "secondary",
            z = 8,
        })
        b.MouseButton1Click:Connect(function()
            pickItem(name)
        end)
        if order <= 14 then
            fadeInTree(r, 0.18, (order - 1) * 0.008)
        end
    end

    -- owned first
    local ownedNames = {}
    for n in pairs(owned) do ownedNames[#ownedNames + 1] = n end
    table.sort(ownedNames)
    for _, n in ipairs(ownedNames) do
        seen[n] = true
        row(n, owned[n])
    end

    -- then the catalog
    for _, btn in ipairs(catalog) do
        if not seen[btn.Name] then
            seen[btn.Name] = true
            row(btn.Name, nil)
        end
    end

    if order == 0 then
        local emptyLabel = label(itemsList, {
            text = "inventar bo'sh",
            color = T.muted,
            size = 12,
            pos = UDim2.fromOffset(8, 8),
            sz = UDim2.new(1, -16, 0, 20),
        })
        emptyLabel.LayoutOrder = 1
    end

    local takeAllRow = Instance.new("Frame")
    takeAllRow.Name = "TakeAllRow"
    takeAllRow.BackgroundTransparency = 1
    takeAllRow.BorderSizePixel = 0
    takeAllRow.Size = UDim2.new(1, -4, 0, 34)
    takeAllRow.LayoutOrder = order + 2
    takeAllRow.ZIndex = 6
    takeAllRow.Parent = itemsList

    local takeAllButton = button(takeAllRow, {
        text = "TAKE ALL",
        sz = UDim2.fromOffset(112, 24),
        pos = UDim2.new(0.5, 0, 0.5, 0),
        anchor = Vector2.new(0.5, 0.5),
        color = T.surfaceAlt,
        textColor = T.text,
        strokeColor = T.ice,
        textSize = 9,
        font = FONT_BOLD,
        corner = 2,
        kind = "secondary",
    })
    takeAllButton.Name = "TakeAllButton"
    takeAllButton.MouseButton1Click:Connect(function()
        if takeAllItems then takeAllItems(takeAllButton) end
    end)

    return returnVal
end

takeAllItems = function(buttonRef)
    if takeAllBusy then return end

    local names, seen = {}, {}
    for _, catalogButton in ipairs(catalogButtons()) do
        local name = catalogButton.Name
        if name ~= "" and not seen[name] then
            seen[name] = true
            names[#names + 1] = name
        end
    end

    if #names == 0 then
        log("olish uchun item topilmadi", T.muted)
        return
    end

    takeAllBusy = true
    if buttonRef and buttonRef.Parent then
        buttonRef.Text = "WORKING..."
    end

    task.spawn(function()
        local obtained, alreadyOwned, failed = 0, 0, 0
        for index, name in ipairs(names) do
            if buttonRef and buttonRef.Parent then
                buttonRef.Text = string.format("TAKING %d/%d", index, #names)
            end
            if findOwnedTool(name) then
                alreadyOwned += 1
            else
                local callOk = pcall(function()
                    pickItem(name)
                end)
                if callOk and findOwnedTool(name) then
                    obtained += 1
                else
                    failed += 1
                end
            end
            -- Small gap between normal catalog button activations.
            task.wait(0.12)
        end

        takeAllBusy = false
        if buildItems then buildItems() end

        local summary = string.format(
            "TAKE ALL: %d olindi, %d oldindan bor, %d bajarilmadi",
            obtained, alreadyOwned, failed
        )
        log(summary, failed == 0 and T.success or T.gold)
    end)
end

local refreshItemsBtn = button(itemsGroup, {
    text = "↻",
    sz = UDim2.fromOffset(22, 20),
    pos = UDim2.new(1, -28, 0, 4),
    anchor = Vector2.new(1, 0),
    color = T.surfaceAlt,
    textColor = T.ice2,
    strokeColor = T.ice,
    textSize = 13,
    font = FONT,
    corner = 2,
    kind = "icon",
})
refreshItemsBtn.MouseButton1Click:Connect(function() buildItems() end)

--------------------------------------------------------------------------------
-- confirm modal
--------------------------------------------------------------------------------

local modalOpen = false

local function showConfirm(titleText, message, confirmText, onConfirm)
    if modalOpen then return end
    modalOpen = true

    local dim = Instance.new("TextButton")
    dim.Name = "ConfirmDim"
    dim.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
    dim.BackgroundTransparency = 1
    dim.AutoButtonColor = false
    dim.Text = ""
    dim.Size = UDim2.fromScale(1, 1)
    dim.ZIndex = 40
    dim.Parent = root

    local card = Instance.new("TextButton")
    card.Name = "ConfirmCard"
    card.BackgroundColor3 = T.surface
    card.BackgroundTransparency = 0.005
    card.AutoButtonColor = false
    card.Text = ""
    card.Size = UDim2.fromOffset(420, 0)
    card.Position = UDim2.fromScale(0.5, 0.5)
    card.AnchorPoint = Vector2.new(0.5, 0.5)
    card.ZIndex = 41
    card.Parent = root
    corner(card, 10)
    stroke(card, T.ice, 1.4, 0.18)
    gradient(card, T.surfaceAlt, T.bg1, 112)
    local modalAccent = Instance.new("Frame")
    modalAccent.BackgroundColor3 = T.ice
    modalAccent.BorderSizePixel = 0
    modalAccent.Position = UDim2.fromOffset(22, 0)
    modalAccent.Size = UDim2.fromOffset(52, 3)
    modalAccent.ZIndex = 42
    modalAccent.Parent = card
    corner(modalAccent, 2)

    libraryTween(card, { Size = UDim2.fromOffset(420, 188) }, 0.20, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
    TweenService:Create(dim, TweenInfo.new(0.20, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 0.5 }):Play()

    label(card, {
        text = titleText,
        color = T.text,
        size = 16,
        font = FONT_BOLD,
        pos = UDim2.fromOffset(22, 18),
        sz = UDim2.new(1, -44, 0, 24),
    })
    label(card, {
        text = message,
        color = T.muted,
        size = 12,
        font = FONT_MED,
        wrap = true,
        pos = UDim2.fromOffset(22, 52),
        sz = UDim2.new(1, -44, 0, 68),
        y = Enum.TextYAlignment.Top,
    })

    local cancel = button(card, {
        text = "BEKOR",
        sz = UDim2.new(0.5, -28, 0, 34),
        pos = UDim2.fromOffset(22, 140),
        color = T.surfaceAlt,
        strokeColor = T.ice,
        textSize = 11,
        kind = "secondary",
    })
    local confirm = button(card, {
        text = confirmText,
        sz = UDim2.new(0.5, -28, 0, 34),
        pos = UDim2.new(0.5, 6, 0, 140),
        color = T.danger,
        textColor = T.text,
        textSize = 11,
        kind = "primary",
    })

    local function closeModal()
        if not modalOpen then return end
        modalOpen = false
        libraryTween(card, { Size = UDim2.fromOffset(420, 0) }, 0.10, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
        TweenService:Create(dim, TweenInfo.new(0.10, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 }):Play()
        task.delay(0.12, function()
            if card and card.Parent then card:Destroy() end
            if dim and dim.Parent then dim:Destroy() end
        end)
    end

    cancel.MouseButton1Click:Connect(closeModal)
    dim.MouseButton1Click:Connect(closeModal)
    confirm.MouseButton1Click:Connect(function()
        closeModal()
        task.defer(function()
            local ok, err = pcall(onConfirm)
            if not ok then log("xato: " .. tostring(err), T.danger) end
        end)
    end)
end

--------------------------------------------------------------------------------
-- house tab
--------------------------------------------------------------------------------

local housePage = page("House")
pageTitle(housePage, "HOUSE", "plot tanlash / uy boshqaruvi")

local houseTypeGroup = libraryGroup(
    housePage,
    "HOUSE TYPE",
    UDim2.fromOffset(14, 55),
    UDim2.new(0.5, -20, 0, 126)
)
local houseActionGroup = libraryGroup(
    housePage,
    "ACTIONS",
    UDim2.new(0.5, 6, 0, 55),
    UDim2.new(0.5, -20, 0, 126)
)

local houseInfo = label(houseTypeGroup, {
    text = "holat: ...",
    color = T.muted,
    size = 9,
    font = FONT,
    pos = UDim2.fromOffset(9, 98),
    sz = UDim2.new(1, -18, 0, 18),
    truncate = true,
})

local houseTypeRow = Instance.new("Frame")
houseTypeRow.Name = "HouseTypeDropdown"
houseTypeRow.BackgroundTransparency = 1
houseTypeRow.Position = UDim2.fromOffset(9, 32)
houseTypeRow.Size = UDim2.new(1, -18, 0, 90)
houseTypeRow.ZIndex = 20
houseTypeRow.Parent = houseTypeGroup

local HOUSE_TYPES = {
    { id = "House1", label = "House 1", preview = "rbxassetid://83146400329265", vip = false },
    { id = "House2", label = "House 2", preview = "rbxassetid://85828076810827", vip = false },
    { id = "VIPHouse", label = "VIP House", preview = "rbxassetid://106103498926020", vip = true },
}

local vipOwned = player:GetAttribute("UHGift_VIP") == true or player:GetAttribute("HasVIPNameTag") == true
local selectedHouse = "House1"
local buildHouseTypes
local lastPlotName, lastPlotHouses, lastPlotAt = nil, nil, 0
local lastMinePlot = nil

buildHouseTypes = function()
    for _, child in ipairs(houseTypeRow:GetChildren()) do
        child:Destroy()
    end

    if selectedHouse ~= "House1" and selectedHouse ~= "House2" and not vipOwned then
        selectedHouse = "House1"
    end

    local opts = {}
    for _, def in ipairs(HOUSE_TYPES) do
        if not def.vip or vipOwned then
            opts[#opts + 1] = def
        end
    end

    local selectedDef = HOUSE_TYPES[1]
    for _, def in ipairs(opts) do
        if def.id == selectedHouse then
            selectedDef = def
            break
        end
    end

    label(houseTypeRow, {
        text = "SELECT HOUSE",
        color = T.muted,
        size = 8,
        font = FONT,
        pos = UDim2.fromOffset(0, 0),
        sz = UDim2.new(1, 0, 0, 13),
    })

    local mainBox = button(houseTypeRow, {
        text = "",
        sz = UDim2.new(1, 0, 0, 22),
        pos = UDim2.fromOffset(0, 16),
        color = T.surfaceAlt,
        strokeColor = T.stroke,
        textSize = 10,
        font = FONT,
        corner = 2,
        kind = "secondary",
    })
    mainBox.ZIndex = 23

    local valueLabel = label(mainBox, {
        text = selectedDef.label,
        color = T.text,
        size = 10,
        font = FONT,
        pos = UDim2.fromOffset(7, 0),
        sz = UDim2.new(1, -30, 1, 0),
        truncate = true,
    })
    valueLabel.Name = "Val"
    valueLabel.ZIndex = 24

    local arrow = label(mainBox, {
        text = "v",
        color = T.muted,
        size = 10,
        font = FONT_BOLD,
        x = Enum.TextXAlignment.Center,
        pos = UDim2.new(1, -22, 0, 0),
        sz = UDim2.fromOffset(18, 22),
    })
    arrow.ZIndex = 24

    local listFrame = Instance.new("Frame")
    listFrame.Name = "Options"
    listFrame.BackgroundColor3 = T.surfaceAlt
    listFrame.BorderSizePixel = 0
    listFrame.Position = UDim2.fromOffset(0, 41)
    listFrame.Size = UDim2.new(1, 0, 0, 0)
    listFrame.Visible = false
    listFrame.ClipsDescendants = true
    listFrame.ZIndex = 50
    listFrame.Parent = houseTypeRow
    corner(listFrame, 2)
    stroke(listFrame, T.stroke, 1, 0.08)

    local optionLayout = Instance.new("UIListLayout")
    optionLayout.SortOrder = Enum.SortOrder.LayoutOrder
    optionLayout.Parent = listFrame

    local expanded = false
    local function closeDropdown()
        if not expanded and not listFrame.Visible then return end
        expanded = false
        libraryTween(listFrame, { Size = UDim2.new(1, 0, 0, 0) }, 0.10)
        libraryTween(arrow, { Rotation = 0 }, 0.10)
        task.delay(0.11, function()
            if listFrame and listFrame.Parent and not expanded then
                listFrame.Visible = false
            end
        end)
    end

    for index, def in ipairs(opts) do
        local option = Instance.new("TextButton")
        option.Name = def.id
        option.BackgroundTransparency = 1
        option.BorderSizePixel = 0
        option.Size = UDim2.new(1, 0, 0, 22)
        option.Text = "  " .. def.label
        option.TextColor3 = def.id == selectedHouse and T.ice or T.muted
        option.TextSize = 10
        option.Font = FONT
        option.TextXAlignment = Enum.TextXAlignment.Left
        option.AutoButtonColor = false
        option.LayoutOrder = index
        option.ZIndex = 51
        option.Parent = listFrame
        option.MouseEnter:Connect(function()
            libraryTween(option, { BackgroundColor3 = T.surface, BackgroundTransparency = 0 }, 0.10)
        end)
        option.MouseLeave:Connect(function()
            libraryTween(option, { BackgroundTransparency = 1 }, 0.10)
        end)
        option.MouseButton1Click:Connect(function()
            selectedHouse = def.id
            closeDropdown()
            buildHouseTypes()
            houseInfo.Text = "holat: uyingiz " .. (lastMinePlot and ("— " .. tostring(lastMinePlot)) or "yo'q") .. " • tur: " .. def.label
            houseInfo.TextColor3 = lastMinePlot and T.success or T.muted
            setStatus("uy turi: " .. def.label, T.ice)
        end)
    end

    mainBox.MouseButton1Click:Connect(function()
        expanded = not expanded
        if expanded then
            listFrame.Visible = true
            libraryTween(listFrame, {
                Size = UDim2.new(1, 0, 0, math.min(#opts * 22, 88)),
            }, 0.10)
            libraryTween(arrow, { Rotation = 180 }, 0.10)
        else
            closeDropdown()
        end
    end)
end

local actions = Instance.new("Frame")
actions.Name = "HouseActionControls"
actions.BackgroundTransparency = 1
actions.Position = UDim2.fromOffset(9, 38)
actions.Size = UDim2.new(1, -18, 0, 70)
actions.ZIndex = 6
actions.Parent = houseActionGroup

local doorBtn = button(actions, {
    text = "DOOR",
    sz = UDim2.fromOffset(88, 24),
    pos = UDim2.fromOffset(0, 0),
    color = T.surfaceAlt,
    strokeColor = T.stroke,
    textColor = T.text,
    textSize = 9,
    font = FONT,
    corner = 2,
    kind = "secondary",
})

local removeBtn = button(actions, {
    text = "REMOVE",
    sz = UDim2.fromOffset(88, 24),
    pos = UDim2.fromOffset(96, 0),
    color = T.surfaceAlt,
    strokeColor = T.danger,
    textColor = T.danger,
    textSize = 9,
    font = FONT,
    corner = 2,
    kind = "secondary",
})

local tpBtn = button(actions, {
    text = "MY HOUSE",
    sz = UDim2.fromOffset(96, 24),
    pos = UDim2.fromOffset(0, 34),
    color = T.surfaceAlt,
    strokeColor = T.ice,
    textColor = T.ice2,
    textSize = 9,
    font = FONT,
    corner = 2,
    kind = "secondary",
})

-- Keep the plot list in its own full-width group, below the compact controls.
local plotGroup = libraryGroup(
    housePage,
    "AVAILABLE PLOTS",
    UDim2.fromOffset(14, 205),
    UDim2.new(1, -28, 1, -219)
)
local plotList, plotLayout = scrollList(
    plotGroup,
    UDim2.fromOffset(8, 34),
    UDim2.new(1, -16, 1, -42)
)
local houseRefresh = button(plotGroup, {
    text = "↻",
    sz = UDim2.fromOffset(21, 19),
    pos = UDim2.new(1, -27, 0, 4),
    color = T.surfaceAlt,
    textColor = T.ice,
    strokeColor = T.stroke,
    textSize = 12,
    font = FONT,
    corner = 2,
    kind = "icon",
})

-- Keep the selector in sync with the server's reaction to a claim prompt.
if remotes.openPlot then
    remotes.openPlot.OnClientEvent:Connect(function(plotName, houses)
        lastPlotName, lastPlotHouses, lastPlotAt = plotName, houses, os.clock()
        if type(houses) == "table" then
            local found, unlocked = false, false
            for _, h in ipairs(houses) do
                if h.Id == "VIPHouse" then
                    found = true
                    unlocked = h.Locked ~= true
                end
            end
            if found then
                local vip = unlocked
                if vip ~= vipOwned then
                    vipOwned = vip
                    if buildHouseTypes then buildHouseTypes() end
                end
            end
        end
    end)
end

task.spawn(function()
    local gpo = remotes.gamepass
    if not gpo then return end
    local ok, res = pcall(function() return gpo:InvokeServer("VIP") end)
    if ok and type(res) == "table" and type(res.Gamepasses) == "table" then
        local vip = res.Gamepasses.VIP == true
        if vip ~= vipOwned then
            vipOwned = vip
            if buildHouseTypes then buildHouseTypes() end
        end
    end
end)

buildHouseTypes()

local function houseControlGui()
    return playerGui:FindFirstChild("HouseControlGui")
end

-- nil = unknown, false = no house, string = owned plot name.
-- The game's HouseControlGui is hidden in some states, so it is only a hint.
local ownedPlotCache = nil

local function houseGuiVisible()
    local h = houseControlGui()
    local main = h and h:FindFirstChild("Main")
    return main ~= nil and main.Visible == true
end

local function hasHouse()
    if ownedPlotCache ~= nil then
        return ownedPlotCache ~= false
    end
    return houseGuiVisible()
end

local function doorOpen()
    local h = houseControlGui()
    local main = h and h:FindFirstChild("Main")
    local b = main and main:FindFirstChild("DoorButton")
    if b then return (b.Text or ""):lower():find("close") ~= nil end
    return false
end

local function plotsData()
    local rf = remotes.phoneHouse
    if rf then
        local ok, res = pcall(function() return rf:InvokeServer("GetAvailablePlots") end)
        if ok and type(res) == "table" then return res end
    end
    local out = {}
    local hp = workspace:FindFirstChild("HousePlots")
    if hp then
        for i, c in ipairs(hp:GetChildren()) do
            out[#out + 1] = { PlotName = c.Name, DisplayName = c.Name, IsOwned = false, OwnerName = nil }
        end
    end
    return out
end

local function plotSigns()
    local hs = workspace:FindFirstChild("HouseSign")
    local out = {}
    if not hs then return out end
    for _, sign in ipairs(hs:GetChildren()) do
        local prompt
        for _, d in ipairs(sign:GetDescendants()) do
            if d:IsA("ProximityPrompt") then prompt = d break end
        end
        if prompt and prompt.Parent and prompt.Parent:IsA("BasePart") then
            out[#out + 1] = { model = sign, prompt = prompt, part = prompt.Parent }
        end
    end
    return out
end

local function signForPlot(plotName)
    local hp = workspace:FindFirstChild("HousePlots")
    local plot = hp and hp:FindFirstChild(plotName)
    local spawnPart = plot and plot:FindFirstChild("SpawnPoint")
    if not spawnPart then return nil end
    local best, bestD
    for _, s in ipairs(plotSigns()) do
        local d = (s.part.Position - spawnPart.Position).Magnitude
        if not bestD or d < bestD then
            best, bestD = s, d
        end
    end
    return best
end

local function myOwnedPlot()
    local found
    for _, p in ipairs(plotsData()) do
        if p.IsOwned and (p.OwnerName == player.DisplayName or p.OwnerName == player.Name) then
            found = p.PlotName
        end
    end
    ownedPlotCache = found or false
    return found
end

local function waitForOwnedPlot(timeout)
    local start = os.clock()
    local nextCheck = start
    while os.clock() - start < (timeout or 3.2) do
        if houseGuiVisible() then
            local mine = myOwnedPlot()
            if mine then return mine end
        end
        if os.clock() >= nextCheck then
            nextCheck = os.clock() + 0.25
            local mine = myOwnedPlot()
            if mine then return mine end
        end
        task.wait(0.06)
    end
    return myOwnedPlot()
end

local function houseTypeLabel(id)
    for _, def in ipairs(HOUSE_TYPES) do
        if def.id == id then return def.label end
    end
    return tostring(id)
end

-- short, anti-cheat-safe teleports: never more than maxStep in one frame
local function hopTo(target, maxStep)
    maxStep = maxStep or 230
    local ch = player.Character
    local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
    if not hrp then return false end
    for _ = 1, 12 do
        local cur = hrp.Position
        local delta = target - cur
        if delta.Magnitude < 3 then return true end
        local step = delta
        if delta.Magnitude > maxStep then step = delta.Unit * maxStep end
        local nextPos = cur + step
        local look = target
        pcall(function()
            if (look - nextPos).Magnitude < 0.1 then
                hrp.CFrame = CFrame.new(nextPos)
            else
                hrp.CFrame = CFrame.lookAt(nextPos, look)
            end
        end)
        task.wait(0.06)
    end
    return (hrp.Position - target).Magnitude < 8
end

local function toggleDoor()
    if not remotes.houseAction then
        log("house remote topilmadi", T.danger)
        return
    end
    remotes.houseAction:FireServer("ToggleDoor")
    task.wait(0.9)
    if doorOpen() then
        log("eshik ochildi", T.success)
    else
        log("eshik yopildi", T.success)
    end
    if buildPlots then buildPlots() end
end

local function removeHouse()
    if not remotes.houseAction then
        log("house remote topilmadi", T.danger)
        return false
    end
    remotes.houseAction:FireServer("RemoveHouse")
    task.wait(0.35)
    local still = myOwnedPlot()
    local t0 = os.clock()
    while still and os.clock() - t0 < 5 do
        task.wait(0.4)
        still = myOwnedPlot()
    end
    local ok = not still
    if ok then
        log("uy o'chirildi", T.success)
    else
        log("uy o'chirilmadi", T.danger)
    end
    if buildPlots then buildPlots() end
    return ok
end

local function removeHouseAsk()
    if not hasHouse() then
        myOwnedPlot()
    end
    if not hasHouse() then
        log("uyingiz yo'q", T.muted)
        return
    end
    showConfirm(
        "UYNI O'CHIRISH",
        "Uyingiz butunlay o'chiriladi. Davom etasizmi?",
        "HA, O'CHIRISH",
        function()
            task.spawn(removeHouse)
        end
    )
end

local claiming = false

local function claimPlot(plotName, houseId, force)
    if claiming then
        log("hali chaqirilmoqda...", T.gold)
        return false
    end
    if not remotes.houseSpawn or not remotes.houseAction then
        log("house remotes topilmadi", T.danger)
        return false
    end
    houseId = houseId or selectedHouse or "House1"

    -- the game hides its house GUI sometimes, so ask the server before deciding
    if not force then
        myOwnedPlot()
    end

    if hasHouse() and not force then
        local mine = myOwnedPlot() or "?"
        showConfirm(
            "UY ALMASHTIRISH",
            "Hozirgi uyingiz (" .. tostring(mine) .. ") o'chiriladi va " .. tostring(plotName) .. " da yangi uy olinadi. Davom etasizmi?",
            "HA, DAVOM",
            function()
                claimPlot(plotName, houseId, true)
            end
        )
        return false
    end

    claiming = true

    local function tryClaim()
        if hasHouse() then
            log("avvalgi uy o'chirilmoqda...", T.gold)
            remotes.houseAction:FireServer("RemoveHouse")
            task.wait(0.35)
            local still = myOwnedPlot()
            local t0 = os.clock()
            while still and os.clock() - t0 < 4.5 do
                task.wait(0.4)
                still = myOwnedPlot()
            end
            if still then
                claiming = false
                log("avvalgi uy o'chirilmadi", T.danger)
                return false
            end
            task.wait(0.5)
        end

        local sign = signForPlot(plotName)
        local char = player.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        if not sign or not hrp then
            claiming = false
            log("plot topilmadi: " .. tostring(plotName), T.danger)
            return false
        end

        local plotGui = playerGui:FindFirstChild("PlotGui")
        local preview = playerGui:FindFirstChild("HousePreviewGui")
        if preview and preview.Enabled then
            local back = preview:FindFirstChild("Back")
            if back then safeSignal(back.MouseButton1Click) end
            task.wait(0.1)
        end
        if plotGui then plotGui.Enabled = false end

        -- stand at the claim sign with short, anti-cheat-safe hops (no walking)
        log(plotName .. "  uy olinmoqda...", T.muted)
        local plotPart = sign.part
        local hp = workspace:FindFirstChild("HousePlots")
        local plotModel = hp and hp:FindFirstChild(plotName)
        local spawnPart = plotModel and plotModel:FindFirstChild("SpawnPoint")
        -- stand on the ground next to the sign, never on top of it
        local groundY = spawnPart and spawnPart.Position.Y or (plotPart.Position.Y - 4)
        local goal = Vector3.new(plotPart.Position.X, groundY + 3, plotPart.Position.Z)
        local dir = spawnPart and (spawnPart.Position - plotPart.Position) or (hrp.Position - plotPart.Position)
        dir = Vector3.new(dir.X, 0, dir.Z)
        if dir.Magnitude < 0.1 then dir = Vector3.new(0, 0, 1) end
        hopTo(goal + dir.Unit * 5, 230)
        task.wait(0.08)

        -- trigger the claim prompt; the server answers with its own house list
        lastPlotName, lastPlotHouses, lastPlotAt = nil, nil, 0
        local opened = false
        for _ = 1, 3 do
            pcall(function() fireproximityprompt(sign.prompt) end)
            local t0 = os.clock()
            repeat
                task.wait(0.03)
                local fresh = lastPlotName == plotName and (os.clock() - lastPlotAt) < 1.5
                if fresh or (plotGui and plotGui.Enabled) then
                    opened = true
                    break
                end
            until os.clock() - t0 > 0.45
            if opened then break end
        end

        if not opened then
            -- last resort: the remote the house card itself fires
            pcall(function() remotes.houseSpawn:FireServer(plotName, houseId) end)
            local newPlot = waitForOwnedPlot(2.2)
            local ok = newPlot ~= nil
            if ok then
                log(plotName .. "  uy tayyor ✓", T.success)
            else
                log("server cooldown — birozdan keyin qayta urining", T.danger)
            end
            if buildPlots then buildPlots() end
            claiming = false
            return ok
        end

        -- pick a house type the server actually allows
        local pick = houseId or "House1"
        local houses = (lastPlotName == plotName) and lastPlotHouses or nil
        if type(houses) == "table" then
            local chosen
            for _, h in ipairs(houses) do
                if h.Id == pick then chosen = h end
            end
            if not chosen or chosen.Locked then
                pick = "House1"
                for _, h in ipairs(houses) do
                    if not h.Locked then
                        pick = h.Id
                        break
                    end
                end
            end
        elseif plotGui then
            local scroll = plotGui.Main and plotGui.Main:FindFirstChild("HouseScroll")
            local btn = scroll and scroll:FindFirstChild(pick)
            local lock = btn and btn:FindFirstChild("LockIcon")
            if lock and lock.Visible then pick = "House1" end
        end

        if plotGui then plotGui.Enabled = false end

        -- exactly what the game's house card does
        remotes.houseSpawn:FireServer(plotName, pick)
        local newPlot = waitForOwnedPlot(3.2)
        local ok = newPlot ~= nil

        if not ok then
            -- fallback: click the card in the game's plot gui
            local scroll = plotGui and plotGui.Main and plotGui.Main:FindFirstChild("HouseScroll")
            local btn = scroll and scroll:FindFirstChild(pick)
            if btn then
                safeSignal(btn.MouseButton1Click)
                newPlot = waitForOwnedPlot(2.5)
                ok = newPlot ~= nil
            end
        end

        if ok then
            if plotGui and plotGui.Enabled then plotGui.Enabled = false end
            log(plotName .. "  " .. houseTypeLabel(pick) .. " tayyor ✓", T.success)
        else
            log("uy chaqirilmadi (cooldown bo'lishi mumkin)", T.danger)
        end
        if buildPlots then buildPlots() end
        claiming = false
        return ok
    end

    task.spawn(function()
        local ok, err = pcall(tryClaim)
        if not ok then
            claiming = false
            log("xato: " .. tostring(err), T.danger)
        end
    end)
    return true
end

local function teleportToHouse()
    local target = myOwnedPlot()
    if not target then
        -- fall back to the plot that has a house model on it
        local hp = workspace:FindFirstChild("HousePlots")
        if hp then
            for _, plot in ipairs(hp:GetChildren()) do
                local sp = plot:FindFirstChild("SpawnPoint")
                if sp then
                    for _, c in ipairs(workspace:GetChildren()) do
                        if c:IsA("Model") and c.Name:find("House") and (c:GetPivot().Position - sp.Position).Magnitude < 14 then
                            target = plot.Name
                            break
                        end
                    end
                end
                if target then break end
            end
        end
    end
    if not target then
        log("uy topilmadi", T.danger)
        return
    end
    local hp = workspace:FindFirstChild("HousePlots")
    local plot = hp and hp:FindFirstChild(target)
    local sp = plot and plot:FindFirstChild("SpawnPoint")
    if not sp then
        log("uy joyi topilmadi", T.danger)
        return
    end
    log("uyga teleport...", T.muted)
    hopTo(sp.Position + Vector3.new(0, 4, 0), 230)
    log("uyga teleport: " .. target, T.success)
end

buildPlots = function()
    for _, c in ipairs(plotList:GetChildren()) do
        if c:IsA("GuiObject") then c:Destroy() end
    end
    plotList.CanvasPosition = Vector2.new()

    local plots = plotsData()
    table.sort(plots, function(a, b)
        local na = tonumber(tostring(a.PlotName):match("%d+")) or 0
        local nb = tonumber(tostring(b.PlotName):match("%d+")) or 0
        if na == nb then return tostring(a.PlotName) < tostring(b.PlotName) end
        return na < nb
    end)

    local minePlot
    for _, p in ipairs(plots) do
        if p.IsOwned and (p.OwnerName == player.DisplayName or p.OwnerName == player.Name) then
            minePlot = p.PlotName
        end
    end
    lastMinePlot = minePlot
    ownedPlotCache = minePlot or false
    if minePlot then
        houseInfo.Text = "holat: uyingiz — " .. tostring(minePlot) .. " • tur: " .. houseTypeLabel(selectedHouse)
        houseInfo.TextColor3 = T.success
    else
        houseInfo.Text = "holat: uyingiz yo'q • tur: " .. houseTypeLabel(selectedHouse)
        houseInfo.TextColor3 = T.muted
    end

    for i, p in ipairs(plots) do
        local name = p.PlotName or p.DisplayName or ("Plot" .. i)
        local owned = p.IsOwned
        local mine = owned and (p.OwnerName == player.DisplayName or p.OwnerName == player.Name)

        local r = Instance.new("Frame")
        r.BackgroundColor3 = T.surface
        r.BackgroundTransparency = 0.015
        r.BorderSizePixel = 0
        r.Size = UDim2.new(1, -4, 0, 38)
        r.LayoutOrder = i
        r.ZIndex = 5
        r.ClipsDescendants = true
        r.Parent = plotList
        cardSurface(r, 8, mine and T.success or (owned and T.danger or T.ice))

        label(r, {
            text = name,
            color = T.text,
            size = 12,
            font = FONT_BOLD,
            pos = UDim2.fromOffset(14, 5),
            sz = UDim2.fromOffset(130, 17),
        })
        label(r, {
            text = owned and ("ega: " .. tostring(p.OwnerName or "?")) or "BO'SH",
            color = mine and T.success or (owned and T.muted or T.ice),
            size = 10,
            font = FONT_MED,
            pos = UDim2.fromOffset(14, 25),
            sz = UDim2.new(1, -140, 0, 15),
            truncate = true,
        })

        if mine then
            label(r, {
                text = "SIZNING UY",
                color = T.success,
                size = 10,
                font = FONT_BOLD,
                pos = UDim2.new(1, -16, 0.5, 0),
                anchor = Vector2.new(1, 0.5),
                sz = UDim2.fromOffset(90, 14),
                x = Enum.TextXAlignment.Right,
            })
        elseif owned then
            label(r, {
                text = "BAND",
                color = T.muted,
                size = 10,
                font = FONT_BOLD,
                pos = UDim2.new(1, -16, 0.5, 0),
                anchor = Vector2.new(1, 0.5),
                sz = UDim2.fromOffset(50, 14),
                x = Enum.TextXAlignment.Right,
            })
        else
            local b = button(r, {
                text = "OLISH",
                sz = UDim2.fromOffset(62, 24),
                pos = UDim2.new(1, -8, 0.5, 0),
                anchor = Vector2.new(1, 0.5),
                color = T.ice2,
                textColor = T.bg0,
                textSize = 11,
                font = FONT_BOLD,
                kind = "secondary",
            })
            b.MouseButton1Click:Connect(function()
                task.spawn(function()
                    runCartoonTransition("HOUSE", name .. " • " .. houseTypeLabel(selectedHouse), function()
                        task.spawn(function()
                            claimPlot(name, selectedHouse)
                        end)
                    end, 0.18)
                end)
            end)
        end

        fadeInTree(r, 0.17, math.min((i - 1) * 0.01, 0.08))
    end

    if #plots == 0 then
        label(plotList, {
            text = "plotlar topilmadi",
            color = T.muted,
            size = 12,
            pos = UDim2.fromOffset(8, 8),
            sz = UDim2.new(1, -16, 0, 20),
        })
    end
end

--------------------------------------------------------------------------------
-- profile helpers (rendered inside the combined Player tab)
--------------------------------------------------------------------------------

local function fieldLabel(parent, text, y)
    label(parent, {
        text = text,
        color = T.muted,
        size = 8,
        font = FONT,
        pos = UDim2.fromOffset(9, y),
        sz = UDim2.new(1, -18, 0, 13),
    })
end

local function textbox(parent, y, placeholder, multiline, h)
    local box = Instance.new("TextBox")
    box.BackgroundColor3 = T.surfaceAlt
    box.BackgroundTransparency = 0
    box.BorderSizePixel = 0
    box.Text = ""
    box.PlaceholderText = placeholder
    box.PlaceholderColor3 = T.muted
    box.TextColor3 = T.text
    box.TextSize = 10
    box:SetAttribute("ObdurateFontRole", "regular")
    box.Font = fontForRole("regular")
    box.ClearTextOnFocus = false
    box.MultiLine = multiline
    box.TextXAlignment = Enum.TextXAlignment.Left
    box.TextYAlignment = multiline and Enum.TextYAlignment.Top or Enum.TextYAlignment.Center
    box.Position = UDim2.fromOffset(9, y)
    box.Size = UDim2.new(1, -18, 0, h)
    box.ZIndex = 6
    box.Parent = parent
    corner(box, 2)
    local boxStroke = stroke(box, T.stroke, 1, 0.10)
    pad(box, 7, 7, 4, 4)
    box.Focused:Connect(function()
        TweenService:Create(boxStroke, fast, { Transparency = 0, Color = T.ice }):Play()
    end)
    box.FocusLost:Connect(function()
        TweenService:Create(boxStroke, fast, { Transparency = 0.10, Color = T.stroke }):Play()
    end)
    return box
end

--------------------------------------------------------------------------------
-- cars tab
--------------------------------------------------------------------------------

local carsPage = page("Cars")
pageTitle(carsPage, "CARS", "vehicle spawn and garage controls")

local vehiclesGroup = libraryGroup(
    carsPage,
    "AVAILABLE VEHICLES",
    UDim2.fromOffset(14, 55),
    UDim2.new(0.5, -20, 1, -69)
)
local carList, carLayout = scrollList(
    vehiclesGroup,
    UDim2.fromOffset(8, 34),
    UDim2.new(1, -16, 1, -42)
)

local vehicleControlGroup = libraryGroup(
    carsPage,
    "GARAGE STATUS",
    UDim2.new(0.5, 6, 0, 55),
    UDim2.new(0.5, -20, 0, 170)
)
local carsInfo = label(vehicleControlGroup, {
    text = "hozir: yo'q",
    color = T.muted,
    size = 9,
    font = FONT,
    pos = UDim2.fromOffset(9, 40),
    sz = UDim2.new(1, -18, 0, 18),
    truncate = true,
})

local carButtons = Instance.new("Frame")
carButtons.BackgroundTransparency = 1
carButtons.Position = UDim2.fromOffset(9, 76)
carButtons.Size = UDim2.new(1, -18, 0, 30)
carButtons.ZIndex = 6
carButtons.Parent = vehicleControlGroup

local despawnBtn = button(carButtons, {
    text = "DESPAWN",
    sz = UDim2.fromOffset(88, 24),
    pos = UDim2.fromOffset(0, 0),
    color = T.surfaceAlt,
    strokeColor = T.danger,
    textColor = T.danger,
    textSize = 9,
    font = FONT,
    corner = 2,
})

--------------------------------------------------------------------------------
-- car speed / speed boost
-- One toggle plus six tuning sliders live only in the Cars page. They change
-- the local vehicle tuning and re-apply automatically whenever the owned car is
-- spawned again. Turning the toggle off restores the car's original tuning.
--------------------------------------------------------------------------------

local carSpeedControl = (function()
local carSpeedGroup = libraryGroup(
    carsPage,
    "SPEED BOOST",
    UDim2.new(0.5, 6, 0, 231),
    UDim2.new(0.5, -20, 0, 92)
)
carSpeedGroup.ClipsDescendants = true

local carSpeedToggle = Instance.new("TextButton")
carSpeedToggle.Name = "SpeedBoostToggle"
carSpeedToggle.BackgroundTransparency = 1
carSpeedToggle.Text = ""
carSpeedToggle.AutoButtonColor = false
carSpeedToggle.Position = UDim2.fromOffset(9, 38)
carSpeedToggle.Size = UDim2.new(1, -18, 0, 24)
carSpeedToggle.ZIndex = 8
carSpeedToggle.Parent = carSpeedGroup

local carSpeedBox = Instance.new("Frame")
carSpeedBox.Name = "ToggleBox"
carSpeedBox.BackgroundColor3 = T.surfaceAlt
carSpeedBox.BorderSizePixel = 0
carSpeedBox.Position = UDim2.fromOffset(0, 6)
carSpeedBox.Size = UDim2.fromOffset(12, 12)
carSpeedBox.ZIndex = 9
carSpeedBox.Parent = carSpeedToggle
corner(carSpeedBox, 2)
stroke(carSpeedBox, T.stroke, 1, 0.20)

local carSpeedCheck = Instance.new("Frame")
carSpeedCheck.Name = "ToggleCheck"
carSpeedCheck.AnchorPoint = Vector2.new(0.5, 0.5)
carSpeedCheck.Position = UDim2.fromScale(0.5, 0.5)
carSpeedCheck.Size = UDim2.new(1, -4, 1, -4)
carSpeedCheck.BackgroundColor3 = T.ice
carSpeedCheck.BackgroundTransparency = 1
carSpeedCheck.BorderSizePixel = 0
carSpeedCheck.ZIndex = 10
carSpeedCheck.Parent = carSpeedBox
corner(carSpeedCheck, 1)

local carSpeedToggleLabel = label(carSpeedToggle, {
    text = "speed boost",
    color = T.muted,
    size = 10,
    font = FONT_BOLD,
    pos = UDim2.fromOffset(20, 0),
    sz = UDim2.new(1, -86, 1, 0),
})

local carSpeedToggleState = label(carSpeedToggle, {
    text = "OFF",
    color = T.muted,
    size = 9,
    font = FONT_BOLD,
    x = Enum.TextXAlignment.Right,
    pos = UDim2.fromOffset(0, 0),
    sz = UDim2.new(1, 0, 1, 0),
})

local carSpeedHint = label(carSpeedGroup, {
    text = "yoqing va sozlashni oching",
    color = T.muted,
    size = 8,
    font = FONT,
    pos = UDim2.fromOffset(9, 66),
    sz = UDim2.new(1, -18, 0, 18),
    truncate = true,
})

local carSpeedNote = label(carSpeedGroup, {
    text = "mashina qayta spawn bo'lsa ham avtomatik qo'llanadi",
    color = T.muted,
    size = 8,
    font = FONT,
    pos = UDim2.fromOffset(9, 306),
    sz = UDim2.new(1, -18, 0, 28),
    wrap = true,
    y = Enum.TextYAlignment.Top,
})
carSpeedNote.Visible = false

local carSpeedState = {
    enabled = false,
    values = {
        top = 1,
        accel = 1,
        steer = 1,
        brake = 1,
        drift = 1,
        grip = 1,
    },
    vehicle = nil,
    originalTuning = nil,
    appliedSignature = nil,
    vehicleMap = nil,
    connections = {},
    lastCheck = 0,
    stopped = false,
}

local function copyTable(source)
    local out = {}
    for key, value in pairs(source) do
        out[key] = value
    end
    return out
end

-- Vehicle.Wheels keep their own TireTuning reference to the original frozen
-- tire tables (BuildWheel sets wheel.TireTuning = tuning.FrontTire/RearTire).
-- Replacing vehicle.Tuning alone does not touch existing wheels, so copy the
-- new tire tables onto them and restore the originals when tuning is removed.
local function syncWheelTireTuning(vehicle, tuning)
    local wheels = vehicle and vehicle.Wheels
    if type(wheels) ~= "table" or type(tuning) ~= "table" then return end
    local frontTire = tuning.FrontTire
    local rearTire = tuning.RearTire
    for _, wheel in ipairs(wheels) do
        if type(wheel) == "table" then
            if wheel.Front then
                if frontTire then wheel.TireTuning = frontTire end
            elseif rearTire then
                wheel.TireTuning = rearTire
            end
        end
    end
end

local function readUpvalues(fn)
    local ok, values = pcall(debug.getupvalues, fn)
    if ok and type(values) == "table" then
        return values
    end

    local out = {}
    local index = 1
    while true do
        local ok2, first, second = pcall(debug.getupvalue, fn, index)
        if not ok2 then break end
        local value = if second ~= nil then second else first
        if value == nil then break end
        out[index] = value
        index += 1
    end
    return out
end

local function findCarVehicleMap()
    if carSpeedState.vehicleMap then
        return carSpeedState.vehicleMap
    end

    local ok, connections = pcall(getconnections, RunService.PreSimulation)
    if not ok or type(connections) ~= "table" then
        return nil
    end

    for _, connection in ipairs(connections) do
        local fn = connection.Function
        if type(fn) == "function" then
            for _, value in ipairs(readUpvalues(fn)) do
                if type(value) == "table" then
                    for _, entry in pairs(value) do
                        if type(entry) == "table"
                            and entry.Vehicle
                            and entry.Vehicle.Tuning
                            and entry.Vehicle.Root then
                            carSpeedState.vehicleMap = value
                            return value
                        end
                    end
                end
            end
        end
    end
    return nil
end

local function findOwnCarVehicle()
    local map = findCarVehicleMap()
    if not map then return nil, nil end

    for model, entry in pairs(map) do
        if typeof(model) == "Instance"
            and model:IsA("Model")
            and model:GetAttribute("OwnerUserId") == player.UserId
            and entry.Vehicle
            and entry.Vehicle.Tuning
            and entry.Vehicle.Root
            and entry.Vehicle.Root:IsDescendantOf(workspace) then
            return model, entry.Vehicle
        end
    end
    return nil, nil
end

local function speedSignature()
    if not carSpeedState.enabled then
        return "off"
    end
    local v = carSpeedState.values
    return string.format(
        "%.2f|%.2f|%.2f|%.2f|%.2f|%.2f",
        v.top,
        v.accel,
        v.steer,
        v.brake,
        v.drift,
        v.grip
    )
end

local function applyCarSpeed(force)
    if carSpeedState.stopped then return end

    local model, vehicle = findOwnCarVehicle()
    if not model or not vehicle then
        carSpeedState.vehicle = nil
        carSpeedState.originalTuning = nil
        carSpeedState.appliedSignature = nil
        return
    end

    if carSpeedState.vehicle ~= vehicle then
        if carSpeedState.vehicle and carSpeedState.originalTuning then
            local prevVehicle = carSpeedState.vehicle
            local prevOriginal = carSpeedState.originalTuning
            pcall(function()
                prevVehicle.Tuning = prevOriginal
            end)
            syncWheelTireTuning(prevVehicle, prevOriginal)
        end
        carSpeedState.vehicle = vehicle
        carSpeedState.originalTuning = vehicle.Tuning
        carSpeedState.appliedSignature = nil
    end

    local signature = speedSignature()
    if not force and carSpeedState.appliedSignature == signature then
        return
    end

    local original = carSpeedState.originalTuning
    if not original or not original.Transmission then
        return
    end

    local v = carSpeedState.values
    local stock = math.abs(v.top - 1) < 0.001
        and math.abs(v.accel - 1) < 0.001
        and math.abs(v.steer - 1) < 0.001
        and math.abs(v.brake - 1) < 0.001
        and math.abs(v.drift - 1) < 0.001
        and math.abs(v.grip - 1) < 0.001

    if not carSpeedState.enabled or stock then
        local ok = pcall(function()
            vehicle.Tuning = original
        end)
        if ok then
            syncWheelTireTuning(vehicle, original)
            carSpeedState.appliedSignature = signature
        end
        return
    end

    local tuning = copyTable(original)
    local transmission = copyTable(original.Transmission)

    -- FinalDrive / top raises the redline top speed.
    -- PeakTorque * top * accel keeps the original wheel force plus acceleration.
    -- Drag * accel / top^2 keeps the force balance at the new top speed.
    if transmission.FinalDrive then
        transmission.FinalDrive = transmission.FinalDrive / v.top
    end
    if transmission.PeakTorque then
        transmission.PeakTorque = transmission.PeakTorque * v.top * v.accel
    end
    if transmission.Drag then
        transmission.Drag = transmission.Drag * v.accel / (v.top * v.top)
    end
    if transmission.BrakeForce then
        transmission.BrakeForce = transmission.BrakeForce * v.brake
    end
    tuning.Transmission = transmission

    if original.Steer then
        local steer = copyTable(original.Steer)
        if steer.MaxAngle then
            steer.MaxAngle = steer.MaxAngle * v.steer
        end
        if steer.HighSpeedAngle then
            steer.HighSpeedAngle = steer.HighSpeedAngle * v.steer
        end
        tuning.Steer = steer
    end

    -- Grip scales Tire.Solve's Load * Grip friction limit for both axles, so
    -- 25x gives maximum lateral bite and launch traction ("yerga yopishish").
    for _, key in ipairs({ "FrontTire", "RearTire" }) do
        local tire = original[key]
        if type(tire) == "table" then
            local tireCopy = copyTable(tire)
            if type(tireCopy.Grip) == "number" then
                tireCopy.Grip = tireCopy.Grip * v.grip
            end
            if type(tireCopy.HandbrakeGrip) == "number" then
                tireCopy.HandbrakeGrip = tireCopy.HandbrakeGrip / v.drift
            end
            tuning[key] = tireCopy
        end
    end

    local ok = pcall(function()
        vehicle.Tuning = tuning
    end)
    if ok then
        syncWheelTireTuning(vehicle, tuning)
        carSpeedState.appliedSignature = signature
    end
end

local sliders = {}
local sliderOrder = {}
local carSpeedDragging = nil

local function snapSliderValue(value, cfg)
    value = tonumber(value) or cfg.default
    value = math.clamp(value, cfg.min, cfg.max)
    local steps = math.floor((value - cfg.min) / cfg.step + 0.5)
    value = cfg.min + steps * cfg.step
    return math.floor(value * 100 + 0.5) / 100
end

local function createSlider(key, cfg)
    local row = Instance.new("Frame")
    row.Name = key .. "SliderRow"
    row.BackgroundTransparency = 1
    row.Position = UDim2.fromOffset(9, cfg.y)
    row.Size = UDim2.new(1, -18, 0, 34)
    row.ZIndex = 6
    row.Parent = carSpeedGroup
    row.Visible = false

    local nameLabel = label(row, {
        text = cfg.label,
        color = T.muted,
        size = 9,
        font = FONT,
        pos = UDim2.fromOffset(0, 0),
        sz = UDim2.new(1, -70, 0, 14),
        truncate = true,
    })
    nameLabel.ZIndex = 7

    local valueLabel = label(row, {
        text = string.format(cfg.format, cfg.default),
        color = T.ice2,
        size = 9,
        font = FONT_BOLD,
        x = Enum.TextXAlignment.Right,
        pos = UDim2.fromOffset(0, 0),
        sz = UDim2.new(1, 0, 0, 14),
    })
    valueLabel.ZIndex = 7

    local bar = Instance.new("Frame")
    bar.Name = "Track"
    bar.BackgroundColor3 = T.surfaceAlt
    bar.BackgroundTransparency = 0
    bar.BorderSizePixel = 0
    bar.Position = UDim2.fromOffset(0, 20)
    bar.Size = UDim2.new(1, 0, 0, 6)
    bar.ZIndex = 7
    bar.Parent = row
    corner(bar, 4)
    stroke(bar, T.stroke, 1, 0.20)

    local fill = Instance.new("Frame")
    fill.Name = "Fill"
    fill.BackgroundColor3 = T.ice
    fill.BorderSizePixel = 0
    fill.Size = UDim2.new(0, 0, 1, 0)
    fill.ZIndex = 8
    fill.Parent = bar
    corner(fill, 4)

    local knob = Instance.new("Frame")
    knob.Name = "Knob"
    knob.AnchorPoint = Vector2.new(0.5, 0.5)
    knob.Position = UDim2.new(0, 0, 0.5, 0)
    knob.Size = UDim2.fromOffset(9, 9)
    knob.BackgroundColor3 = T.ice2
    knob.BorderSizePixel = 0
    knob.ZIndex = 9
    knob.Parent = bar
    corner(knob, 5)
    stroke(knob, T.bg0, 1, 0.10)

    local hit = Instance.new("TextButton")
    hit.Name = "Hit"
    hit.BackgroundTransparency = 1
    hit.Text = ""
    hit.AutoButtonColor = false
    hit.Position = UDim2.fromOffset(0, 0)
    hit.Size = UDim2.new(1, 0, 0, 34)
    hit.ZIndex = 10
    hit.Parent = row

    local slider = {
        row = row,
        bar = bar,
        fill = fill,
        knob = knob,
        valueLabel = valueLabel,
        cfg = cfg,
        value = cfg.default,
    }

    function slider.set(value, silent)
        value = snapSliderValue(value, cfg)
        slider.value = value
        carSpeedState.values[key] = value
        local percent = (value - cfg.min) / (cfg.max - cfg.min)
        fill.Size = UDim2.new(percent, 0, 1, 0)
        knob.Position = UDim2.new(percent, 0, 0.5, 0)
        valueLabel.Text = string.format(cfg.format, value)
        valueLabel.TextColor3 = math.abs(value - cfg.default) < 0.001 and T.ice2 or T.gold
        if not silent then
            applyCarSpeed(true)
        end
    end

    function slider.updateFromInput(input)
        local width = bar.AbsoluteSize.X
        if width <= 0 then return end
        local percent = math.clamp(
            (input.Position.X - bar.AbsolutePosition.X) / width,
            0,
            1
        )
        slider.set(cfg.min + (cfg.max - cfg.min) * percent)
    end

    hit.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            carSpeedDragging = slider
            slider.updateFromInput(input)
        end
    end)

    slider.set(cfg.default, true)
    sliders[key] = slider
    table.insert(sliderOrder, slider)
end

createSlider("top", {
    label = "top speed",
    min = 1,
    max = 50,
    default = 1,
    step = 0.05,
    format = "%.2fx",
    y = 90,
})

createSlider("accel", {
    label = "acceleration",
    min = 0.5,
    max = 25,
    default = 1,
    step = 0.05,
    format = "%.2fx",
    y = 126,
})

createSlider("steer", {
    label = "steering force",
    min = 0.5,
    max = 2,
    default = 1,
    step = 0.05,
    format = "%.2fx",
    y = 162,
})

createSlider("brake", {
    label = "brake force",
    min = 0.5,
    max = 10,
    default = 1,
    step = 0.05,
    format = "%.2fx",
    y = 198,
})

createSlider("drift", {
    label = "handbrake / drift",
    min = 0.25,
    max = 10,
    default = 1,
    step = 0.05,
    format = "%.2fx",
    y = 234,
})

createSlider("grip", {
    label = "ground grip",
    min = 1,
    max = 25,
    default = 1,
    step = 0.05,
    format = "%.2fx",
    y = 270,
})

local collapsedHeight = 92
local expandedHeight = 342

local function refreshSpeedBoostUI(animate)
    local enabled = carSpeedState.enabled

    carSpeedCheck.BackgroundTransparency = enabled and 0 or 1
    carSpeedToggleLabel.TextColor3 = enabled and T.ice2 or T.muted
    carSpeedToggleState.Text = enabled and "ON" or "OFF"
    carSpeedToggleState.TextColor3 = enabled and T.success or T.muted
    carSpeedHint.Text = enabled
        and "hozirgi mashinaga qo'llanadi"
        or "yoqing va sozlashni oching"

    for _, slider in ipairs(sliderOrder) do
        slider.row.Visible = enabled
    end
    carSpeedNote.Visible = enabled

    local target = UDim2.new(
        0.5,
        -20,
        0,
        enabled and expandedHeight or collapsedHeight
    )
    if animate then
        TweenService:Create(
            carSpeedGroup,
            TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
            { Size = target }
        ):Play()
    else
        carSpeedGroup.Size = target
    end
end

local function setSpeedBoost(enabled)
    enabled = enabled == true
    if carSpeedState.enabled == enabled then
        refreshSpeedBoostUI(false)
        return
    end

    carSpeedState.enabled = enabled
    refreshSpeedBoostUI(true)
    applyCarSpeed(true)
end

carSpeedToggle.MouseButton1Click:Connect(function()
    setSpeedBoost(not carSpeedState.enabled)
end)

table.insert(carSpeedState.connections, UserInputService.InputChanged:Connect(function(input)
    local slider = carSpeedDragging
    if not slider then return end

    if input.UserInputType == Enum.UserInputType.MouseMovement then
        if not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
            carSpeedDragging = nil
            return
        end
        slider.updateFromInput(input)
    elseif input.UserInputType == Enum.UserInputType.Touch then
        slider.updateFromInput(input)
    end
end))

table.insert(carSpeedState.connections, UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        carSpeedDragging = nil
    end
end))

table.insert(carSpeedState.connections, RunService.Heartbeat:Connect(function()
    if carSpeedState.stopped then return end
    local now = os.clock()
    if now - carSpeedState.lastCheck < 0.25 then return end
    carSpeedState.lastCheck = now
    applyCarSpeed(false)
end))

function carSpeedState.stop()
    if carSpeedState.stopped then return end
    carSpeedState.stopped = true
    carSpeedDragging = nil

    if carSpeedState.vehicle and carSpeedState.originalTuning then
        local prevVehicle = carSpeedState.vehicle
        local prevOriginal = carSpeedState.originalTuning
        pcall(function()
            prevVehicle.Tuning = prevOriginal
        end)
        syncWheelTireTuning(prevVehicle, prevOriginal)
    end

    for _, connection in ipairs(carSpeedState.connections) do
        pcall(function()
            connection:Disconnect()
        end)
    end
    carSpeedState.connections = {}
    carSpeedState.vehicle = nil
    carSpeedState.originalTuning = nil
    carSpeedState.appliedSignature = nil
end

local function setCarSpeedTop(value)
    local slider = sliders.top
    if slider then
        slider.set(value, true)
    end
    carSpeedState.enabled = true
    refreshSpeedBoostUI(true)
    applyCarSpeed(true)
end

local function setCarTuning(values)
    if type(values) ~= "table" then return end
    for key, slider in pairs(sliders) do
        local value = values[key]
        if value ~= nil then
            slider.set(value, true)
        end
    end
    carSpeedState.enabled = true
    refreshSpeedBoostUI(true)
    applyCarSpeed(true)
end

refreshSpeedBoostUI(false)
applyCarSpeed(true)

return {
    state = carSpeedState,
    apply = applyCarSpeed,
    set = setCarSpeedTop,
    setBoost = setSpeedBoost,
    getBoost = function()
        return carSpeedState.enabled
    end,
    setTuning = setCarTuning,
    getTuning = function()
        return {
            top = carSpeedState.values.top,
            accel = carSpeedState.values.accel,
            steer = carSpeedState.values.steer,
            brake = carSpeedState.values.brake,
            drift = carSpeedState.values.drift,
            grip = carSpeedState.values.grip,
        }
    end,
    -- Used by the seat carrier: find the live Vehicle table for any car that
    -- contains this seat/part, including a car we are only riding in.
    vehicleForModel = function(instance)
        if typeof(instance) ~= "Instance" then return nil end
        local map = findCarVehicleMap()
        if not map then return nil end
        for carModel, entry in pairs(map) do
            if typeof(carModel) == "Instance"
                and carModel:IsA("Model")
                and entry.Vehicle
                and entry.Vehicle.Telemetry
                and (instance == carModel or instance:IsDescendantOf(carModel)) then
                return entry.Vehicle
            end
        end
        return nil
    end,
    stop = carSpeedState.stop,
}
end)()

-- Keep the game's internal IDs unchanged; only the displayed model names are corrected.
local CARS = {
    { id = "Metro", label = "Spark", note = "Bepul", access = "FREE" },
    { id = "Crest", label = "Malibu", note = "VIP • Gamepass kerak", access = "VIP" },
}

local function spawnCar(id)
    local rf = remotes.garage
    if not rf then
        log("GarageRequest topilmadi", T.danger)
        return
    end
    local current = player:GetAttribute("UHSpawnedCar")
    if current then
        pcall(function() rf:InvokeServer("Despawn", current) end)
        task.wait(0.5)
    end
    log("mashina chaqirilmoqda: " .. id, T.gold)
    local ok, res = pcall(function() return rf:InvokeServer("Spawn", id) end)
    if ok and type(res) == "table" then
        if res.ok then
            log(tostring(res.message or (id .. " tayyor")), T.success)
        else
            log(tostring(res.message or "rad etildi"), T.danger)
        end
    elseif ok then
        log(id .. " chaqirildi", T.success)
    else
        log("xato: " .. tostring(res), T.danger)
    end
    carsRefresh()
    task.delay(0.45, function()
        carSpeedControl.apply(true)
    end)
end

local function despawnCar()
    local rf = remotes.garage
    if not rf then return end
    local current = player:GetAttribute("UHSpawnedCar")
    if not current then
        log("mashina yo'q", T.muted)
        carsRefresh()
        return
    end
    log("mashina qaytarilmoqda...", T.muted)
    local ok, res = pcall(function() return rf:InvokeServer("Despawn", current) end)
    if ok and type(res) == "table" then
        log(tostring(res.message or "despawn"), res.ok and T.success or T.danger)
    elseif ok then
        log("despawn", T.success)
    else
        log("xato: " .. tostring(res), T.danger)
    end
    carsRefresh()
end

carsRefresh = function()
    for _, c in ipairs(carList:GetChildren()) do
        if c:IsA("GuiObject") then c:Destroy() end
    end
    carList.CanvasPosition = Vector2.new()
    local spawned = player:GetAttribute("UHSpawnedCar")
    carsInfo.Text = "hozir: " .. tostring(spawned or "yo'q")

    for i, car in ipairs(CARS) do
        local r = Instance.new("Frame")
        r.BackgroundColor3 = T.surface
        r.BackgroundTransparency = 0.015
        r.BorderSizePixel = 0
        r.Size = UDim2.new(1, -4, 0, 42)
        r.LayoutOrder = i
        r.ZIndex = 5
        r.ClipsDescendants = true
        r.Parent = carList
        cardSurface(r, 8, spawned == car.id and T.success or T.ice)

        label(r, {
            text = car.label,
            color = T.text,
            size = 12,
            font = FONT_BOLD,
            pos = UDim2.fromOffset(14, 6),
            sz = UDim2.new(1, -130, 0, 18),
        })
        label(r, {
            text = car.note,
            color = car.access == "VIP" and T.gold or T.success,
            size = 10,
            font = FONT_MED,
            pos = UDim2.fromOffset(14, 27),
            sz = UDim2.new(1, -130, 0, 14),
        })

        local b = button(r, {
            text = spawned == car.id and "SPAWNED" or "SPAWN",
            sz = UDim2.fromOffset(74, 24),
            pos = UDim2.new(1, -8, 0.5, 0),
            anchor = Vector2.new(1, 0.5),
            color = spawned == car.id and T.success or (car.access == "VIP" and T.gold or T.ice),
            textColor = T.bg0,
            textSize = 10,
            corner = 12,
            kind = "secondary",
        })
        b.MouseButton1Click:Connect(function()
            task.spawn(function() spawnCar(car.id) end)
        end)
        fadeInTree(r, 0.18, (i - 1) * 0.02)
    end
end

despawnBtn.MouseButton1Click:Connect(function()
    task.spawn(despawnCar)
end)

--------------------------------------------------------------------------------
-- house / cars button wiring
--------------------------------------------------------------------------------

doorBtn.MouseButton1Click:Connect(function()
    task.spawn(function()
        runCartoonTransition("HOUSE", "eshik", function()
            task.spawn(toggleDoor)
        end, 0.10)
    end)
end)

removeBtn.MouseButton1Click:Connect(function()
    removeHouseAsk()
end)

tpBtn.MouseButton1Click:Connect(function()
    task.spawn(function()
        runCartoonTransition("HOUSE", "uyga teleport", function()
            task.spawn(teleportToHouse)
        end, 0.18)
    end)
end)

houseRefresh.MouseButton1Click:Connect(function()
    if buildPlots then buildPlots() end
end)

--------------------------------------------------------------------------------
-- player tab
-- walk speed, noclip, and fly. Client-only movement helpers.
--------------------------------------------------------------------------------

local playerTools = (function()
local playerPage = page("Player")
pageTitle(playerPage, "PLAYER", "profile / speed / noclip / fly / teleport")

local isPC = UserInputService.KeyboardEnabled

local playerState = {
    walkSpeed = 16,
    flySpeed = 16,
    noclip = false,
    fly = false,
    noclipKey = Enum.KeyCode.N,
    flyKey = Enum.KeyCode.F,
    listening = nil,
    baseWalkSpeed = nil,
    noclipOriginal = {},
    flyVelocity = nil,
    flyGyro = nil,
    speedMode = "walkspeed",
    speedVelocity = nil,
    seatHold = nil,
    seatGyro = nil,
    seatCarrier = nil,
    flySeat = false,
    flyJumpHeight = nil,
    flyJumpPower = nil,
    carrierActive = false,
    carrierBrakeUntil = 0,
    carrierGroundOffset = 3,
    carrierLastFloor = nil,
    carrierVerticalVelocity = 0,
    carrierAirborne = false,
    carrierLastStep = 0,
    carrierYaw = nil,
    carrierAnim = nil,
    jumpLockHeight = nil,
    jumpLockPower = nil,
    pendingFly = false,
    autoSeatOrigin = nil,
    autoSeatRetryAt = nil,
    malibuTrusted = nil,
    speedCoinTrusted = false,
    trustChecked = false,
    autoSeatBusy = false,
    autoSeatActive = false,
    autoSeatSeat = nil,
    autoSeatLogged = false,
    autoSeatReleaseAt = nil,
    autoCar = nil,
    autoCarSpawned = false,
    autoCarActive = false,
    autoCarHold = nil,
    carrierTeleporting = false,
    teleporting = false,
    spectating = false,
    spectatingName = nil,
    warnedTrust = false,
    uiKey = T.config.uiKey or Enum.KeyCode.G,
    appearanceListening = false,
    keyCaptureGuard = 0,
    uiTransparency = 0,
    theme = "Dark",
    font = "Code",
    backgroundImage = "",
    appearanceUI = nil,
    onThemeChanged = nil,
    connections = {},
    lastApply = 0,
    stopped = false,
}

local function getCharacter()
    local char = player.Character
    if not char then return nil, nil, nil end
    local hum = char:FindFirstChildOfClass("Humanoid")
    local root = char:FindFirstChild("HumanoidRootPart")
    return char, hum, root
end

local function isCharacterPart(part, character)
    if not part or not character then return false end
    return part == character or part:IsDescendantOf(character)
end

-- The playground has swings, a tire swing and seesaws. Swings and the tire
-- pendulum move on their own and used to drag the carrier backwards/forwards.
-- Seesaw seats are stable and are the only auto-seat targets we prefer.
local function isSwingLikeSeat(seat)
    if not seat then return true end
    local path = string.lower(seat:GetFullName())
    if string.find(path, "seesaw", 1, true) then return false end
    if string.find(path, "swing set", 1, true) then return true end
    if string.find(path, "tire swing", 1, true) then return true end
    if string.find(path, "swingseat", 1, true) then return true end
    return false
end

local function isPreferredSeat(seat)
    if not seat then return false end
    local path = string.lower(seat:GetFullName())
    return string.find(path, "seesaw", 1, true) ~= nil and not isSwingLikeSeat(seat)
end

-- A real non-car VehicleSeat is the server trust token. Plain Seats (cars,
-- cafeteria benches, pianos) are never pulled out of their models.
local function isCarrierTokenSeat(seat)
    if not seat or not seat:IsA("VehicleSeat") then return false end
    if seat.Anchored or not seat:IsDescendantOf(workspace) then return false end
    local carsFolder = workspace:FindFirstChild("Cars")
    if carsFolder and seat:IsDescendantOf(carsFolder) then return false end
    if isSwingLikeSeat(seat) then return false end
    return true
end

-- Swing seats are the only playground seats that are actually network-owned by
-- the local player. That lets the seat itself move while the Humanoid stays
-- Seated, so the server sees the character at the real, moving position instead
-- of leaving it behind on a seesaw. The swing mesh/ropes are kept at the
-- playground by the carrier; only this invisible seat travels.
local function isServerSeatToken(seat)
    if not seat or not seat:IsA("VehicleSeat") then return false end
    if seat.Anchored or not seat:IsDescendantOf(workspace) then return false end
    local carsFolder = workspace:FindFirstChild("Cars")
    if carsFolder and seat:IsDescendantOf(carsFolder) then return false end
    local path = string.lower(seat:GetFullName())
    return string.find(path, "swing set", 1, true) ~= nil
end

-- The auto-car token is a real server-spawned car. Its driver seat is a plain
-- Seat welded into an unanchored vehicle assembly, so moving the car moves the
-- character server-side. The swing seats looked right locally but the server
-- still held their rope welds, which left the server-side character behind.
local function isAutoCarSeat(seat)
    local token = playerState.autoCar
    return token ~= nil
        and token.seat == seat
        and seat ~= nil
        and seat:IsA("BasePart")
end

local function setSeatJumpLock(hum, locked)
    if not hum then return end
    if locked then
        if playerState.jumpLockHeight == nil then
            playerState.jumpLockHeight = hum.JumpHeight
            playerState.jumpLockPower = hum.JumpPower
        end
        if hum.JumpHeight ~= 0 then hum.JumpHeight = 0 end
        if hum.JumpPower ~= 0 then hum.JumpPower = 0 end
    elseif playerState.jumpLockHeight ~= nil then
        pcall(function()
            hum.JumpHeight = playerState.jumpLockHeight
            hum.JumpPower = playerState.jumpLockPower
        end)
        playerState.jumpLockHeight = nil
        playerState.jumpLockPower = nil
    end
end

local function refreshSeatJumpLock(hum)
    if not hum then return end
    setSeatJumpLock(hum, playerState.seatCarrier ~= nil or playerState.flySeat == true)
end

local function stopCarrierAnimation()
    local anim = playerState.carrierAnim
    if not anim then return end
    playerState.carrierAnim = nil
    for _, track in pairs(anim.tracks or {}) do
        pcall(function()
            track:Stop(0.10)
        end)
    end
    if anim.animate and anim.animate.Parent then
        pcall(function()
            anim.animate.Enabled = true
        end)
    end
end

local function findAnimateAnimation(character, folderName, childName)
    local animate = character and character:FindFirstChild("Animate")
    local folder = animate and animate:FindFirstChild(folderName)
    if not folder then return nil end
    if childName then
        local child = folder:FindFirstChild(childName)
        if child and child:IsA("Animation") then return child end
    end
    for _, child in ipairs(folder:GetChildren()) do
        if child:IsA("Animation") then return child end
    end
    return nil
end

-- While the server sees a seated character, the local character should still
-- look like a normal walking player. We stop the default seated animation,
-- keep `Animate` disabled, and play the normal idle/run/jump/fall clips.
local function startCarrierAnimation(character, hum)
    stopCarrierAnimation()
    if not character or not hum then return end
    local animate = character:FindFirstChild("Animate")
    local animator = hum:FindFirstChildOfClass("Animator")
    if not animate or not animator then return end

    local idleAnim = findAnimateAnimation(character, "idle")
    local runAnim = findAnimateAnimation(character, "run", "RunAnim")
        or findAnimateAnimation(character, "walk", "WalkAnim")
    local jumpAnim = findAnimateAnimation(character, "jump", "JumpAnim")
    local fallAnim = findAnimateAnimation(character, "fall", "FallAnim")
    if not idleAnim and not runAnim then return end

    local ok = pcall(function()
        for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
            track:Stop(0.10)
        end
        animate.Enabled = false
    end)
    if not ok then return end

    local tracks = {}
    local function load(key, animation)
        if not animation then return nil end
        local loaded
        local loadedOk = pcall(function()
            loaded = animator:LoadAnimation(animation)
        end)
        if loadedOk and loaded then
            tracks[key] = loaded
            if key == "idle" or key == "run" then
                loaded.Looped = true
            end
            return loaded
        end
        return nil
    end

    local data = {
        animate = animate,
        animator = animator,
        idle = load("idle", idleAnim),
        run = load("run", runAnim),
        jump = load("jump", jumpAnim),
        fall = load("fall", fallAnim),
        tracks = tracks,
        current = nil,
    }
    playerState.carrierAnim = data
    if data.idle then
        data.current = "idle"
        pcall(function()
            data.idle:Play(0.12)
        end)
    end
end

local function updateCarrierAnimation(moving, airborne, verticalVelocity)
    local anim = playerState.carrierAnim
    if not anim then return end
    local key
    if airborne then
        key = (verticalVelocity or 0) >= 0 and "jump" or "fall"
    elseif moving then
        key = "run"
    else
        key = "idle"
    end
    local track = anim[key]
    if not track then
        key = "idle"
        track = anim.idle
    end
    if not track then return end

    if anim.current ~= key then
        local current = anim[anim.current]
        if current then
            pcall(function()
                current:Stop(0.12)
            end)
        end
        anim.current = key
        pcall(function()
            track:Play(0.12)
        end)
    end

    if key == "run" and anim.run then
        pcall(function()
            anim.run:AdjustSpeed(math.clamp(1 + (playerState.walkSpeed / 70), 1, 2.5))
        end)
    end
end

-- Floor probing for the seated carrier. BodyPosition keeps the root above the
-- terrain even when noclip disabled every character collision, and the ahead
-- probe lifts the player before a slope instead of stopping at its base.
local carrierRayParams = RaycastParams.new()
carrierRayParams.FilterType = Enum.RaycastFilterType.Exclude
carrierRayParams.IgnoreWater = true

local function carrierFloorY(character, x, z, fromY)
    -- Never let the carrier itself become the "floor": a car chassis (or the
    -- invisible swing seat) sits right under the root, so without this filter
    -- the downward probe hits the carrier, raises the target, and the carrier
    -- climbs into the sky one frame at a time.
    local filter = {}
    if character then table.insert(filter, character) end
    local autoToken = playerState and playerState.autoCar
    if autoToken and autoToken.model then table.insert(filter, autoToken.model) end
    local carrier = playerState and playerState.seatCarrier
    if carrier then
        if carrier.vehicle then table.insert(filter, carrier.vehicle) end
        if carrier.mover and carrier.mover:IsA("BasePart") then table.insert(filter, carrier.mover) end
    end
    carrierRayParams.FilterDescendantsInstances = filter
    local hit = workspace:Raycast(
        Vector3.new(x, fromY, z),
        Vector3.new(0, -260, 0),
        carrierRayParams
    )
    return hit and hit.Position.Y or nil
end

local function getCarrierFloor(character, root, direction, speed, moving)
    if not root then return nil end
    -- Start just above the root, not 45 studs up: a roof/balcony above the
    -- player must not be mistaken for the floor and push the carrier upward.
    local current = carrierFloorY(character, root.Position.X, root.Position.Z, root.Position.Y + 4)
    if not current then
        -- Recovery when noclip let the root sink into terrain. Only this second
        -- probe looks higher, and the result is still rise-limited below.
        current = carrierFloorY(character, root.Position.X, root.Position.Z, root.Position.Y + 34)
    end
    if current then
        playerState.carrierLastFloor = current
    else
        current = playerState.carrierLastFloor
    end

    if moving then
        local dir = direction and Vector3.new(direction.X, 0, direction.Z) or Vector3.zero
        if dir.Magnitude > 0.01 then
            dir = dir.Unit
            local look = math.clamp((speed or 0) * 0.018, 2, 5)
            local ahead = carrierFloorY(
                character,
                root.Position.X + dir.X * look,
                root.Position.Z + dir.Z * look,
                root.Position.Y + 12
            )
            if not ahead then
                ahead = carrierFloorY(
                    character,
                    root.Position.X + dir.X * look,
                    root.Position.Z + dir.Z * look,
                    root.Position.Y + 28
                )
            end
            if ahead and current and ahead > current then
                -- Climb a slope gradually. A hard cap prevents a roof or a
                -- near-vertical wall from launching the player into the sky.
                current = current + math.min(ahead - current, 2.5)
            elseif ahead and not current then
                current = ahead
            end
        end
    end
    return current
end

-- Malibu and the SpeedCoil gamepass (the game's Coils gamepass) are trusted
-- server-side. Their owners can raise their own speed directly with no
-- teleport. Everyone else is routed through the real playground VehicleSeat.
local function isGamepassTrusted()
    return playerState.malibuTrusted == true or playerState.speedCoinTrusted == true
end

local function isHighSpeed()
    return playerState.walkSpeed > 20
        or (playerState.pendingFly and playerState.flySpeed > 20)
        or (playerState.fly and playerState.flySpeed > 20)
end

-- Only true once the ownership check finished. While trust is unknown the
-- speed target stays low instead of guessing.
local function needsSeatToken()
    return playerState.trustChecked and isHighSpeed() and not isGamepassTrusted()
end

local function setCarrierCamera(root, hum)
    if root and playerState.seatCarrier then
        local cam = workspace.CurrentCamera
        if cam and cam.CameraSubject ~= root then
            cam.CameraSubject = root
        end
    elseif hum then
        local cam = workspace.CurrentCamera
        if cam and cam.CameraSubject ~= hum then
            cam.CameraSubject = hum
        end
    end
end

-- Replaced below, once the UI and seat helpers exist. ensureSpeedVelocity
-- calls through this forward reference so auto-sit stays non-blocking.
local requestAutoSeat = function() end

-- A real, server-replicated non-car VehicleSeat (the playground swings,
-- seesaws and tire swing) is the trusted carrier. The player sits on the real
-- seat, we release only the character's SeatWeld, and the Humanoid stays in the
-- Seated state while the character moves. The server still sees a seated player
-- on a real VehicleSeat, so no AntiCheatNotify fires at 200. Car seats are
-- deliberately excluded: player speed must never pull a car seat out of its car
-- and leave the car behind.
local function swingTokenData(data)
    return {
        seat = data.seat,
        swingModel = data.swingModel,
        originalCFrame = data.originalCFrame,
        visibleParts = data.visibleParts,
        visibleWelds = data.visibleWelds,
        transparency = data.transparency,
        canCollide = data.canCollide,
    }
end

local function returnSwingToken(data)
    local seat = data and data.seat
    if not seat or not seat.Parent then return end
    pcall(function()
        seat.AssemblyLinearVelocity = Vector3.zero
        seat.AssemblyAngularVelocity = Vector3.zero
        if data.originalCFrame then
            seat.CFrame = data.originalCFrame
        end
        for part, cf in pairs(data.visibleParts or {}) do
            if part and part.Parent and part ~= seat then
                pcall(function()
                    part.CFrame = cf
                end)
            end
        end
        for weld, enabled in pairs(data.visibleWelds or {}) do
            if weld and weld.Parent then
                pcall(function()
                    weld.Enabled = enabled
                end)
            end
        end
        if data.transparency ~= nil then
            seat.Transparency = data.transparency
        end
        if data.canCollide ~= nil then
            seat.CanCollide = data.canCollide
        end
        seat.Disabled = false
    end)
end

local function holdSwingSeat(data)
    local seat = data and data.seat
    if not seat or not seat.Parent then return end
    pcall(function()
        seat.AssemblyLinearVelocity = Vector3.zero
        seat.AssemblyAngularVelocity = Vector3.zero
        -- Leave the invisible seat where the player stopped and disable its
        -- automatic sit so walking over it cannot drag the player back in.
        -- The visible mesh/ropes stay at the playground.
        seat.Disabled = true
        for part, cf in pairs(data.visibleParts or {}) do
            if part and part.Parent and part ~= seat then
                pcall(function()
                    part.CFrame = cf
                end)
            end
        end
    end)
    playerState.swingToken = swingTokenData(data)
end

local function restoreHiddenCarParts(token)
    if not token then return end
    for part, data in pairs(token.hidden or {}) do
        if part and part.Parent then
            pcall(function()
                part.Transparency = data.transparency
                part.CanCollide = data.canCollide
            end)
        end
    end
    token.hidden = nil
end

local function releaseAutoCarToken(token, full)
    if not token then return end
    local seat = token.seat
    local chassis = token.chassis
    if seat and seat.Parent then
        pcall(function()
            seat.AssemblyLinearVelocity = Vector3.zero
            seat.AssemblyAngularVelocity = Vector3.zero
            seat.Disabled = true
        end)
    end
    if chassis and chassis.Parent then
        pcall(function()
            chassis.AssemblyLinearVelocity = Vector3.zero
            chassis.AssemblyAngularVelocity = Vector3.zero
        end)
    end
    playerState.autoCarActive = false
    if not full then
        -- Our own auto-spawned car stays hidden at the stop point for a fast
        -- re-sit. A car that already belonged to the player is restored to its
        -- normal visible state; it is still kept as the token and hidden again
        -- on the next speed raise.
        if not token.spawned then
            restoreHiddenCarParts(token)
            if seat and seat.Parent then
                pcall(function() seat.Disabled = false end)
            end
        end
        return
    end
    restoreHiddenCarParts(token)
    if seat and seat.Parent then
        pcall(function() seat.Disabled = false end)
    end
    if token.spawned and token.carId and remotes.garage then
        task.spawn(function()
            pcall(function()
                if player:GetAttribute("UHSpawnedCar") == token.carId then
                    remotes.garage:InvokeServer("Despawn", token.carId)
                end
            end)
        end)
    elseif token.originalChassisCFrame and chassis and chassis.Parent then
        pcall(function() chassis.CFrame = token.originalChassisCFrame end)
    end
    if playerState.autoCar == token then
        playerState.autoCar = nil
        playerState.autoCarSpawned = false
    end
end

-- During the settle window after a speed drop the player is still seated on the
-- hidden car. Kill any leftover horizontal drive (ours or the car's own input)
-- so the server can catch up to the last position instead of chasing it.
local function setAutoCarHold(enabled)
    local token = playerState.autoCar
    local chassis = token and token.chassis
    if enabled and chassis and chassis.Parent then
        local hold = playerState.autoCarHold
        if not hold or hold.Parent ~= chassis then
            if hold then pcall(function() hold:Destroy() end) end
            hold = Instance.new("BodyVelocity")
            hold.Name = "ObdurateAutoCarHold"
            hold.MaxForce = Vector3.new(1e6, 0, 1e6)
            hold.P = 10000
            hold.Velocity = Vector3.zero
            hold.Parent = chassis
            playerState.autoCarHold = hold
        end
        hold.Velocity = Vector3.zero
    elseif playerState.autoCarHold then
        pcall(function() playerState.autoCarHold:Destroy() end)
        playerState.autoCarHold = nil
    end
end

local function restoreSeatCarrier(full)
    local carrier = playerState.seatCarrier
    if not carrier then return end
    local seat = carrier.seat
    if not seat or not seat.Parent then
        playerState.seatCarrier = nil
        return
    end

    local character = player.Character
    local hum = character and character:FindFirstChildOfClass("Humanoid")
    if hum and hum.Sit and hum.SeatPart == seat then
        if carrier.serverSeat or carrier.carSeat then
            -- Unseat first. Moving a swing seat or stopping a car while the
            -- character is still welded would drag the character with it.
            pcall(function()
                hum.Sit = false
            end)
        else
            -- Keep the seat detached while the player is still sitting on it.
            return
        end
    end
    playerState.seatCarrier = nil
    playerState.carrierActive = false
    playerState.carrierAirborne = false
    playerState.carrierVerticalVelocity = 0
    playerState.carrierLastStep = 0
    playerState.carrierLastFloor = nil
    stopCarrierAnimation()
    refreshSeatJumpLock(hum)
    local cam = workspace.CurrentCamera
    if cam and hum then
        cam.CameraSubject = hum
    end

    if carrier.carSeat then
        -- The character has just been unseated; the car itself is the real
        -- server-side carrier. On a speed drop keep it hidden at the current
        -- position so the next speed raise can sit again immediately. On a
        -- respawn/stop restore it (or despawn it if we spawned it).
        setAutoCarHold(false)
        releaseAutoCarToken(carrier.autoCar or playerState.autoCar, full == true)
        return
    end

    if carrier.serverSeat then
        if full then
            -- Respawn/stop: put the swing assembly back so the server does not
            -- keep a detached seat at the old character position.
            task.spawn(function()
                task.wait(0.08)
                returnSwingToken(carrier)
                if playerState.swingToken
                    and playerState.swingToken.seat == seat then
                    playerState.swingToken = nil
                end
            end)
        else
            -- Speed drop: unseat in place and keep the hidden token next to the
            -- player so the next speed raise does not need another trip.
            holdSwingSeat(carrier)
        end
        return
    end

    -- The player can teleport away while the seat carrier is active. Do not
    -- re-enable the old character SeatWeld from a distance: the weld would pull
    -- the character all the way back to the playground seat. Leaving it disabled
    -- is harmless; Roblox creates a fresh seat weld on the next real sit.
    local root = character and character:FindFirstChild("HumanoidRootPart")
    local nearSeat = root and (root.Position - seat.Position).Magnitude <= 12

    pcall(function()
        if carrier.anchorPart and carrier.anchorPart.Parent and carrier.anchorOffset then
            seat.CFrame = carrier.anchorPart.CFrame * carrier.anchorOffset
        elseif carrier.originalCFrame then
            seat.CFrame = carrier.originalCFrame
        end
        seat.AssemblyLinearVelocity = Vector3.zero
        seat.AssemblyAngularVelocity = Vector3.zero
        if carrier.transparency ~= nil then
            seat.Transparency = carrier.transparency
        end
        if carrier.canCollide ~= nil then
            seat.CanCollide = carrier.canCollide
        end
        for _, entry in ipairs(carrier.joints) do
            if nearSeat and entry.joint and entry.joint.Parent then
                pcall(function()
                    entry.joint.Enabled = entry.enabled
                end)
            end
        end
    end)
end

local function prepareSeatCarrier(seat, vehicle)
    if not seat or not seat:IsA("BasePart") then return nil end
    if seat.Anchored or not seat:IsDescendantOf(workspace) then return nil end
    local existing = playerState.seatCarrier
    if existing and existing.seat == seat then
        return existing
    end
    if existing then
        restoreSeatCarrier()
    end

    local character = player.Character
    local hum = character and character:FindFirstChildOfClass("Humanoid")
    local root = character and character:FindFirstChild("HumanoidRootPart")

    -- Auto-car carrier: keep the character's SeatWeld, never detach the car
    -- seat. The chassis is the mover, so the whole real car (and the seated
    -- character) travels server-side. The car body is hidden locally by the
    -- acquisition/release helpers; the server still sees a normal car.
    local autoCar = playerState.autoCar
    if autoCar and autoCar.seat == seat and autoCar.chassis and autoCar.chassis.Parent then
        local chassis = autoCar.chassis
        local floorY = root and carrierFloorY(character, root.Position.X, root.Position.Z, root.Position.Y + 4)
        if not floorY and root then
            floorY = carrierFloorY(character, root.Position.X, root.Position.Z, root.Position.Y + 34)
        end
        local groundOffset = 3
        if floorY and root then
            groundOffset = math.clamp(root.Position.Y - floorY, 1.5, 4.5)
        end
        local carrier = {
            seat = seat,
            vehicle = autoCar.model,
            carSeat = true,
            mover = chassis,
            flyMover = chassis,
            joints = {},
            originalCFrame = chassis.CFrame,
            transparency = seat.Transparency,
            canCollide = seat.CanCollide,
            groundOffset = groundOffset,
            verticalVelocity = 0,
            airborne = false,
            serverSeat = false,
            seatRootOffset = root and (root.Position.Y - seat.Position.Y) or 2,
            moverOffset = root and (root.Position.Y - chassis.Position.Y) or 2,
            autoCar = autoCar,
        }
        playerState.seatCarrier = carrier
        playerState.carrierGroundOffset = groundOffset
        playerState.carrierLastFloor = floorY
        playerState.carrierVerticalVelocity = 0
        playerState.carrierAirborne = false
        playerState.carrierLastStep = os.clock()
        playerState.carrierYaw = nil
        pcall(function()
            chassis.AssemblyLinearVelocity = Vector3.zero
            chassis.AssemblyAngularVelocity = Vector3.zero
        end)
        return carrier
    end

    local serverSeat = isServerSeatToken(seat)
    local joints = {}
    local detachable = true
    if not serverSeat then
        for _, joint in ipairs(seat:GetJoints()) do
            local other = (joint.Part0 == seat) and joint.Part1 or joint.Part0
            -- Only release the joint that binds the character to the seat. The
            -- seat's own welds (for example the swing rope and mesh) stay intact,
            -- so the real seat keeps hanging at the playground while the character
            -- moves. Keeping Humanoid.Sit true is what preserves server trust.
            local characterJoint = joint.Name == "SeatWeld"
                or isCharacterPart(other, character)
            if characterJoint then
                local ok, enabled = pcall(function()
                    return joint.Enabled
                end)
                if ok and type(enabled) == "boolean" then
                    table.insert(joints, { joint = joint, enabled = enabled })
                    pcall(function()
                        joint.Enabled = false
                    end)
                else
                    -- A joint without an Enabled flag cannot be detached safely.
                    detachable = false
                    break
                end
            end
        end
    end
    if not detachable then
        for _, entry in ipairs(joints) do
            if entry.joint and entry.joint.Parent then
                pcall(function()
                    entry.joint.Enabled = entry.enabled
                end)
            end
        end
        return nil
    end

    local anchorPart
    local ancestor = seat.Parent
    while ancestor and ancestor ~= workspace do
        if ancestor:IsA("Model") then
            anchorPart = ancestor:FindFirstChild("BodyHub", true)
                or ancestor:FindFirstChild("Chassis", true)
            if anchorPart then break end
        end
        ancestor = ancestor.Parent
    end

    local floorY = root and carrierFloorY(character, root.Position.X, root.Position.Z, root.Position.Y + 4)
    if not floorY and root then
        floorY = carrierFloorY(character, root.Position.X, root.Position.Z, root.Position.Y + 34)
    end
    local groundOffset = 3
    if floorY and root then
        groundOffset = math.clamp(root.Position.Y - floorY, 1.5, 4.5)
    end
    local visibleParts = {}
    local visibleWelds = {}
    local swingModel
    local originalCFrame = seat.CFrame
    local originalTransparency = seat.Transparency
    local originalCanCollide = seat.CanCollide
    local token = playerState.swingToken
    if serverSeat then
        swingModel = seat:FindFirstAncestorOfClass("Model")
        if token and token.seat == seat then
            -- Reusing a swing token that is already detached and parked at the
            -- player. Keep the original playground CFrame and the saved mesh
            -- positions so a later full release still restores the swing.
            swingModel = token.swingModel or swingModel
            originalCFrame = token.originalCFrame or originalCFrame
            if token.transparency ~= nil then
                originalTransparency = token.transparency
            end
            if token.canCollide ~= nil then
                originalCanCollide = token.canCollide
            end
            visibleParts = token.visibleParts or {}
            visibleWelds = token.visibleWelds or {}
            for weld in pairs(visibleWelds) do
                if weld.Parent then
                    pcall(function() weld.Enabled = false end)
                end
            end
        elseif swingModel then
            for _, part in ipairs(swingModel:GetDescendants()) do
                if part:IsA("BasePart") then
                    visibleParts[part] = part.CFrame
                elseif part:IsA("Weld") or part:IsA("JointInstance") then
                    -- Never touch the character SeatWeld: it is what keeps the
                    -- Humanoid attached to the moving swing seat. Only the
                    -- swing's own mesh/rope joints are detached.
                    local characterJoint = isCharacterPart(part.Part0, character)
                        or isCharacterPart(part.Part1, character)
                    if not characterJoint then
                        local ok, enabled = pcall(function()
                            return part.Enabled
                        end)
                        if ok and type(enabled) == "boolean" then
                            visibleWelds[part] = enabled
                            pcall(function()
                                part.Enabled = false
                            end)
                        end
                    end
                end
            end
            playerState.swingToken = {
                seat = seat,
                swingModel = swingModel,
                originalCFrame = originalCFrame,
                visibleParts = visibleParts,
                visibleWelds = visibleWelds,
                transparency = originalTransparency,
                canCollide = originalCanCollide,
            }
        end
        -- Keep the visible mesh, ropes and hooks at the playground. Only
        -- the invisible seat is allowed to travel with the character.
        for part, cf in pairs(visibleParts) do
            if part ~= seat and part.Parent then
                pcall(function()
                    part.CFrame = cf
                end)
            end
        end
        pcall(function()
            seat.CanCollide = false
            seat.Transparency = 1
        end)
    end

    local carrier = {
        seat = seat,
        vehicle = vehicle,
        joints = joints,
        originalCFrame = originalCFrame,
        anchorPart = serverSeat and nil or anchorPart,
        anchorOffset = not serverSeat and anchorPart and anchorPart.CFrame:ToObjectSpace(seat.CFrame) or nil,
        transparency = originalTransparency,
        canCollide = originalCanCollide,
        groundOffset = groundOffset,
        verticalVelocity = 0,
        airborne = false,
        serverSeat = serverSeat,
        swingModel = swingModel,
        visibleParts = visibleParts,
        visibleWelds = visibleWelds,
        seatRootOffset = root and (root.Position.Y - seat.Position.Y) or 1.6,
    }
    if serverSeat and not playerState.swingToken then
        playerState.swingToken = {
            seat = seat,
            swingModel = swingModel,
            originalCFrame = originalCFrame,
            visibleParts = visibleParts,
            visibleWelds = visibleWelds,
            transparency = originalTransparency,
            canCollide = originalCanCollide,
        }
    end
    playerState.seatCarrier = carrier
    playerState.carrierGroundOffset = groundOffset
    playerState.carrierLastFloor = floorY
    playerState.carrierVerticalVelocity = 0
    playerState.carrierAirborne = false
    playerState.carrierLastStep = os.clock()
    playerState.carrierYaw = nil
    -- The seat itself stays where it is, so there is no need to hide it or
    -- disable its collision. Only the character/seat weld is released.
    seat.AssemblyLinearVelocity = Vector3.zero
    seat.AssemblyAngularVelocity = Vector3.zero
    setSeatJumpLock(hum, true)
    startCarrierAnimation(character, hum)
    return carrier
end

local function destroySpeedVelocity()
    if playerState.speedVelocity then
        pcall(function()
            playerState.speedVelocity:Destroy()
        end)
        playerState.speedVelocity = nil
    end
    if playerState.seatHold then
        pcall(function()
            playerState.seatHold:Destroy()
        end)
        playerState.seatHold = nil
    end
    if playerState.seatGyro then
        pcall(function()
            playerState.seatGyro:Destroy()
        end)
        playerState.seatGyro = nil
    end
    playerState.carrierActive = false
    playerState.carrierBrakeUntil = 0
end

-- Humanoid.MoveDirection is already camera-relative for keyboard and joystick.
-- The returned vector is flat (Y = 0), so BodyVelocity never fights gravity.
local function getSpeedDirection(hum)
    if not hum then return Vector3.zero end
    local move = hum.MoveDirection
    if move.Magnitude > 0.05 then
        return Vector3.new(move.X, 0, move.Z).Unit
    end
    return Vector3.zero
end

local function flatUnit(vector)
    local flat = Vector3.new(vector.X, 0, vector.Z)
    if flat.Magnitude > 0.001 then
        return flat.Unit
    end
    return Vector3.zero
end

-- The real non-car seat is the trusted mover. Only the seat and the seated
-- Humanoid move; cars are never touched, so the car's own separate Tuning boost
-- keeps working normally. Cars are handled only by the car speed module.
local function getSeatDirection(hum, target, vehicle)
    local telemetry = vehicle and vehicle.Telemetry
    if telemetry then
        local throttle = tonumber(telemetry.Throttle) or 0
        local braking = telemetry.Braking == true or telemetry.Handbrake == true
        if throttle > 0.03 and not braking then
            local look = flatUnit(target.CFrame.LookVector)
            local gear = telemetry.Gear
            if gear == "R" or gear == -1 or gear == "-1" then
                return -look
            end
            local current = flatUnit(target.AssemblyLinearVelocity)
            if current.Magnitude > 0.5 and current:Dot(look) < -0.2 then
                return -look
            end
            return look
        end
        return Vector3.zero
    end

    local move = flatUnit(hum.MoveDirection)
    if move.Magnitude > 0.05 then
        return move
    end

    if isPC then
        local cam = workspace.CurrentCamera
        if cam then
            local look = flatUnit(cam.CFrame.LookVector)
            local right = flatUnit(cam.CFrame.RightVector)
            local x, z = 0, 0
            if UserInputService:IsKeyDown(Enum.KeyCode.W) then z += 1 end
            if UserInputService:IsKeyDown(Enum.KeyCode.S) then z -= 1 end
            if UserInputService:IsKeyDown(Enum.KeyCode.D) then x += 1 end
            if UserInputService:IsKeyDown(Enum.KeyCode.A) then x -= 1 end
            local direction = right * x + look * z
            if direction.Magnitude > 0.05 then
                return direction.Unit
            end
        end
    end

    return Vector3.zero
end

local function getSeatCarrier(hum)
    local seat = hum and hum.SeatPart
    if not seat or not seat:IsA("BasePart") then
        return nil
    end
    if seat.Anchored or not seat:IsDescendantOf(workspace) then
        return nil
    end

    -- The auto-car's driver seat is the only plain/car Seat we accept. Normal
    -- car seats stay on the game's own vehicle path; only our server-spawned
    -- auto-car token is promoted to a player-speed carrier.
    if isAutoCarSeat(seat) then
        return seat
    end

    -- Seesaws keep the old detached-character path. Swing seats use the
    -- server-visible path below: they are network-owned and invisible, so the
    -- seat can travel with the player while the server still sees a real sit.
    if not (isCarrierTokenSeat(seat) or isServerSeatToken(seat)) then
        return nil
    end

    return seat
end

-- Assigned later, once the auto-car helpers exist. Teleport uses it before that
-- point in the file when a car carrier is the active seat token.
local driveAutoCarTo

local function requestCarrierJump()
    local carrier = playerState.seatCarrier
    if not carrier or playerState.fly or playerState.autoSeatBusy then return end
    if carrier.airborne then return end
    local power = playerState.jumpLockPower
    if type(power) ~= "number" or power <= 0 then power = 52 end
    carrier.airborne = true
    carrier.verticalVelocity = math.clamp(power, 40, 70)
    playerState.carrierAirborne = true
    playerState.carrierVerticalVelocity = carrier.verticalVelocity
end

-- Nearest free, unanchored, non-car VehicleSeat. Playground seats are preferred
-- because the model is built for sitting and swinging, but any non-car
-- VehicleSeat is acceptable.
local function seatFamilyFree(seat)
    local model = seat and seat:FindFirstAncestorOfClass("Model")
    if not model then return true end
    for _, part in ipairs(model:GetDescendants()) do
        if part:IsA("VehicleSeat") and part.Occupant ~= nil then
            return false
        end
    end
    return true
end

local function findAutoSeat()
    local _, _, root = getCharacter()
    if not root then return nil end
    local best, bestDist
    local preferred, preferredDist
    local function consider(candidate)
        if not isCarrierTokenSeat(candidate) or candidate.Occupant ~= nil then return end
        if not seatFamilyFree(candidate) then return end
        local distance = (candidate.Position - root.Position).Magnitude
        if isPreferredSeat(candidate) then
            if not preferredDist or distance < preferredDist then
                preferred = candidate
                preferredDist = distance
            end
        elseif not bestDist or distance < bestDist then
            best = candidate
            bestDist = distance
        end
    end

    local playground = workspace:FindFirstChild("PlayGround")
    if playground then
        for _, candidate in ipairs(playground:GetDescendants()) do
            consider(candidate)
        end
    end
    if not preferred and not best then
        for _, candidate in ipairs(workspace:GetDescendants()) do
            consider(candidate)
        end
    end
    return preferred or best
end

local function ensureSpeedVelocity()
    if playerState.stopped or playerState.fly or playerState.carrierTeleporting then
        destroySpeedVelocity()
        return
    end

    local character, hum, root = getCharacter()
    if not hum or not root or hum.Health <= 0 then
        destroySpeedVelocity()
        return
    end

    -- Never guess while the ownership check is still running.
    if isHighSpeed() and not playerState.trustChecked then
        destroySpeedVelocity()
        return
    end

    local seatedSeat, vehicle = getSeatCarrier(hum)
    if (hum.Sit or hum.SeatPart) and not seatedSeat then
        -- An anchored chair/car seat cannot be used as a carrier. Leave cars
        -- alone; their own speed module keeps working.
        destroySpeedVelocity()
        return
    end

    -- Untrusted high speed needs the real playground vehicle seat. Start the
    -- auto-sit in the background and never apply high on-foot velocity first.
    if needsSeatToken() and not seatedSeat then
        destroySpeedVelocity()
        requestAutoSeat()
        return
    end

    local target = root
    local velocity = playerState.speedVelocity

    if seatedSeat then
        local carrier = prepareSeatCarrier(seatedSeat, vehicle)
        if not carrier then
            destroySpeedVelocity()
            return
        end
        local mover = carrier.mover or (carrier.serverSeat and carrier.seat or target)
        local moverOffset = carrier.moverOffset or 1.6
        local cam = workspace.CurrentCamera
        if cam and cam.CameraSubject ~= target then
            -- The game's seated camera pins to the seat. Follow the moving
            -- character instead, otherwise the seat is left behind on screen.
            cam.CameraSubject = target
        end
        local direction = getSeatDirection(hum, seatedSeat, vehicle)
        local moving = direction.Magnitude > 0.01

        if not velocity or velocity.Parent ~= mover then
            if playerState.speedVelocity then
                pcall(function() playerState.speedVelocity:Destroy() end)
            end
            velocity = Instance.new("BodyVelocity")
            velocity.Name = "ObdurateSeatCarrierVelocity"
            velocity.MaxForce = Vector3.new(1e6, 0, 1e6)
            velocity.P = 10000
            velocity.Velocity = Vector3.zero
            velocity.Parent = mover
            playerState.speedVelocity = velocity
        end
        if not playerState.seatHold or playerState.seatHold.Parent ~= mover then
            local hold = Instance.new("BodyPosition")
            hold.Name = "ObdurateSeatHold"
            hold.P = 10000
            hold.D = 500
            hold.MaxForce = Vector3.new(0, 1e6, 0)
            hold.Position = mover.Position
            hold.Parent = mover
            playerState.seatHold = hold
        end
        if not playerState.seatGyro or playerState.seatGyro.Parent ~= mover then
            local gyro = Instance.new("BodyGyro")
            gyro.Name = "ObdurateSeatGyro"
            gyro.MaxTorque = Vector3.new(4e5, 4e5, 4e5)
            gyro.P = 3000
            gyro.D = 100
            gyro.CFrame = mover.CFrame
            gyro.Parent = mover
            playerState.seatGyro = gyro
        end

        -- Vertical carrier physics: BodyPosition holds the root at the probed
        -- floor, while a separate small gravity simulation gives a believable
        -- jump without ever letting the Humanoid leave the seat.
        local now = os.clock()
        local dt = math.clamp(now - (carrier.lastStep or now), 0, 0.12)
        carrier.lastStep = now
        local floorY = getCarrierFloor(character, target, direction, playerState.walkSpeed, moving)
        local groundOffset = carrier.groundOffset or playerState.carrierGroundOffset or 3
        local floorRootY = floorY and (floorY + groundOffset) or nil
        local seatOffset = carrier.seatRootOffset or 1.6
        if carrier.airborne then
            carrier.verticalVelocity = (carrier.verticalVelocity or 0) - workspace.Gravity * dt
            local baseRootY = carrier.targetRootY or target.Position.Y
            local nextRootY = baseRootY + carrier.verticalVelocity * dt
            if floorRootY and nextRootY <= floorRootY and carrier.verticalVelocity <= 0 then
                nextRootY = floorRootY
                carrier.verticalVelocity = 0
                carrier.airborne = false
            end
            carrier.targetRootY = nextRootY
            -- BodyPosition is intentionally soft in Y for smooth slopes; during
            -- a jump set the vertical position directly so the arc has proper
            -- velocity and a readable normal-player height.
            if carrier.serverSeat or carrier.carSeat then
                carrier.targetY = nextRootY - (carrier.carSeat and moverOffset or seatOffset)
                pcall(function()
                    mover.CFrame = CFrame.new(mover.Position.X, carrier.targetY, mover.Position.Z)
                        * mover.CFrame.Rotation
                end)
            else
                carrier.targetY = nextRootY
                pcall(function()
                    target.CFrame = CFrame.new(target.Position.X, nextRootY, target.Position.Z)
                        * target.CFrame.Rotation
                end)
            end
        else
            carrier.verticalVelocity = 0
            carrier.targetRootY = floorRootY or target.Position.Y
            if carrier.serverSeat then
                carrier.targetY = carrier.targetRootY - seatOffset
            elseif carrier.carSeat then
                carrier.targetY = carrier.targetRootY - moverOffset
            else
                carrier.targetY = carrier.targetRootY
            end
        end
        playerState.carrierVerticalVelocity = carrier.verticalVelocity or 0
        playerState.carrierAirborne = carrier.airborne == true
        if playerState.seatHold then
            local holdX = carrier.carSeat and mover.Position.X or target.Position.X
            local holdZ = carrier.carSeat and mover.Position.Z or target.Position.Z
            playerState.seatHold.Position = Vector3.new(
                holdX,
                carrier.targetY or mover.Position.Y,
                holdZ
            )
        end

        -- The visible swing mesh and ropes must stay at the playground. The
        -- invisible seat (and the seated character welded to it) is the only
        -- part that travels, so other players see a normal moving character.
        if carrier.serverSeat and carrier.visibleParts then
            for part, cf in pairs(carrier.visibleParts) do
                if part ~= carrier.seat and part.Parent then
                    pcall(function()
                        part.CFrame = cf
                    end)
                end
            end
        end

        local look = moving and direction or flatUnit(mover.CFrame.LookVector)
        if moving then
            playerState.carrierYaw = direction
        end
        if playerState.seatGyro and look.Magnitude > 0.01 then
            playerState.seatGyro.CFrame = CFrame.lookAt(mover.Position, mover.Position + look)
        end
        updateCarrierAnimation(moving, carrier.airborne == true, carrier.verticalVelocity or 0)

        playerState.carrierActive = true
        if moving then
            playerState.carrierBrakeUntil = 0
            velocity.Velocity = direction * playerState.walkSpeed
        else
            -- Keep the seat token and the floor hold alive while idle too.
            velocity.Velocity = Vector3.zero
            playerState.carrierBrakeUntil = 0
        end
        return
    end

    if playerState.seatCarrier then
        restoreSeatCarrier()
    end

    if playerState.speedMode ~= "velocity" then
        destroySpeedVelocity()
        return
    end

    if not velocity or velocity.Parent ~= target then
        destroySpeedVelocity()
        velocity = Instance.new("BodyVelocity")
        velocity.Name = "ObdurateSpeedVelocity"
        -- Y force is zero: jumping/gravity still work normally.
        velocity.MaxForce = Vector3.new(1e6, 0, 1e6)
        velocity.P = 10000
        velocity.Velocity = Vector3.zero
        velocity.Parent = target
        playerState.speedVelocity = velocity
    end

    local direction = getSpeedDirection(hum)
    velocity.Velocity = direction * playerState.walkSpeed
end

local function updateSpeedVelocity()
    if playerState.fly then
        destroySpeedVelocity()
        return
    end
    if playerState.carrierTeleporting then return end
    local _, hum = getCharacter()
    local seated = hum and hum.Sit and hum.SeatPart
    if playerState.seatCarrier
        and (not seated or seated ~= playerState.seatCarrier.seat) then
        restoreSeatCarrier()
    end

    -- If speed is lowered while the auto-seat walk is still in progress, stop
    -- it and put the character back where speed was raised. The carrier itself
    -- is released in place, because by then the player has already travelled.
    if playerState.autoSeatBusy and not needsSeatToken() then
        playerState.autoSeatBusy = false
        local origin = playerState.autoSeatOrigin
        playerState.autoSeatOrigin = nil
        local character, _, root = getCharacter()
        if origin and root then
            task.spawn(function()
                task.wait(0.06)
                local currentChar, currentRoot = getCharacter()
                if currentRoot and currentChar == character then
                    currentRoot.CFrame = origin
                end
            end)
        end
    end

    -- Falling back to <=20 (or becoming a trusted gamepass owner) releases the
    -- auto-sit so normal walking works again. Cars/chairs are never touched.
    --
    -- Do not unseat the instant speed drops. The car is client-driven and the
    -- server needs a moment to catch up with its last position; unseating
    -- immediately makes the character snap back to an older server CFrame. Keep
    -- the (hidden) carrier seated and stationary for a short settle window, then
    -- release. Pressing a movement key again cancels the pending release.
    if playerState.autoSeatActive then
        if needsSeatToken() then
            playerState.autoSeatReleaseAt = nil
            setAutoCarHold(false)
        else
            if not playerState.autoSeatReleaseAt then
                playerState.autoSeatReleaseAt = os.clock() + 2.5
            end
            if os.clock() < playerState.autoSeatReleaseAt then
                -- Hold the character in place while the server catches up. The
                -- carrier is destroyed so the car has no drive force left.
                destroySpeedVelocity()
                setAutoCarHold(true)
            else
                setAutoCarHold(false)
                if hum and hum.Sit and playerState.autoSeatSeat
                    and hum.SeatPart == playerState.autoSeatSeat then
                    pcall(function()
                        hum.Sit = false
                    end)
                end
                playerState.autoSeatActive = false
                playerState.autoSeatSeat = nil
                playerState.autoSeatLogged = false
                playerState.autoSeatReleaseAt = nil
                local cam = workspace.CurrentCamera
                if cam and hum then
                    cam.CameraSubject = hum
                end
                restoreSeatCarrier()
            end
        end
    end

    if needsSeatToken() then
        ensureSpeedVelocity()
        return
    end

    if playerState.speedMode ~= "velocity" then
        destroySpeedVelocity()
        return
    end
    ensureSpeedVelocity()
end

local function applyWalkSpeed()
    local _, hum = getCharacter()
    if not hum then return end

    if playerState.baseWalkSpeed == nil and not playerState.fly then
        playerState.baseWalkSpeed = hum.WalkSpeed
    end

    local seated = hum.Sit and hum.SeatPart
    local tokenMode = needsSeatToken()
    local waitingForTrust = isHighSpeed() and not playerState.trustChecked
    local target
    if playerState.fly then
        target = 0
    elseif tokenMode or waitingForTrust then
        -- Untrusted high speed always goes through the real seat token. Never
        -- raise the replicated WalkSpeed to 200 on foot first.
        target = 16
    elseif playerState.speedMode == "velocity" then
        -- Keep the replicated property legit-looking; the real seat does the work.
        target = math.min(playerState.walkSpeed, 16)
    elseif seated then
        -- Just sitting on a chair/car is not an opt-in to player speed. Keep the
        -- car's own movement and the car seat's joints completely untouched.
        target = 16
    else
        target = playerState.walkSpeed
    end

    if math.abs(hum.WalkSpeed - target) > 0.05 then
        hum.WalkSpeed = target
    end

    if not playerState.fly and (tokenMode or playerState.speedMode == "velocity") then
        ensureSpeedVelocity()
    else
        destroySpeedVelocity()
    end
end

local function applyNoclip()
    if playerState.stopped then return end
    local char = player.Character
    if not char then return end

    if playerState.noclip then
        for _, part in ipairs(char:GetDescendants()) do
            if part:IsA("BasePart") then
                if playerState.noclipOriginal[part] == nil then
                    playerState.noclipOriginal[part] = part.CanCollide
                end
                if part.CanCollide then
                    part.CanCollide = false
                end
            end
        end
    else
        for part, original in pairs(playerState.noclipOriginal) do
            if part and part.Parent then
                pcall(function()
                    part.CanCollide = original
                end)
            end
        end
        playerState.noclipOriginal = {}
    end
end

-- While flying from a real seat, Space is our ascend key. Left alone, Space
-- also makes the Humanoid jump and stand up, which breaks the seated trust
-- token. Zeroing jump height/power keeps the character Seated while Space still
-- reaches UserInputService for the vertical fly direction.
local function setFlySeatJump(hum, enabled)
    if not hum then return end
    if enabled then
        setSeatJumpLock(hum, true)
    elseif not playerState.seatCarrier then
        setSeatJumpLock(hum, false)
    end
end

local function destroyFly()
    if playerState.flyVelocity then
        pcall(function()
            playerState.flyVelocity:Destroy()
        end)
        playerState.flyVelocity = nil
    end
    if playerState.flyGyro then
        pcall(function()
            playerState.flyGyro:Destroy()
        end)
        playerState.flyGyro = nil
    end

    playerState.flySeat = false
    playerState.flyTarget = nil

    local _, hum = getCharacter()
    if hum then
        setFlySeatJump(hum, false)
        hum.PlatformStand = false
        local cam = workspace.CurrentCamera
        if cam then
            cam.CameraSubject = hum
        end
    end
    applyWalkSpeed()
end

local function setupFly()
    local _, hum, root = getCharacter()
    if not hum or not root or hum.Health <= 0 then return end

    -- Untrusted fly above 20 needs the real seat token too. Auto-seat first,
    -- then start fly from the returned origin; never free-float at 200.
    local existingSeat = getSeatCarrier(hum)
    if not existingSeat
        and playerState.trustChecked
        and not isGamepassTrusted()
        and playerState.flySpeed > 20 then
        playerState.fly = false
        playerState.pendingFly = true
        requestAutoSeat()
        return
    end

    destroySpeedVelocity()

    -- A real non-car playground VehicleSeat is also the trusted fly token. The
    -- character stays Seated on a real seat while the BodyVelocity lifts it, so
    -- the server sees a legitimate seated player rather than free-floating speed.
    local seat = getSeatCarrier(hum)
    if seat then
        local carrier = prepareSeatCarrier(seat)
        if not carrier then
            playerState.fly = false
            playerState.flySeat = false
            return
        end
        playerState.flySeat = true
        setFlySeatJump(hum, true)
        local cam = workspace.CurrentCamera
        if cam and cam.CameraSubject ~= root then
            cam.CameraSubject = root
        end
    elseif hum.Sit then
        -- Never try to fly out of a car or an anchored chair. Cars keep their
        -- own speed path; a seated player without a real carrier does nothing.
        playerState.fly = false
        playerState.flySeat = false
        setFlySeatJump(hum, false)
        return
    else
        playerState.flySeat = false
        setFlySeatJump(hum, false)
    end

    local carrier = playerState.seatCarrier
    local flyTarget = carrier
        and (carrier.flyMover or (carrier.serverSeat and carrier.seat))
        or root
    playerState.flyTarget = flyTarget

    if playerState.flyVelocity and playerState.flyVelocity.Parent == flyTarget then
        if playerState.flySeat then
            setFlySeatJump(hum, true)
            local cam = workspace.CurrentCamera
            if cam and cam.CameraSubject ~= root then
                cam.CameraSubject = root
            end
        end
        hum.PlatformStand = not playerState.flySeat
        hum.WalkSpeed = 0
        return
    end

    if playerState.flyVelocity then
        pcall(function()
            playerState.flyVelocity:Destroy()
        end)
    end
    if playerState.flyGyro then
        pcall(function()
            playerState.flyGyro:Destroy()
        end)
    end

    local velocity = Instance.new("BodyVelocity")
    velocity.Name = "ObdurateFlyVelocity"
    velocity.MaxForce = Vector3.new(1e6, 1e6, 1e6)
    velocity.P = 10000
    velocity.Velocity = Vector3.zero
    velocity.Parent = flyTarget

    local gyro = Instance.new("BodyGyro")
    gyro.Name = "ObdurateFlyGyro"
    gyro.MaxTorque = Vector3.new(4e5, 4e5, 4e5)
    gyro.P = 3000
    gyro.D = 100
    gyro.CFrame = flyTarget.CFrame
    gyro.Parent = flyTarget

    playerState.flyVelocity = velocity
    playerState.flyGyro = gyro
    playerState.flyTarget = flyTarget
    hum.PlatformStand = not playerState.flySeat
    hum.WalkSpeed = 0
end

local refreshFlyUI, refreshNoclipUI
local function updateFly()
    if not playerState.fly or playerState.stopped then return end

    local _, hum, root = getCharacter()
    if not hum or not root or hum.Health <= 0 then return end

    if playerState.flySeat and not getSeatCarrier(hum) then
        playerState.fly = false
        destroyFly()
        if refreshFlyUI then refreshFlyUI(false) end
        return
    end

    if playerState.flySeat then
        setFlySeatJump(hum, true)
        local camSubject = workspace.CurrentCamera
        if camSubject and camSubject.CameraSubject ~= root then
            -- Keep the camera on the moving character, not on the seat left
            -- behind at the playground.
            camSubject.CameraSubject = root
        end
        updateCarrierAnimation(false, false, 0)
    end

    local flyTarget = playerState.flyTarget or root
    if not playerState.flyVelocity or playerState.flyVelocity.Parent ~= flyTarget then
        setupFly()
        flyTarget = playerState.flyTarget or root
    end

    local velocity = playerState.flyVelocity
    local gyro = playerState.flyGyro
    if not velocity or not gyro then return end

    local cam = workspace.CurrentCamera
    local look, right, flatLook
    if cam then
        local cf = cam.CFrame
        look = cf.LookVector
        right = cf.RightVector
        flatLook = Vector3.new(look.X, 0, look.Z)
        if flatLook.Magnitude < 0.01 then
            flatLook = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
        end
        flatLook = flatLook.Unit
    else
        look = root.CFrame.LookVector
        right = root.CFrame.RightVector
        flatLook = Vector3.new(look.X, 0, look.Z).Unit
    end

    local x, z = 0, 0
    if isPC then
        if UserInputService:IsKeyDown(Enum.KeyCode.W) then z += 1 end
        if UserInputService:IsKeyDown(Enum.KeyCode.S) then z -= 1 end
        if UserInputService:IsKeyDown(Enum.KeyCode.D) then x += 1 end
        if UserInputService:IsKeyDown(Enum.KeyCode.A) then x -= 1 end
    else
        local move = hum.MoveDirection
        if move.Magnitude > 0.05 then
            x = move:Dot(right)
            z = move:Dot(flatLook)
        end
    end

    local direction = right * x + look * z
    if isPC then
        if UserInputService:IsKeyDown(Enum.KeyCode.Space) then
            direction += Vector3.new(0, 1, 0)
        end
        if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift)
            or UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then
            direction -= Vector3.new(0, 1, 0)
        end
    end

    if direction.Magnitude > 1 then
        direction = direction.Unit
    end
    velocity.Velocity = direction * playerState.flySpeed

    local yaw = Vector3.new(look.X, 0, look.Z)
    if yaw.Magnitude > 0.01 then
        gyro.CFrame = CFrame.lookAt(flyTarget.Position, flyTarget.Position + yaw.Unit)
    end

    hum.PlatformStand = not playerState.flySeat
    hum.WalkSpeed = 0
end

local activeSlider = nil

local function makeSlider(parent, cfg)
    local row = Instance.new("Frame")
    row.Name = cfg.name
    row.BackgroundTransparency = 1
    row.Position = UDim2.fromOffset(9, cfg.y)
    row.Size = UDim2.new(1, -18, 0, 34)
    row.ZIndex = 6
    row.Parent = parent

    local nameLabel = label(row, {
        text = cfg.label,
        color = T.muted,
        size = 9,
        font = FONT,
        pos = UDim2.fromOffset(0, 0),
        sz = UDim2.new(1, -70, 0, 14),
        truncate = true,
    })
    nameLabel.ZIndex = 7

    local valueLabel = label(row, {
        text = string.format(cfg.format, cfg.default),
        color = T.ice2,
        size = 9,
        font = FONT_BOLD,
        x = Enum.TextXAlignment.Right,
        pos = UDim2.fromOffset(0, 0),
        sz = UDim2.new(1, 0, 0, 14),
    })
    valueLabel.ZIndex = 7

    local bar = Instance.new("Frame")
    bar.Name = "Track"
    bar.BackgroundColor3 = T.surfaceAlt
    bar.BackgroundTransparency = 0
    bar.BorderSizePixel = 0
    bar.Position = UDim2.fromOffset(0, 20)
    bar.Size = UDim2.new(1, 0, 0, 6)
    bar.ZIndex = 7
    bar.Parent = row
    corner(bar, 4)
    stroke(bar, T.stroke, 1, 0.20)

    local fill = Instance.new("Frame")
    fill.Name = "Fill"
    fill.BackgroundColor3 = T.ice
    fill.BorderSizePixel = 0
    fill.Size = UDim2.new(0, 0, 1, 0)
    fill.ZIndex = 8
    fill.Parent = bar
    corner(fill, 4)

    local knob = Instance.new("Frame")
    knob.Name = "Knob"
    knob.AnchorPoint = Vector2.new(0.5, 0.5)
    knob.Position = UDim2.new(0, 0, 0.5, 0)
    knob.Size = UDim2.fromOffset(9, 9)
    knob.BackgroundColor3 = T.ice2
    knob.BorderSizePixel = 0
    knob.ZIndex = 9
    knob.Parent = bar
    corner(knob, 5)
    stroke(knob, T.bg0, 1, 0.10)

    local hit = Instance.new("TextButton")
    hit.Name = "Hit"
    hit.BackgroundTransparency = 1
    hit.Text = ""
    hit.AutoButtonColor = false
    hit.Position = UDim2.fromOffset(0, 0)
    hit.Size = UDim2.new(1, 0, 0, 34)
    hit.ZIndex = 10
    hit.Parent = row

    local slider = {
        row = row,
        value = cfg.default,
        cfg = cfg,
    }

    function slider.set(value, silent)
        value = tonumber(value) or cfg.default
        value = math.clamp(value, cfg.min, cfg.max)
        local steps = math.floor((value - cfg.min) / cfg.step + 0.5)
        value = cfg.min + steps * cfg.step
        if cfg.integer then
            value = math.floor(value + 0.5)
        end

        slider.value = value
        local percent = (value - cfg.min) / (cfg.max - cfg.min)
        fill.Size = UDim2.new(percent, 0, 1, 0)
        knob.Position = UDim2.new(percent, 0, 0.5, 0)
        valueLabel.Text = string.format(cfg.format, value)
        valueLabel.TextColor3 = math.abs(value - cfg.default) < 0.001 and T.ice2 or T.gold
        if cfg.onChange and not silent then
            cfg.onChange(value)
        end
        return value
    end

    function slider.updateFromInput(input)
        local width = bar.AbsoluteSize.X
        if width <= 0 then return end
        local percent = math.clamp(
            (input.Position.X - bar.AbsolutePosition.X) / width,
            0,
            1
        )
        slider.set(cfg.min + (cfg.max - cfg.min) * percent)
    end

    hit.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            activeSlider = slider
            slider.updateFromInput(input)
        end
    end)

    slider.set(cfg.default, true)
    return slider
end

-- Small keybind row used by the appearance tab (label + keycap button).
local function makeKeybindRow(parent, y)
    local row = Instance.new("Frame")
    row.Name = "KeybindRow"
    row.BackgroundTransparency = 1
    row.Position = UDim2.fromOffset(9, y)
    row.Size = UDim2.new(1, -18, 0, 22)
    row.ZIndex = 8
    row.Parent = parent

    local textLabel = label(row, {
        text = "keybind",
        color = T.muted,
        size = 9,
        font = FONT,
        pos = UDim2.fromOffset(0, 0),
        sz = UDim2.new(1, -74, 1, 0),
    })
    textLabel.ZIndex = 9

    local btn = button(row, {
        text = "",
        sz = UDim2.fromOffset(64, 20),
        pos = UDim2.new(1, -64, 0, 1),
        color = T.surfaceAlt,
        strokeColor = T.ice,
        textColor = T.ice2,
        textSize = 9,
        corner = 3,
    })
    btn.ZIndex = 9

    return row, btn, textLabel
end

--------------------------------------------------------------------------------
-- Player tab layout: one scrolling column with four accordion cards
-- (PROFILE / BOOST / PLAYERS / AVATAR). Every card starts collapsed.
--------------------------------------------------------------------------------

local PLAYER_CARD_ICONS = {
    profile = "◉",
    boost   = "▲",
    players = "◆",
    avatar  = "✦",
}

local playerScroll = scrollList(
    playerPage,
    UDim2.fromOffset(6, 55),
    UDim2.new(1, -11, 1, -69)
)
playerScroll.Name = "PlayerScroll"

local function playerCard(title, icon, expandedHeight, summary, onToggle, order)
    local g = libraryGroup(
        playerScroll,
        title,
        UDim2.new(),
        UDim2.new(1, 0, 0, expandedHeight),
        {
            icon = icon,
            summary = summary or "",
            expandedHeight = expandedHeight,
            defaultCollapsed = true,
            onToggle = onToggle,
        }
    )
    g.LayoutOrder = order or 1
    return g
end

local function setCardSummary(group, text)
    local controls = groupCollapseControls[group]
    if controls then controls.setSummary(text) end
end

local function cardIsOpen(group)
    local controls = groupCollapseControls[group]
    return controls ~= nil and not controls.isCollapsed()
end

-- Shared immediate ON/OFF style for flow-card buttons (never waits for hover).
local function styleFlowButton(btn, fill, textColor, edgeColor)
    btn:SetAttribute("BaseColor", fill)
    btn:SetAttribute("BaseTextColor", textColor)
    btn:SetAttribute("BaseStrokeColor", edgeColor)
    btn.BackgroundColor3 = fill
    btn.TextColor3 = textColor
    local edge = btn:FindFirstChildOfClass("UIStroke")
    if edge then edge.Color = edgeColor end
end

local function styleFlowRow(row, fill, textColor, subColor, edgeColor)
    row:SetAttribute("BaseColor", fill)
    row:SetAttribute("BaseTextColor", textColor)
    row:SetAttribute("BaseStrokeColor", edgeColor)
    row:SetAttribute("BaseTransparency", 0)
    row.BackgroundColor3 = fill
    row.BackgroundTransparency = 0
    row.TextColor3 = textColor
    local edge = row:FindFirstChildOfClass("UIStroke")
    if edge then edge.Color = edgeColor end
    for _, d in ipairs(row:GetDescendants()) do
        if d:IsA("TextLabel") then
            if d:GetAttribute("FlowRowRole") == "name" then
                d.TextColor3 = textColor
            elseif d:GetAttribute("FlowRowRole") == "sub" then
                d.TextColor3 = subColor
            end
        end
    end
end

--------------------------------------------------------------------------------
-- PROFILE card
--------------------------------------------------------------------------------

local PROFILE_H = 226
local profileGroup = playerCard("PROFILE", PLAYER_CARD_ICONS.profile, PROFILE_H, "", nil, 1)

fieldLabel(profileGroup, "NICKNAME", 38)
local nameBox = textbox(profileGroup, 52, "masalan: Obdurate", false, 24)
nameBox.ZIndex = 7
fieldLabel(profileGroup, "BIO", 84)
local bioBox = textbox(profileGroup, 98, "o'zingiz haqida...", true, 52)
bioBox.ZIndex = 7

local saveBtn = button(profileGroup, {
    text = "SAVE PROFILE",
    sz = UDim2.fromOffset(112, 26),
    pos = UDim2.fromOffset(9, 158),
    color = T.ice,
    textColor = T.ink,
    strokeColor = T.ice,
    textSize = 9,
    corner = 2,
    kind = "primary",
    z = 7,
})
saveBtn.ZIndex = 7

local profileHint = label(profileGroup, {
    text = "",
    color = T.muted,
    size = 8,
    font = FONT,
    pos = UDim2.fromOffset(9, 190),
    sz = UDim2.new(1, -18, 0, 28),
    wrap = true,
    y = Enum.TextYAlignment.Top,
})
profileHint.ZIndex = 7

local function profileRefresh()
    nameBox.Text = player:GetAttribute("PhoneDisplayName") or player.DisplayName
    bioBox.Text = player:GetAttribute("PhoneBio") or ""
    setCardSummary(profileGroup, tostring(player:GetAttribute("PhoneDisplayName") or player.DisplayName or ""))
    profileHint.Text = "hozirgi: " .. tostring(player:GetAttribute("PhoneDisplayName") or "?")
        .. " • bio: " .. tostring(#(player:GetAttribute("PhoneBio") or "")) .. " belgi"
end

-- Age Group is intentionally not editable in the UI anymore; the existing
-- PhoneAgeGroup attribute is sent back unchanged when the profile is saved.
local function saveProfile(name, bio, group)
    local rf = remotes.phone
    if not rf then
        log("PhoneProfileRemote topilmadi", T.danger)
        return false
    end
    local raw = tostring(name or "")
    local nm = raw:gsub("^%s+", ""):gsub("%s+$", "")
    if #nm < 1 then
        log("nickname bo'sh", T.danger)
        return false
    end
    local sendName = raw
    if #sendName > 20 then sendName = string.sub(sendName, 1, 20) end
    local payload = {
        AgeGroup = group or player:GetAttribute("PhoneAgeGroup") or "Kid",
        Name = sendName,
        Bio = tostring(bio or ""),
    }
    log("profil saqlanmoqda...", T.gold)
    local ok, res = pcall(function()
        return rf:InvokeServer("SaveMyProfile", payload)
    end)
    task.wait(0.6)
    if ok and type(res) == "table" and res.Success == false then
        log(tostring(res.Message or "server rad etdi"), T.danger)
        return false
    end
    if ok then
        log("profil saqlandi: " .. nm, T.success)
        profileRefresh()
        return true
    end
    log("profil saqlanmadi", T.danger)
    return false
end

saveBtn.MouseButton1Click:Connect(function()
    task.spawn(function()
        saveProfile(nameBox.Text, bioBox.Text)
    end)
end)

profileRefresh()

--------------------------------------------------------------------------------
-- BOOST card: walk speed + mode, fly + fly speed, noclip.
-- Each toggle is a slider / ON-OFF button / rebindable keycap; the keycap is
-- hidden on mobile and the ON/OFF button reclaims its space.
--------------------------------------------------------------------------------

local BOOST_H = 214
local boostGroup = playerCard("BOOST", PLAYER_CARD_ICONS.boost, BOOST_H, "16 • WALKSPEED", nil, 2)

local walkModeRow = Instance.new("Frame")
walkModeRow.Name = "SpeedModeRow"
walkModeRow.BackgroundTransparency = 1
walkModeRow.Position = UDim2.fromOffset(9, 36)
walkModeRow.Size = UDim2.new(1, -18, 0, 22)
walkModeRow.ZIndex = 6
walkModeRow.Parent = boostGroup

local walkModeBtn = button(walkModeRow, {
    text = "WALKSPEED",
    sz = UDim2.fromOffset(92, 22),
    pos = UDim2.fromOffset(0, 0),
    color = T.surfaceAlt,
    strokeColor = T.stroke,
    textColor = T.muted,
    textSize = 8,
    corner = 3,
    z = 7,
})
walkModeBtn.ZIndex = 7

local velocityModeBtn = button(walkModeRow, {
    text = "VELOCITY",
    sz = UDim2.fromOffset(92, 22),
    pos = UDim2.fromOffset(96, 0),
    color = T.surfaceAlt,
    strokeColor = T.stroke,
    textColor = T.muted,
    textSize = 8,
    corner = 3,
    z = 7,
})
velocityModeBtn.ZIndex = 7

local walkHint = label(walkModeRow, {
    text = "",
    color = T.muted,
    size = 8,
    font = FONT,
    x = Enum.TextXAlignment.Right,
    pos = UDim2.fromOffset(194, 0),
    sz = UDim2.new(1, -194, 0, 22),
    truncate = true,
})
walkHint.ZIndex = 7

local function boostSummaryText()
    return tostring(math.floor((playerState.walkSpeed or 16) + 0.5))
        .. " • " .. (playerState.speedMode == "velocity" and "VELOCITY" or "WALKSPEED")
end

local function refreshBoostSummary()
    setCardSummary(boostGroup, boostSummaryText())
end

local syncFlySpeedToWalk

local walkSlider = makeSlider(boostGroup, {
    name = "WalkSpeedSlider",
    label = "walk speed • 14-250",
    y = 64,
    min = 14,
    max = 250,
    default = 16,
    step = 1,
    integer = true,
    format = "%d",
    onChange = function(value)
        playerState.walkSpeed = value
        if value > 20
            and playerState.trustChecked
            and not isGamepassTrusted()
            and not playerState.warnedTrust then
            playerState.warnedTrust = true
            log("20+ avto-seat yoqildi • gamepass: teleportsiz oddiy speed", T.muted)
        end
        if syncFlySpeedToWalk then
            syncFlySpeedToWalk(value)
        end
        refreshBoostSummary()
        applyWalkSpeed()
    end,
})
walkSlider.row.ZIndex = 6

local function styleSpeedModeButton(b, active)
    local base = active and T.ice or T.surfaceAlt
    local textColor = active and T.ink or T.muted
    local edgeColor = active and T.ice or T.stroke
    b:SetAttribute("BaseColor", base)
    b:SetAttribute("BaseTextColor", textColor)
    b:SetAttribute("BaseStrokeColor", edgeColor)
    b.BackgroundColor3 = base
    b.TextColor3 = textColor
    local edge = b:FindFirstChildOfClass("UIStroke")
    if edge then edge.Color = edgeColor end
end

local function refreshSpeedModeUI()
    local velocity = playerState.speedMode == "velocity"
    styleSpeedModeButton(walkModeBtn, not velocity)
    styleSpeedModeButton(velocityModeBtn, velocity)

    local trust
    if not playerState.trustChecked then
        trust = "GP: checking"
    elseif isGamepassTrusted() then
        trust = "GP: trusted — teleportsiz"
    else
        trust = "GP: yo'q — 20+ avto-seat"
    end

    walkHint.Text = (velocity and "Velocity: instant" or "WalkSpeed: silliq") .. " • " .. trust
    walkHint.TextColor3 = (playerState.trustChecked and not isGamepassTrusted()) and T.danger or T.muted
    refreshBoostSummary()
end

local function setSpeedMode(mode)
    mode = (mode == "velocity") and "velocity" or "walkspeed"
    playerState.speedMode = mode
    if mode == "velocity" then
        applyWalkSpeed()
        updateSpeedVelocity()
    else
        destroySpeedVelocity()
        applyWalkSpeed()
        restoreSeatCarrier()
    end
    refreshSpeedModeUI()
end

-- Thin divider between the walk row and the fly/noclip columns.
local boostDivider = Instance.new("Frame")
boostDivider.Name = "Divider"
boostDivider.BackgroundColor3 = T.stroke
boostDivider.BackgroundTransparency = 0.25
boostDivider.BorderSizePixel = 0
boostDivider.Position = UDim2.fromOffset(9, 104)
boostDivider.Size = UDim2.new(1, -18, 0, 1)
boostDivider.ZIndex = 6
boostDivider.Parent = boostGroup

local flyCol = Instance.new("Frame")
flyCol.Name = "FlyColumn"
flyCol.BackgroundTransparency = 1
flyCol.Position = UDim2.fromOffset(9, 112)
flyCol.Size = UDim2.new(0.5, -15, 0, 92)
flyCol.ZIndex = 6
flyCol.Parent = boostGroup

local noclipCol = Instance.new("Frame")
noclipCol.Name = "NoclipColumn"
noclipCol.BackgroundTransparency = 1
noclipCol.Position = UDim2.new(0.5, 3, 0, 112)
noclipCol.Size = UDim2.new(0.5, -12, 0, 92)
noclipCol.ZIndex = 6
noclipCol.Parent = boostGroup

-- One header row: title label + rebindable keycap + ON/OFF button.
-- PC:    [title .............] [keycap] [ON/OFF]
-- Mobile: [title .............] [   ON/OFF   ]  (keycap hidden, space reclaimed)
local POWER_KEY_W, POWER_ON_W, POWER_GAP = 54, 72, 4
local POWER_RIGHT_W = POWER_KEY_W + POWER_GAP + POWER_ON_W

local function makePowerControl(parent, name, title)
    local head = Instance.new("Frame")
    head.Name = name .. "Header"
    head.BackgroundTransparency = 1
    head.Position = UDim2.fromOffset(0, 0)
    head.Size = UDim2.new(1, 0, 0, 24)
    head.ZIndex = 8
    head.Parent = parent

    local titleLabel = label(head, {
        text = title,
        color = T.ice2,
        size = 9,
        font = FONT_BOLD,
        bold = true,
        pos = UDim2.fromOffset(0, 0),
        sz = UDim2.new(1, -(POWER_RIGHT_W + 8), 1, 0),
        truncate = true,
    })
    titleLabel.Name = "Title"
    titleLabel.ZIndex = 9

    local keyBtn = button(head, {
        text = "",
        sz = UDim2.fromOffset(POWER_KEY_W, 22),
        pos = UDim2.new(1, -(POWER_ON_W + POWER_GAP + POWER_KEY_W), 0, 1),
        color = T.surfaceAlt,
        strokeColor = T.stroke,
        textColor = T.ice2,
        textSize = 9,
        corner = 3,
        z = 9,
    })
    keyBtn.Name = "Keybind"
    keyBtn.Visible = isPC

    local powerBtn = button(head, {
        text = "OFF",
        sz = UDim2.fromOffset(isPC and POWER_ON_W or POWER_RIGHT_W, 22),
        pos = isPC and UDim2.new(1, -POWER_ON_W, 0, 1) or UDim2.new(1, -POWER_RIGHT_W, 0, 1),
        color = T.surfaceAlt,
        strokeColor = T.stroke,
        textColor = T.muted,
        textSize = 9,
        corner = 3,
        z = 9,
    })
    powerBtn.Name = "Power"

    local control = {
        head = head,
        keyBtn = keyBtn,
        powerBtn = powerBtn,
        titleLabel = titleLabel,
        enabled = false,
        listening = false,
        keyName = "",
    }

    local function stylePower()
        local on = control.enabled == true
        local fill = on and T.ice or T.surfaceAlt
        local textColor = on and T.ink or T.muted
        local edgeColor = on and T.ice or T.stroke
        powerBtn.Text = on and "ON" or "OFF"
        powerBtn:SetAttribute("BaseColor", fill)
        powerBtn:SetAttribute("BaseTextColor", textColor)
        powerBtn:SetAttribute("BaseStrokeColor", edgeColor)
        powerBtn.BackgroundColor3 = fill
        powerBtn.TextColor3 = textColor
        local edge = powerBtn:FindFirstChildOfClass("UIStroke")
        if edge then edge.Color = edgeColor end
    end

    local function styleKey()
        local listening = control.listening == true
        keyBtn.Text = listening and "press..." or tostring(control.keyName or "")
        local fill = listening and T.gold or T.surfaceAlt
        local textColor = listening and T.ink or T.ice2
        local edgeColor = listening and T.gold or T.stroke
        keyBtn:SetAttribute("BaseColor", fill)
        keyBtn:SetAttribute("BaseTextColor", textColor)
        keyBtn:SetAttribute("BaseStrokeColor", edgeColor)
        keyBtn.BackgroundColor3 = fill
        keyBtn.TextColor3 = textColor
        local edge = keyBtn:FindFirstChildOfClass("UIStroke")
        if edge then edge.Color = edgeColor end
    end

    function control.setEnabled(enabled)
        control.enabled = enabled == true
        stylePower()
    end

    function control.setListening(listening, keyName)
        control.listening = listening == true
        if keyName ~= nil then control.keyName = keyName end
        styleKey()
    end

    stylePower()
    styleKey()
    return control
end

local flyToggle = makePowerControl(flyCol, "Fly", "FLY")
local noclipToggle = makePowerControl(noclipCol, "Noclip", "NOCLIP")

local flyHint = label(flyCol, {
    text = "",
    color = T.muted,
    size = 8,
    font = FONT,
    pos = UDim2.fromOffset(0, 28),
    sz = UDim2.new(1, 0, 0, 14),
    truncate = true,
})
flyHint.ZIndex = 7

local flySpeedSlider
flySpeedSlider = makeSlider(flyCol, {
    name = "FlySpeedSlider",
    label = "fly speed",
    y = 44,
    min = 14,
    max = 350,
    default = 16,
    step = 1,
    integer = true,
    format = "%d",
    onChange = function(value)
        local floor = math.max(14, playerState.walkSpeed or 16)
        local finalValue = math.max(value, floor)
        if finalValue ~= value then
            flySpeedSlider.set(finalValue, true)
        end
        playerState.flySpeed = finalValue
        refreshFlyUI(false)
    end,
})
flySpeedSlider.row.Position = UDim2.fromOffset(0, 44)
flySpeedSlider.row.Size = UDim2.new(1, 0, 0, 34)

local flyNote = label(flyCol, {
    text = "WASD yo'nalish • Space / Shift balandlik",
    color = T.muted,
    size = 8,
    font = FONT,
    pos = UDim2.fromOffset(0, 80),
    sz = UDim2.new(1, 0, 0, 12),
    truncate = true,
})
flyNote.ZIndex = 7

local noclipHint = label(noclipCol, {
    text = "",
    color = T.muted,
    size = 8,
    font = FONT,
    pos = UDim2.fromOffset(0, 28),
    sz = UDim2.new(1, 0, 0, 30),
    wrap = true,
    y = Enum.TextYAlignment.Top,
})
noclipHint.ZIndex = 7

syncFlySpeedToWalk = function(walkSpeed)
    local currentFly = playerState.flySpeed or 16
    local targetFly = math.max(currentFly, walkSpeed or 16)
    if targetFly > currentFly then
        playerState.flySpeed = targetFly
        flySpeedSlider.set(targetFly, true)
    end
end

refreshNoclipUI = function()
    noclipToggle.setEnabled(playerState.noclip)
    noclipToggle.setListening(playerState.listening == "noclip", playerState.noclipKey.Name)
    noclipHint.Text = isPC
        and "keycap yoki ON/OFF • tez yoqish"
        or "ON/OFF orqali boshqariladi"
end

refreshFlyUI = function(animate)
    flyToggle.setEnabled(playerState.fly)
    flyToggle.setListening(playerState.listening == "fly", playerState.flyKey.Name)
    if playerState.pendingFly then
        flyHint.Text = "seat tayyorlanmoqda..."
        flyHint.TextColor3 = T.gold
    elseif playerState.fly then
        flyHint.Text = isPC and "WASD • Space / Shift" or "joystick + kamera"
        flyHint.TextColor3 = T.success
    else
        flyHint.Text = "uchish uchun ON • speed " .. tostring(math.floor((playerState.flySpeed or 16) + 0.5))
        flyHint.TextColor3 = T.muted
    end
    flyNote.Text = isPC
        and "WASD yo'nalish • Space / Shift balandlik"
        or "joystick harakat • kamera balandlik"
    refreshBoostSummary()
end

--------------------------------------------------------------------------------
-- PLAYERS card: multi-select player list (1-7), teleport / carry / spectate.
--------------------------------------------------------------------------------

local MAX_PLAYER_SELECTION = 7
local PLAYERS_H = 292
local refreshPlayerList

local playersGroup = playerCard("PLAYERS", PLAYER_CARD_ICONS.players, PLAYERS_H, "0/7 tanlov", function(open)
    if open then task.defer(refreshPlayerList) end
end, 3)

local playersSelectedLabel = label(playersGroup, {
    text = "tanlangan: yo'q • qatorga bosib tanlang",
    color = T.muted,
    size = 8,
    font = FONT,
    pos = UDim2.fromOffset(9, 36),
    sz = UDim2.new(1, -18, 0, 14),
    truncate = true,
})
playersSelectedLabel.ZIndex = 7

local playersList = Instance.new("ScrollingFrame")
playersList.Name = "PlayerList"
playersList.BackgroundTransparency = 1
playersList.BorderSizePixel = 0
playersList.Position = UDim2.fromOffset(9, 52)
playersList.Size = UDim2.new(1, -18, 0, 164)
playersList.CanvasSize = UDim2.new()
playersList.AutomaticCanvasSize = Enum.AutomaticSize.Y
playersList.ScrollBarThickness = 3
playersList.ScrollBarImageColor3 = T.ice
playersList.ScrollBarImageTransparency = 0.45
playersList.ScrollingDirection = Enum.ScrollingDirection.Y
playersList.ElasticBehavior = Enum.ElasticBehavior.WhenScrollable
playersList.ClipsDescendants = true
playersList.ZIndex = 7
playersList.Parent = playersGroup

local playersListPad = Instance.new("UIPadding")
playersListPad.PaddingRight = UDim.new(0, 8)
playersListPad.PaddingBottom = UDim.new(0, 4)
playersListPad.Parent = playersList

local playersListLayout = Instance.new("UIListLayout")
playersListLayout.Padding = UDim.new(0, 4)
playersListLayout.SortOrder = Enum.SortOrder.LayoutOrder
playersListLayout.Parent = playersList

local teleportButton = button(playersGroup, {
    text = "TELEPORT",
    sz = UDim2.new(1 / 3, -10, 0, 24),
    pos = UDim2.fromOffset(9, 224),
    color = T.surfaceAlt,
    strokeColor = T.stroke,
    textColor = T.muted,
    textSize = 9,
    corner = 3,
    z = 7,
})
teleportButton.ZIndex = 7

local carryButton = button(playersGroup, {
    text = "CARRY",
    sz = UDim2.new(1 / 3, -10, 0, 24),
    pos = UDim2.new(1 / 3, 5, 0, 224),
    color = T.surfaceAlt,
    strokeColor = T.stroke,
    textColor = T.muted,
    textSize = 9,
    corner = 3,
    z = 7,
})
carryButton.ZIndex = 7

local spectateButton = button(playersGroup, {
    text = "SPECTATE",
    sz = UDim2.new(1 / 3, -10, 0, 24),
    pos = UDim2.new(2 / 3, 1, 0, 224),
    color = T.surfaceAlt,
    strokeColor = T.stroke,
    textColor = T.muted,
    textSize = 9,
    corner = 3,
    z = 7,
})
spectateButton.ZIndex = 7

local playersHint = label(playersGroup, {
    text = "TELEPORT / SPECTATE — 1 ta tanlov • CARRY — 1-7 ta\nqatorni bosish = tanlash / bekor qilish",
    color = T.muted,
    size = 8,
    font = FONT,
    pos = UDim2.fromOffset(9, 256),
    sz = UDim2.new(1, -18, 0, 26),
    wrap = true,
    y = Enum.TextYAlignment.Top,
})
playersHint.ZIndex = 7

local selectedPlayers = {}
local teleportSelectedPlayer = nil -- first selected player (API compatibility)
local playerRows = {}
local teleportBusy = false
local friendCache = {}

local spectatingPlayer = nil
local spectateRenderConnection = nil
local spectateBound = false
local stopSpectate
local startSpectate

local function playerSelectionIndex(target)
    for i, p in ipairs(selectedPlayers) do
        if p == target then return i end
    end
    return nil
end

local function refreshPlayersActionButtons()
    local count = #selectedPlayers
    if count == 1 then
        styleFlowButton(teleportButton, T.ice, T.ink, T.ice)
    else
        styleFlowButton(teleportButton, T.surfaceAlt, T.muted, T.stroke)
    end
    if count >= 1 and count <= MAX_PLAYER_SELECTION then
        styleFlowButton(carryButton, T.surfaceAlt, T.gold, T.gold)
    else
        styleFlowButton(carryButton, T.surfaceAlt, T.muted, T.stroke)
    end
    if spectatingPlayer then
        spectateButton.Text = "STOP"
        styleFlowButton(spectateButton, T.ice, T.ink, T.ice)
    else
        spectateButton.Text = "SPECTATE"
        if count == 1 then
            styleFlowButton(spectateButton, T.surfaceAlt, T.ice2, T.ice)
        else
            styleFlowButton(spectateButton, T.surfaceAlt, T.muted, T.stroke)
        end
    end
end

local function refreshPlayerRowStyles()
    for _, entry in ipairs(playerRows) do
        local other = entry.player
        if entry.row and entry.row.Parent and other and other.Parent then
            local idx = playerSelectionIndex(other)
            local selected = idx ~= nil
            styleFlowRow(
                entry.row,
                selected and T.ice or T.surfaceAlt,
                selected and T.ink or T.text,
                selected and T.ink or T.muted,
                selected and T.ice or T.stroke
            )
            if entry.badge then
                entry.badge.BackgroundColor3 = selected and T.ink or T.surface
                entry.badge.BackgroundTransparency = selected and 0.86 or 0.0
            end
            if entry.badgeLabel then
                entry.badgeLabel.Text = selected and tostring(idx) or "+"
                entry.badgeLabel.TextColor3 = selected and T.ice or T.muted
            end
            if entry.friendBadge then
                entry.friendBadge.ImageColor3 = selected and T.ink or T.success
            end
        end
    end
end

local function selectionNamesText()
    local parts = {}
    for i, p in ipairs(selectedPlayers) do
        if p.Parent then
            parts[#parts + 1] = tostring(i) .. ". " .. (p.DisplayName or p.Name)
        end
    end
    return table.concat(parts, "  •  ")
end

local function syncPlayerSelection()
    local pruned = {}
    for _, p in ipairs(selectedPlayers) do
        if p and p.Parent and p ~= player then
            pruned[#pruned + 1] = p
        end
    end
    selectedPlayers = pruned
    teleportSelectedPlayer = selectedPlayers[1]
    if playersSelectedLabel then
        if #selectedPlayers == 0 then
            playersSelectedLabel.Text = "tanlangan: yo'q • qatorga bosib tanlang"
            playersSelectedLabel.TextColor3 = T.muted
        else
            playersSelectedLabel.Text = "tanlangan " .. tostring(#selectedPlayers) .. "/"
                .. tostring(MAX_PLAYER_SELECTION) .. ": " .. selectionNamesText()
            playersSelectedLabel.TextColor3 = #selectedPlayers == 1 and T.ice2 or T.gold
        end
    end
    setCardSummary(playersGroup, tostring(#selectedPlayers) .. "/" .. tostring(MAX_PLAYER_SELECTION) .. " tanlov")
    refreshPlayerRowStyles()
    refreshPlayersActionButtons()
end

local function setPlayerSelected(target, selected)
    if playerState.stopped then return false end
    if type(target) == "string" then
        target = Players:FindFirstChild(target)
    end
    if not target or target == player or not target.Parent then return false end
    local idx = playerSelectionIndex(target)
    if selected == nil then selected = idx == nil end
    if selected then
        if idx then return true end
        if #selectedPlayers >= MAX_PLAYER_SELECTION then
            log("Players: maksimal " .. MAX_PLAYER_SELECTION .. " ta tanlash mumkin", T.muted)
            return false
        end
        selectedPlayers[#selectedPlayers + 1] = target
    else
        if not idx then return true end
        table.remove(selectedPlayers, idx)
    end
    syncPlayerSelection()
    if spectatingPlayer and #selectedPlayers == 1 and selectedPlayers[1] ~= spectatingPlayer then
        startSpectate(selectedPlayers[1])
    end
    return true
end

-- Spectate: follow the selected player with the local camera. The camera is
-- re-asserted after the normal camera update every frame because the game's
-- own camera controllers (phone, vehicles, respawns) can overwrite
-- CameraSubject/CameraType. STOP restores the local humanoid.
local function updateSpectateUI()
    local active = spectatingPlayer ~= nil
    playerState.spectating = active
    playerState.spectatingName = spectatingPlayer and spectatingPlayer.Name or nil
    refreshPlayersActionButtons()
end

local function spectateStep()
    if not spectatingPlayer then return end
    if not spectatingPlayer.Parent then
        stopSpectate(true)
        return
    end
    local cam = workspace.CurrentCamera
    if not cam then return end
    local targetChar = spectatingPlayer.Character
    local targetHum = targetChar and targetChar:FindFirstChildOfClass("Humanoid")
    if targetHum then
        if cam.CameraSubject ~= targetHum then
            cam.CameraSubject = targetHum
        end
        if cam.CameraType ~= Enum.CameraType.Custom then
            cam.CameraType = Enum.CameraType.Custom
        end
    end
end

function stopSpectate(silent)
    local wasActive = spectatingPlayer ~= nil or spectateBound or spectateRenderConnection ~= nil
    spectatingPlayer = nil
    if spectateBound then
        pcall(function()
            RunService:UnbindFromRenderStep("ObdurateSpectateCamera")
        end)
        spectateBound = false
    end
    if spectateRenderConnection then
        spectateRenderConnection:Disconnect()
        spectateRenderConnection = nil
    end
    if wasActive then
        local cam = workspace.CurrentCamera
        if cam then
            local _, myHum = getCharacter()
            if myHum then
                cam.CameraSubject = myHum
                cam.CameraType = Enum.CameraType.Custom
            end
        end
        updateSpectateUI()
        if not silent then
            log("Spectate to'xtatildi", T.muted)
        end
    end
end

function startSpectate(target)
    if playerState.stopped then return false end
    target = target or selectedPlayers[1]
    if not target or not target.Parent then
        log("Spectate: playerni tanlang", T.danger)
        return false
    end
    if target == player then
        log("Spectate: o'zingizni kuzatib bo'lmaydi", T.danger)
        return false
    end
    local char = target.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not hum then
        log("Spectate: player hozir o'yinda emas", T.danger)
        return false
    end

    spectatingPlayer = target
    local cam = workspace.CurrentCamera
    if cam then
        cam.CameraSubject = hum
        cam.CameraType = Enum.CameraType.Custom
    end
    if not spectateBound and not spectateRenderConnection then
        local ok = pcall(function()
            RunService:BindToRenderStep(
                "ObdurateSpectateCamera",
                Enum.RenderPriority.Camera.Value + 1,
                spectateStep
            )
        end)
        if ok then
            spectateBound = true
        else
            spectateRenderConnection = RunService.RenderStepped:Connect(spectateStep)
        end
    end
    updateSpectateUI()
    log("Spectate: " .. (target.DisplayName or target.Name) .. " (@" .. target.Name .. ")", T.success)
    return true
end

-- Player:IsFriendsWith yields, so the badge starts hidden and appears after
-- the check. Cache the result briefly; the list is rebuilt on every selection.
local function refreshFriendBadge(other, badge)
    if not other or other == player then
        badge.Visible = false
        return
    end
    local cached = friendCache[other.UserId]
    if cached and os.clock() - cached.at < 60 then
        badge.Visible = cached.value
        return
    end
    task.spawn(function()
        local ok, result = pcall(function()
            return player:IsFriendsWith(other.UserId)
        end)
        local isFriend = ok and result == true
        friendCache[other.UserId] = { value = isFriend, at = os.clock() }
        if badge.Parent and other.Parent then
            badge.Visible = isFriend
        end
    end)
end

refreshPlayerList = function()
    if playerState.stopped then return end
    local savedScroll = playersList.CanvasPosition.Y
    for _, entry in ipairs(playerRows) do
        if entry.row then
            pcall(function() entry.row:Destroy() end)
        end
    end
    playerRows = {}

    local list = {}
    for _, other in ipairs(Players:GetPlayers()) do
        if other ~= player then
            table.insert(list, other)
        end
    end
    table.sort(list, function(a, b)
        return string.lower(a.DisplayName or a.Name) < string.lower(b.DisplayName or b.Name)
    end)

    if #list == 0 then
        local empty = label(playersList, {
            text = "boshqa player yo'q",
            color = T.muted,
            size = 8,
            font = FONT,
            pos = UDim2.fromOffset(4, 4),
            sz = UDim2.new(1, -8, 0, 18),
            truncate = true,
        })
        empty.Name = "EmptyPlayers"
        empty.LayoutOrder = 1
        empty.ZIndex = 8
        table.insert(playerRows, { row = empty })
    else
        for i, other in ipairs(list) do
            local row = button(playersList, {
                text = "",
                sz = UDim2.new(1, 0, 0, 34),
                pos = UDim2.new(),
                color = T.surfaceAlt,
                strokeColor = T.stroke,
                transparency = 0,
                corner = 3,
                z = 8,
            })
            row.Name = "Player_" .. other.Name
            row.LayoutOrder = i
            row.ZIndex = 8

            local avatar = Instance.new("ImageLabel")
            avatar.Name = "Avatar"
            avatar.BackgroundColor3 = T.bg0
            avatar.BackgroundTransparency = 0.15
            avatar.BorderSizePixel = 0
            avatar.Image = "rbxthumb://type=AvatarHeadShot&id="
                .. tostring(other.UserId)
                .. "&w=48&h=48"
            avatar.ImageColor3 = Color3.fromRGB(255, 255, 255)
            avatar.ScaleType = Enum.ScaleType.Crop
            avatar.Position = UDim2.fromOffset(5, 4)
            avatar.Size = UDim2.fromOffset(26, 26)
            avatar.ZIndex = 9
            avatar.Parent = row
            corner(avatar, 3)
            stroke(avatar, T.stroke, 1, 0.45)

            local nameLabel = label(row, {
                text = other.DisplayName or other.Name,
                color = T.text,
                size = 9,
                font = FONT_BOLD,
                bold = true,
                pos = UDim2.fromOffset(37, 2),
                sz = UDim2.new(1, -88, 0, 16),
                truncate = true,
            })
            nameLabel.Name = "NameLabel"
            nameLabel:SetAttribute("FlowRowRole", "name")
            nameLabel.ZIndex = 9

            local userLabel = label(row, {
                text = "@" .. other.Name,
                color = T.muted,
                size = 8,
                font = FONT,
                pos = UDim2.fromOffset(37, 17),
                sz = UDim2.new(1, -88, 0, 13),
                truncate = true,
            })
            userLabel.Name = "UserLabel"
            userLabel:SetAttribute("FlowRowRole", "sub")
            userLabel.ZIndex = 9

            local friendBadge = Instance.new("ImageLabel")
            friendBadge.Name = "FriendBadge"
            friendBadge.BackgroundTransparency = 1
            friendBadge.BorderSizePixel = 0
            friendBadge.Image = "rbxasset://textures/ui/PlayerList/FriendIcon.png"
            friendBadge.ImageColor3 = T.success
            friendBadge.ImageTransparency = 0
            friendBadge.ScaleType = Enum.ScaleType.Fit
            friendBadge.Position = UDim2.new(1, -44, 0, 9)
            friendBadge.Size = UDim2.fromOffset(16, 16)
            friendBadge.ZIndex = 9
            friendBadge.Visible = false
            friendBadge.Parent = row
            refreshFriendBadge(other, friendBadge)

            local badge = Instance.new("Frame")
            badge.Name = "SelectBadge"
            badge.BackgroundColor3 = T.surface
            badge.BackgroundTransparency = 0
            badge.BorderSizePixel = 0
            badge.Position = UDim2.new(1, -26, 0, 8)
            badge.Size = UDim2.fromOffset(18, 18)
            badge.ZIndex = 9
            badge.Parent = row
            corner(badge, 2)
            stroke(badge, T.stroke, 1, 0.3)

            local badgeLabel = label(badge, {
                text = "+",
                color = T.muted,
                size = 9,
                font = FONT_BOLD,
                bold = true,
                x = Enum.TextXAlignment.Center,
                pos = UDim2.fromScale(0, 0),
                sz = UDim2.fromScale(1, 1),
            })
            badgeLabel.Name = "BadgeLabel"
            badgeLabel.ZIndex = 10

            row.MouseButton1Click:Connect(function()
                setPlayerSelected(other, nil)
            end)

            table.insert(playerRows, {
                player = other,
                row = row,
                nameLabel = nameLabel,
                userLabel = userLabel,
                friendBadge = friendBadge,
                badge = badge,
                badgeLabel = badgeLabel,
            })
        end
    end

    syncPlayerSelection()
    task.defer(function()
        if playersList.Parent then
            playersList.CanvasPosition = Vector2.new(0, savedScroll)
        end
    end)
end

--------------------------------------------------------------------------------
-- AVATAR: server-confirmed whole-avatar apply, Headless/Korblox part tweaks,
-- 3D avatar library modal and local JSON save/load files.
--------------------------------------------------------------------------------

-- Part toggles: Headless Horseman head (head only) and Korblox Deathspeaker
-- right leg (right leg only). Each remembers the part value from before it was
-- enabled (persisted across hub reloads in getgenv) and puts that value back
-- when disabled.
local AVATAR_TWEAK_HEADLESS_ID = 15093053680
local AVATAR_TWEAK_KORBLOX_ID = 139607718

local avatarTweaks = getgenv().__ObdurateAvatarTweaks
if type(avatarTweaks) ~= "table" or avatarTweaks.userId ~= player.UserId then
    avatarTweaks = {
        userId = player.UserId,
        headless = { enabled = false, saved = nil },
        korblox = { enabled = false, saved = nil },
    }
    getgenv().__ObdurateAvatarTweaks = avatarTweaks
end
for _, kind in ipairs({ "headless", "korblox" }) do
    local entry = avatarTweaks[kind]
    if type(entry) ~= "table" then
        entry = { enabled = false, saved = nil }
        avatarTweaks[kind] = entry
    end
    entry.enabled = entry.enabled == true
    if type(entry.saved) ~= "number" then entry.saved = nil end
    if entry.enabled and entry.saved == nil then entry.enabled = false end
end

local avatarTweakDesired = { headless = nil, korblox = nil }

local function avatarTweakShown(kind)
    local desired = avatarTweakDesired[kind]
    if desired ~= nil then return desired == true end
    local st = avatarTweaks[kind]
    return st ~= nil and st.enabled == true
end

-- AVATAR COPY: copies a player's current avatar onto the local player through
-- Avalog's own UpdateAvatar packet
-- (Workspace.Avalog -> Shared.Zap.client). The game's own server callback
-- (SourceCode.Server.Avatar) applies the description to the real character
-- and patches the saved profile, so the copy is server-confirmed and
-- survives respawn. Success is reported only after our own server-applied
-- HumanoidDescription replicates back and matches the pushed data.
local avatarCopyBusy = false
local avatarCopyLastAt = 0

local function avatarCopyGetAvalog()
    local av = workspace:FindFirstChild("Avalog")
    local pkg = av and av:FindFirstChild("Avalog") and av.Avalog:FindFirstChild("Packages")
    if not pkg then return nil end
    local hdMod = pkg:FindFirstChild("HumanoidDescriber")
    local esMod = pkg:FindFirstChild("EnumSerDes")
    local avPkg = pkg:FindFirstChild("Avalog")
    local source = avPkg and avPkg:FindFirstChild("SourceCode")
    local shared = source and source:FindFirstChild("Shared")
    local zapFolder = shared and shared:FindFirstChild("Zap")
    local zapMod = zapFolder and zapFolder:FindFirstChild("client")
    if not (hdMod and esMod and zapMod) then return nil end
    local okHD, HD = pcall(require, hdMod)
    local okES, ES = pcall(require, esMod)
    local okZap, zap = pcall(require, zapMod)
    if not (okHD and okES and okZap) then return nil end
    if type(HD) ~= "function" or type(ES) ~= "table" or type(zap) ~= "table" then
        return nil
    end
    if type(ES.SerializeTree) ~= "function" or type(zap.UpdateAvatar) ~= "table"
        or type(zap.UpdateAvatar.Fire) ~= "function" then
        return nil
    end
    return HD, ES, zap
end

local function avatarCopyDataFromHumanoid(HD, hum)
    if not HD or not hum then return nil end
    local ok, data = pcall(function()
        local desc = hum:GetAppliedDescription()
        local describer = HD(desc)
        local result = describer:GetData()
        pcall(function() describer:Destroy() end)
        pcall(function() desc:Destroy() end)
        return result
    end)
    if ok and type(data) == "table" then return data end
    return nil
end

-- Whole-description signature (all body parts, clothing, scale, colors,
-- accessories, emotes, animations) used to verify that the server-applied
-- description matches what we pushed. Values are rounded so float roundtrips
-- through the description do not cause false mismatches; table keys are
-- sorted so accessory order does not matter.
local function avatarValueSig(v, depth)
    depth = depth or 0
    if depth > 12 then return "..." end
    local vt = typeof(v)
    if vt == "number" then
        if v ~= v then return "nan" end
        return string.format("%.4f", v)
    elseif vt == "Color3" then
        return string.format(
            "c:%d,%d,%d",
            math.floor(v.R * 255 + 0.5),
            math.floor(v.G * 255 + 0.5),
            math.floor(v.B * 255 + 0.5)
        )
    elseif vt == "Vector3" then
        return string.format("v:%.2f,%.2f,%.2f", v.X, v.Y, v.Z)
    elseif vt == "EnumItem" then
        return "e:" .. tostring(v.EnumType) .. "." .. tostring(v.Name)
    elseif vt == "table" then
        local keys = {}
        for k in pairs(v) do keys[#keys + 1] = k end
        table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
        local out = {}
        for _, k in ipairs(keys) do
            out[#out + 1] = tostring(k) .. "=" .. avatarValueSig(v[k], depth + 1)
        end
        return "{" .. table.concat(out, ";") .. "}"
    end
    return tostring(v)
end

local function avatarCopyNormalizedForServer(data)
    -- The server Avatar.ApplyData fills missing default shirt/pants ids
    -- before applying, so mirror that in the expected signature.
    local copy = table.clone(data)
    copy.Clothing = table.clone(data.Clothing or {})
    if copy.Clothing.Shirt == 0 then copy.Clothing.Shirt = 855777286 end
    if copy.Clothing.Pants == 0 then copy.Clothing.Pants = 855782781 end
    return copy
end

local function avatarCopySignature(data)
    if type(data) ~= "table" then return "" end
    return avatarValueSig(avatarCopyNormalizedForServer(data))
end

-- Push a HumanoidDescriber data table through Avalog's own server packet and
-- wait until the server-applied result replicates back on our own humanoid.
-- Returns true, or false plus "serialize" / "fire: ..." / "verify".
local function avatarPushData(HD, ES, zap, data)
    local expectedSig = avatarCopySignature(data)
    local okSend, payload = pcall(ES.SerializeTree, data)
    if not okSend or payload == nil then
        return false, "serialize"
    end
    local fired, fireErr = pcall(function()
        zap.UpdateAvatar.Fire(payload)
    end)
    if not fired then
        return false, "fire: " .. tostring(fireErr)
    end
    for _ = 1, 30 do
        task.wait(0.2)
        if playerState.stopped or not player.Parent then break end
        local myChar = player.Character
        local myHum = myChar and myChar:FindFirstChildOfClass("Humanoid")
        if myHum then
            local appliedData = avatarCopyDataFromHumanoid(HD, myHum)
            if appliedData and avatarCopySignature(appliedData) == expectedSig then
                return true
            end
        end
    end
    return false, "verify"
end

-- Local avatar files (executor filesystem API). Data contains Color3, Vector3
-- and EnumItem values that JSONEncode cannot serialize directly, so values are
-- wrapped in a small tagged JSON tree and rebuilt on load.
local AVATAR_SAVE_FOLDER = "Obdurate/avatars"

local avatarSaveStatus = nil
local avatarLastSaveAt = nil
local refreshAvatarTweakUI = nil
local refreshSavedAvatarList = nil
local avatarModal = nil
local avatarModalTab = "players"
local savedAvatarRowCount = 0

local function avatarStorageReady()
    return type(isfile) == "function" and type(readfile) == "function"
        and type(writefile) == "function" and type(isfolder) == "function"
        and type(makefolder) == "function" and type(listfiles) == "function"
        and type(delfile) == "function"
end

local function ensureAvatarFolder()
    if not avatarStorageReady() then return false end
    if not isfolder("Obdurate") then pcall(makefolder, "Obdurate") end
    if not isfolder(AVATAR_SAVE_FOLDER) then pcall(makefolder, AVATAR_SAVE_FOLDER) end
    return isfolder(AVATAR_SAVE_FOLDER)
end

local function avatarSafeName(name)
    return (tostring(name or "player"):gsub("[^%w_]", "_"))
end

local function avatarFileName(path)
    return (tostring(path):match("[^\\/]+$")) or tostring(path)
end

local function avatarMainPath()
    return AVATAR_SAVE_FOLDER .. "/main_" .. tostring(player.UserId)
        .. "_" .. avatarSafeName(player.Name) .. ".json"
end

local function avatarPlayerPath(target)
    return AVATAR_SAVE_FOLDER .. "/player_" .. tostring(target.UserId)
        .. "_" .. avatarSafeName(target.Name) .. ".json"
end

local function avatarEncodeValue(v, depth)
    depth = depth or 0
    if depth > 12 then return nil end
    local vt = typeof(v)
    if vt == "boolean" or vt == "string" then return v end
    if vt == "number" then
        if v ~= v or v == math.huge or v == -math.huge then return nil end
        return v
    end
    if vt == "Color3" then
        return { __ob = "Color3", r = v.R, g = v.G, b = v.B }
    end
    if vt == "Vector3" then
        return { __ob = "Vector3", x = v.X, y = v.Y, z = v.Z }
    end
    if vt == "EnumItem" then
        -- tostring(v.EnumType) is just "AccessoryType" on this executor, not
        -- "Enum.AccessoryType" - the old pattern match always failed here and
        -- silently dropped every EnumItem field (eg. accessory AccessoryType),
        -- which is why a saved/loaded avatar's accessories came back wrong.
        local ok, enumName = pcall(function()
            local s = tostring(v.EnumType)
            return s:match("^Enum%.(.+)$") or s
        end)
        if not ok or not enumName then return nil end
        return { __ob = "EnumItem", enum = enumName, name = v.Name }
    end
    if vt == "table" then
        local n = #v
        local isArray = true
        for k in pairs(v) do
            if type(k) ~= "number" or k < 1 or k > n or k % 1 ~= 0 then
                isArray = false
                break
            end
        end
        if isArray and n > 0 then
            local items = {}
            for i = 1, n do
                items[i] = avatarEncodeValue(v[i], depth + 1)
            end
            return { __ob = "array", v = items }
        end
        local out = {}
        local count = 0
        for k, val in pairs(v) do
            if type(k) == "string" or type(k) == "number" then
                local ev = avatarEncodeValue(val, depth + 1)
                if ev ~= nil then
                    out[tostring(k)] = ev
                    count += 1
                end
            end
        end
        if count == 0 then
            if next(v) == nil then
                return { __ob = "empty" }
            end
            return { __ob = "dict", v = {} }
        end
        if out.__ob ~= nil then
            return { __ob = "dict", v = out }
        end
        return out
    end
    return nil
end

local function avatarDecodeValue(v, depth)
    depth = depth or 0
    if depth > 24 or type(v) ~= "table" then return v end
    local tag = v.__ob
    if tag == "array" then
        local out = {}
        local src = type(v.v) == "table" and v.v or {}
        for i = 1, #src do
            out[i] = avatarDecodeValue(src[i], depth + 1)
        end
        return out
    elseif tag == "empty" then
        return {}
    elseif tag == "dict" then
        local out = {}
        if type(v.v) == "table" then
            for k, item in pairs(v.v) do
                out[k] = avatarDecodeValue(item, depth + 1)
            end
        end
        return out
    elseif tag == "Color3" then
        return Color3.new(tonumber(v.r) or 0, tonumber(v.g) or 0, tonumber(v.b) or 0)
    elseif tag == "Vector3" then
        return Vector3.new(tonumber(v.x) or 0, tonumber(v.y) or 0, tonumber(v.z) or 0)
    elseif tag == "EnumItem" then
        local ok, item = pcall(function()
            return Enum[tostring(v.enum)][tostring(v.name)]
        end)
        if ok and typeof(item) == "EnumItem" then return item end
        return nil
    end
    local out = {}
    for k, item in pairs(v) do
        if k ~= "__ob" then
            out[k] = avatarDecodeValue(item, depth + 1)
        end
    end
    return out
end

local function avatarWriteJson(path, payload)
    if not avatarStorageReady() then return false, "executor fayl API yo'q" end
    if not ensureAvatarFolder() then return false, "avatars papkasi yaratilmadi" end
    local okE, encoded = pcall(function() return HttpService:JSONEncode(payload) end)
    if not okE or type(encoded) ~= "string" then return false, "encode xatosi" end
    local okW, errW = pcall(writefile, path, encoded)
    if not okW then return false, tostring(errW) end
    return true
end

local function avatarReadRawPayload(path)
    if not avatarStorageReady() then return nil, "executor fayl API yo'q" end
    local okExists, exists = pcall(isfile, path)
    if not okExists or not exists then return nil, "fayl topilmadi" end
    local ok, raw = pcall(readfile, path)
    if not ok or type(raw) ~= "string" then return nil, "o'qib bo'lmadi" end
    local okJ, payload = pcall(function() return HttpService:JSONDecode(raw) end)
    if not okJ or type(payload) ~= "table" then return nil, "JSON buzilgan" end
    return payload
end

local function avatarReadFile(path)
    local payload, err = avatarReadRawPayload(path)
    if not payload then return nil, err end
    if type(payload.data) ~= "table" then return nil, "avatar ma'lumoti yo'q" end
    local data = avatarDecodeValue(payload.data)
    if type(data) ~= "table" or type(data.BodyParts) ~= "table" then
        return nil, "avatar ma'lumoti noto'g'ri"
    end
    payload.data = data
    return payload
end

local function avatarListFiles()
    if not avatarStorageReady() or not isfolder(AVATAR_SAVE_FOLDER) then return {} end
    local ok, files = pcall(listfiles, AVATAR_SAVE_FOLDER)
    if not ok or type(files) ~= "table" then return {} end
    local out = {}
    for _, path in ipairs(files) do
        if type(path) == "string" and string.sub(string.lower(path), -5) == ".json" then
            out[#out + 1] = path
        end
    end
    table.sort(out, function(a, b) return avatarFileName(a) < avatarFileName(b) end)
    return out
end

local function updateAvatarSaveStatus(overrideText, overrideColor)
    if not avatarSaveStatus or not avatarSaveStatus.Parent then return end
    if overrideText then
        avatarSaveStatus.Text = overrideText
        avatarSaveStatus.TextColor3 = overrideColor or T.muted
        return
    end
    local path = avatarMainPath()
    if avatarLastSaveAt and avatarStorageReady() and isfile(path) then
        avatarSaveStatus.Text = "auto-save: " .. os.date("%H:%M:%S", avatarLastSaveAt)
            .. " • " .. avatarFileName(path)
        avatarSaveStatus.TextColor3 = T.muted
    else
        avatarSaveStatus.Text = "auto-save: hali saqlanmagan • SELECT AVATAR"
        avatarSaveStatus.TextColor3 = T.muted
    end
end

-- Pick up the existing main file's timestamp on load (if there is one).
do
    local ok, payload = pcall(function()
        local raw = readfile and isfile and avatarStorageReady() and isfile(avatarMainPath())
        if not raw then return nil end
        return avatarReadRawPayload(avatarMainPath())
    end)
    if ok and type(payload) == "table" and type(payload.savedAt) == "number" then
        avatarLastSaveAt = payload.savedAt
    end
end

local function avatarSnapshotLocalData()
    local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
    if not hum then return nil end
    local HD = avatarCopyGetAvalog()
    if not HD then return nil end
    return avatarCopyDataFromHumanoid(HD, hum)
end

local function avatarWriteMainFile(data, reason)
    local encoded = avatarEncodeValue(data)
    if encoded == nil then return false, "encode xatosi" end
    local payload = {
        version = 1,
        kind = "main",
        savedAt = os.time(),
        savedAtText = os.date("%Y-%m-%d %H:%M:%S"),
        userId = player.UserId,
        username = player.Name,
        displayName = player.DisplayName,
        reason = tostring(reason or "manual"),
        data = encoded,
    }
    local path = avatarMainPath()
    local ok, err = avatarWriteJson(path, payload)
    if ok then
        avatarLastSaveAt = payload.savedAt
        updateAvatarSaveStatus()
        if avatarModal and avatarModal.Visible and avatarModalTab == "saved" and refreshSavedAvatarList then
            task.defer(refreshSavedAvatarList)
        end
    end
    return ok, err
end

-- Auto-save the main avatar file. Called after every successful avatar
-- mutation (copy / tweak / file load) and manual save.
local function avatarAutoSaveMain(fallbackData, reason)
    local data = avatarSnapshotLocalData() or fallbackData
    if type(data) ~= "table" then
        updateAvatarSaveStatus("auto-save: avatar ma'lumoti olinmadi", T.danger)
        return false
    end
    local ok, err = avatarWriteMainFile(data, reason)
    if ok then
        log("Avatar: auto-save • " .. avatarFileName(avatarMainPath()), T.success)
    else
        updateAvatarSaveStatus("auto-save xatosi: " .. tostring(err), T.danger)
        log("Avatar: auto-save xatosi — " .. tostring(err), T.danger)
    end
    return ok
end

local function saveAvatarOfPlayer(target)
    if playerState.stopped then return false end
    if type(target) == "string" then
        target = Players:FindFirstChild(target)
    end
    if not target or not target.Parent then
        log("Avatar: player topilmadi", T.danger)
        return false
    end
    if target == player then
        local ok, err = avatarWriteMainFile(avatarSnapshotLocalData(), "manual")
        if ok then
            log("Avatar: saqlandi • " .. avatarFileName(avatarMainPath()), T.success)
        else
            log("Avatar: saqlanmadi — " .. tostring(err), T.danger)
        end
        return ok
    end
    local hum = target.Character and target.Character:FindFirstChildOfClass("Humanoid")
    if not hum then
        log("Avatar: " .. (target.DisplayName or target.Name) .. " hozir o'yinda emas", T.danger)
        return false
    end
    local HD = avatarCopyGetAvalog()
    if not HD then
        log("Avatar: Avalog topilmadi", T.danger)
        return false
    end
    local data = avatarCopyDataFromHumanoid(HD, hum)
    if not data then
        log("Avatar: tavsifni o'qib bo'lmadi", T.danger)
        return false
    end
    local encoded = avatarEncodeValue(data)
    if encoded == nil then
        log("Avatar: ma'lumot tayyorlanmadi", T.danger)
        return false
    end
    local payload = {
        version = 1,
        kind = "player",
        savedAt = os.time(),
        savedAtText = os.date("%Y-%m-%d %H:%M:%S"),
        userId = target.UserId,
        username = target.Name,
        displayName = target.DisplayName,
        reason = "save_player",
        data = encoded,
    }
    local path = avatarPlayerPath(target)
    local ok, err = avatarWriteJson(path, payload)
    if ok then
        log("Avatar: @" .. target.Name .. " saqlandi • " .. avatarFileName(path), T.success)
        if avatarModal and avatarModal.Visible and avatarModalTab == "saved" and refreshSavedAvatarList then
            refreshSavedAvatarList()
        end
    else
        log("Avatar: saqlanmadi — " .. tostring(err), T.danger)
    end
    return ok
end

local function loadSavedAvatar(path)
    if playerState.stopped then return false end
    if avatarCopyBusy then
        log("Avatar: hozir amal bajarilmoqda...", T.muted)
        return false
    end
    local now = os.clock()
    if now - avatarCopyLastAt < 1 then
        log("Avatar: biroz kuting", T.muted)
        return false
    end
    local payload, err = avatarReadFile(path)
    if not payload then
        log("Avatar: " .. tostring(err or "fayl o'qilmadi"), T.danger)
        return false
    end
    local data = payload.data
    local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
    if not hum then
        log("Avatar: character topilmadi", T.danger)
        return false
    end
    local HD, ES, zap = avatarCopyGetAvalog()
    if not HD then
        log("Avatar: Avalog topilmadi", T.danger)
        return false
    end

    avatarCopyBusy = true
    avatarCopyLastAt = now
    local ok, pushErr = avatarPushData(HD, ES, zap, data)
    avatarCopyBusy = false
    if playerState.stopped then return false end
    if ok then
        -- A whole-avatar apply replaces the parts, so the two part toggles no
        -- longer own anything; return them to OFF without a restore packet.
        avatarTweaks.headless.enabled = false
        avatarTweaks.headless.saved = nil
        avatarTweaks.korblox.enabled = false
        avatarTweaks.korblox.saved = nil
        if refreshAvatarTweakUI then refreshAvatarTweakUI() end
        log("Avatar: yuklandi • " .. tostring(payload.displayName or payload.username or "?")
            .. " (@" .. tostring(payload.username or "?") .. ")", T.success)
        avatarAutoSaveMain(data, "load")
        return true
    end
    if pushErr == "serialize" then
        log("Avatar: ma'lumot tayyorlanmadi", T.danger)
    elseif type(pushErr) == "string" and string.sub(pushErr, 1, 5) == "fire:" then
        log("Avatar: yuborishda xatolik — " .. tostring(pushErr), T.danger)
    else
        log("Avatar: server tasdig'i kelmadi", T.danger)
    end
    return false
end

local function copyAvatarFrom(target)
    if playerState.stopped then return false end
    target = target or selectedPlayers[1]
    if type(target) == "string" then
        target = Players:FindFirstChild(target)
    end
    if not target or not target.Parent then
        log("Avatar: playerni tanlang", T.danger)
        return false
    end
    if target == player then
        log("Avatar: boshqa playerni tanlang", T.danger)
        return false
    end
    if avatarCopyBusy then
        log("Avatar: hozir ko'chirilmoqda...", T.muted)
        return false
    end
    local now = os.clock()
    if now - avatarCopyLastAt < 1 then
        log("Avatar: biroz kuting", T.muted)
        return false
    end

    local targetHum = target.Character and target.Character:FindFirstChildOfClass("Humanoid")
    if not targetHum then
        log("Avatar: player hozir o'yinda emas", T.danger)
        return false
    end

    local HD, ES, zap = avatarCopyGetAvalog()
    if not HD then
        log("Avatar: Avalog topilmadi", T.danger)
        return false
    end

    local targetData = avatarCopyDataFromHumanoid(HD, targetHum)
    if not targetData then
        log("Avatar: player tavsifini o'qib bo'lmadi", T.danger)
        return false
    end

    avatarCopyBusy = true
    avatarCopyLastAt = now
    local displayName = target.DisplayName or target.Name
    local ok, err = avatarPushData(HD, ES, zap, targetData)
    avatarCopyBusy = false
    if playerState.stopped then return false end
    if ok then
        avatarTweaks.headless.enabled = false
        avatarTweaks.headless.saved = nil
        avatarTweaks.korblox.enabled = false
        avatarTweaks.korblox.saved = nil
        if refreshAvatarTweakUI then refreshAvatarTweakUI() end
        log("Avatar: " .. displayName .. " (@" .. target.Name .. ") • server tasdiqladi", T.success)
        avatarAutoSaveMain(targetData, "copy")
        return true
    end
    if err == "serialize" then
        log("Avatar: ma'lumot tayyorlanmadi", T.danger)
    elseif type(err) == "string" and string.sub(err, 1, 5) == "fire:" then
        log("Avatar: yuborishda xatolik — " .. tostring(err), T.danger)
    else
        log("Avatar: server tasdig'i kelmadi", T.danger)
    end
    return false
end

--------------------------------------------------------------------------------
-- AVATAR card
--------------------------------------------------------------------------------

local AVATAR_H = 172
local avatarGroup = playerCard("AVATAR", PLAYER_CARD_ICONS.avatar, AVATAR_H, "H:OFF • K:OFF", nil, 4)

local function makeAvatarTile(parent, name, title, pos, size)
    local tile = button(parent, {
        text = "",
        sz = size,
        pos = pos,
        color = T.surfaceAlt,
        strokeColor = T.stroke,
        textColor = T.ice2,
        textSize = 9,
        corner = 3,
        z = 7,
        kind = "secondary",
    })
    tile.Name = name

    local titleLabel = label(tile, {
        text = title,
        color = T.ice2,
        size = 9,
        font = FONT_BOLD,
        bold = true,
        pos = UDim2.fromOffset(10, 0),
        sz = UDim2.new(1, -62, 1, 0),
        truncate = true,
    })
    titleLabel.Name = "TileTitle"
    titleLabel.ZIndex = 8

    local stateLabel = label(tile, {
        text = "OFF",
        color = T.muted,
        size = 9,
        font = FONT_BOLD,
        bold = true,
        x = Enum.TextXAlignment.Right,
        pos = UDim2.new(1, -50, 0, 0),
        sz = UDim2.fromOffset(42, 32),
        truncate = true,
    })
    stateLabel.Name = "TileState"
    stateLabel.ZIndex = 8

    return tile, titleLabel, stateLabel
end

local headlessTile, headlessTitle, headlessState = makeAvatarTile(
    avatarGroup,
    "HeadlessToggle",
    "HEADLESS",
    UDim2.fromOffset(9, 38),
    UDim2.new(0.5, -13, 0, 32)
)
local korbloxTile, korbloxTitle, korbloxState = makeAvatarTile(
    avatarGroup,
    "KorbloxToggle",
    "KORBLOX",
    UDim2.new(0.5, 4, 0, 38),
    UDim2.new(0.5, -13, 0, 32)
)

local selectAvatarBtn = button(avatarGroup, {
    text = "SELECT AVATAR",
    sz = UDim2.new(1, -18, 0, 30),
    pos = UDim2.fromOffset(9, 80),
    color = T.ice,
    textColor = T.ink,
    strokeColor = T.ice,
    textSize = 10,
    corner = 3,
    kind = "primary",
    z = 7,
})
selectAvatarBtn.Name = "SelectAvatarButton"
selectAvatarBtn.ZIndex = 7

local avatarCardHint = label(avatarGroup, {
    text = "3D avatar tanlash • boshqa playerlarni saqlash / yuklash",
    color = T.muted,
    size = 8,
    font = FONT,
    pos = UDim2.fromOffset(9, 116),
    sz = UDim2.new(1, -18, 0, 24),
    wrap = true,
    y = Enum.TextYAlignment.Top,
})
avatarCardHint.ZIndex = 7

avatarSaveStatus = label(avatarGroup, {
    text = "auto-save: hali saqlanmagan • SELECT AVATAR",
    color = T.muted,
    size = 8,
    font = FONT,
    pos = UDim2.fromOffset(9, 144),
    sz = UDim2.new(1, -18, 0, 14),
    truncate = true,
})
avatarSaveStatus.Name = "AvatarSaveStatus"
avatarSaveStatus.ZIndex = 7
updateAvatarSaveStatus()

local function styleAvatarTile(tile, titleLabel, stateLabel, enabled, pending)
    local fill = enabled and T.ice or T.surfaceAlt
    local textColor = enabled and T.ink or T.ice2
    local edgeColor = enabled and T.ice or T.stroke
    local stateText, stateColor
    if enabled then
        stateText = pending and "ON..." or "ON"
        stateColor = T.ink
    else
        stateText = pending and "OFF..." or "OFF"
        stateColor = pending and T.gold or T.muted
    end
    tile:SetAttribute("BaseColor", fill)
    tile:SetAttribute("BaseTextColor", textColor)
    tile:SetAttribute("BaseStrokeColor", edgeColor)
    tile.BackgroundColor3 = fill
    tile.TextColor3 = textColor
    if titleLabel then titleLabel.TextColor3 = textColor end
    if stateLabel then
        stateLabel.Text = stateText
        stateLabel.TextColor3 = stateColor
    end
    local edge = tile:FindFirstChildOfClass("UIStroke")
    if edge then
        edge.Color = edgeColor
        edge.Transparency = enabled and 0.05 or 0.3
    end
end

refreshAvatarTweakUI = function()
    styleAvatarTile(
        headlessTile, headlessTitle, headlessState,
        avatarTweakShown("headless"), avatarTweakDesired.headless ~= nil
    )
    styleAvatarTile(
        korbloxTile, korbloxTitle, korbloxState,
        avatarTweakShown("korblox"), avatarTweakDesired.korblox ~= nil
    )
    setCardSummary(
        avatarGroup,
        (avatarTweakShown("headless") and "H:ON" or "H:OFF")
            .. " • " .. (avatarTweakShown("korblox") and "K:ON" or "K:OFF")
    )
end
refreshAvatarTweakUI()

local function setAvatarTweak(kind, enabled)
    if playerState.stopped then return false end
    local state = avatarTweaks[kind]
    if type(state) ~= "table" then return false end
    local cfg
    if kind == "headless" then
        cfg = { title = "Headless", part = "Head", id = AVATAR_TWEAK_HEADLESS_ID }
    elseif kind == "korblox" then
        cfg = { title = "Korblox", part = "RightLeg", id = AVATAR_TWEAK_KORBLOX_ID }
    else
        return false
    end
    if avatarTweakDesired[kind] ~= nil then
        log(cfg.title .. ": amal bajarilmoqda, kuting...", T.muted)
        return false
    end
    if enabled == nil then enabled = not avatarTweakShown(kind) end
    enabled = enabled == true
    if enabled == state.enabled then
        refreshAvatarTweakUI()
        return true
    end
    if avatarCopyBusy then
        log("Avatar: amal bajarilmoqda, kuting...", T.muted)
        return false
    end
    local now = os.clock()
    if now - avatarCopyLastAt < 1 then
        log("Avatar: biroz kuting", T.muted)
        return false
    end

    local myHum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
    if not myHum then
        log(cfg.title .. ": character topilmadi", T.danger)
        return false
    end
    local HD, ES, zap = avatarCopyGetAvalog()
    if not HD then
        log("Avatar: Avalog topilmadi", T.danger)
        return false
    end
    local currentData = avatarCopyDataFromHumanoid(HD, myHum)
    if not currentData or type(currentData.BodyParts) ~= "table" then
        log("Avatar: tavsifni o'qib bo'lmadi", T.danger)
        return false
    end

    local previousValue = currentData.BodyParts[cfg.part]
    local newValue
    if enabled then
        newValue = cfg.id
    else
        newValue = state.saved
        if newValue == nil then
            state.enabled = false
            refreshAvatarTweakUI()
            return true
        end
    end

    -- Change only the one body part; every other field is sent back as-is.
    local newData = table.clone(currentData)
    newData.BodyParts = table.clone(currentData.BodyParts)
    newData.BodyParts[cfg.part] = newValue

    -- Optimistic UI: show the requested state immediately, before the server
    -- round-trip yields, then keep it or revert once the push resolves.
    avatarTweakDesired[kind] = enabled
    avatarCopyBusy = true
    avatarCopyLastAt = now
    refreshAvatarTweakUI()
    local ok, err = avatarPushData(HD, ES, zap, newData)
    avatarCopyBusy = false
    avatarTweakDesired[kind] = nil
    if playerState.stopped then return false end
    if ok then
        if enabled then
            state.saved = previousValue
            state.enabled = true
            log(cfg.title .. " yoqildi • oldingi qiymat eslab qolindi", T.success)
        else
            state.enabled = false
            state.saved = nil
            log(cfg.title .. " o'chirildi • oldingi holat qaytarildi", T.success)
        end
        refreshAvatarTweakUI()
        avatarAutoSaveMain(newData, kind .. (enabled and "_on" or "_off"))
        return true
    end
    refreshAvatarTweakUI()
    if err == "serialize" then
        log(cfg.title .. ": ma'lumot tayyorlanmadi", T.danger)
    elseif type(err) == "string" and string.sub(err, 1, 5) == "fire:" then
        log(cfg.title .. ": yuborishda xatolik — " .. tostring(err), T.danger)
    else
        log(cfg.title .. ": server tasdig'i kelmadi", T.danger)
    end
    return false
end

--------------------------------------------------------------------------------
-- Avatar library modal: 3D previews of every server player + saved files.
--------------------------------------------------------------------------------

-- Only these five names are used outside this section (by the public playerTools
-- table and refresh() below); forward-declaring them here lets everything else in
-- this big, widget-heavy section live in its own scope and free its registers.
local buildAvatarPlayerRows, closeAvatarModal, openAvatarModal, getAvatarModalState, layoutAvatarModal
do

local avatarPlayerRows = {}
local avatarSpinConnection = nil

local avatarBlocker = Instance.new("TextButton")
avatarBlocker.Name = "AvatarBlocker"
avatarBlocker.Text = ""
avatarBlocker.AutoButtonColor = false
avatarBlocker.BackgroundColor3 = T.bg0
avatarBlocker.BackgroundTransparency = 0.42
avatarBlocker.BorderSizePixel = 0
avatarBlocker.Size = UDim2.fromScale(1, 1)
avatarBlocker.Position = UDim2.fromScale(0, 0)
avatarBlocker.Active = true
avatarBlocker.Visible = false
avatarBlocker.ZIndex = 890
avatarBlocker.Parent = gui

avatarModal = Instance.new("Frame")
avatarModal.Name = "AvatarModal"
avatarModal.AnchorPoint = Vector2.new(0.5, 0.5)
avatarModal.Position = UDim2.fromScale(0.5, 0.5)
avatarModal.Size = UDim2.fromOffset(640, 460)
avatarModal.BackgroundColor3 = T.bg1
avatarModal.BackgroundTransparency = 0
avatarModal.BorderSizePixel = 0
avatarModal.ClipsDescendants = true
avatarModal.Active = true
avatarModal.Visible = false
avatarModal.ZIndex = 900
avatarModal.Parent = gui
corner(avatarModal, 3)
stroke(avatarModal, T.ice, 1, 0.55)

local modalHeader = Instance.new("Frame")
modalHeader.Name = "Header"
modalHeader.Position = UDim2.fromOffset(1, 1)
modalHeader.Size = UDim2.new(1, -2, 0, 44)
modalHeader.BackgroundColor3 = T.surfaceAlt
modalHeader.BackgroundTransparency = 0
modalHeader.BorderSizePixel = 0
modalHeader.ZIndex = 901
modalHeader.Parent = avatarModal
corner(modalHeader, 2)

local modalTitle = label(modalHeader, {
    text = "AVATAR LIBRARY",
    color = T.ice2,
    size = 12,
    font = FONT_BOLD,
    bold = true,
    pos = UDim2.fromOffset(14, 6),
    sz = UDim2.new(1, -70, 0, 16),
    truncate = true,
})
modalTitle.Name = "Title"
modalTitle.ZIndex = 902

local modalSubtitle = label(modalHeader, {
    text = "3D preview • server playerlari • saqlangan fayllar",
    color = T.muted,
    size = 8,
    font = FONT,
    pos = UDim2.fromOffset(14, 24),
    sz = UDim2.new(1, -70, 0, 12),
    truncate = true,
})
modalSubtitle.Name = "Subtitle"
modalSubtitle.ZIndex = 902

local closeModalBtn = button(modalHeader, {
    text = "X",
    sz = UDim2.fromOffset(26, 26),
    pos = UDim2.new(1, -34, 0, 9),
    color = T.surfaceAlt,
    strokeColor = T.stroke,
    textColor = T.ice2,
    textSize = 10,
    corner = 3,
    z = 902,
    kind = "icon",
})
closeModalBtn.Name = "CloseModal"
closeModalBtn.ZIndex = 902

local avatarTabPlayers = button(avatarModal, {
    text = "SERVER PLAYERS",
    sz = UDim2.fromOffset(132, 26),
    pos = UDim2.fromOffset(12, 52),
    color = T.ice,
    strokeColor = T.ice,
    textColor = T.ink,
    textSize = 8,
    corner = 3,
    z = 902,
})
avatarTabPlayers.Name = "PlayersTab"

local avatarTabSaved = button(avatarModal, {
    text = "SAVED FILES",
    sz = UDim2.fromOffset(112, 26),
    pos = UDim2.fromOffset(150, 52),
    color = T.surfaceAlt,
    strokeColor = T.stroke,
    textColor = T.muted,
    textSize = 8,
    corner = 3,
    z = 902,
})
avatarTabSaved.Name = "SavedTab"

local avatarTabInfo = label(avatarModal, {
    text = "",
    color = T.muted,
    size = 8,
    font = FONT,
    x = Enum.TextXAlignment.Right,
    pos = UDim2.fromOffset(268, 52),
    sz = UDim2.new(1, -280, 0, 26),
    truncate = true,
})
avatarTabInfo.Name = "TabInfo"
avatarTabInfo.ZIndex = 902

local function makeModalScroll(name)
    local scroll = Instance.new("ScrollingFrame")
    scroll.Name = name
    scroll.BackgroundTransparency = 1
    scroll.BorderSizePixel = 0
    scroll.Position = UDim2.fromOffset(12, 88)
    scroll.Size = UDim2.new(1, -24, 1, -134)
    scroll.CanvasSize = UDim2.new()
    scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
    scroll.ScrollBarThickness = 4
    scroll.ScrollBarImageColor3 = T.ice
    scroll.ScrollBarImageTransparency = 0.2
    scroll.ScrollingDirection = Enum.ScrollingDirection.Y
    scroll.ElasticBehavior = Enum.ElasticBehavior.WhenScrollable
    scroll.ClipsDescendants = true
    scroll.ZIndex = 902
    scroll.Parent = avatarModal
    local padding = Instance.new("UIPadding")
    padding.PaddingRight = UDim.new(0, 6)
    padding.PaddingBottom = UDim.new(0, 8)
    padding.Parent = scroll
    return scroll
end

local avatarPlayersScroll = makeModalScroll("PlayersScroll")
local avatarPlayersGrid = Instance.new("UIGridLayout")
avatarPlayersGrid.CellSize = UDim2.new(0.5, -5, 0, 132)
avatarPlayersGrid.CellPadding = UDim2.new(0, 10, 0, 10)
avatarPlayersGrid.SortOrder = Enum.SortOrder.LayoutOrder
avatarPlayersGrid.HorizontalAlignment = Enum.HorizontalAlignment.Left
avatarPlayersGrid.VerticalAlignment = Enum.VerticalAlignment.Top
avatarPlayersGrid.Parent = avatarPlayersScroll

local avatarSavedScroll = makeModalScroll("SavedScroll")
avatarSavedScroll.Visible = false
local avatarSavedLayout = Instance.new("UIListLayout")
avatarSavedLayout.Padding = UDim.new(0, 6)
avatarSavedLayout.SortOrder = Enum.SortOrder.LayoutOrder
avatarSavedLayout.Parent = avatarSavedScroll

local modalFooter = Instance.new("Frame")
modalFooter.Name = "Footer"
modalFooter.Position = UDim2.new(0, 1, 1, -35)
modalFooter.Size = UDim2.new(1, -2, 0, 34)
modalFooter.BackgroundColor3 = T.surfaceAlt
modalFooter.BackgroundTransparency = 0
modalFooter.BorderSizePixel = 0
modalFooter.ZIndex = 901
modalFooter.Parent = avatarModal
corner(modalFooter, 2)

local avatarModalStatus = label(modalFooter, {
    text = "player tanlang → APPLY • SAVE bilan faylga saqlang",
    color = T.muted,
    size = 8,
    font = FONT,
    pos = UDim2.fromOffset(12, 0),
    sz = UDim2.new(1, -24, 1, 0),
    truncate = true,
})
avatarModalStatus.Name = "Status"
avatarModalStatus.ZIndex = 902

local function setAvatarModalStatus(text, color)
    if not avatarModalStatus then return end
    avatarModalStatus.Text = tostring(text or "")
    avatarModalStatus.TextColor3 = color or T.muted
end

local function styleModalTab(btn, active)
    styleFlowButton(
        btn,
        active and T.ice or T.surfaceAlt,
        active and T.ink or T.muted,
        active and T.ice or T.stroke
    )
end

local function stripCharacterClone(clone)
    local remove = {}
    for _, d in ipairs(clone:GetDescendants()) do
        if d:IsA("BasePart") then
            d.Anchored = true
            d.CanCollide = false
            d.CanQuery = false
            d.CanTouch = false
        elseif d:IsA("LuaSourceContainer") or d:IsA("Tool") or d:IsA("ForceField")
            or d:IsA("Humanoid") then
            remove[#remove + 1] = d
        end
    end
    for _, d in ipairs(remove) do
        pcall(function() d:Destroy() end)
    end
end

local function makeAvatarPreview(parent, character, slot)
    local viewport = Instance.new("ViewportFrame")
    viewport.Name = "Preview"
    viewport.BackgroundColor3 = T.bg0
    viewport.BackgroundTransparency = 0
    viewport.BorderSizePixel = 0
    viewport.Position = UDim2.fromOffset(8, 9)
    viewport.Size = UDim2.fromOffset(92, 114)
    viewport.Ambient = Color3.fromRGB(150, 154, 164)
    viewport.LightColor = Color3.fromRGB(255, 255, 255)
    viewport.LightDirection = Vector3.new(-0.45, -1, -0.65)
    viewport.ZIndex = 903
    viewport.Parent = parent
    corner(viewport, 2)
    stroke(viewport, T.stroke, 1, 0.2)

    if not character then return viewport, nil, 0 end
    local okClone, clone = pcall(function() return character:Clone() end)
    if not okClone or not clone then return viewport, nil, 0 end
    stripCharacterClone(clone)
    local world = Instance.new("WorldModel")
    world.Parent = viewport
    clone.Parent = world
    pcall(function() clone:PivotTo(CFrame.new(0, 0, 0)) end)

    local boxSize = Vector3.new(4, 5.5, 2)
    local boxCenter = Vector3.new(0, 0, 0)
    local okBox, cf, size = pcall(function() return clone:GetBoundingBox() end)
    if okBox and cf and size then
        boxCenter = cf.Position
        boxSize = size
    end

    local fov = 32
    local halfV = math.tan(math.rad(fov * 0.5))
    local aspect = 92 / 114
    local halfH = math.max(boxSize.Y * 0.5, 0.8)
    local halfW = math.max(boxSize.X * 0.5, boxSize.Z * 0.5, 0.6)
    local dist = math.max(halfH / halfV, halfW / (halfV * aspect)) * 1.16
    dist = math.clamp(dist, 5, 60)
    local cam = Instance.new("Camera")
    cam.Name = "PreviewCamera"
    cam.FieldOfView = fov
    local lookTarget = boxCenter + Vector3.new(0, boxSize.Y * 0.02, 0)
    local dir = Vector3.new(0.42, 0.10, 1).Unit
    cam.CFrame = CFrame.lookAt(lookTarget + dir * dist, lookTarget)
    cam.Parent = viewport
    viewport.CurrentCamera = cam

    local baseSpin = math.pi + 0.28 + (((slot or 1) % 5) - 2) * 0.22
    pcall(function()
        clone:PivotTo(CFrame.new(0, 0, 0) * CFrame.Angles(0, baseSpin, 0))
    end)
    viewport.Visible = false
    return viewport, clone, baseSpin
end

local function updateAvatarPreviewVisibility()
    if not avatarModal or not avatarModal.Visible or avatarModalTab ~= "players" then return end
    local top = avatarPlayersScroll.AbsolutePosition.Y
    local height = avatarPlayersScroll.AbsoluteSize.Y
    local scrollY = avatarPlayersScroll.CanvasPosition.Y
    local viewTop = scrollY - 200
    local viewBottom = scrollY + height + 200
    for _, entry in ipairs(avatarPlayerRows) do
        local card = entry.card
        if card and card.Parent and entry.viewport then
            local rowTop = (card.AbsolutePosition.Y - top) + scrollY
            local visible = rowTop + card.AbsoluteSize.Y >= viewTop and rowTop <= viewBottom
            entry.viewport.Visible = visible
        end
    end
end

local function updateAvatarPreviewSpin()
    if not avatarModal or not avatarModal.Visible or avatarModalTab ~= "players" then return end
    local now = os.clock()
    for _, entry in ipairs(avatarPlayerRows) do
        if entry.model and entry.model.Parent and entry.viewport and entry.viewport.Visible then
            local spin = (entry.baseSpin or math.pi) + now * 0.42
            pcall(function()
                entry.model:PivotTo(CFrame.new(0, 0, 0) * CFrame.Angles(0, spin, 0))
            end)
        end
    end
end

buildAvatarPlayerRows = function()
    avatarPlayerRows = {}
    for _, child in ipairs(avatarPlayersScroll:GetChildren()) do
        if child:IsA("GuiObject") then child:Destroy() end
    end
    local HD = avatarCopyGetAvalog()
    local list = {}
    for _, p in ipairs(Players:GetPlayers()) do
        list[#list + 1] = p
    end
    table.sort(list, function(a, b)
        if a == player then return true end
        if b == player then return false end
        return string.lower(a.DisplayName or a.Name) < string.lower(b.DisplayName or b.Name)
    end)

    for i, other in ipairs(list) do
        local isSelf = other == player
        local hum = other.Character and other.Character:FindFirstChildOfClass("Humanoid")
        local data = (HD and hum) and avatarCopyDataFromHumanoid(HD, hum) or nil

        local card = Instance.new("Frame")
        card.Name = "Avatar_" .. other.Name
        card.BackgroundColor3 = T.surface
        card.BackgroundTransparency = 0
        card.BorderSizePixel = 0
        card.ZIndex = 902
        card.LayoutOrder = i
        card.Parent = avatarPlayersScroll
        corner(card, 2)
        stroke(card, isSelf and T.ice or T.stroke, 1, isSelf and 0.25 or 0.15)

        local viewport, model, baseSpin = makeAvatarPreview(card, other.Character, i)

        local displayName = label(card, {
            text = other.DisplayName or other.Name,
            color = isSelf and T.ice or T.ice2,
            size = 11,
            font = FONT_BOLD,
            bold = true,
            pos = UDim2.fromOffset(108, 11),
            sz = UDim2.new(1, -118, 0, 16),
            truncate = true,
        })
        displayName.Name = "DisplayName"
        displayName.ZIndex = 903

        local userName = label(card, {
            text = "@" .. other.Name,
            color = T.muted,
            size = 8,
            font = FONT,
            pos = UDim2.fromOffset(108, 29),
            sz = UDim2.new(1, -118, 0, 12),
            truncate = true,
        })
        userName.Name = "UserName"
        userName.ZIndex = 903

        local tags = {}
        if isSelf then tags[#tags + 1] = "SIZ" end
        if data then
            local accCount = type(data.Accessories) == "table" and #data.Accessories or 0
            tags[#tags + 1] = "acc " .. tostring(accCount)
            local parts = data.BodyParts or {}
            local extra = {}
            if parts.Head == AVATAR_TWEAK_HEADLESS_ID then extra[#extra + 1] = "headless" end
            if parts.RightLeg == AVATAR_TWEAK_KORBLOX_ID then extra[#extra + 1] = "korblox" end
            if #extra > 0 then tags[#tags + 1] = table.concat(extra, "+") end
        else
            tags[#tags + 1] = hum and "tavsif o'qilmadi" or "o'yinda emas"
        end
        local meta = label(card, {
            text = table.concat(tags, " • "),
            color = isSelf and T.success or T.muted,
            size = 8,
            font = FONT,
            pos = UDim2.fromOffset(108, 45),
            sz = UDim2.new(1, -118, 0, 14),
            truncate = true,
        })
        meta.Name = "Meta"
        meta.ZIndex = 903

        if isSelf then
            local saveBtn = button(card, {
                text = "SAVE TO FILE",
                sz = UDim2.new(1, -116, 0, 26),
                pos = UDim2.fromOffset(108, 96),
                color = T.surfaceAlt,
                strokeColor = T.stroke,
                textColor = T.ice2,
                textSize = 9,
                corner = 3,
                z = 904,
            })
            saveBtn.Name = "SaveBtn"
            saveBtn.ZIndex = 904
            saveBtn.MouseButton1Click:Connect(function()
                task.spawn(function()
                    local ok = saveAvatarOfPlayer(other)
                    setAvatarModalStatus(
                        ok and ("saqlandi: " .. avatarFileName(avatarMainPath()))
                            or "saqlanmadi — log'ga qarang",
                        ok and T.success or T.danger
                    )
                end)
            end)
        else
            local applyBtn = button(card, {
                text = "APPLY",
                sz = UDim2.new(0.5, -61, 0, 26),
                pos = UDim2.fromOffset(108, 96),
                color = T.ice,
                strokeColor = T.ice,
                textColor = T.ink,
                textSize = 9,
                corner = 3,
                z = 904,
                kind = "primary",
            })
            applyBtn.Name = "ApplyBtn"
            applyBtn.ZIndex = 904

            local saveBtn = button(card, {
                text = "SAVE",
                sz = UDim2.new(0.5, -61, 0, 26),
                pos = UDim2.new(0.5, 53, 0, 96),
                color = T.surfaceAlt,
                strokeColor = T.stroke,
                textColor = T.ice2,
                textSize = 9,
                corner = 3,
                z = 904,
            })
            saveBtn.Name = "SaveBtn"
            saveBtn.ZIndex = 904

            applyBtn.MouseButton1Click:Connect(function()
                if avatarCopyBusy then
                    setAvatarModalStatus("avatar hozir ko'chirilmoqda, kuting...", T.gold)
                    return
                end
                applyBtn.Text = "..."
                setAvatarModalStatus("qo'llanmoqda: " .. (other.DisplayName or other.Name) .. "...", T.gold)
                task.spawn(function()
                    local ok = copyAvatarFrom(other)
                    if applyBtn.Parent then applyBtn.Text = "APPLY" end
                    if ok then
                        setAvatarModalStatus("qo'llandi: @" .. other.Name, T.success)
                        task.wait(0.25)
                        closeAvatarModal()
                    else
                        setAvatarModalStatus("qo'llanmadi — log'ga qarang", T.danger)
                    end
                end)
            end)

            saveBtn.MouseButton1Click:Connect(function()
                task.spawn(function()
                    local ok = saveAvatarOfPlayer(other)
                    setAvatarModalStatus(
                        ok and ("saqlandi: @" .. other.Name) or "saqlanmadi — log'ga qarang",
                        ok and T.success or T.danger
                    )
                end)
            end)
        end

        table.insert(avatarPlayerRows, {
            player = other,
            card = card,
            viewport = viewport,
            model = model,
            baseSpin = baseSpin,
            data = data,
        })
    end

    avatarTabInfo.Text = tostring(#list) .. " player • 3D preview"
    task.defer(function()
        if avatarPlayersScroll.Parent then
            avatarPlayersScroll.CanvasPosition = Vector2.new(0, 0)
        end
        updateAvatarPreviewVisibility()
    end)
end

refreshSavedAvatarList = function()
    savedAvatarRowCount = 0
    for _, child in ipairs(avatarSavedScroll:GetChildren()) do
        if child:IsA("GuiObject") then child:Destroy() end
    end
    local files = avatarListFiles()
    if #files == 0 then
        local empty = label(avatarSavedScroll, {
            text = "saqlangan avatar yo'q\nSELECT AVATAR → SAVE yoki auto-save bilan yaratiladi",
            color = T.muted,
            size = 9,
            font = FONT,
            pos = UDim2.fromOffset(8, 8),
            sz = UDim2.new(1, -16, 0, 44),
            wrap = true,
            y = Enum.TextYAlignment.Top,
        })
        empty.Name = "EmptySaved"
        empty.LayoutOrder = 1
        empty.ZIndex = 903
        avatarTabInfo.Text = "0 fayl"
        return
    end

    for i, path in ipairs(files) do
        local payload = avatarReadRawPayload(path)
        local name = avatarFileName(path)
        local isMain = string.sub(name, 1, 5) == "main_"
        local titleText = "buzilgan fayl"
        local metaText = name
        if type(payload) == "table" then
            local owner = tostring(payload.displayName or payload.username or "?")
            local user = tostring(payload.username or "?")
            local whenText = tostring(payload.savedAtText or "?")
            if not payload.savedAtText and type(payload.savedAt) == "number" then
                whenText = os.date("%Y-%m-%d %H:%M", payload.savedAt)
            end
            titleText = owner .. " (@" .. user .. ")"
            metaText = (payload.kind == "main" and "MAIN" or "PLAYER") .. " • " .. whenText
        end

        local card = Instance.new("Frame")
        card.Name = "SavedRow_" .. tostring(i)
        card.BackgroundColor3 = T.surface
        card.BackgroundTransparency = 0
        card.BorderSizePixel = 0
        card.Size = UDim2.new(1, 0, 0, 64)
        card.ZIndex = 902
        card.LayoutOrder = i
        card.Parent = avatarSavedScroll
        corner(card, 2)
        stroke(card, isMain and T.ice or T.stroke, 1, isMain and 0.4 or 0.15)

        local titleLabel = label(card, {
            text = titleText,
            color = T.ice2,
            size = 10,
            font = FONT_BOLD,
            bold = true,
            pos = UDim2.fromOffset(12, 8),
            sz = UDim2.new(1, -190, 0, 15),
            truncate = true,
        })
        titleLabel.Name = "Title"
        titleLabel.ZIndex = 903

        local metaLabel = label(card, {
            text = metaText,
            color = isMain and T.success or T.muted,
            size = 8,
            font = FONT,
            pos = UDim2.fromOffset(12, 24),
            sz = UDim2.new(1, -190, 0, 12),
            truncate = true,
        })
        metaLabel.Name = "Meta"
        metaLabel.ZIndex = 903

        local fileLabel = label(card, {
            text = name,
            color = T.muted,
            size = 8,
            font = FONT,
            pos = UDim2.fromOffset(12, 39),
            sz = UDim2.new(1, -190, 0, 12),
            truncate = true,
        })
        fileLabel.Name = "File"
        fileLabel.ZIndex = 903

        local loadBtn = button(card, {
            text = "LOAD",
            sz = UDim2.fromOffset(72, 26),
            pos = UDim2.new(1, -164, 0, 19),
            color = T.ice,
            strokeColor = T.ice,
            textColor = T.ink,
            textSize = 8,
            corner = 3,
            z = 904,
            kind = "primary",
        })
        loadBtn.Name = "LoadBtn"
        loadBtn.ZIndex = 904

        local deleteBtn = button(card, {
            text = "DELETE",
            sz = UDim2.fromOffset(76, 26),
            pos = UDim2.new(1, -86, 0, 19),
            color = T.surfaceAlt,
            strokeColor = T.danger,
            textColor = T.danger,
            textSize = 8,
            corner = 3,
            z = 904,
        })
        deleteBtn.Name = "DeleteBtn"
        deleteBtn.ZIndex = 904

        loadBtn.MouseButton1Click:Connect(function()
            if avatarCopyBusy then
                setAvatarModalStatus("avatar hozir ko'chirilmoqda, kuting...", T.gold)
                return
            end
            loadBtn.Text = "..."
            setAvatarModalStatus("yuklanmoqda: " .. name .. "...", T.gold)
            task.spawn(function()
                local ok = loadSavedAvatar(path)
                if loadBtn.Parent then loadBtn.Text = "LOAD" end
                if ok then
                    setAvatarModalStatus("yuklandi: " .. name, T.success)
                    task.wait(0.25)
                    closeAvatarModal()
                else
                    setAvatarModalStatus("yuklanmadi — log'ga qarang", T.danger)
                end
            end)
        end)

        local deleteArmed = false
        deleteBtn.MouseButton1Click:Connect(function()
            if not deleteArmed then
                deleteArmed = true
                deleteBtn.Text = "SURE?"
                task.delay(2.5, function()
                    if deleteBtn.Parent then
                        deleteArmed = false
                        deleteBtn.Text = "DELETE"
                    end
                end)
                return
            end
            local ok = pcall(delfile, path)
            if ok then
                log("Avatar: o'chirildi • " .. name, T.muted)
                setAvatarModalStatus("o'chirildi: " .. name, T.muted)
            else
                log("Avatar: o'chirib bo'lmadi • " .. name, T.danger)
                setAvatarModalStatus("o'chirib bo'lmadi: " .. name, T.danger)
            end
            refreshSavedAvatarList()
        end)

        savedAvatarRowCount += 1
    end
    avatarTabInfo.Text = tostring(#files) .. " fayl"
end

function layoutAvatarModal()
    if not avatarModal then return end
    local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
    local w = math.clamp(vp.X - 40, 300, 920)
    local h = math.clamp(vp.Y - 60, 300, 640)
    avatarModal.Size = UDim2.fromOffset(w, h)
    local cols = w >= 600 and 2 or 1
    if cols == 2 then
        avatarPlayersGrid.CellSize = UDim2.new(0.5, -5, 0, 132)
    else
        avatarPlayersGrid.CellSize = UDim2.new(1, 0, 0, 132)
    end
end

local function setAvatarModalTab(tab)
    tab = (tab == "saved") and "saved" or "players"
    avatarModalTab = tab
    local playersActive = tab == "players"
    styleModalTab(avatarTabPlayers, playersActive)
    styleModalTab(avatarTabSaved, not playersActive)
    avatarPlayersScroll.Visible = playersActive
    avatarSavedScroll.Visible = not playersActive
    if playersActive then
        avatarTabInfo.Text = ""
        setAvatarModalStatus("player tanlang → APPLY • SAVE bilan faylga saqlang", T.muted)
        buildAvatarPlayerRows()
    else
        setAvatarModalStatus("LOAD — avatarni qo'llash • DELETE — faylni o'chirish", T.muted)
        refreshSavedAvatarList()
    end
end

closeAvatarModal = function()
    if not avatarModal or not avatarModal.Visible then return end
    avatarModal.Visible = false
    avatarBlocker.Visible = false
    for _, entry in ipairs(avatarPlayerRows) do
        if entry.card and entry.card.Parent then
            entry.card:Destroy()
        end
    end
    for _, child in ipairs(avatarSavedScroll:GetChildren()) do
        if child:IsA("GuiObject") then child:Destroy() end
    end
    avatarPlayerRows = {}
    savedAvatarRowCount = 0
end

function openAvatarModal(tab)
    if playerState.stopped then return end
    layoutAvatarModal()
    avatarBlocker.Visible = true
    avatarModal.Visible = true
    setAvatarModalTab(tab or "players")
end

function getAvatarModalState()
    local previews = 0
    for _, entry in ipairs(avatarPlayerRows) do
        if entry.model and entry.model.Parent then previews += 1 end
    end
    return {
        visible = avatarModal ~= nil and avatarModal.Visible == true,
        tab = avatarModalTab,
        playerRows = #avatarPlayerRows,
        previews = previews,
        savedRows = savedAvatarRowCount,
    }
end

table.insert(playerState.connections, avatarPlayersScroll:GetPropertyChangedSignal("CanvasPosition"):Connect(updateAvatarPreviewVisibility))
avatarSpinConnection = RunService.RenderStepped:Connect(updateAvatarPreviewSpin)
table.insert(playerState.connections, avatarSpinConnection)

local function refreshAvatarModalLayoutOnViewport()
    if avatarModal and avatarModal.Visible then
        layoutAvatarModal()
        task.defer(updateAvatarPreviewVisibility)
    end
end
table.insert(playerState.connections, workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
    local cam = workspace.CurrentCamera
    if cam then
        table.insert(playerState.connections, cam:GetPropertyChangedSignal("ViewportSize"):Connect(refreshAvatarModalLayoutOnViewport))
        refreshAvatarModalLayoutOnViewport()
    end
end))

closeModalBtn.MouseButton1Click:Connect(closeAvatarModal)
avatarBlocker.MouseButton1Click:Connect(closeAvatarModal)
avatarTabPlayers.MouseButton1Click:Connect(function()
    if avatarModalTab ~= "players" then
        setAvatarModalTab("players")
    end
end)
avatarTabSaved.MouseButton1Click:Connect(function()
    if avatarModalTab ~= "saved" then
        setAvatarModalTab("saved")
    end
end)

selectAvatarBtn.MouseButton1Click:Connect(function()
    openAvatarModal("players")
end)

headlessTile.MouseButton1Click:Connect(function()
    if avatarTweakDesired.headless ~= nil then return end
    local target = not avatarTweakShown("headless")
    task.spawn(function()
        setAvatarTweak("headless", target)
    end)
end)

korbloxTile.MouseButton1Click:Connect(function()
    if avatarTweakDesired.korblox ~= nil then return end
    local target = not avatarTweakShown("korblox")
    task.spawn(function()
        setAvatarTweak("korblox", target)
    end)
end)

end -- sl4sh: closes the avatar-modal register-saving `do` opened above

--------------------------------------------------------------------------------
-- PLAYERS actions: carry (1-7 targets), teleport (1 target), spectate (1)
--------------------------------------------------------------------------------

-- Fire the game's CarryRemote directly. The original carry GUI checks
-- isPlayerInRange (MAX_CARRY_DISTANCE = 15) on the client and refuses to send;
-- this path intentionally skips that check so the request can travel farther.
local carryLastAt = 0

local function fireCarryRequest(target)
    if playerState.stopped then return false, "stopped" end
    if not target or not target.Parent then return false, "left" end
    if target == player then return false, "self" end
    local targetChar = target.Character
    local targetRoot = targetChar and targetChar:FindFirstChild("HumanoidRootPart")
    if not targetRoot then return false, "offline" end

    local carryReplic = ReplicatedStorage:FindFirstChild("CarryReplic")
    local carryRemotes = carryReplic and carryReplic:FindFirstChild("CarryRemotes")
    local carryRemote = carryRemotes and carryRemotes:FindFirstChild("CarryRemote")
    local carryChoices = carryReplic and carryReplic:FindFirstChild("CarryChoices")
    local carryChoice = carryChoices and carryChoices:FindFirstChild("Carry")
    if not (carryRemote and carryChoice) then return false, "system" end

    local canAsk = player:FindFirstChild("CanAskCarry")
    if canAsk and canAsk:IsA("BoolValue") and not canAsk.Value then
        return false, "busy_self"
    end
    local targetCanAsk = target:FindFirstChild("CanAskCarry")
    if targetCanAsk and targetCanAsk:IsA("BoolValue") and not targetCanAsk.Value then
        return false, "busy_target"
    end

    carryLastAt = os.clock()
    local ok, err = pcall(function()
        carryRemote:FireServer({
            cmd = "AskCarry",
            targetPlr = target,
            carrychoicesss = carryChoice,
        })
    end)
    if ok then return true end
    return false, tostring(err)
end

local function carryFailText(reason)
    if reason == "busy_target" then return "hozir band" end
    if reason == "busy_self" then return "hozir request yuborib bo'lmaydi" end
    if reason == "offline" or reason == "left" then return "o'yinda emas" end
    if reason == "system" then return "tizim topilmadi" end
    if reason == "self" then return "o'zingizga bo'lmaydi" end
    return tostring(reason)
end

local function sendCarryBatch(targets)
    if #targets == 0 then return end
    local okCount, failCount = 0, 0
    for i, target in ipairs(targets) do
        if playerState.stopped then break end
        -- The game rate-limits carry requests to about one per second.
        while not playerState.stopped and os.clock() - carryLastAt < 1.02 do
            task.wait(0.05)
        end
        if playerState.stopped then break end
        if not target.Parent then
            failCount += 1
            log("Carry " .. i .. "/" .. #targets .. ": @" .. target.Name .. " chiqib ketdi", T.muted)
        else
            local ok, reason = fireCarryRequest(target)
            local dn = target.DisplayName or target.Name
            if ok then
                okCount += 1
                log("Carry " .. i .. "/" .. #targets .. ": " .. dn .. " (@" .. target.Name .. ") ga request", T.success)
            else
                failCount += 1
                log("Carry " .. i .. "/" .. #targets .. ": " .. dn .. " — " .. carryFailText(reason), T.danger)
            end
        end
    end
    if #targets > 1 and not playerState.stopped then
        log(
            "Carry: " .. tostring(okCount) .. "/" .. tostring(#targets) .. " ta request yuborildi",
            okCount > 0 and T.success or T.danger
        )
    end
end

carryButton.MouseButton1Click:Connect(function()
    if #selectedPlayers < 1 then
        log("Carry: playerni tanlang", T.danger)
        return
    end
    if #selectedPlayers > MAX_PLAYER_SELECTION then
        log("Carry: maksimum " .. MAX_PLAYER_SELECTION .. " ta player", T.danger)
        return
    end
    local targets = table.clone(selectedPlayers)
    task.spawn(function()
        sendCarryBatch(targets)
    end)
end)

spectateButton.MouseButton1Click:Connect(function()
    if spectatingPlayer then
        stopSpectate(false)
        return
    end
    if #selectedPlayers ~= 1 then
        if #selectedPlayers == 0 then
            log("Spectate: playerni tanlang", T.danger)
        else
            log("Spectate: faqat 1 ta player tanlang (" .. tostring(#selectedPlayers) .. " tanlangan)", T.danger)
        end
        return
    end
    startSpectate(selectedPlayers[1])
end)

-- Extracted so both the hidden button (below) and the exposed api.fireTeleportToPlayer
-- (firesignal is a silent no-op in this executor, so the button must be re-usable as a
-- real function instead of "clicked" synthetically) run the exact same logic.
local function doTeleportToSelected()
    if #selectedPlayers ~= 1 then
        if #selectedPlayers == 0 then
            log("Teleport: playerni tanlang", T.danger)
        else
            log("Teleport: faqat 1 ta player tanlang (" .. tostring(#selectedPlayers) .. " tanlangan)", T.danger)
        end
        return
    end
    local target = selectedPlayers[1]
    if not target or not target.Parent then
        log("Teleport: playerni tanlang", T.danger)
        return
    end
    if teleportBusy then
        log("Teleport: allaqachon yo'lda", T.muted)
        return
    end

    local targetChar = target.Character
    local targetRoot = targetChar and targetChar:FindFirstChild("HumanoidRootPart")
    local myChar = player.Character
    local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
    local myHum = myChar and myChar:FindFirstChildOfClass("Humanoid")
    if not targetRoot or not myRoot then
        log("Teleport: player topilmadi", T.danger)
        return
    end

    teleportBusy = true

    -- If the untrusted 20+ speed path is still walking to its playground seat,
    -- let it finish first. Otherwise the auto-seat loop and this teleport would
    -- fight over HumanoidRootPart.CFrame.
    if playerState.autoSeatBusy then
        log("TP: avto-seat tayyorlanmoqda, kuting...", T.muted)
        local waited = 0
        while playerState.autoSeatBusy and not playerState.stopped and waited < 8 do
            task.wait(0.25)
            waited += 0.25
        end
        if playerState.stopped then
            teleportBusy = false
            return
        end
        if not target.Parent then
            teleportBusy = false
            log("Teleport: player chiqib ketdi", T.danger)
            return
        end
        if playerState.autoSeatBusy then
            -- The wait timed out. Cancel the old walk; the loop checks this
            -- flag on its next step.
            playerState.autoSeatBusy = false
            task.wait(0.1)
        end
        myChar = player.Character
        myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
        myHum = myChar and myChar:FindFirstChildOfClass("Humanoid")
        if not myRoot then
            teleportBusy = false
            log("Teleport: character topilmadi", T.danger)
            return
        end
    end

    -- A car/chair seat weld would immediately pull the character back. The
    -- playground seat carrier is different: keep it, because it is the trusted
    -- speed token. Cars are never kept as a speed carrier.
    local carrier = playerState.seatCarrier
    local seatedCarrier = carrier
        and myHum
        and myHum.Sit
        and myHum.SeatPart == carrier.seat
    if myHum and myHum.Sit and not seatedCarrier then
        pcall(function()
            myHum.Sit = false
        end)
        task.wait(0.1)
    end

    playerState.teleporting = true

    -- With the real seat token still active a direct CFrame teleport is exactly
    -- what the player asked for: no 110-stud stepping. The seat itself stays at
    -- the playground; only the already-trusted character moves.
    if seatedCarrier and seatedCarrier.carSeat and playerState.autoCar then
        log("TP: " .. (target.DisplayName or target.Name) .. " (@" .. target.Name .. ") • car tez", T.muted)
        task.spawn(function()
            runCartoonTransition("TELEPORT", (target.DisplayName or target.Name) .. " • instant", function()
                local token = playerState.autoCar
                local currentChar = target.Character
                local currentRoot = currentChar and currentChar:FindFirstChild("HumanoidRootPart")
                if token and token.chassis and token.chassis.Parent
                    and currentRoot and myRoot.Parent then
                    local desired = currentRoot.CFrame * CFrame.new(0, 3, 4)
                    local desiredRoot = CFrame.lookAt(desired.Position, currentRoot.Position)
                    local look = flatUnit(desiredRoot.LookVector)
                    if look.Magnitude < 0.1 then look = Vector3.new(0, 0, -1) end
                    local offset = math.clamp(carrier.moverOffset or 2.4, 1.5, 4.5)
                    local targetPos = desiredRoot.Position - Vector3.new(0, offset, 0)
                    playerState.carrierTeleporting = true
                    setAutoCarHold(false)
                    destroySpeedVelocity()
                    driveAutoCarTo(token, CFrame.lookAt(targetPos, targetPos + look))
                    playerState.carrierTeleporting = false
                    pcall(function()
                        myRoot.CFrame = desiredRoot
                    end)
                    -- Let the server accept the car's new position before the
                    -- next movement frame; otherwise the first key press snaps
                    -- the character back to the old spot.
                    task.wait(1.2)
                    if playerState.seatCarrier then ensureSpeedVelocity() end
                    if currentRoot and (myRoot.Position - currentRoot.Position).Magnitude <= 24 then
                        log("TP: " .. (target.DisplayName or target.Name) .. " (@" .. target.Name .. ")", T.success)
                    else
                        log("TP: " .. (target.DisplayName or target.Name) .. " (joylashdi)", T.success)
                    end
                end
                playerState.teleporting = false
                teleportBusy = false
            end, 0.12)
        end)
        return
    end

    if seatedCarrier then
        log("TP: " .. (target.DisplayName or target.Name) .. " (@" .. target.Name .. ") • tez", T.muted)
        task.spawn(function()
            runCartoonTransition("TELEPORT", (target.DisplayName or target.Name) .. " • instant", function()
                local currentChar = target.Character
                local currentRoot = currentChar and currentChar:FindFirstChild("HumanoidRootPart")
                if currentRoot and myRoot.Parent then
                    local desired = currentRoot.CFrame * CFrame.new(0, 3, 4)
                    local desiredRoot = CFrame.lookAt(desired.Position, currentRoot.Position)
                    if seatedCarrier.serverSeat and seatedCarrier.seat
                        and seatedCarrier.seat.Parent then
                        local seat = seatedCarrier.seat
                        local offset = myRoot.Position - seat.Position
                        seat.CFrame = CFrame.new(desiredRoot.Position - offset)
                            * desiredRoot.Rotation
                    end
                    myRoot.CFrame = desiredRoot
                    task.wait(0.12)
                    if playerState.seatCarrier then ensureSpeedVelocity() end
                    if currentRoot and (myRoot.Position - currentRoot.Position).Magnitude <= 24 then
                        log("TP: " .. (target.DisplayName or target.Name) .. " (@" .. target.Name .. ")", T.success)
                    else
                        log("TP: " .. (target.DisplayName or target.Name) .. " (joylashdi)", T.success)
                    end
                end
                playerState.teleporting = false
                teleportBusy = false
            end, 0.12)
        end)
        return
    end

    -- Malibu / SpeedCoin owners are trusted by the game server. A direct CFrame
    -- teleport is accepted for them (verified), so do not use the stepped
    -- travel path that slowly leaves the original spot.
    if isGamepassTrusted() then
        log("TP: " .. (target.DisplayName or target.Name) .. " (@" .. target.Name .. ") • gamepass instant", T.muted)
        task.spawn(function()
            runCartoonTransition("TELEPORT", (target.DisplayName or target.Name) .. " • instant", function()
                pcall(function()
                    local currentChar = target.Character
                    local currentRoot = currentChar and currentChar:FindFirstChild("HumanoidRootPart")
                    if currentRoot and myRoot and myRoot.Parent then
                        local desired = currentRoot.CFrame * CFrame.new(0, 3, 4)
                        myRoot.CFrame = CFrame.lookAt(desired.Position, currentRoot.Position)
                        task.wait(0.2)
                        if currentRoot and (myRoot.Position - currentRoot.Position).Magnitude <= 24 then
                            log("TP: " .. (target.DisplayName or target.Name) .. " (@" .. target.Name .. ")", T.success)
                        else
                            log("TP: " .. (target.DisplayName or target.Name) .. " (joylashdi)", T.success)
                        end
                    end
                end)
                playerState.teleporting = false
                teleportBusy = false
            end, 0.12)
        end)
        return
    end

    log("TP: " .. (target.DisplayName or target.Name) .. " (@" .. target.Name .. ") (yo'lda...)", T.muted)

    -- Without a seat token fall back to the proven stepped travel:
    -- 110 studs / 0.75s, no AntiCheatNotify.
    task.spawn(function()
        runCartoonTransition("TELEPORT", (target.DisplayName or target.Name) .. " • yo'lda", function()
            task.spawn(function()
                local guard = 0
                while guard < 24
                    and not playerState.stopped
                    and target.Parent
                    and myRoot.Parent
                do
                    local currentChar = target.Character
                    local currentRoot = currentChar and currentChar:FindFirstChild("HumanoidRootPart")
                    if not currentRoot then break end
                    if (currentRoot.Position - myRoot.Position).Magnitude <= 8 then break end
                    local desired = (currentRoot.CFrame * CFrame.new(0, 3, 4)).Position
                    local delta = desired - myRoot.Position
                    local distance = delta.Magnitude
                    if distance <= 2 then break end
                    local step = math.min(distance, 110)
                    local position = myRoot.Position + delta.Unit * step
                    myRoot.CFrame = CFrame.new(position, position + myRoot.CFrame.LookVector)
                    guard += 1
                    task.wait(0.75)
                end
                playerState.teleporting = false
                teleportBusy = false
                if playerState.stopped or not target.Parent or not myRoot.Parent then
                    return
                end
                local currentChar = target.Character
                local currentRoot = currentChar and currentChar:FindFirstChild("HumanoidRootPart")
                if currentRoot and (myRoot.Position - currentRoot.Position).Magnitude <= 24 then
                    log("TP: " .. (target.DisplayName or target.Name) .. " (@" .. target.Name .. ")", T.success)
                else
                    log("TP: yetib bo'lmadi (player uzoqlashdi)", T.danger)
                end
            end)
        end, 0.10)
    end)
end

teleportButton.MouseButton1Click:Connect(doTeleportToSelected)

local function rebuildOpenAvatarPlayers()
    if avatarModal and avatarModal.Visible and avatarModalTab == "players" then
        task.defer(buildAvatarPlayerRows)
    end
end

table.insert(playerState.connections, Players.PlayerAdded:Connect(function()
    if cardIsOpen(playersGroup) then
        task.defer(refreshPlayerList)
    end
    rebuildOpenAvatarPlayers()
end))

table.insert(playerState.connections, Players.PlayerRemoving:Connect(function(leaving)
    if spectatingPlayer == leaving then
        stopSpectate(true)
    end
    for i = #selectedPlayers, 1, -1 do
        if selectedPlayers[i] == leaving then
            table.remove(selectedPlayers, i)
        end
    end
    syncPlayerSelection()
    if cardIsOpen(playersGroup) then
        task.defer(refreshPlayerList)
    end
    rebuildOpenAvatarPlayers()
end))

task.defer(refreshPlayerList)
syncPlayerSelection()

--------------------------------------------------------------------------------
-- Movement toggle implementations (walk mode buttons, fly, noclip, keybinds)
--------------------------------------------------------------------------------

local function setNoclip(enabled)
    enabled = enabled == true
    playerState.noclip = enabled
    applyNoclip()
    refreshNoclipUI()
end

local function setFly(enabled)
    enabled = enabled == true
    if enabled then
        if playerState.pendingFly then return end
        playerState.fly = true
        setupFly()
        if playerState.pendingFly then
            log("Fly 20+: real seat tayyorlanmoqda...", T.muted)
            refreshFlyUI(true)
            return
        end
    else
        playerState.pendingFly = false
        playerState.fly = false
        destroyFly()
        -- If auto-seat was only running for pending fly, cancel it and return
        -- to where the player was when they pressed fly.
        if playerState.autoSeatBusy and not (playerState.walkSpeed > 20) then
            playerState.autoSeatBusy = false
            local origin = playerState.autoSeatOrigin
            playerState.autoSeatOrigin = nil
            local _, _, root = getCharacter()
            if origin and root then
                root.CFrame = origin
            end
        end
    end
    refreshFlyUI(true)
end

walkModeBtn.MouseButton1Click:Connect(function()
    setSpeedMode("walkspeed")
end)

velocityModeBtn.MouseButton1Click:Connect(function()
    setSpeedMode("velocity")
end)

task.spawn(function()
    local remotesFolder = ReplicatedStorage:FindFirstChild("Remotes")
    local ownershipRemote = remotesFolder and remotesFolder:FindFirstChild("GetGamepassOwnership")

    local function applyTrustFallback()
        playerState.malibuTrusted = player:GetAttribute("UHGift_Malibu") == true
        playerState.speedCoinTrusted = player:GetAttribute("UHGift_Coils") == true
            or player:GetAttribute("UHGift_SpeedCoin") == true
        playerState.trustChecked = true
        refreshSpeedModeUI()
    end

    if not ownershipRemote then
        applyTrustFallback()
        return
    end

    local ok, result = pcall(function()
        return ownershipRemote:InvokeServer()
    end)
    if not ok or type(result) ~= "table" or type(result.Gamepasses) ~= "table" then
        applyTrustFallback()
        return
    end

    local gp = result.Gamepasses
    local speedCoin = gp.Coils == true or gp.SpeedCoin == true or gp.SpeedCoil == true
    for key, value in pairs(gp) do
        if value == true then
            local lower = string.lower(tostring(key))
            if string.find(lower, "speed", 1, true) or string.find(lower, "coin", 1, true) then
                speedCoin = true
            end
        end
    end
    if player:GetAttribute("UHGift_Coils") == true
        or player:GetAttribute("UHGift_SpeedCoin") == true then
        speedCoin = true
    end

    playerState.malibuTrusted = gp.Malibu == true
    playerState.speedCoinTrusted = speedCoin
    playerState.trustChecked = true
    refreshSpeedModeUI()
end)

-- Shared styling for the appearance keybind button (Boost keycaps style
-- themselves through their power controls).
local function setKeyButton(btn, listening, keyName)
    btn.Text = listening and "press..." or keyName
    local base = listening and T.gold or T.surfaceAlt
    local textColor = listening and T.ink or T.ice2
    btn:SetAttribute("BaseColor", base)
    btn:SetAttribute("BaseTextColor", textColor)
    btn.BackgroundColor3 = base
    btn.TextColor3 = textColor
end

local function refreshKeyButtons()
    noclipToggle.setListening(playerState.listening == "noclip", playerState.noclipKey.Name)
    flyToggle.setListening(playerState.listening == "fly", playerState.flyKey.Name)
end

local function setBind(target, keyCode)
    if target == "noclip" then
        local old = playerState.noclipKey
        playerState.noclipKey = keyCode
        if playerState.flyKey == keyCode then
            playerState.flyKey = old
        end
    elseif target == "fly" then
        local old = playerState.flyKey
        playerState.flyKey = keyCode
        if playerState.noclipKey == keyCode then
            playerState.noclipKey = old
        end
    end

    refreshKeyButtons()
    refreshNoclipUI()
    refreshFlyUI(false)
end

--------------------------------------------------------------------------------
-- appearance: theme, transparency, background image, UI keybind
--------------------------------------------------------------------------------

local THEME_ROLES = {
    "bg0", "bg1", "surface", "surfaceAlt", "ice", "ice2",
    "text", "muted", "danger", "success", "gold", "stroke", "ink",
    "toastSurface", "toastBottom",
    "notifyInfo", "notifyGood", "notifyBad", "notifyWarn", "notifyMuted",
}

local THEMES = {
    Dark = {},
    Midnight = {
        bg0 = Color3.fromRGB(8, 10, 16),
        bg1 = Color3.fromRGB(11, 14, 22),
        surface = Color3.fromRGB(14, 18, 28),
        surfaceAlt = Color3.fromRGB(22, 28, 42),
        ice = Color3.fromRGB(108, 158, 220),
        ice2 = Color3.fromRGB(188, 214, 245),
        text = Color3.fromRGB(188, 198, 214),
        muted = Color3.fromRGB(112, 122, 142),
        danger = Color3.fromRGB(200, 100, 110),
        success = Color3.fromRGB(90, 170, 145),
        gold = Color3.fromRGB(200, 170, 120),
        stroke = Color3.fromRGB(32, 40, 58),
        ink = Color3.fromRGB(5, 8, 12),
        toastSurface = Color3.fromRGB(13, 17, 26),
        toastBottom = Color3.fromRGB(9, 12, 19),
        notifyInfo = Color3.fromRGB(108, 158, 220),
        notifyGood = Color3.fromRGB(90, 170, 145),
        notifyBad = Color3.fromRGB(200, 100, 110),
        notifyWarn = Color3.fromRGB(200, 170, 120),
        notifyMuted = Color3.fromRGB(150, 160, 175),
    },
    Violet = {
        bg0 = Color3.fromRGB(14, 10, 19),
        bg1 = Color3.fromRGB(18, 13, 25),
        surface = Color3.fromRGB(22, 16, 30),
        surfaceAlt = Color3.fromRGB(33, 24, 45),
        ice = Color3.fromRGB(188, 150, 230),
        ice2 = Color3.fromRGB(226, 206, 246),
        text = Color3.fromRGB(214, 204, 226),
        muted = Color3.fromRGB(135, 120, 152),
        danger = Color3.fromRGB(205, 105, 130),
        success = Color3.fromRGB(120, 175, 150),
        gold = Color3.fromRGB(205, 175, 120),
        stroke = Color3.fromRGB(48, 36, 62),
        ink = Color3.fromRGB(9, 6, 13),
        toastSurface = Color3.fromRGB(20, 14, 27),
        toastBottom = Color3.fromRGB(15, 10, 21),
        notifyInfo = Color3.fromRGB(188, 150, 230),
        notifyGood = Color3.fromRGB(120, 175, 150),
        notifyBad = Color3.fromRGB(205, 105, 130),
        notifyWarn = Color3.fromRGB(205, 175, 120),
        notifyMuted = Color3.fromRGB(160, 148, 175),
    },
    Light = {
        bg0 = Color3.fromRGB(238, 236, 230),
        bg1 = Color3.fromRGB(246, 244, 239),
        surface = Color3.fromRGB(252, 251, 248),
        surfaceAlt = Color3.fromRGB(229, 227, 220),
        ice = Color3.fromRGB(52, 96, 116),
        ice2 = Color3.fromRGB(26, 42, 50),
        text = Color3.fromRGB(32, 36, 38),
        muted = Color3.fromRGB(98, 104, 108),
        danger = Color3.fromRGB(160, 62, 72),
        success = Color3.fromRGB(48, 118, 88),
        gold = Color3.fromRGB(140, 106, 52),
        stroke = Color3.fromRGB(188, 186, 178),
        ink = Color3.fromRGB(250, 250, 248),
        toastSurface = Color3.fromRGB(242, 240, 234),
        toastBottom = Color3.fromRGB(228, 226, 219),
        notifyInfo = Color3.fromRGB(52, 96, 116),
        notifyGood = Color3.fromRGB(48, 118, 88),
        notifyBad = Color3.fromRGB(160, 62, 72),
        notifyWarn = Color3.fromRGB(140, 106, 52),
        notifyMuted = Color3.fromRGB(110, 116, 120),
    },
}

for _, role in ipairs(THEME_ROLES) do
    THEMES.Dark[role] = T[role]
    for name, palette in pairs(THEMES) do
        if name ~= "Dark" and palette[role] == nil then
            palette[role] = T[role]
        end
    end
end

local THEME_NAMES = { "Dark", "Midnight", "Violet", "Light" }

local function nearestThemeColor(color, palette, threshold)
    local bestRole = nil
    local bestDistance = threshold
    for role, candidate in pairs(palette) do
        local dr = color.R - candidate.R
        local dg = color.G - candidate.G
        local db = color.B - candidate.B
        local distance = dr * dr + dg * dg + db * db
        if distance <= bestDistance then
            bestDistance = distance
            bestRole = role
        end
    end
    return bestRole
end

local function applyUITransparency()
    local offset = math.clamp(playerState.uiTransparency / 100, 0, 0.85)
    for _, obj in ipairs(gui:GetDescendants()) do
        if obj:IsA("GuiObject")
            and not obj:GetAttribute("ObdurateIgnoreTheme")
            and obj.BackgroundTransparency < 0.995 then
            local base = obj:GetAttribute("ObdurateBaseTransparency")
            if base == nil then
                if obj:IsA("TextButton") or obj:IsA("ImageButton") then
                    base = obj:GetAttribute("BaseTransparency")
                end
                if base == nil then base = obj.BackgroundTransparency end
                obj:SetAttribute("ObdurateBaseTransparency", base)
            end

            local target = math.clamp(base + offset, 0, 1)
            obj.BackgroundTransparency = target
            if obj:IsA("TextButton") or obj:IsA("ImageButton") then
                obj:SetAttribute("BaseTransparency", target)
            end
        end
    end
end

local appearancePage = page("Appearance")
pageTitle(appearancePage, "SETTINGS", "theme / font / ui transparency / background / keybind")

local bgImage = Instance.new("ImageLabel")
bgImage.Name = "ObdurateBackground"
bgImage.BackgroundTransparency = 1
bgImage.BorderSizePixel = 0
bgImage.Size = UDim2.fromScale(1, 1)
bgImage.Position = UDim2.fromScale(0, 0)
bgImage.ScaleType = Enum.ScaleType.Crop
bgImage.ImageTransparency = 0.28
bgImage.Visible = false
bgImage.ZIndex = 0
bgImage.Parent = root
bgImage:SetAttribute("ObdurateIgnoreTheme", true)
corner(bgImage, 3)

local function setBackgroundImage(value)
    local id = tostring(value or ""):match("%d+")
    if not id then
        playerState.backgroundImage = ""
        bgImage.Image = ""
        bgImage.Visible = false
        return
    end
    playerState.backgroundImage = id
    bgImage.Image = "rbxassetid://" .. id
    bgImage.Visible = true
end

local themeGroup = libraryGroup(
    appearancePage,
    "THEME",
    UDim2.fromOffset(14, 55),
    UDim2.new(0.5, -20, 0, 218)
)

label(themeGroup, {
    text = "theme",
    color = T.muted,
    size = 8,
    font = FONT,
    pos = UDim2.fromOffset(9, 36),
    sz = UDim2.new(1, -18, 0, 12),
})

local themeRow = Instance.new("Frame")
themeRow.Name = "ThemeRow"
themeRow.BackgroundTransparency = 1
themeRow.Position = UDim2.fromOffset(9, 50)
themeRow.Size = UDim2.new(1, -18, 0, 22)
themeRow.ZIndex = 6
themeRow.Parent = themeGroup

local themeButtons = {}
for i, name in ipairs(THEME_NAMES) do
    local b = button(themeRow, {
        text = string.upper(name),
        sz = UDim2.fromOffset(55, 22),
        pos = UDim2.fromOffset((i - 1) * 61, 0),
        color = T.surfaceAlt,
        strokeColor = T.stroke,
        textColor = T.muted,
        textSize = 8,
        corner = 3,
    })
    b.ZIndex = 7
    themeButtons[name] = b
end

local uiTransparencySlider = makeSlider(themeGroup, {
    name = "UITransparencySlider",
    label = "ui transparency",
    y = 80,
    min = 0,
    max = 80,
    default = 0,
    step = 5,
    integer = true,
    format = "%d%%",
    onChange = function(value)
        playerState.uiTransparency = value
        applyUITransparency()
    end,
})

label(themeGroup, {
    text = "0% = qattiq • 80% = shisha",
    color = T.muted,
    size = 8,
    font = FONT,
    pos = UDim2.fromOffset(9, 114),
    sz = UDim2.new(1, -18, 0, 14),
})

label(themeGroup, {
    text = "background image",
    color = T.muted,
    size = 8,
    font = FONT,
    pos = UDim2.fromOffset(9, 132),
    sz = UDim2.new(1, -18, 0, 12),
})

local bgBox = Instance.new("TextBox")
bgBox.Name = "BackgroundImage"
bgBox.BackgroundColor3 = T.surfaceAlt
bgBox.BackgroundTransparency = 0
bgBox.BorderSizePixel = 0
bgBox.Text = ""
bgBox.PlaceholderText = "rbxassetid://..."
bgBox.PlaceholderColor3 = T.muted
bgBox.TextColor3 = T.text
bgBox.TextSize = 9
bgBox.Font = FONT
bgBox.ClearTextOnFocus = false
bgBox.TextXAlignment = Enum.TextXAlignment.Left
bgBox.Position = UDim2.fromOffset(9, 148)
bgBox.Size = UDim2.new(1, -86, 0, 24)
bgBox.ZIndex = 6
bgBox.Parent = themeGroup
corner(bgBox, 3)
stroke(bgBox, T.stroke, 1, 0.20)
pad(bgBox, 6, 6, 0, 0)

local bgSetBtn = button(themeGroup, {
    text = "SET",
    sz = UDim2.fromOffset(64, 24),
    pos = UDim2.new(1, -73, 0, 148),
    color = T.surfaceAlt,
    strokeColor = T.ice,
    textColor = T.ice2,
    textSize = 9,
    corner = 3,
})
bgSetBtn.ZIndex = 7

label(themeGroup, {
    text = "asset id • bo'sh = o'chirish",
    color = T.muted,
    size = 8,
    font = FONT,
    pos = UDim2.fromOffset(9, 176),
    sz = UDim2.new(1, -18, 0, 20),
    wrap = true,
    y = Enum.TextYAlignment.Top,
})

bgSetBtn.MouseButton1Click:Connect(function()
    setBackgroundImage(bgBox.Text)
    setStatus(playerState.backgroundImage ~= "" and "background set" or "background cleared", T.ice)
end)

bgBox.FocusLost:Connect(function(enterPressed)
    if enterPressed then
        setBackgroundImage(bgBox.Text)
    end
end)

local function refreshThemeButtons()
    for name, b in pairs(themeButtons) do
        local active = playerState.theme == name
        local base = active and T.ice or T.surfaceAlt
        local textColor = active and T.ink or T.muted
        b:SetAttribute("BaseColor", base)
        b:SetAttribute("BaseTextColor", textColor)
        b.BackgroundColor3 = base
        b.TextColor3 = textColor
        local edge = b:FindFirstChildOfClass("UIStroke")
        if edge then
            local edgeColor = active and T.ice or T.stroke
            edge.Color = edgeColor
            b:SetAttribute("BaseStrokeColor", edgeColor)
        end
    end
end

local function applyTheme(name)
    local target = THEMES[name]
    local old = THEMES[playerState.theme] or THEMES.Dark
    if not target then return end
    if name == playerState.theme then
        refreshThemeButtons()
        premiumResetAll()
        return
    end

    local function mapColor(color, threshold)
        local role = nearestThemeColor(color, old, threshold or 0.004)
        if role and target[role] then return target[role] end
        return nil
    end

    for _, obj in ipairs(gui:GetDescendants()) do
        if obj:GetAttribute("ObdurateIgnoreTheme") then
            continue
        elseif obj:IsA("GuiObject") then
            local bg = mapColor(obj.BackgroundColor3)
            if bg then obj.BackgroundColor3 = bg end

            if obj:IsA("TextBox") then
                local placeholder = mapColor(obj.PlaceholderColor3)
                if placeholder then obj.PlaceholderColor3 = placeholder end
            end

            if obj:IsA("TextLabel")
                or obj:IsA("TextButton")
                or obj:IsA("TextBox") then
                local textColor = mapColor(obj.TextColor3)
                if textColor then obj.TextColor3 = textColor end
            end

            if obj:IsA("ImageLabel") or obj:IsA("ImageButton") then
                local imageColor = mapColor(obj.ImageColor3)
                if imageColor then obj.ImageColor3 = imageColor end
            end

            if obj:IsA("ScrollingFrame") then
                local scroll = mapColor(obj.ScrollBarImageColor3)
                if scroll then obj.ScrollBarImageColor3 = scroll end
            end

            if obj:IsA("TextButton") or obj:IsA("ImageButton") then
                for _, attr in ipairs({ "BaseColor", "BaseTextColor", "BaseStrokeColor" }) do
                    local value = obj:GetAttribute(attr)
                    if typeof(value) == "Color3" then
                        local mapped = mapColor(value)
                        if mapped then obj:SetAttribute(attr, mapped) end
                    end
                end
            end
        elseif obj:IsA("UIStroke") then
            local edge = mapColor(obj.Color)
            if edge then obj.Color = edge end
        elseif obj:IsA("UIGradient") then
            local ok, sequence = pcall(function()
                return obj.Color
            end)
            if ok then
                local changed = false
                local keypoints = {}
                for i, keypoint in ipairs(sequence.Keypoints) do
                    local mapped = mapColor(keypoint.Value, 0.02)
                    if mapped then
                        changed = true
                    else
                        mapped = keypoint.Value
                    end
                    keypoints[i] = ColorSequenceKeypoint.new(keypoint.Time, mapped)
                end
                if changed then
                    obj.Color = ColorSequence.new(keypoints)
                end
            end
        end
    end

    for role, color in pairs(target) do
        T[role] = color
    end
    playerState.theme = name
    refreshThemeButtons()

    -- Re-apply every bound button from its Base* attributes. Without this,
    -- static button text keeps the old palette until the user hovers it.
    premiumResetAll()

    -- Rebuild the visible page so dynamic cards use the new palette too.
    if playerState.onThemeChanged then
        local ok, err = pcall(playerState.onThemeChanged)
        if not ok then
            log("theme refresh: " .. tostring(err), T.danger)
        end
    end

    applyUITransparency()
    setStatus("theme: " .. name, T.ice)
end

for name, b in pairs(themeButtons) do
    b.MouseButton1Click:Connect(function()
        applyTheme(name)
    end)
end

local fontGroup = libraryGroup(
    appearancePage,
    "FONT",
    UDim2.fromOffset(14, 281),
    UDim2.new(0.5, -20, 0, 150)
)

label(fontGroup, {
    text = "font family",
    color = T.muted,
    size = 8,
    font = FONT,
    pos = UDim2.fromOffset(9, 36),
    sz = UDim2.new(1, -18, 0, 12),
})

local fontRow = Instance.new("Frame")
fontRow.Name = "FontRow"
fontRow.BackgroundTransparency = 1
fontRow.Position = UDim2.fromOffset(9, 50)
fontRow.Size = UDim2.new(1, -18, 0, 50)
fontRow.ZIndex = 6
fontRow.Parent = fontGroup

local fontButtons = {}
for i, name in ipairs(FONT_NAMES) do
    local column = (i - 1) % 3
    local line = math.floor((i - 1) / 3)
    local b = button(fontRow, {
        text = FONT_PRESETS[name].label,
        sz = UDim2.fromOffset(74, 22),
        pos = UDim2.fromOffset(column * 80, line * 28),
        color = T.surfaceAlt,
        strokeColor = T.stroke,
        textColor = T.muted,
        textSize = 8,
        corner = 3,
    })
    b.ZIndex = 7
    fontButtons[name] = b
end

local fontPreview = label(fontGroup, {
    text = "Aa Bb 0123",
    color = T.text,
    size = 15,
    font = FONT_BOLD,
    bold = true,
    pos = UDim2.fromOffset(9, 104),
    sz = UDim2.new(1, -18, 0, 22),
})

local fontHint = label(fontGroup, {
    text = "selected: CODE",
    color = T.muted,
    size = 8,
    font = FONT,
    pos = UDim2.fromOffset(9, 128),
    sz = UDim2.new(1, -18, 0, 14),
    truncate = true,
})

local function refreshFontButtons()
    local selected = playerState.font or "Code"
    for name, b in pairs(fontButtons) do
        local active = selected == name
        local base = active and T.ice or T.surfaceAlt
        local textColor = active and T.ink or T.muted
        b:SetAttribute("BaseColor", base)
        b:SetAttribute("BaseTextColor", textColor)
        b.BackgroundColor3 = base
        b.TextColor3 = textColor
        local edge = b:FindFirstChildOfClass("UIStroke")
        if edge then
            local edgeColor = active and T.ice or T.stroke
            edge.Color = edgeColor
            b:SetAttribute("BaseStrokeColor", edgeColor)
        end
    end
    fontHint.Text = "selected: " .. string.upper(FONT_PRESETS[selected] and FONT_PRESETS[selected].label or "CODE")
end

local function applyFont(name, instant)
    local resolved = FONT_PRESETS[name] and name or "Code"
    local preset = FONT_PRESETS[resolved]
    activeFont = preset
    FONT = preset.regular
    FONT_BOLD = preset.bold
    FONT_MED = preset.medium

    for _, obj in ipairs(gui:GetDescendants()) do
        if obj:IsA("TextLabel") or obj:IsA("TextButton") or obj:IsA("TextBox") then
            local role = obj:GetAttribute("ObdurateFontRole")
            if not role then
                role = obj:IsA("TextButton") and "bold" or "regular"
                obj:SetAttribute("ObdurateFontRole", role)
            end
            obj.Font = fontForRole(role)
        end
    end

    playerState.font = resolved
    refreshFontButtons()
    if instant ~= true then
        setStatus("font: " .. string.lower(preset.label), T.ice)
    end
end

for name, b in pairs(fontButtons) do
    b.MouseButton1Click:Connect(function()
        applyFont(name)
    end)
end

local uiGroup = libraryGroup(
    appearancePage,
    "UI",
    UDim2.new(0.5, 6, 0, 55),
    UDim2.new(0.5, -20, 0, 150)
)

local appearanceKeyRow, appearanceKeyBtn, appearanceKeyLabel = makeKeybindRow(uiGroup, 38)

local appearanceHint = label(uiGroup, {
    text = "G • UI ochish/yopish",
    color = T.muted,
    size = 8,
    font = FONT,
    pos = UDim2.fromOffset(9, 68),
    sz = UDim2.new(1, -18, 0, 18),
    wrap = true,
    y = Enum.TextYAlignment.Top,
})

local resetAppearanceBtn = button(uiGroup, {
    text = "RESET UI",
    sz = UDim2.fromOffset(100, 24),
    pos = UDim2.fromOffset(9, 98),
    color = T.surfaceAlt,
    strokeColor = T.stroke,
    textColor = T.muted,
    textSize = 9,
    corner = 3,
})
resetAppearanceBtn.ZIndex = 7

local scriptGroup = libraryGroup(
    appearancePage,
    "SCRIPT ICONS",
    UDim2.fromOffset(14, 443),
    UDim2.new(1, -28, 0, 92)
)

label(scriptGroup, {
    text = 'Tab icons: T.config.tabIcons. type = "text" (emoji) yoki type = "image" (rbxassetid).',
    color = T.muted,
    size = 8,
    font = FONT,
    pos = UDim2.fromOffset(9, 38),
    sz = UDim2.new(1, -18, 0, 44),
    wrap = true,
    y = Enum.TextYAlignment.Top,
})

local function refreshAppearanceKey()
    if not isPC then
        appearanceKeyLabel.Text = "mobile: float"
        appearanceKeyBtn.Visible = false
        appearanceHint.Text = "mobil: suzuvchi tugma orqali"
        return
    end

    appearanceKeyBtn.Visible = true
    setKeyButton(appearanceKeyBtn, playerState.appearanceListening, playerState.uiKey.Name)
    appearanceHint.Text = playerState.uiKey.Name .. " • UI ochish/yopish"
end

local function setUIBind(keyCode)
    if keyCode == Enum.KeyCode.Unknown then return end
    local old = playerState.uiKey
    playerState.uiKey = keyCode
    if playerState.noclipKey == keyCode then playerState.noclipKey = old end
    if playerState.flyKey == keyCode then playerState.flyKey = old end
    playerState.keyCaptureGuard = os.clock()
    refreshKeyButtons()
    refreshAppearanceKey()
    setStatus("UI key: " .. keyCode.Name, T.success)
end

appearanceKeyBtn.MouseButton1Click:Connect(function()
    if not isPC then return end
    playerState.appearanceListening = not playerState.appearanceListening
    if playerState.appearanceListening then
        playerState.listening = nil
        refreshKeyButtons()
    end
    refreshAppearanceKey()
end)

local function resetAppearance()
    uiTransparencySlider.set(0)
    setBackgroundImage("")
    bgBox.Text = ""
    applyTheme("Dark")
    applyFont("Code", true)
    playerState.uiKey = T.config.uiKey or Enum.KeyCode.G
    refreshAppearanceKey()
    refreshKeyButtons()
    setStatus("settings reset", T.ice)
end

resetAppearanceBtn.MouseButton1Click:Connect(resetAppearance)

playerState.appearanceUI = {
    btn = appearanceKeyBtn,
    label = appearanceKeyLabel,
    hint = appearanceHint,
}

local transparencyQueued = false
table.insert(playerState.connections, gui.DescendantAdded:Connect(function(obj)
    if playerState.uiTransparency <= 0 or not obj:IsA("GuiObject") then return end
    if transparencyQueued then return end
    transparencyQueued = true
    task.delay(0.12, function()
        transparencyQueued = false
        if not playerState.stopped then applyUITransparency() end
    end)
end))

local function refreshAppearance()
    refreshThemeButtons()
    refreshFontButtons()
    refreshAppearanceKey()
    applyUITransparency()
end

refreshThemeButtons()
refreshFontButtons()
refreshAppearanceKey()
applyUITransparency()
applyFont(playerState.font or "Code", true)

noclipToggle.powerBtn.MouseButton1Click:Connect(function()
    setNoclip(not playerState.noclip)
end)

flyToggle.powerBtn.MouseButton1Click:Connect(function()
    setFly(not playerState.fly)
end)

noclipToggle.keyBtn.MouseButton1Click:Connect(function()
    if not isPC then return end
    playerState.listening = playerState.listening == "noclip" and nil or "noclip"
    if playerState.listening then
        playerState.appearanceListening = false
        refreshAppearanceKey()
    end
    refreshKeyButtons()
end)

flyToggle.keyBtn.MouseButton1Click:Connect(function()
    if not isPC then return end
    playerState.listening = playerState.listening == "fly" and nil or "fly"
    if playerState.listening then
        playerState.appearanceListening = false
        refreshAppearanceKey()
    end
    refreshKeyButtons()
end)

table.insert(playerState.connections, UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if playerState.stopped then return end

    if playerState.appearanceListening then
        if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
        if input.KeyCode == Enum.KeyCode.Escape then
            playerState.appearanceListening = false
            refreshAppearanceKey()
            return
        end
        if input.KeyCode == Enum.KeyCode.Unknown then return end

        playerState.appearanceListening = false
        setUIBind(input.KeyCode)
        return
    end

    if playerState.listening then
        if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
        if input.KeyCode == Enum.KeyCode.Escape then
            playerState.listening = nil
            refreshKeyButtons()
            return
        end
        if input.KeyCode == Enum.KeyCode.Unknown
            or input.KeyCode == Enum.KeyCode.RightShift
            or input.KeyCode == playerState.uiKey then
            return
        end

        local target = playerState.listening
        playerState.listening = nil
        playerState.keyCaptureGuard = os.clock()
        setBind(target, input.KeyCode)
        return
    end

    if not isPC or gameProcessed then return end
    if input.KeyCode == playerState.noclipKey then
        setNoclip(not playerState.noclip)
    elseif input.KeyCode == playerState.flyKey then
        setFly(not playerState.fly)
    end
end))

table.insert(playerState.connections, UserInputService.InputChanged:Connect(function(input)
    if not activeSlider then return end

    if input.UserInputType == Enum.UserInputType.MouseMovement then
        if not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
            activeSlider = nil
            return
        end
        activeSlider.updateFromInput(input)
    elseif input.UserInputType == Enum.UserInputType.Touch then
        activeSlider.updateFromInput(input)
    end
end))

table.insert(playerState.connections, UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        activeSlider = nil
    end
end))

table.insert(playerState.connections, UserInputService.JumpRequest:Connect(function()
    if playerState.seatCarrier and not playerState.fly and not playerState.stopped then
        requestCarrierJump()
    end
end))

table.insert(playerState.connections, player.CharacterAdded:Connect(function()
    setAutoCarHold(false)
    restoreSeatCarrier(true)
    if playerState.autoCar then
        releaseAutoCarToken(playerState.autoCar, true)
    end
    if playerState.swingToken then
        returnSwingToken(playerState.swingToken)
        playerState.swingToken = nil
    end
    stopCarrierAnimation()
    playerState.teleporting = false
    playerState.autoSeatBusy = false
    playerState.autoSeatActive = false
    playerState.autoSeatSeat = nil
    playerState.autoSeatOrigin = nil
    playerState.autoSeatRetryAt = nil
    playerState.autoSeatReleaseAt = nil
    playerState.pendingFly = false
    playerState.jumpLockHeight = nil
    playerState.jumpLockPower = nil
    playerState.noclipOriginal = {}
    playerState.flyVelocity = nil
    playerState.flyGyro = nil
    playerState.speedVelocity = nil
    playerState.seatHold = nil
    playerState.seatGyro = nil
    playerState.carrierAirborne = false
    playerState.carrierVerticalVelocity = 0

    task.delay(0.25, function()
        if playerState.stopped then return end
        applyWalkSpeed()
        if playerState.noclip then applyNoclip() end
        if playerState.fly then setupFly() end
    end)
end))

-- The swing seats are invisible, dynamic and small. The real server-visible
-- token is the seat itself: get near one so the server makes us its network
-- owner, sit on it, detach the swing mesh from it, then move the seat. The
-- character stays Seated and follows the seat, so the server sees the real
-- position instead of the playground. The visible mesh and ropes never move.
local function findServerSwingSeat()
    local _, _, root = getCharacter()
    if not root then return nil end
    local playground = workspace:FindFirstChild("PlayGround")
    if not playground then return nil end
    local best, bestDist
    for _, seat in ipairs(playground:GetDescendants()) do
        if isServerSeatToken(seat) and seat.Occupant == nil and seatFamilyFree(seat) then
            local distance = (seat.Position - root.Position).Magnitude
            if not bestDist or distance < bestDist then
                best = seat
                bestDist = distance
            end
        end
    end
    return best
end

local function markServerSeatActive(seat)
    playerState.autoSeatSeat = seat
    playerState.autoSeatActive = true
    playerState.autoSeatLogged = false
end

-- Move an already-detached held seat back under the player and sit again. This
-- is the normal path after a speed drop: no trip to the playground is needed.
local function tryReuseHeldSeat()
    local token = playerState.swingToken
    local seat = token and token.seat
    if not token or not seat or not seat.Parent or seat.Occupant ~= nil then
        return false
    end
    local _, hum, root = getCharacter()
    if not hum or not root or hum.Health <= 0 or hum.Sit then return false end
    if (seat.Position - root.Position).Magnitude > 160 then
        returnSwingToken(token)
        playerState.swingToken = nil
        return false
    end

    local target = root.Position - Vector3.new(0, 1.6, 0)
    local look = flatUnit(root.CFrame.LookVector)
    if look.Magnitude < 0.1 then look = Vector3.new(0, 0, -1) end
    seat.Disabled = false
    pcall(function()
        seat.CFrame = CFrame.lookAt(target, target + look)
        seat.CanCollide = false
        seat.Transparency = 1
        seat.AssemblyLinearVelocity = Vector3.zero
        seat.AssemblyAngularVelocity = Vector3.zero
    end)
    task.wait(0.08)
    pcall(function() seat:Sit(hum) end)
    task.wait(0.4)
    if not (hum.Sit and hum.SeatPart == seat) then
        seat.Disabled = true
        return false
    end
    local carrier = prepareSeatCarrier(seat)
    if not carrier then
        pcall(function() hum.Sit = false end)
        task.wait(0.08)
        seat.Disabled = true
        return false
    end
    markServerSeatActive(seat)
    ensureSpeedVelocity()
    return true
end

-- First acquisition. Walk/step to a real swing seat while still unseated so the
-- server grants us network ownership, sit on it, detach the visible swing from
-- the seat, then move the seat (with the seated character) back to the point
-- where speed was raised. The server follows the seat, not the old playground.
local function acquireSwingSeat(origin)
    local character, hum, root = getCharacter()
    if not character or not hum or not root or hum.Health <= 0 or hum.Sit then return false end
    local seat = findServerSwingSeat()
    if not seat then return false end
    local target = seat.Position + Vector3.new(0, 2.2, 0)
    local guard = 0

    seat.Disabled = true
    while (root.Position - target).Magnitude > 4 and guard < 40 do
        if playerState.stopped or playerState.teleporting
            or not playerState.autoSeatBusy or not needsSeatToken()
            or not root.Parent or not hum.Parent then
            return false
        end
        local currentChar, currentHum, currentRoot = getCharacter()
        if currentChar ~= root.Parent or currentHum ~= hum then return false end
        local delta = target - currentRoot.Position
        local step = math.min(delta.Magnitude, 80)
        local pos = currentRoot.Position + delta.Unit * step
        currentRoot.CFrame = CFrame.new(pos, pos + currentRoot.CFrame.LookVector)
        guard += 1
        task.wait(0.45)
    end
    if (root.Position - target).Magnitude > 8 then return false end

    -- A nearby swing may have auto-seated us on the way. Use only the chosen
    -- seat, otherwise stand up and retry manually.
    if hum.Sit and hum.SeatPart ~= seat then
        pcall(function() hum.Sit = false end)
        task.wait(0.2)
    end
    seat.Disabled = false
    pcall(function() seat:Sit(hum) end)
    task.wait(0.5)
    if not (hum.Sit and hum.SeatPart == seat) then
        seat.Disabled = true
        return false
    end

    local carrier = prepareSeatCarrier(seat)
    if not carrier then
        pcall(function() hum.Sit = false end)
        task.wait(0.1)
        seat.Disabled = true
        return false
    end

    -- The seat is now detached from the visible swing and network-owned. Move
    -- the real seat (and the welded character) back to the original spot.
    local offset = carrier.seatRootOffset or 1.6
    local look = flatUnit(origin.LookVector)
    if look.Magnitude < 0.1 then look = Vector3.new(0, 0, -1) end
    local seatPos = origin.Position - Vector3.new(0, offset, 0)
    pcall(function()
        seat.CFrame = CFrame.lookAt(seatPos, seatPos + look)
        root.CFrame = origin
    end)
    destroySpeedVelocity()
    playerState.carrierLastFloor = nil
    local originFloor = carrierFloorY(
        character,
        origin.Position.X,
        origin.Position.Z,
        origin.Position.Y + 4
    )
    if originFloor then
        carrier.groundOffset = math.clamp(origin.Position.Y - originFloor, 1.5, 4.5)
        playerState.carrierGroundOffset = carrier.groundOffset
    end
    carrier.seatRootOffset = root.Position.Y - seat.Position.Y
    task.wait(0.18)
    if not (hum.Sit and hum.SeatPart == seat) then
        return false
    end
    markServerSeatActive(seat)
    ensureSpeedVelocity()
    return true
end

-- Real car token. Unlike the playground swing, the car is a free unanchored
-- vehicle assembly: the server replicates the chassis and the seated player
-- follows. The car body is hidden locally so the player sees a running
-- character, while the server/other clients still see a legitimate car.
local function findAutoCarModel()
    local folder = workspace:FindFirstChild("Cars")
    if not folder then return nil end
    for _, model in ipairs(folder:GetChildren()) do
        local owner = model:GetAttribute("OwnerUserId")
        if owner == nil or tostring(owner) == tostring(player.UserId) then
            local seat = model:FindFirstChild("DriverSeat", true)
            local chassis = model:FindFirstChild("Chassis", true)
            if seat and seat:IsA("BasePart") and chassis and chassis:IsA("BasePart") then
                return model, seat, chassis
            end
        end
    end
    return nil
end

local function hideAutoCarParts(token)
    if not token or token.hidden then return end
    token.hidden = {}
    for _, part in ipairs(token.model:GetDescendants()) do
        if part:IsA("BasePart") then
            token.hidden[part] = {
                transparency = part.Transparency,
                canCollide = part.CanCollide,
            }
            pcall(function()
                part.Transparency = 1
                part.CanCollide = false
            end)
        end
    end
end

local function drawAutoCarToken(token)
    if not token then return end
    if token.seat and token.seat.Parent then
        pcall(function() token.seat.Disabled = true end)
    end
    hideAutoCarParts(token)
    playerState.autoCarActive = false
end

local function ensureAutoCarToken()
    local current = playerState.autoCar
    if current and current.model and current.model.Parent
        and current.seat and current.seat.Parent
        and current.chassis and current.chassis.Parent then
        return current
    end
    playerState.autoCar = nil

    local model, seat, chassis = findAutoCarModel()
    local spawned = false
    if not model then
        local rf = remotes.garage
        if not rf then return nil end
        local ok = pcall(function()
            rf:InvokeServer("Spawn", "Metro")
        end)
        if not ok then return nil end
        spawned = true
        for _ = 1, 60 do
            task.wait(0.1)
            model, seat, chassis = findAutoCarModel()
            if model then break end
        end
    end
    if not model or not seat or not chassis then return nil end

    local carId = player:GetAttribute("UHSpawnedCar")
    local token = {
        model = model,
        seat = seat,
        chassis = chassis,
        spawned = spawned,
        carId = carId,
        originalChassisCFrame = chassis.CFrame,
        originalSeatCFrame = seat.CFrame,
        hidden = nil,
    }
    playerState.autoCar = token
    playerState.autoCarSpawned = spawned
    drawAutoCarToken(token)
    return token
end

-- A direct CFrame write to a network-owned car is not reliably replicated while
-- the character is welded to its seat: the server keeps the old car position
-- and the character snaps back with it. Drive the real chassis with a temporary
-- BodyVelocity instead, then settle it on the exact target. The car is hidden
-- locally during this short trip.
driveAutoCarTo = function(token, targetCFrame)
    local chassis = token and token.chassis
    if not chassis or not chassis.Parent then return false end
    local targetPos = targetCFrame.Position
    local look = flatUnit(targetCFrame.LookVector)
    if look.Magnitude < 0.1 then look = Vector3.new(0, 0, -1) end
    local bv = Instance.new("BodyVelocity")
    bv.Name = "ObdurateAutoCarMove"
    bv.MaxForce = Vector3.new(1e6, 1e6, 1e6)
    bv.P = 10000
    bv.Velocity = Vector3.zero
    bv.Parent = chassis
    local deadline = os.clock() + 3.5
    while os.clock() < deadline do
        local delta = targetPos - chassis.Position
        local dist = delta.Magnitude
        if dist < 1.5 then break end
        bv.Velocity = delta.Unit * math.clamp(dist * 12, 250, 2200)
        task.wait(0.02)
        if not chassis.Parent then break end
    end
    bv:Destroy()
    pcall(function()
        chassis.AssemblyLinearVelocity = Vector3.zero
        chassis.AssemblyAngularVelocity = Vector3.zero
        chassis.CFrame = CFrame.lookAt(targetPos, targetPos + look)
    end)
    task.wait(0.04)
    return (chassis.Position - targetPos).Magnitude < 8
end

local function tryReuseAutoCar()
    local token = playerState.autoCar
    if not token or not token.model or not token.model.Parent
        or not token.seat or not token.seat.Parent
        or not token.chassis or not token.chassis.Parent then
        return false
    end
    if token.seat.Occupant ~= nil then return false end
    local _, hum, root = getCharacter()
    if not hum or not root or hum.Health <= 0 or hum.Sit then return false end
    if (token.chassis.Position - root.Position).Magnitude > 240 then
        return false
    end

    local targetRoot = root.CFrame
    hideAutoCarParts(token)
    token.seat.Disabled = true
    local look = flatUnit(targetRoot.LookVector)
    if look.Magnitude < 0.1 then look = Vector3.new(0, 0, -1) end
    pcall(function()
        local pos = targetRoot.Position - Vector3.new(0, 2.4, 0)
        token.chassis.CFrame = CFrame.lookAt(pos, pos + look)
        token.chassis.AssemblyLinearVelocity = Vector3.zero
        token.chassis.AssemblyAngularVelocity = Vector3.zero
    end)
    task.wait(0.08)
    token.seat.Disabled = false
    pcall(function() token.seat:Sit(hum) end)
    task.wait(0.45)
    if not (hum.Sit and hum.SeatPart == token.seat) then
        token.seat.Disabled = true
        return false
    end

    -- Once seated the car becomes network-owned. The server may have kept the
    -- car at its old spot, so drive the real chassis back to the player.
    playerState.carrierTeleporting = true
    destroySpeedVelocity()
    local offset = math.clamp(targetRoot.Position.Y - token.chassis.Position.Y, 1.5, 4.5)
    local targetPos = targetRoot.Position - Vector3.new(0, offset, 0)
    driveAutoCarTo(token, CFrame.lookAt(targetPos, targetPos + look))
    playerState.carrierTeleporting = false
    pcall(function() root.CFrame = targetRoot end)
    playerState.carrierLastFloor = nil
    task.wait(0.12)
    if not (hum.Sit and hum.SeatPart == token.seat) then
        token.seat.Disabled = true
        return false
    end
    local carrier = prepareSeatCarrier(token.seat)
    if not carrier then
        pcall(function() hum.Sit = false end)
        task.wait(0.08)
        token.seat.Disabled = true
        return false
    end
    playerState.autoCarActive = true
    markServerSeatActive(token.seat)
    ensureSpeedVelocity()
    return true
end

local function acquireAutoCar(origin)
    local token = ensureAutoCarToken()
    if not token then return false end
    local character, hum, root = getCharacter()
    if not character or not hum or not root or hum.Health <= 0 or hum.Sit then return false end

    token.seat.Disabled = true
    hideAutoCarParts(token)
    local target = token.chassis.Position + Vector3.new(0, 2.4, 0)
    local guard = 0
    while (root.Position - target).Magnitude > 5 and guard < 50 do
        if playerState.stopped or playerState.teleporting
            or not playerState.autoSeatBusy or not needsSeatToken()
            or not root.Parent or not hum.Parent then
            return false
        end
        local currentChar, currentHum, currentRoot = getCharacter()
        if currentChar ~= root.Parent or currentHum ~= hum then return false end
        local delta = target - currentRoot.Position
        local step = math.min(delta.Magnitude, 80)
        local pos = currentRoot.Position + delta.Unit * step
        currentRoot.CFrame = CFrame.new(pos, pos + currentRoot.CFrame.LookVector)
        guard += 1
        task.wait(0.45)
    end
    if (root.Position - target).Magnitude > 8 then return false end

    if hum.Sit and hum.SeatPart ~= token.seat then
        pcall(function() hum.Sit = false end)
        task.wait(0.2)
    end
    token.seat.Disabled = false
    pcall(function() token.seat:Sit(hum) end)
    task.wait(0.5)
    if not (hum.Sit and hum.SeatPart == token.seat) then
        token.seat.Disabled = true
        return false
    end

    -- Move the real car and the welded character back to the original point.
    -- A direct CFrame write is dropped by the server, so drive the hidden
    -- chassis with a short, strong BodyVelocity and then settle it.
    local look = flatUnit(origin.LookVector)
    if look.Magnitude < 0.1 then look = Vector3.new(0, 0, -1) end
    local offset = math.max(1.5, hum.RootPart and (hum.RootPart.Position.Y - token.chassis.Position.Y) or 2.4)
    playerState.carrierTeleporting = true
    destroySpeedVelocity()
    local targetPos = origin.Position - Vector3.new(0, offset, 0)
    driveAutoCarTo(token, CFrame.lookAt(targetPos, targetPos + look))
    playerState.carrierTeleporting = false
    pcall(function() root.CFrame = origin end)
    playerState.carrierLastFloor = nil
    task.wait(0.18)
    if not (hum.Sit and hum.SeatPart == token.seat) then return false end

    local carrier = prepareSeatCarrier(token.seat)
    if not carrier then
        pcall(function() hum.Sit = false end)
        token.seat.Disabled = true
        return false
    end
    carrier.moverOffset = root.Position.Y - token.chassis.Position.Y
    carrier.seatRootOffset = root.Position.Y - token.seat.Position.Y
    local floorY = carrierFloorY(character, origin.Position.X, origin.Position.Z, origin.Position.Y + 4)
    if floorY then
        carrier.groundOffset = math.clamp(origin.Position.Y - floorY, 1.5, 4.5)
        playerState.carrierGroundOffset = carrier.groundOffset
    end
    playerState.autoCarActive = true
    markServerSeatActive(token.seat)
    ensureSpeedVelocity()
    return true
end

-- Auto-seat for untrusted high speed. It uses a real car because playground
-- swing seats are held by server-side rope welds: their local CFrame changed
-- for us but the server still kept the character at the playground. A car
-- chassis is a free vehicle assembly, so the movement is genuinely replicated.
requestAutoSeat = function()
    if playerState.stopped or playerState.fly or playerState.autoSeatBusy
        or playerState.teleporting then
        return
    end
    if playerState.autoSeatRetryAt and os.clock() < playerState.autoSeatRetryAt then
        return
    end
    if not needsSeatToken() then return end

    local _, hum, root = getCharacter()
    if not hum or not root or hum.Health <= 0 then return end

    local existingSeat = getSeatCarrier(hum)
    if existingSeat then
        markServerSeatActive(existingSeat)
        ensureSpeedVelocity()
        if playerState.pendingFly then
            playerState.pendingFly = false
            setFly(true)
        end
        return
    end
    if hum.Sit then return end

    playerState.autoSeatBusy = true
    playerState.autoSeatOrigin = root.CFrame
    if playerState.speedMode ~= "velocity" then
        playerState.speedMode = "velocity"
        refreshSpeedModeUI()
    end
    if not playerState.autoSeatLogged then
        playerState.autoSeatLogged = true
        log("20+ avto-seat: real car tayyorlanmoqda...", T.muted)
    end

    task.spawn(function()
        local origin = playerState.autoSeatOrigin
        local ok = tryReuseAutoCar()
        if not ok then
            if playerState.autoCar then
                releaseAutoCarToken(playerState.autoCar, true)
            end
            ok = acquireAutoCar(origin or root.CFrame)
        end
        if not playerState.autoSeatBusy then
            if playerState.autoCar then
                releaseAutoCarToken(playerState.autoCar, true)
            end
            return
        end
        if ok then
            playerState.autoSeatBusy = false
            playerState.autoSeatOrigin = nil
            playerState.autoSeatRetryAt = nil
            playerState.autoSeatReleaseAt = nil
            log("server-visible car tayyor • server sizni shu joyda ko'radi", T.success)
            ensureSpeedVelocity()
            if playerState.pendingFly then
                playerState.pendingFly = false
                setFly(true)
            end
        else
            playerState.autoSeatBusy = false
            playerState.autoSeatOrigin = nil
            playerState.autoSeatRetryAt = os.clock() + 3
            local _, currentHum, currentRoot = getCharacter()
            if currentHum and currentHum.Sit then
                pcall(function() currentHum.Sit = false end)
                task.wait(0.08)
            end
            if playerState.autoCar then
                releaseAutoCarToken(playerState.autoCar, true)
            end
            if origin and currentRoot and not (currentHum and currentHum.Sit) then
                pcall(function() currentRoot.CFrame = origin end)
            end
            log("Real car tayyorlanmadi • qayta urinaman", T.danger)
        end
    end)
end

table.insert(playerState.connections, RunService.Heartbeat:Connect(function()
    if playerState.stopped then return end

    if playerState.fly then
        updateFly()
    else
        updateSpeedVelocity()
    end

    local now = os.clock()
    if now - playerState.lastApply < 0.15 then return end
    playerState.lastApply = now
    applyWalkSpeed()
    if playerState.noclip then applyNoclip() end
end))

function playerState.stop()
    if playerState.stopped then return end
    playerState.stopped = true
    activeSlider = nil
    playerState.listening = nil
    playerState.appearanceListening = false
    stopSpectate(true)
    destroySpeedVelocity()
    setAutoCarHold(false)
    restoreSeatCarrier(true)
    playerState.autoSeatReleaseAt = nil
    if playerState.autoCar then
        releaseAutoCarToken(playerState.autoCar, true)
    end
    if playerState.swingToken then
        returnSwingToken(playerState.swingToken)
        playerState.swingToken = nil
    end

    if playerState.noclip then
        playerState.noclip = false
        applyNoclip()
    end
    if playerState.fly then
        playerState.fly = false
        destroyFly()
    end

    local _, hum = getCharacter()
    if hum and playerState.baseWalkSpeed then
        pcall(function()
            hum.WalkSpeed = playerState.baseWalkSpeed
        end)
    end

    for _, connection in ipairs(playerState.connections) do
        pcall(function()
            connection:Disconnect()
        end)
    end
    playerState.connections = {}
end

refreshNoclipUI()
refreshFlyUI(false)
refreshKeyButtons()
refreshSpeedModeUI()
refreshAppearanceKey()

task.defer(function()
    applyWalkSpeed()
end)

return {
    page = playerPage,
    appearancePage = appearancePage,
    state = playerState,
    setWalkSpeed = function(value)
        walkSlider.set(value)
    end,
    getWalkSpeed = function()
        return playerState.walkSpeed
    end,
    setSpeedMode = setSpeedMode,
    getSpeedMode = function()
        return playerState.speedMode
    end,
    getSpeedTarget = function()
        local _, hum = getCharacter()
        if hum and hum.Sit and hum.SeatPart then
            return "seat"
        end
        return "foot"
    end,
    getMalibuTrusted = function()
        return playerState.malibuTrusted
    end,
    setNoclip = setNoclip,
    getNoclip = function()
        return playerState.noclip
    end,
    setFly = setFly,
    getFly = function()
        return playerState.fly
    end,
    setNoclipKey = function(name)
        local ok, code = pcall(function() return Enum.KeyCode[name] end)
        if ok and code then setBind("noclip", code) end
    end,
    getNoclipKey = function()
        return playerState.noclipKey.Name
    end,
    setFlyKey = function(name)
        local ok, code = pcall(function() return Enum.KeyCode[name] end)
        if ok and code then setBind("fly", code) end
    end,
    getFlyKey = function()
        return playerState.flyKey.Name
    end,
    setFlySpeed = function(value)
        flySpeedSlider.set(value)
    end,
    getFlySpeed = function()
        return playerState.flySpeed
    end,
    startSpectate = startSpectate,
    stopSpectate = stopSpectate,
    getSpectating = function()
        return spectatingPlayer
    end,
    copyAvatar = copyAvatarFrom,
    setHeadless = function(enabled)
        return setAvatarTweak("headless", enabled)
    end,
    setKorbloxLeg = function(enabled)
        return setAvatarTweak("korblox", enabled)
    end,
    getAvatarTweaks = function()
        return {
            headless = avatarTweaks.headless.enabled == true,
            korbloxLeg = avatarTweaks.korblox.enabled == true,
            savedHead = avatarTweaks.headless.saved,
            savedRightLeg = avatarTweaks.korblox.saved,
        }
    end,
    selectPlayer = setPlayerSelected,
    getSelectedPlayers = function()
        local copy = {}
        for i, p in ipairs(selectedPlayers) do copy[i] = p end
        return copy
    end,
    getSelectedPlayerNames = function()
        local names = {}
        for i, p in ipairs(selectedPlayers) do names[i] = p.Name end
        return names
    end,
    clearSelectedPlayers = function()
        selectedPlayers = {}
        syncPlayerSelection()
    end,
    openAvatarModal = openAvatarModal,
    closeAvatarModal = closeAvatarModal,
    getAvatarModalState = getAvatarModalState,
    saveAvatarFile = saveAvatarOfPlayer,
    loadAvatarFile = loadSavedAvatar,
    listAvatarFiles = avatarListFiles,
    getAvatarMainPath = avatarMainPath,
    getAvatarSaveStatus = function()
        return avatarLastSaveAt, avatarMainPath()
    end,
    refreshPlayerList = refreshPlayerList,
    refreshAvatarTweakUI = refreshAvatarTweakUI,
    updateAvatarSaveStatus = updateAvatarSaveStatus,
    setTheme = function(name)
        applyTheme(name)
    end,
    getTheme = function()
        return playerState.theme
    end,
    setFont = function(name)
        applyFont(name)
    end,
    getFont = function()
        return playerState.font
    end,
    setUITransparency = function(value)
        uiTransparencySlider.set(value)
    end,
    getUITransparency = function()
        return playerState.uiTransparency
    end,
    setBackgroundImage = function(value)
        bgBox.Text = tostring(value or "")
        setBackgroundImage(value)
    end,
    getBackgroundImage = function()
        return playerState.backgroundImage
    end,
    getUIKey = function()
        return playerState.uiKey
    end,
    setUIKey = function(keyCode)
        if typeof(keyCode) == "EnumItem" then
            setUIBind(keyCode)
        end
    end,
    refreshAppearance = refreshAppearance,
    applyUITransparency = applyUITransparency,
    saveProfile = saveProfile,
    refreshProfile = profileRefresh,
    refresh = function()
        applyWalkSpeed()
        if playerState.noclip then applyNoclip() end
        if playerState.fly then setupFly() end
        refreshNoclipUI()
        refreshFlyUI(false)
        refreshKeyButtons()
        refreshSpeedModeUI()
        profileRefresh()
        if refreshAvatarTweakUI then refreshAvatarTweakUI() end
        if updateAvatarSaveStatus then updateAvatarSaveStatus() end
        if cardIsOpen(playersGroup) and refreshPlayerList then
            local okList = pcall(refreshPlayerList)
            if not okList then end
        end
        if avatarModal and avatarModal.Visible then
            layoutAvatarModal()
            if avatarModalTab == "players" then
                buildAvatarPlayerRows()
            elseif refreshSavedAvatarList then
                refreshSavedAvatarList()
            end
        end
    end,
    -- firesignal is a silent no-op in this executor, so these call the same validated
    -- logic the hidden buttons use directly, instead of "clicking" them synthetically.
    fireCarry = function()
        if #selectedPlayers < 1 then
            log("Carry: playerni tanlang", T.danger)
            return false, "no_selection"
        end
        if #selectedPlayers > MAX_PLAYER_SELECTION then
            log("Carry: maksimum " .. MAX_PLAYER_SELECTION .. " ta player", T.danger)
            return false, "too_many"
        end
        local targets = table.clone(selectedPlayers)
        task.spawn(function()
            sendCarryBatch(targets)
        end)
        return true
    end,
    fireTeleportToPlayer = function()
        doTeleportToSelected()
    end,
    stop = playerState.stop,
}
end)()

--------------------------------------------------------------------------------
-- piano tab
-- Custom music player for the Piano Bundle. It sits the player on the piano
-- bench, sends notes through the game's GlobalPianoConnector, and plays the
-- same piano samples locally so the player hears their own song immediately.
--------------------------------------------------------------------------------

local pianoTools = (function()
local pianoPage = page("Piano")
pageTitle(pianoPage, "PIANO", "custom music player • GlobalPianoConnector")

local PIANO_SOUND_IDS = {
    "233836579", "233844049", "233845680",
    "233852841", "233854135", "233856105",
}
local PIANO_DEFAULT_OCTAVE = 4
local PIANO_MIN_BPM, PIANO_MAX_BPM = 60, 240

local pianoState = {
    seated = false,
    activated = false,
    playing = false,
    loop = false,
    bpm = 140,
    selectedPreset = nil,
    programmaticText = nil,
    generation = 0,
    currentIndex = 0,
    total = 0,
    busySit = false,
    sounds = {},
    connections = {},
    activeSlider = nil,
    lastCheck = 0,
    stopped = false,
}

local PRESETS = {
    {
        name = "HAPPY B-DAY",
        notes = "G4/ G4/ A4 G4/ C5/ B4= - G4/ G4/ A4 G4/ D5/ C5= - G4/ G4/ G5/ E5/ C5/ B4/ A4= - F5/ F5/ E5/ C5/ D5/ C5=",
    },
    {
        name = "FUR ELISE",
        notes = "E5/ D#5/ E5/ D#5/ E5/ B4/ D5/ C5/ A4= - C4/ E4/ A4/ B4= - E4/ G#4/ B4/ C5= - E4/ E5/ D#5/ E5/ D#5/ E5/ B4/ D5/ C5/ A4=",
    },
    {
        name = "ODE TO JOY",
        notes = "E4 E4 F4 G4 G4 F4 E4 D4 C4 C4 D4 E4 E4= D4/ D4= E4 E4 F4 G4 G4 F4 E4 D4 C4 C4 D4 E4 D4= C4/ C4=",
    },
    {
        name = "TWINKLE",
        notes = "C4 C4 G4 G4 A4 A4 G4= F4 F4 E4 E4 D4 D4 C4= G4 G4 F4 F4 E4 E4 D4= G4 G4 F4 F4 E4 E4 D4= C4 C4 G4 G4 A4 A4 G4= F4 F4 E4 E4 D4 D4 C4=",
    },
    {
        name = "MEGALOVANIA",
        notes = "D4/ D4/ D5= A4= -/ G#4= -/ G4= -/ F4= -/ D4/ F4/ G4= -/ C4/ C4/ D5= A4= -/ G#4= -/ G4= -/ F4= -/ D4/ F4/ G4=",
    },
    {
        name = "C SCALE",
        notes = "C4 D4 E4 F4 G4 A4 B4 C5= B4 A4 G4 F4 E4 D4 C4=",
    },
}

local PIANO_TEST_NOTES = {
    { "C4", 25 }, { "D4", 27 }, { "E4", 29 }, { "F4", 30 },
    { "G4", 32 }, { "A4", 34 }, { "B4", 36 }, { "C5", 37 },
}

--------------------------------------------------------------------------------
-- helpers: notes, seats, sounds
--------------------------------------------------------------------------------

local PIANO_PITCH = { C = 0, D = 2, E = 4, F = 5, G = 7, A = 9, B = 11 }

local function parsePianoNote(token)
    if not token or token == "" then return nil end
    if token:match("^%d+$") then
        local n = tonumber(token)
        if n and n >= 1 and n <= 61 then return n end
        return nil
    end
    local letter, accidental, octaveText = token:match("^([A-Ga-g])([#b]?)(%d?)$")
    if not letter then return nil end
    local pitch = PIANO_PITCH[string.upper(letter)]
    if pitch == nil then return nil end
    if accidental == "#" then
        pitch += 1
    elseif accidental == "b" then
        pitch -= 1
    end
    local octave = tonumber(octaveText)
    if not octave then octave = PIANO_DEFAULT_OCTAVE end
    local note = (octave - 2) * 12 + pitch + 1
    if note < 1 or note > 61 then return nil end
    return math.floor(note + 0.5)
end

-- Tokens are separated by spaces / commas / newlines, "|" is ignored as a
-- bar line. A trailing "/" halves a step and "=" doubles it. "-", ".", "_",
-- "~" and "0" are rests. "C4+E4+G4" plays a chord on the same step.
local function parsePianoSong(text)
    local events = {}
    local invalid = 0
    local cleaned = tostring(text or ""):gsub("|", " "):gsub(",", " ")
    for raw in cleaned:gmatch("%S+") do
        local token = raw
        local beats = 1
        if token:sub(-1) == "/" then
            beats = 0.5
            token = token:sub(1, -2)
        elseif token:sub(-1) == "=" then
            beats = 2
            token = token:sub(1, -2)
        end
        if token == "" or token == "-" or token == "." or token == "_" or token == "~" or token == "0" then
            events[#events + 1] = { notes = {}, beats = beats, text = "-" }
        else
            local notes = {}
            local parts = {}
            local bad = false
            for part in token:gmatch("[^+]+") do
                local n = parsePianoNote(part)
                if n then
                    notes[#notes + 1] = n
                    parts[#parts + 1] = string.upper(part)
                else
                    bad = true
                end
            end
            if bad or #notes == 0 then
                invalid += 1
            else
                events[#events + 1] = {
                    notes = notes,
                    beats = beats,
                    text = table.concat(parts, "+"),
                }
            end
        end
    end
    local totalNotes = 0
    for _, ev in ipairs(events) do
        totalNotes += #ev.notes
    end
    return events, invalid, totalNotes
end

local function getPianoSeat(preferPiano)
    local bundle = workspace:FindFirstChild("Piano Bundle")
    if not bundle then return nil end
    local order = preferPiano and { "Piano", "Keyboard" } or { "Keyboard", "Piano" }
    for _, name in ipairs(order) do
        local model = bundle:FindFirstChild(name)
        local bench = model and model:FindFirstChild("Bench")
        local seat = bench and bench:FindFirstChild("Seat")
        if seat and seat:IsA("Seat") then
            return seat
        end
    end
    return nil
end

local function getCharacterParts()
    local char = player.Character
    if not char then return nil, nil, nil end
    return char, char:FindFirstChildOfClass("Humanoid"), char:FindFirstChild("HumanoidRootPart")
end

local function getPianoGuiInner()
    local pg = playerGui:FindFirstChild("PianoGui")
    return pg and pg:FindFirstChild("PianoGui")
end

local function getPianoGuiActivated()
    local inner = getPianoGuiInner()
    if not inner then return false end
    return inner.Position.Y.Offset < -190
end

local function getPianoSeatState()
    local _, hum = getCharacterParts()
    if not hum then return false end
    local seatPart = hum.SeatPart
    if hum.Sit ~= true or not seatPart then return false end
    local bundle = workspace:FindFirstChild("Piano Bundle")
    if not bundle then return false end
    return seatPart:IsDescendantOf(bundle) == true
end

local function waitForPianoActivation(timeout)
    local deadline = os.clock() + (timeout or 1.5)
    repeat
        if getPianoGuiActivated() then return true end
        task.wait(0.08)
    until os.clock() >= deadline
    return getPianoGuiActivated()
end

local pianoSoundHost = Instance.new("Folder")
pianoSoundHost.Name = "ObduratePianoSounds"
pianoSoundHost.Parent = gui

local function trimPianoSounds()
    while #pianoState.sounds > 24 do
        local old = table.remove(pianoState.sounds)
        if old then
            pcall(function()
                old:Stop()
                old:Destroy()
            end)
        end
    end
end

-- Mirrors the game's PianoGui.PlayNoteSound for local playback. The server
-- skips echoing a "play" event back to the sender, so without this the hub
-- would be the only player who cannot hear the song they started.
local function playLocalPianoSound(note)
    if player:GetAttribute("PianoSoundEnabled") == false then return end
    if not pianoSoundHost or not pianoSoundHost.Parent then return end
    local v1 = (note - 1) % 12 + 1
    local v2 = math.ceil(note / 12)
    local v3 = math.ceil(v1 / 2)
    local v4 = (v2 - 1) * 16 + 8 * (1 - v1 % 2)
    local sound = Instance.new("Sound")
    sound.Name = "PianoNote"
    sound.SoundId = "rbxassetid://" .. PIANO_SOUND_IDS[v3]
    if PIANO_SOUND_IDS[v3] == "233845680" then
        sound.SoundId = "rbxassetid://233844049"
        sound.PlaybackSpeed = 1.12246
    end
    sound.TimePosition = math.max(0, v4 + (v2 - 0.9) / 15)
    sound.Parent = pianoSoundHost
    sound:Play()
    table.insert(pianoState.sounds, 1, sound)
    trimPianoSounds()
    task.delay(4, function()
        if sound and sound.Parent then
            sound:Stop()
            sound:Destroy()
        end
    end)
end

local PIANO_BLACK_KEYS = { [2] = true, [4] = true, [7] = true, [9] = true, [11] = true }

local function highlightPianoKey(note)
    local inner = getPianoGuiInner()
    if not inner then return end
    local keys = inner:FindFirstChild("Keys")
    local key = keys and keys:FindFirstChild(tostring(note))
    if not key or not key:IsA("GuiObject") then return end
    local black = PIANO_BLACK_KEYS[note % 12] == true
    if black then
        key.BackgroundColor3 = Color3.fromRGB(50, 50, 50)
    else
        key.BackgroundColor3 = Color3.fromRGB(200, 200, 200)
    end
    task.delay(0.35, function()
        if key and key.Parent then
            key.BackgroundColor3 = black and Color3.new(0, 0, 0) or Color3.new(1, 1, 1)
        end
    end)
end

local function playNote(note)
    if type(note) ~= "number" then return end
    playLocalPianoSound(note)
    highlightPianoKey(note)
    local connector = workspace:FindFirstChild("GlobalPianoConnector")
    if connector and connector:IsA("RemoteEvent") then
        pcall(function()
            connector:FireServer("play", note)
        end)
    end
end

--------------------------------------------------------------------------------
-- UI: piano control (left column)
--------------------------------------------------------------------------------

local controlGroup = libraryGroup(
    pianoPage,
    "PIANO CONTROL",
    UDim2.fromOffset(14, 55),
    UDim2.new(0.5, -20, 0, 332)
)

local pianoStatusLabel = label(controlGroup, {
    text = "holat: tekshirilmoqda...",
    color = T.gold,
    size = 9,
    font = FONT_BOLD,
    bold = true,
    pos = UDim2.fromOffset(9, 36),
    sz = UDim2.new(1, -18, 0, 16),
    truncate = true,
})
pianoStatusLabel.ZIndex = 7

local pianoStatusHint = label(controlGroup, {
    text = "PIANOGA O'TIRISH tugmasini bosing",
    color = T.muted,
    size = 8,
    font = FONT,
    pos = UDim2.fromOffset(9, 53),
    sz = UDim2.new(1, -18, 0, 14),
    truncate = true,
})

local sitPianoButton = button(controlGroup, {
    text = "PIANOGA O'TIRISH",
    sz = UDim2.new(0.5, -13, 0, 28),
    pos = UDim2.fromOffset(9, 72),
    color = T.ice,
    strokeColor = T.ice,
    textColor = T.ink,
    textSize = 8,
    corner = 3,
    z = 8,
})
sitPianoButton.ZIndex = 8

local leavePianoButton = button(controlGroup, {
    text = "TURISH",
    sz = UDim2.new(0.5, -13, 0, 28),
    pos = UDim2.new(0.5, 4, 0, 72),
    color = T.surfaceAlt,
    strokeColor = T.danger,
    textColor = T.danger,
    textSize = 9,
    corner = 3,
    z = 8,
})
leavePianoButton.ZIndex = 8

label(controlGroup, {
    text = "tugma sizni pianoga olib borib o'tiradi. musiqa faqat o'tirganda yangraydi.",
    color = T.muted,
    size = 8,
    font = FONT,
    pos = UDim2.fromOffset(9, 106),
    sz = UDim2.new(1, -18, 0, 26),
    wrap = true,
    y = Enum.TextYAlignment.Top,
})

-- Forward declarations for widgets defined later in this IIFE but referenced
-- by the tempo slider callback.
local songStatus

local tempoRow = Instance.new("Frame")
tempoRow.Name = "TempoRow"
tempoRow.BackgroundTransparency = 1
tempoRow.Position = UDim2.fromOffset(9, 140)
tempoRow.Size = UDim2.new(1, -18, 0, 34)
tempoRow.ZIndex = 6
tempoRow.Parent = controlGroup

local tempoName = label(tempoRow, {
    text = "tezlik (bpm)",
    color = T.muted,
    size = 9,
    font = FONT,
    pos = UDim2.fromOffset(0, 0),
    sz = UDim2.new(1, -70, 0, 14),
    truncate = true,
})
tempoName.ZIndex = 7

local tempoValue = label(tempoRow, {
    text = "140 BPM",
    color = T.ice2,
    size = 9,
    font = FONT_BOLD,
    bold = true,
    x = Enum.TextXAlignment.Right,
    pos = UDim2.fromOffset(0, 0),
    sz = UDim2.new(1, 0, 0, 14),
})
tempoValue.ZIndex = 7

local tempoBar = Instance.new("Frame")
tempoBar.Name = "Track"
tempoBar.BackgroundColor3 = T.surfaceAlt
tempoBar.BackgroundTransparency = 0
tempoBar.BorderSizePixel = 0
tempoBar.Position = UDim2.fromOffset(0, 20)
tempoBar.Size = UDim2.new(1, 0, 0, 6)
tempoBar.ZIndex = 7
tempoBar.Parent = tempoRow
corner(tempoBar, 4)
stroke(tempoBar, T.stroke, 1, 0.20)

local tempoFill = Instance.new("Frame")
tempoFill.Name = "Fill"
tempoFill.BackgroundColor3 = T.ice
tempoFill.BorderSizePixel = 0
tempoFill.Size = UDim2.new(0, 0, 1, 0)
tempoFill.ZIndex = 8
tempoFill.Parent = tempoBar
corner(tempoFill, 4)

local tempoKnob = Instance.new("Frame")
tempoKnob.Name = "Knob"
tempoKnob.AnchorPoint = Vector2.new(0.5, 0.5)
tempoKnob.Position = UDim2.new(0, 0, 0.5, 0)
tempoKnob.Size = UDim2.fromOffset(9, 9)
tempoKnob.BackgroundColor3 = T.ice2
tempoKnob.BorderSizePixel = 0
tempoKnob.ZIndex = 9
tempoKnob.Parent = tempoBar
corner(tempoKnob, 5)
stroke(tempoKnob, T.bg0, 1, 0.10)

local tempoHit = Instance.new("TextButton")
tempoHit.Name = "Hit"
tempoHit.BackgroundTransparency = 1
tempoHit.Text = ""
tempoHit.AutoButtonColor = false
tempoHit.Position = UDim2.fromOffset(0, 0)
tempoHit.Size = UDim2.new(1, 0, 0, 34)
tempoHit.ZIndex = 10
tempoHit.Parent = tempoRow

local tempoSlider = {}
function tempoSlider.set(value, silent)
    value = tonumber(value) or 140
    value = math.clamp(value, PIANO_MIN_BPM, PIANO_MAX_BPM)
    value = math.floor(value + 0.5)
    pianoState.bpm = value
    local percent = (value - PIANO_MIN_BPM) / (PIANO_MAX_BPM - PIANO_MIN_BPM)
    tempoFill.Size = UDim2.new(percent, 0, 1, 0)
    tempoKnob.Position = UDim2.new(percent, 0, 0.5, 0)
    tempoValue.Text = tostring(value) .. " BPM"
    tempoValue.TextColor3 = value == 140 and T.ice2 or T.gold
    if not silent and pianoState.playing then
        songStatus.Text = string.format(
            "chalinmoqda • %d BPM%s",
            value,
            pianoState.loop and " • LOOP" or ""
        )
    end
    return value
end

function tempoSlider.updateFromInput(input)
    local width = tempoBar.AbsoluteSize.X
    if width <= 0 then return end
    local percent = math.clamp(
        (input.Position.X - tempoBar.AbsolutePosition.X) / width,
        0,
        1
    )
    tempoSlider.set(PIANO_MIN_BPM + (PIANO_MAX_BPM - PIANO_MIN_BPM) * percent)
end

tempoHit.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        pianoState.activeSlider = tempoSlider
        tempoSlider.updateFromInput(input)
    end
end)

tempoSlider.set(140, true)

local loopButton = Instance.new("TextButton")
loopButton.Name = "LoopToggle"
loopButton.BackgroundTransparency = 1
loopButton.Text = ""
loopButton.AutoButtonColor = false
loopButton.Position = UDim2.fromOffset(9, 198)
loopButton.Size = UDim2.new(1, -18, 0, 24)
loopButton.ZIndex = 8
loopButton.Parent = controlGroup

local loopBox = Instance.new("Frame")
loopBox.Name = "ToggleBox"
loopBox.BackgroundColor3 = T.surfaceAlt
loopBox.BorderSizePixel = 0
loopBox.Position = UDim2.fromOffset(0, 6)
loopBox.Size = UDim2.fromOffset(12, 12)
loopBox.ZIndex = 9
loopBox.Parent = loopButton
corner(loopBox, 2)
stroke(loopBox, T.stroke, 1, 0.20)

local loopCheck = Instance.new("Frame")
loopCheck.Name = "ToggleCheck"
loopCheck.AnchorPoint = Vector2.new(0.5, 0.5)
loopCheck.Position = UDim2.fromScale(0.5, 0.5)
loopCheck.Size = UDim2.new(1, -4, 1, -4)
loopCheck.BackgroundColor3 = T.ice
loopCheck.BorderSizePixel = 0
loopCheck.BackgroundTransparency = 1
loopCheck.ZIndex = 10
loopCheck.Parent = loopBox
corner(loopCheck, 2)

local loopLabel = label(loopButton, {
    text = "LOOP — qayta-qayta",
    color = T.muted,
    size = 9,
    font = FONT,
    pos = UDim2.fromOffset(20, 0),
    sz = UDim2.new(1, -20, 1, 0),
})
loopLabel.ZIndex = 9

label(controlGroup, {
    text = "sinov notalari",
    color = T.muted,
    size = 8,
    font = FONT,
    pos = UDim2.fromOffset(9, 234),
    sz = UDim2.new(1, -18, 0, 12),
})

local testRow = Instance.new("Frame")
testRow.Name = "TestNotes"
testRow.BackgroundTransparency = 1
testRow.Position = UDim2.fromOffset(9, 250)
testRow.Size = UDim2.new(1, -18, 0, 26)
testRow.ZIndex = 6
testRow.Parent = controlGroup

local testNoteButtons = {}
for i, def in ipairs(PIANO_TEST_NOTES) do
    local b = button(testRow, {
        text = def[1],
        sz = UDim2.fromOffset(25, 26),
        pos = UDim2.fromOffset((i - 1) * 29, 0),
        color = T.surfaceAlt,
        strokeColor = T.stroke,
        textColor = T.text,
        textSize = 7,
        corner = 3,
        z = 7,
    })
    b.ZIndex = 7
    testNoteButtons[i] = { button = b, note = def[2], label = def[1] }
end

local nowLabel = label(controlGroup, {
    text = "hozir: —",
    color = T.ice2,
    size = 8,
    font = FONT,
    pos = UDim2.fromOffset(9, 284),
    sz = UDim2.new(1, -18, 0, 16),
    truncate = true,
})

label(controlGroup, {
    text = "PLAY notalarni ketma-ket chaladi",
    color = T.muted,
    size = 8,
    font = FONT,
    pos = UDim2.fromOffset(9, 306),
    sz = UDim2.new(1, -18, 0, 16),
    truncate = true,
})

--------------------------------------------------------------------------------
-- UI: notation guide (left column, below controls)
--------------------------------------------------------------------------------

local guideGroup = libraryGroup(
    pianoPage,
    "NOTA QO'LLANMASI",
    UDim2.fromOffset(14, 397),
    UDim2.new(0.5, -20, 0, 199)
)

local function guideLine(text, y, color, size)
    label(guideGroup, {
        text = text,
        color = color or T.muted,
        size = size or 8,
        font = FONT,
        pos = UDim2.fromOffset(9, y),
        sz = UDim2.new(1, -18, 0, 14),
        truncate = true,
    })
end

guideLine("C4 D4 E4 F4 G4 A4 B4 C5", 38, T.text, 9)
guideLine("C#4 yoki Db4 — diyez / bemol", 54)
guideLine("C4/ — tez (0.5 zarb)  C4= — cho'zilgan (2)", 70)
guideLine("- yoki . — tanaffus   | — takt ajratgich", 86)
guideLine("C4+E4+G4 — akkord (birga chalinadi)", 102)
guideLine("1..61 — o'yindagi tugma raqami (C2..C7)", 118)

label(guideGroup, {
    text = "Masalan: C4/ D4/ E4= - G4/ A4/ B4=\nLoop yoqilsa musiqa qayta-qayta yangraydi.",
    color = T.muted,
    size = 8,
    font = FONT,
    pos = UDim2.fromOffset(9, 138),
    sz = UDim2.new(1, -18, 0, 36),
    wrap = true,
    y = Enum.TextYAlignment.Top,
})

--------------------------------------------------------------------------------
-- UI: custom music editor (right column)
--------------------------------------------------------------------------------

local songGroup = libraryGroup(
    pianoPage,
    "CUSTOM MUSIC",
    UDim2.new(0.5, 6, 0, 55),
    UDim2.new(0.5, -20, 0, 541)
)

label(songGroup, {
    text = "preset qo'shiqlar",
    color = T.muted,
    size = 8,
    font = FONT,
    pos = UDim2.fromOffset(9, 36),
    sz = UDim2.new(1, -18, 0, 12),
})

local presetButtons = {}
for i, preset in ipairs(PRESETS) do
    local col = (i - 1) % 3
    local row = math.floor((i - 1) / 3)
    local b = button(songGroup, {
        text = preset.name,
        sz = UDim2.fromOffset(74, 22),
        pos = UDim2.fromOffset(9 + col * 81, 50 + row * 26),
        color = T.surfaceAlt,
        strokeColor = T.stroke,
        textColor = T.text,
        textSize = 7,
        corner = 3,
        z = 7,
    })
    b.ZIndex = 7
    presetButtons[i] = b
end

label(songGroup, {
    text = "custom notalar",
    color = T.muted,
    size = 8,
    font = FONT,
    pos = UDim2.fromOffset(9, 108),
    sz = UDim2.new(1, -18, 0, 12),
})

local songBox = textbox(songGroup, 122, "C4 D4 E4 F4 G4 A4 B4 C5=", true, 236)
songBox.Name = "SongBox"
songBox.TextWrapped = true
songBox.TextSize = 10
songBox.Text = "C4 D4 E4 F4 G4 A4 B4 C5= B4 A4 G4 F4 E4 D4 C4="
songBox:SetAttribute("ObdurateFontRole", "regular")
songBox.ZIndex = 7

label(songGroup, {
    text = "Format: C4 D4 E4 • / tez (0.5) • = cho'zilgan (2)\n- yoki . tanaffus • | takt • + akkord\n1..61 = o'yindagi tugma raqami",
    color = T.muted,
    size = 8,
    font = FONT,
    pos = UDim2.fromOffset(9, 364),
    sz = UDim2.new(1, -18, 0, 44),
    wrap = true,
    y = Enum.TextYAlignment.Top,
})

local playButton = button(songGroup, {
    text = "PLAY",
    sz = UDim2.fromOffset(128, 32),
    pos = UDim2.fromOffset(9, 414),
    color = T.ice,
    strokeColor = T.ice,
    textColor = T.ink,
    textSize = 10,
    corner = 3,
    z = 7,
})
playButton.ZIndex = 7

local stopButton = button(songGroup, {
    text = "STOP",
    sz = UDim2.fromOffset(105, 32),
    pos = UDim2.new(1, -114, 0, 414),
    color = T.surfaceAlt,
    strokeColor = T.danger,
    textColor = T.danger,
    textSize = 10,
    corner = 3,
    z = 7,
})
stopButton.ZIndex = 7

songStatus = label(songGroup, {
    text = "namuna tayyor • preset tanlang yoki PLAY",
    color = T.muted,
    size = 8,
    font = FONT,
    pos = UDim2.fromOffset(9, 454),
    sz = UDim2.new(1, -18, 0, 14),
    truncate = true,
})

local progressBar = Instance.new("Frame")
progressBar.Name = "SongProgress"
progressBar.BackgroundColor3 = T.surfaceAlt
progressBar.BackgroundTransparency = 0
progressBar.BorderSizePixel = 0
progressBar.Position = UDim2.fromOffset(9, 472)
progressBar.Size = UDim2.new(1, -18, 0, 5)
progressBar.ZIndex = 6
progressBar.Parent = songGroup
corner(progressBar, 3)
stroke(progressBar, T.stroke, 1, 0.20)

local progressFill = Instance.new("Frame")
progressFill.Name = "Fill"
progressFill.BackgroundColor3 = T.ice
progressFill.BorderSizePixel = 0
progressFill.Size = UDim2.new(0, 0, 1, 0)
progressFill.ZIndex = 7
progressFill.Parent = progressBar
corner(progressFill, 3)

local currentLabel = label(songGroup, {
    text = "hozir: —",
    color = T.ice2,
    size = 8,
    font = FONT,
    pos = UDim2.fromOffset(9, 482),
    sz = UDim2.new(1, -18, 0, 14),
    truncate = true,
})

--------------------------------------------------------------------------------
-- UI state + playback
--------------------------------------------------------------------------------

local function refreshPresetButtons()
    for i, b in ipairs(presetButtons) do
        local active = pianoState.selectedPreset == i
        local base = active and T.ice or T.surfaceAlt
        local textColor = active and T.ink or T.text
        b:SetAttribute("BaseColor", base)
        b:SetAttribute("BaseTextColor", textColor)
        b.BackgroundColor3 = base
        b.TextColor3 = textColor
        local edge = b:FindFirstChildOfClass("UIStroke")
        if edge then
            local edgeColor = active and T.ice or T.stroke
            edge.Color = edgeColor
            b:SetAttribute("BaseStrokeColor", edgeColor)
        end
    end
end

local function updateLoopUI()
    loopCheck.BackgroundTransparency = pianoState.loop and 0 or 1
    loopLabel.TextColor3 = pianoState.loop and T.ice2 or T.muted
end

local function updateSeatUI()
    local seated = getPianoSeatState()
    local activated = seated and getPianoGuiActivated()
    pianoState.seated = seated
    pianoState.activated = activated
    if seated and activated then
        pianoStatusLabel.Text = "holat: pianoda o'tiribsiz"
        pianoStatusLabel.TextColor3 = T.success
        pianoStatusHint.Text = "tayyor — PLAY bosing yoki notalarni tahrirlang"
    elseif seated then
        pianoStatusLabel.Text = "holat: pianoda • faollashmoqda"
        pianoStatusLabel.TextColor3 = T.gold
        pianoStatusHint.Text = "piano biroz kutgandan keyin tayyor bo'ladi"
    else
        pianoStatusLabel.Text = "holat: pianoda o'tirilmagan"
        pianoStatusLabel.TextColor3 = T.gold
        pianoStatusHint.Text = "PIANOGA O'TIRISH tugmasini bosing"
    end
end

local function refreshPianoUI()
    updateSeatUI()
    updateLoopUI()
    refreshPresetButtons()
    tempoSlider.set(pianoState.bpm, true)
    if not pianoState.playing then
        local events, invalid, totalNotes = parsePianoSong(songBox.Text)
        if #events > 0 then
            local suffix = invalid > 0 and (" • " .. invalid .. " xato token") or ""
            songStatus.Text = string.format("tayyor • %d nota%s", totalNotes, suffix)
            songStatus.TextColor3 = invalid > 0 and T.gold or T.muted
        end
    end
end

local function setProgress(index, total)
    local percent = 0
    if total and total > 0 then
        percent = math.clamp(index / total, 0, 1)
    end
    progressFill.Size = UDim2.new(percent, 0, 1, 0)
end

local function stopPlayback(silent)
    local wasActive = pianoState.playing
    pianoState.generation += 1
    pianoState.playing = false
    pianoState.currentIndex = 0
    pianoState.total = 0
    currentLabel.Text = "hozir: —"
    nowLabel.Text = "hozir: —"
    setProgress(0, 0)
    if wasActive then
        songStatus.Text = "to'xtatildi"
        songStatus.TextColor3 = T.muted
        if not silent then
            log("musiqa to'xtatildi", T.ice)
        end
    end
end

local function setSongText(text)
    pianoState.programmaticText = tostring(text or "")
    songBox.Text = pianoState.programmaticText
end

local function startPlayback(customText)
    if pianoState.stopped then return false end
    if customText ~= nil then
        setSongText(customText)
        pianoState.selectedPreset = nil
        refreshPresetButtons()
    end
    local events, invalid, totalNotes = parsePianoSong(songBox.Text)
    if #events == 0 then
        songStatus.Text = "nota topilmadi — C4 D4 E4 ko'rinishida yozing"
        songStatus.TextColor3 = T.danger
        log("notalar topilmadi", T.danger)
        return false
    end
    if not getPianoSeatState() then
        songStatus.Text = "avval PIANOGA O'TIRISH tugmasini bosing"
        songStatus.TextColor3 = T.gold
        log("pianoda o'tirilmagan — PIANOGA O'TIRISH", T.gold)
        return false
    end

    stopPlayback(true)
    local playId = pianoState.generation + 1
    pianoState.generation = playId
    pianoState.playing = true
    pianoState.total = #events
    pianoState.currentIndex = 0

    local warn = invalid > 0 and (" • " .. invalid .. " xato token") or ""
    songStatus.Text = string.format(
        "chalinmoqda • %d nota • %d BPM%s%s",
        totalNotes,
        math.clamp(pianoState.bpm, PIANO_MIN_BPM, PIANO_MAX_BPM),
        pianoState.loop and " • LOOP" or "",
        warn
    )
    songStatus.TextColor3 = T.ice2
    log("musiqa boshlandi: " .. totalNotes .. " nota", T.ice)

    task.spawn(function()
        waitForPianoActivation(0.8)
        repeat
            for i, ev in ipairs(events) do
                if pianoState.generation ~= playId or pianoState.stopped then return end
                if not getPianoSeatState() then
                    stopPlayback(true)
                    songStatus.Text = "pianodan turdingiz — to'xtatildi"
                    songStatus.TextColor3 = T.gold
                    log("pianodan turdingiz — musiqa to'xtadi", T.gold)
                    return
                end
                pianoState.currentIndex = i
                local stepText = ev.text or "—"
                currentLabel.Text = string.format("%s  (%d/%d)", stepText, i, #events)
                nowLabel.Text = "hozir: " .. stepText
                setProgress(i - 1, #events)
                for _, note in ipairs(ev.notes) do
                    playNote(note)
                end
                setProgress(i, #events)
                local bpm = math.clamp(pianoState.bpm, PIANO_MIN_BPM, PIANO_MAX_BPM)
                task.wait(math.max(0.05, ev.beats * 60 / bpm))
            end
        until not pianoState.loop or pianoState.generation ~= playId or pianoState.stopped

        if pianoState.generation == playId then
            pianoState.playing = false
            pianoState.currentIndex = 0
            currentLabel.Text = "tugadi"
            nowLabel.Text = "hozir: —"
            setProgress(0, 0)
            local suffix = invalid > 0 and (" • " .. invalid .. " xato token") or ""
            songStatus.Text = string.format("tayyor • %d nota%s", totalNotes, suffix)
            songStatus.TextColor3 = invalid > 0 and T.gold or T.success
            log("musiqa tugadi", T.success)
        end
    end)
    return true
end

local function sitAtPiano()
    if pianoState.stopped then return false end
    if getPianoSeatState() then
        updateSeatUI()
        log("pianoda allaqachon o'tiribsiz", T.ice)
        return true
    end
    if pianoState.busySit then return false end
    local seat = getPianoSeat(true)
    if not seat then
        log("piano topilmadi (Piano Bundle)", T.danger)
        return false
    end
    local _, hum, root = getCharacterParts()
    if not hum or not root then
        log("personaj topilmadi", T.danger)
        return false
    end

    pianoState.busySit = true
    stopPlayback(true)
    task.spawn(function()
        if hum.Sit then
            pcall(function() hum.Jump = true end)
            task.wait(0.45)
        end
        log("pianoga o'tirilmoqda...", T.muted)
        local target = seat.Position + Vector3.new(0, 4, 0)
        pcall(hopTo, target, 230)
        local _, hum2 = getCharacterParts()
        if not hum2 then
            pianoState.busySit = false
            log("personaj yo'qoldi", T.danger)
            return
        end
        local sitOk, sitErr = pcall(function()
            seat:Sit(hum2)
        end)
        if not sitOk then
            pianoState.busySit = false
            refreshPianoUI()
            log("o'tirish xatosi: " .. tostring(sitErr), T.danger)
            return
        end
        local ready = waitForPianoActivation(1.6)
        pianoState.busySit = false
        refreshPianoUI()
        if ready then
            log("pianoga o'tirdingiz — endi PLAY bosing", T.success)
        else
            log("pianoga o'tirdingiz (faollashuv kechikdi)", T.gold)
        end
    end)
    return true
end

local function leavePiano()
    stopPlayback(true)
    local _, hum = getCharacterParts()
    if not hum then return end
    if not getPianoSeatState() then
        updateSeatUI()
        return
    end
    local inner = getPianoGuiInner()
    local exitBtn = inner and inner:FindFirstChild("ExitButton")
    if exitBtn and exitBtn:IsA("GuiButton") then
        pcall(function()
            firesignal(exitBtn.InputBegan, { UserInputType = { Name = "MouseButton1" } })
        end)
    end
    task.wait(0.15)
    if hum.Sit then
        pcall(function() hum.Jump = true end)
    end
    task.wait(0.3)
    if hum.Sit then
        pcall(function() hum.Sit = false end)
        pcall(function() hum.Jump = true end)
    end
    task.wait(0.2)
    updateSeatUI()
    log("pianodan turdingiz", T.ice)
end

local function shutdown()
    if pianoState.stopped then return end
    pianoState.stopped = true
    pianoState.generation += 1
    pianoState.playing = false
    pianoState.activeSlider = nil
    for _, connection in ipairs(pianoState.connections) do
        pcall(function() connection:Disconnect() end)
    end
    pianoState.connections = {}
    for _, sound in ipairs(pianoState.sounds) do
        pcall(function()
            sound:Stop()
            sound:Destroy()
        end)
    end
    pianoState.sounds = {}
    if pianoSoundHost then
        pcall(function() pianoSoundHost:Destroy() end)
    end
end

--------------------------------------------------------------------------------
-- connections
--------------------------------------------------------------------------------

sitPianoButton.MouseButton1Click:Connect(function()
    sitAtPiano()
end)

leavePianoButton.MouseButton1Click:Connect(function()
    task.spawn(leavePiano)
end)

loopButton.MouseButton1Click:Connect(function()
    pianoState.loop = not pianoState.loop
    updateLoopUI()
    if pianoState.playing then
        songStatus.Text = string.format(
            "chalinmoqda • %d BPM%s",
            math.clamp(pianoState.bpm, PIANO_MIN_BPM, PIANO_MAX_BPM),
            pianoState.loop and " • LOOP" or ""
        )
    end
end)

for i, entry in ipairs(testNoteButtons) do
    entry.button.MouseButton1Click:Connect(function()
        playNote(entry.note)
        currentLabel.Text = "sinov: " .. entry.label
    end)
end

for i, b in ipairs(presetButtons) do
    b.MouseButton1Click:Connect(function()
        local preset = PRESETS[i]
        setSongText(preset.notes)
        pianoState.selectedPreset = i
        refreshPresetButtons()
        local events, invalid, totalNotes = parsePianoSong(preset.notes)
        songStatus.Text = string.format("preset: %s • %d nota", preset.name, totalNotes)
        songStatus.TextColor3 = invalid > 0 and T.gold or T.ice2
        currentLabel.Text = "hozir: —"
        nowLabel.Text = "hozir: —"
        setProgress(0, #events)
    end)
end

songBox.Changed:Connect(function(prop)
    if prop ~= "Text" then return end
    if pianoState.programmaticText ~= nil and songBox.Text == pianoState.programmaticText then
        pianoState.programmaticText = nil
        return
    end
    pianoState.programmaticText = nil
    if pianoState.selectedPreset ~= nil then
        pianoState.selectedPreset = nil
        refreshPresetButtons()
    end
end)

playButton.MouseButton1Click:Connect(function()
    startPlayback()
end)

stopButton.MouseButton1Click:Connect(function()
    stopPlayback(false)
end)

table.insert(pianoState.connections, UserInputService.InputChanged:Connect(function(input)
    local slider = pianoState.activeSlider
    if not slider then return end
    if input.UserInputType == Enum.UserInputType.MouseMovement then
        if not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
            pianoState.activeSlider = nil
            return
        end
        slider.updateFromInput(input)
    elseif input.UserInputType == Enum.UserInputType.Touch then
        slider.updateFromInput(input)
    end
end))

table.insert(pianoState.connections, UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        pianoState.activeSlider = nil
    end
end))

table.insert(pianoState.connections, RunService.Heartbeat:Connect(function()
    if pianoState.stopped then return end
    local now = os.clock()
    if now - pianoState.lastCheck < 0.25 then return end
    pianoState.lastCheck = now
    if pianoState.playing and not getPianoSeatState() then
        stopPlayback(true)
        songStatus.Text = "pianodan turdingiz — to'xtatildi"
        songStatus.TextColor3 = T.gold
    end
    updateSeatUI()
end))

updateLoopUI()
updateSeatUI()
refreshPresetButtons()

return {
    page = pianoPage,
    state = pianoState,
    refresh = refreshPianoUI,
    sit = sitAtPiano,
    leave = leavePiano,
    play = startPlayback,
    stop = stopPlayback,
    setTempo = function(value)
        return tempoSlider.set(value)
    end,
    getTempo = function()
        return pianoState.bpm
    end,
    setLoop = function(enabled)
        pianoState.loop = enabled == true
        updateLoopUI()
    end,
    getLoop = function()
        return pianoState.loop
    end,
    isSeated = function()
        return getPianoSeatState()
    end,
    isPlaying = function()
        return pianoState.playing
    end,
    getState = function()
        return {
            seated = getPianoSeatState(),
            activated = getPianoGuiActivated(),
            playing = pianoState.playing,
            bpm = pianoState.bpm,
            loop = pianoState.loop,
            currentIndex = pianoState.currentIndex,
            total = pianoState.total,
            busySit = pianoState.busySit == true,
        }
    end,
    shutdown = shutdown,
}
end)()

--------------------------------------------------------------------------------
-- tabs wiring
--------------------------------------------------------------------------------

local tabs = {
    items = { name = "ITEMS", icon = "▦", page = itemsPage, refresh = function() buildItems() end },
    house = { name = "HOUSE", icon = "⌂", page = housePage, refresh = function() buildPlots() end },
    cars = { name = "CARS", icon = "◇", page = carsPage, refresh = function() carsRefresh() end },
    player = { name = "PLAYER", icon = "◉", page = playerTools.page, refresh = function() playerTools.refresh() end },
    piano = {
        name = "PIANO",
        icon = "♪",
        page = pianoTools.page,
        refresh = function() pianoTools.refresh() end,
    },
    appearance = {
        name = "SETTINGS",
        icon = "✦",
        page = playerTools.appearancePage,
        refresh = function() playerTools.refreshAppearance() end,
    },
}

local tabOrder = { "player", "house", "cars", "items", "piano", "appearance" }
local tabButtons = {}
local currentTab = nil

local function setTab(key)
    if key == "settings" then key = "appearance" end
    local t = tabs[key]
    if not t then return end
    currentTab = key

    for k, btn in pairs(tabButtons) do
        local active = (k == key)
        local base = active and T.surfaceAlt or T.surface
        local icon = btn:FindFirstChild("TabIcon")
        local edge = btn:FindFirstChildOfClass("UIStroke")
        btn:SetAttribute("BaseColor", base)
        btn:SetAttribute("BaseTransparency", 0)
        libraryTween(btn, {
            BackgroundColor3 = base,
            BackgroundTransparency = 0,
        }, 0.20, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
        if icon then
            if icon:IsA("ImageLabel") then
                libraryTween(icon, {
                    ImageColor3 = active and T.ice2 or T.muted,
                }, 0.20, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
            else
                libraryTween(icon, {
                    TextColor3 = active and T.ice2 or T.muted,
                }, 0.20, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
            end
        end
        local navName = btn:FindFirstChild("TabName")
        if navName then
            libraryTween(navName, {
                TextColor3 = active and T.ice2 or T.muted,
            }, 0.20, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
        end
        if edge then
            libraryTween(edge, {
                Color = active and T.ice or T.stroke,
                Transparency = active and 0.02 or 0.38,
            }, 0.20, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
        end
    end

    local activeBtn = tabButtons[key]
    if activeBtn then
        railMarker.Visible = true
        libraryTween(railMarker, {
            Position = UDim2.fromOffset(4, activeBtn.Position.Y.Offset + 7),
        }, 0.20, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
    end

    -- Match UItemplate: show the selected page and hide the others directly.
    for _, v in pairs(tabs) do
        v.page.Visible = (v.page == t.page)
        v.page.GroupTransparency = 0
        v.page.Position = UDim2.new()
    end

    if t.refresh then
        local ok, err = pcall(t.refresh)
        if not ok then
            log("tab xatosi: " .. tostring(err), T.danger)
        end
    end

    if playerTools.applyUITransparency then
        playerTools.applyUITransparency()
    end
end

-- Rebuild the visible page after a theme switch so dynamic cards and any
-- captured card colors use the new palette.
playerTools.state.onThemeChanged = function()
    if currentTab then
        setTab(currentTab)
    end
end

for i, key in ipairs(tabOrder) do
    local t = tabs[key]
    local btn = Instance.new("TextButton")
    btn.Name = key
    btn.BackgroundColor3 = T.bg0
    btn.BackgroundTransparency = 0
    btn.BorderSizePixel = 0
    btn.Text = ""
    btn.AutoButtonColor = false
    btn.Position = UDim2.fromOffset(10, 15 + (i - 1) * 50)
    btn.Size = UDim2.fromOffset(40, 40)
    btn.ZIndex = 6
    btn.Parent = rail
    corner(btn, 3)
    local edge = stroke(btn, T.stroke, 1, 0.42)
    btn:SetAttribute("BaseColor", T.bg0)
    btn:SetAttribute("BaseTransparency", 0)
    btn:SetAttribute("BaseStrokeColor", edge.Color)
    btn:SetAttribute("BaseStrokeTransparency", edge.Transparency)
    btn:SetAttribute("BaseStrokeThickness", edge.Thickness)
    btn:SetAttribute("WinterKind", "tab")

    local iconCfg = T.config.tabIcons[key] or { type = "text", icon = t.icon }
    local icon
    if iconCfg.type == "image" then
        icon = Instance.new("ImageLabel")
        icon.Name = "TabIcon"
        icon.BackgroundTransparency = 1
        icon.BorderSizePixel = 0
        icon.Image = iconCfg.icon
        icon.ImageColor3 = T.muted
        icon.ImageTransparency = 0
        icon.ScaleType = Enum.ScaleType.Fit
        icon.AnchorPoint = Vector2.new(0.5, 0.5)
        icon.Position = UDim2.fromScale(0.5, 0.5)
        icon.Size = UDim2.fromScale(0.64, 0.64)
        icon.ZIndex = 7
        icon.Parent = btn
    else
        icon = label(btn, {
            text = iconCfg.icon or t.icon,
            color = T.muted,
            size = 17,
            font = FONT,
            x = Enum.TextXAlignment.Center,
            pos = UDim2.fromScale(0, 0),
            sz = UDim2.fromScale(1, 1),
        })
        icon.Name = "TabIcon"
        icon.ZIndex = 7
    end

    pressFx(btn)
    btn.MouseButton1Click:Connect(function()
        setTab(key)
    end)
    tabButtons[key] = btn
end

--------------------------------------------------------------------------------
-- show / hide
--------------------------------------------------------------------------------

local floatBtn = Instance.new("TextButton")
floatBtn.Name = "Float"
floatBtn.BackgroundColor3 = T.surface
floatBtn.BackgroundTransparency = 0.005
floatBtn.BorderSizePixel = 0
floatBtn.Text = "C"
floatBtn.TextColor3 = readableTextColor(floatBtn.BackgroundColor3, T.ice2)
floatBtn.TextSize = 16
floatBtn.Font = FONT_BOLD
floatBtn.Size = UDim2.fromOffset(48, 48)
floatBtn.AnchorPoint = Vector2.new(1, 1)
floatBtn.Position = UDim2.new(1, -28, 1, -28)
floatBtn.Visible = false
floatBtn.ZIndex = 5
floatBtn.Parent = gui
corner(floatBtn, 3)
gradient(floatBtn, T.surfaceAlt, T.ice, 90)
local floatStroke = stroke(floatBtn, T.ice, 1.5, 0.22)
floatBtn:SetAttribute("WinterKind", "icon")
floatBtn:SetAttribute("BaseColor", floatBtn.BackgroundColor3)
floatBtn:SetAttribute("BaseTransparency", floatBtn.BackgroundTransparency)
floatBtn:SetAttribute("BaseTextColor", floatBtn.TextColor3)
floatBtn:SetAttribute("BaseStrokeColor", floatStroke.Color)
floatBtn:SetAttribute("BaseStrokeTransparency", floatStroke.Transparency)
floatBtn:SetAttribute("BaseStrokeThickness", floatStroke.Thickness)
pressFx(floatBtn)

local uiSeq = 0

local function openWindow()
    uiSeq += 1
    local seq = uiSeq
    premiumResetAll()
    root.Visible = true
    floatBtn.Visible = false
    root.Rotation = 0

    -- First-open feel: a short scale/slide-in. `fitScale` is held while the
    -- tween runs so viewport callbacks cannot cancel it.
    scaleAnimating = true
    scale.Scale = fitBase * 0.92
    root.Position = UDim2.fromScale(0.5, 0.515)
    local info = TweenInfo.new(0.42, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
    TweenService:Create(scale, info, { Scale = fitBase }):Play()
    windowPositionTween = TweenService:Create(root, info, { Position = UDim2.fromScale(0.5, 0.5) })
    windowPositionTween:Play()
    task.delay(0.44, function()
        if seq ~= uiSeq then return end
        scaleAnimating = false
        scale.Scale = fitBase
        if not windowDragActive then
            root.Position = UDim2.fromScale(0.5, 0.5)
        end
    end)
end

local function hideWindow()
    if playerTools.closeAvatarModal then pcall(playerTools.closeAvatarModal) end
    if not root.Visible then return end
    uiSeq += 1
    local seq = uiSeq
    premiumResetAll()
    scaleAnimating = true
    local info = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
    TweenService:Create(scale, info, { Scale = fitBase * 0.92 }):Play()
    windowPositionTween = TweenService:Create(root, info, { Position = UDim2.fromScale(0.5, 0.515) })
    windowPositionTween:Play()
    task.delay(0.19, function()
        if seq ~= uiSeq then return end
        scaleAnimating = false
        scale.Scale = fitBase
        if not windowDragActive then
            root.Position = UDim2.fromScale(0.5, 0.5)
        end
        root.Rotation = 0
        root.Visible = false
        floatBtn.Visible = true
    end)
end

floatBtn.MouseButton1Click:Connect(function()
    openWindow()
    setStatus("sl4sh opened")
end)

minimizeBtn.MouseButton1Click:Connect(function()
    hideWindow()
end)

closeBtn.MouseButton1Click:Connect(function()
    hideWindow()
    setStatus("sl4sh hidden — press " .. playerTools.state.uiKey.Name .. " to reopen")
end)

UserInputService.InputBegan:Connect(function(input, processed)
    local state = playerTools.state
    if state.listening or state.appearanceListening then return end
    if os.clock() - (state.keyCaptureGuard or 0) < 0.25 then return end

    if input.KeyCode == Enum.KeyCode.Escape
        and playerTools.getAvatarModalState
        and playerTools.getAvatarModalState().visible then
        playerTools.closeAvatarModal()
        return
    end

    if processed then return end

    if input.KeyCode == state.uiKey then
        if root.Visible then
            hideWindow()
        else
            openWindow()
        end
    end
end)

--------------------------------------------------------------------------------
-- boot
--------------------------------------------------------------------------------

setTab("player")

task.defer(function()
    task.wait(0.12)
    runTransition("OBDURATE", "client hub", function()
        openWindow()
    end, 0.12)
end)

task.spawn(function()
    task.wait(1.2)
    pcall(function() buildItems() end)
end)

local api = {
    pickItem = pickItem,
    equipTool = equipToolByName,
    claimPlot = claimPlot,
    toggleDoor = toggleDoor,
    removeHouse = removeHouse,
    removeHouseAsk = removeHouseAsk,
    teleportToHouse = teleportToHouse,
    setHouseType = function(id)
        selectedHouse = id
        buildHouseTypes()
        setStatus("uy turi: " .. tostring(id), T.ice)
    end,
    refreshVip = function()
        vipOwned = player:GetAttribute("UHGift_VIP") == true or player:GetAttribute("HasVIPNameTag") == true
        buildHouseTypes()
    end,
    saveProfile = playerTools.saveProfile,
    spawnCar = spawnCar,
    despawnCar = despawnCar,
    setTab = setTab,
    refreshItems = buildItems,
    takeAllItems = function() takeAllItems() end,
    refreshHouse = buildPlots,
    refreshCars = carsRefresh,
    setCarSpeed = carSpeedControl.set,
    getCarSpeed = function()
        if not carSpeedControl.state.enabled then return 1 end
        return carSpeedControl.state.values.top
    end,
    refreshCarSpeed = function() carSpeedControl.apply(true) end,
    setSpeedBoost = carSpeedControl.setBoost,
    getSpeedBoost = carSpeedControl.getBoost,
    setCarTuning = carSpeedControl.setTuning,
    getCarTuning = carSpeedControl.getTuning,
    setWalkSpeed = playerTools.setWalkSpeed,
    getWalkSpeed = playerTools.getWalkSpeed,
    setSpeedMode = playerTools.setSpeedMode,
    getSpeedMode = playerTools.getSpeedMode,
    getSpeedTarget = playerTools.getSpeedTarget,
    getMalibuTrusted = playerTools.getMalibuTrusted,
    setNoclip = playerTools.setNoclip,
    getNoclip = playerTools.getNoclip,
    setNoclipKey = playerTools.setNoclipKey,
    getNoclipKey = playerTools.getNoclipKey,
    setFly = playerTools.setFly,
    getFly = playerTools.getFly,
    setFlyKey = playerTools.setFlyKey,
    getFlyKey = playerTools.getFlyKey,
    setFlySpeed = playerTools.setFlySpeed,
    getFlySpeed = playerTools.getFlySpeed,
    setSpectate = playerTools.startSpectate,
    stopSpectate = playerTools.stopSpectate,
    fireCarry = playerTools.fireCarry,
    fireTeleportToPlayer = playerTools.fireTeleportToPlayer,
    getSpectating = playerTools.getSpectating,
    copyAvatar = playerTools.copyAvatar,
    setHeadless = playerTools.setHeadless,
    setKorbloxLeg = playerTools.setKorbloxLeg,
    getAvatarTweaks = playerTools.getAvatarTweaks,
    selectPlayer = playerTools.selectPlayer,
    getSelectedPlayers = playerTools.getSelectedPlayers,
    getSelectedPlayerNames = playerTools.getSelectedPlayerNames,
    clearSelectedPlayers = playerTools.clearSelectedPlayers,
    openAvatarModal = playerTools.openAvatarModal,
    closeAvatarModal = playerTools.closeAvatarModal,
    getAvatarModalState = playerTools.getAvatarModalState,
    saveAvatarFile = playerTools.saveAvatarFile,
    loadAvatarFile = playerTools.loadAvatarFile,
    listAvatarFiles = playerTools.listAvatarFiles,
    getAvatarMainPath = playerTools.getAvatarMainPath,
    getAvatarSaveStatus = playerTools.getAvatarSaveStatus,
    refreshPlayerList = playerTools.refreshPlayerList,
    refreshAvatarTweakUI = playerTools.refreshAvatarTweakUI,
    updateAvatarSaveStatus = playerTools.updateAvatarSaveStatus,
    pianoSit = pianoTools.sit,
    pianoLeave = pianoTools.leave,
    pianoPlay = pianoTools.play,
    pianoStop = pianoTools.stop,
    setPianoTempo = pianoTools.setTempo,
    getPianoTempo = pianoTools.getTempo,
    setPianoLoop = pianoTools.setLoop,
    getPianoLoop = pianoTools.getLoop,
    getPianoState = pianoTools.getState,
    refreshPiano = pianoTools.refresh,
    refreshPlayerTools = function() playerTools.refresh() end,
    setTheme = playerTools.setTheme,
    getTheme = playerTools.getTheme,
    setFont = playerTools.setFont,
    getFont = playerTools.getFont,
    setUITransparency = playerTools.setUITransparency,
    getUITransparency = playerTools.getUITransparency,
    setBackgroundImage = playerTools.setBackgroundImage,
    getBackgroundImage = playerTools.getBackgroundImage,
    getUIKey = playerTools.getUIKey,
    setUIKey = playerTools.setUIKey,
    refreshAppearance = playerTools.refreshAppearance,
}

getgenv().__Obdurate = {
    gui = gui,
    root = root,
    api = api,
    config = T.config,
    carSpeed = carSpeedControl.state,
    player = playerTools.state,
    piano = pianoTools.state,
    avatarTweaks = avatarTweaks,
    show = function()
        openWindow()
    end,
    hide = function()
        hideWindow()
    end,
    destroy = function()
        springShutdown()
        playerTools.stop()
        carSpeedControl.stop()
        pianoTools.shutdown()
        if gui then gui:Destroy() end
        if getgenv().__Obdurate then getgenv().__Obdurate = nil end
    end,
}

gui.Destroying:Connect(springShutdown)
gui.Destroying:Connect(function()
    playerTools.stop()
    carSpeedControl.stop()
    pianoTools.shutdown()
end)

print("[sl4sh] loaded • " .. playerTools.state.uiKey.Name .. " toggle • tabs: player / house / cars / items / piano / settings")
setStatus("sl4sh tayyor • " .. playerTools.state.uiKey.Name)
 
