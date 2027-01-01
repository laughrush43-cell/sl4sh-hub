-- Control panel v13. Boxes are persistent: only the options inside them change.
-- Tab switch: a slanted beam of light crosses each box, wiping the old options and drawing the new ones behind it.
-- Each tab's options are built once and kept, so their values survive a tab switch.
-- Glass: each layer has a horizontal and a vertical light gradient; a soft glare follows the cursor.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local REDUCED = GuiService.ReducedMotionEnabled

-- Same logo image the cutscene uses, not a plain "S" letter.
local LOGO_ICON = "rbxassetid://118210378505307"

-- Wipe every previous run of this UI (re-running/live-reloading can leave more than one stuck loader behind).
local wipeNames = { MenuUI = true, MenuBackdrop = true, MenuToasts = true, SL4SHKeyGate = true }
for _, child in ipairs(playerGui:GetChildren()) do
	if wipeNames[child.Name] then
		child:Destroy()
	end
end
for _, child in ipairs(Lighting:GetChildren()) do
	if child.Name == "MenuBlur" then
		child:Destroy()
	end
end

--==================== sl4sh: only runs when the loader called it ====================
-- hub.luau refuses to boot on its own. The loader is the only thing that ever
-- sets __sl4shAuth, and only after our key-auth backend already accepted a
-- key - but a public raw-GitHub link is still readable by anyone, so this
-- does its own live re-check with whatever key/hwid the loader handed it,
-- rather than trusting that flag by itself. Someone pulling this file
-- straight off GitHub and running it alone has no way to pass that re-check.
do
	local HttpService = game:GetService("HttpService")
	local auth = getgenv().__sl4shAuth
	if not auth or not auth.key or not auth.hwid then
		warn("sl4sh: hub.luau to'g'ridan-to'g'ri ishlamaydi - loader orqali oching.")
		return
	end

	local AUTH_API = "https://sl4sh-auth.laughrush43.workers.dev/license"
	local url = AUTH_API .. "?key=" .. HttpService:UrlEncode(auth.key) .. "&hwid=" .. HttpService:UrlEncode(auth.hwid)
	local ok, resp = pcall(function() return game:HttpGet(url) end)
	local okDecode, licData = false, nil
	if ok then
		okDecode, licData = pcall(function() return HttpService:JSONDecode(resp) end)
	end
	if not (ok and okDecode and licData and licData.success) then
		warn("sl4sh: hub.luau kalitni qayta tekshirishda rad etdi: "
			.. tostring(licData and licData.message or "ulanib bo'lmadi"))
		return
	end
end

--==================== sl4sh: usage stats, saved to this device ====================
-- Shares one file on disk with loader.luau (which only ever touches .key).
-- Everything here lives under .stats so the two scripts never step on each other.
local HttpService = game:GetService("HttpService")
local SL4SH_DATA_FILE = "sl4sh_data.json"

local function sl4shLoadData()
	local ok, raw = pcall(readfile, SL4SH_DATA_FILE)
	if not ok or not raw or raw == "" then
		return {}
	end
	local okDecode, data = pcall(function() return HttpService:JSONDecode(raw) end)
	if not okDecode or type(data) ~= "table" then
		return {}
	end
	return data
end

local function sl4shSaveData(data)
	pcall(writefile, SL4SH_DATA_FILE, HttpService:JSONEncode(data))
end

local sl4shData = sl4shLoadData()
sl4shData.stats = sl4shData.stats or {}
local stats = sl4shData.stats
stats.totalUsageSeconds = stats.totalUsageSeconds or 0
stats.totalKeysRedeemed = stats.totalKeysRedeemed or 0
stats.totalAvatarsCopied = stats.totalAvatarsCopied or 0
stats.totalNicknameChanges = stats.totalNicknameChanges or 0
stats.totalCarSpawns = stats.totalCarSpawns or 0
stats.commandCounts = stats.commandCounts or {}
stats.totalDistance = stats.totalDistance or 0
stats.longestSessionSeconds = stats.longestSessionSeconds or 0

-- Language: English by default; Settings lets a player switch to Russian or
-- Uzbek. The choice is saved to disk and applies immediately via
-- refreshLanguageTexts() (tab names, card titles and subtitles only -
-- everything else stays English).
sl4shData.lang = sl4shData.lang or "en"
local sl4shLang = sl4shData.lang
local STR = {
	["Player"] = { ru = "Игрок", uz = "O'yinchi" },
	["House"] = { ru = "Дом", uz = "Uy" },
	["Cars"] = { ru = "Машины", uz = "Mashinalar" },
	["Items"] = { ru = "Предметы", uz = "Buyumlar" },
	["Settings"] = { ru = "Настройки", uz = "Sozlamalar" },
	["Profile & Avatar"] = { ru = "Профиль и аватар", uz = "Profil va Avatar" },
	["Nickname, bio, look"] = { ru = "Ник, био, внешность", uz = "Nik, bio, korinish" },
	["Movement & Players"] = { ru = "Движение и игроки", uz = "Harakat va O'yinchilar" },
	["Speed, fly, noclip, select"] = { ru = "Скорость, полёт, нокпип, выбор", uz = "Tezlik, uchish, noclip, tanlash" },
	["Plot"] = { ru = "Участок", uz = "Uchastka" },
	["Claim and travel"] = { ru = "Занять и телепорт", uz = "Egallash va borish" },
	["Door & Access"] = { ru = "Дверь и доступ", uz = "Eshik va Kirish" },
	["Garage"] = { ru = "Гараж", uz = "Garaj" },
	["Spawn and despawn"] = { ru = "Создать и убрать", uz = "Chiqarish va olib tashlash" },
	["Tuning"] = { ru = "Тюнинг", uz = "Tyuning" },
	["Multipliers (1x = stock)"] = { ru = "Множители (1x = стандарт)", uz = "Koeffitsientlar (1x = standart)" },
	["Inventory"] = { ru = "Инвентарь", uz = "Yuk (inventar)" },
	["Backpack items"] = { ru = "Предметы рюкзака", uz = "Ryukzakdagi buyumlar" },
	["Catalog"] = { ru = "Каталог", uz = "Katalog" },
	["Pick from catalog or equip owned"] = { ru = "Выбрать из каталога или надеть своё", uz = "Katalogdan tanlang yoki o'zingizni kiying" },
	["Appearance"] = { ru = "Внешний вид", uz = "Korinish" },
	["This menu's look"] = { ru = "Вид этого меню", uz = "Shu menyuning ko'rinishi" },
	["Hub"] = { ru = "Хаб", uz = "Markaz (Hub)" },
	["Toggle key, background"] = { ru = "Клавиша, фон", uz = "Tugma, fon" },
}
local function L(s)
	local entry = STR[s]
	if not entry then
		return s
	end
	return entry[sl4shLang] or s
end

local sl4shAlive = true
local sl4shSessionStart = os.clock()
local sl4shLastTick = sl4shSessionStart

local function sl4shPersistStats()
	local now = os.clock()
	stats.totalUsageSeconds += (now - sl4shLastTick)
	sl4shLastTick = now
	local sessionElapsed = now - sl4shSessionStart
	if sessionElapsed > stats.longestSessionSeconds then
		stats.longestSessionSeconds = sessionElapsed
	end
	sl4shSaveData(sl4shData)
end

task.spawn(function()
	while sl4shAlive do
		task.wait(15)
		if sl4shAlive then
			sl4shPersistStats()
		end
	end
end)

-- Distance walked: sampled once a second, ignoring big jumps (teleports, carries).
task.spawn(function()
	local lastPos
	while sl4shAlive do
		task.wait(1)
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if hrp then
			if lastPos then
				local d = (hrp.Position - lastPos).Magnitude
				if d < 150 then
					stats.totalDistance += d
				end
			end
			lastPos = hrp.Position
		else
			lastPos = nil
		end
	end
end)

local function sl4shCountCommand(label)
	stats.commandCounts[label] = (stats.commandCounts[label] or 0) + 1
end

local function sl4shMostUsedCommand()
	local bestName, bestCount = "-", 0
	for name, count in pairs(stats.commandCounts) do
		if count > bestCount then
			bestName, bestCount = name, count
		end
	end
	return bestName, bestCount
end

--==================== sl4sh: boot the Obdurate logic layer, hide its own UI ====================
-- This file is the UI only. It loads the existing client hub script (unchanged logic:
-- speed/fly/noclip, house, cars, items, piano, avatar...) from the same Workspace folder,
-- keeps every system it starts running, and just hides its native window so this one
-- shows instead. If it is already loaded (re-running this file), it reuses it as-is.
local api
local nativeGui
local function tryBootObdurate()
	if getgenv().__Obdurate and getgenv().__Obdurate.api then
		return true
	end
	if getgenv().__ObdurateBooting then
		-- Another run of this script is already booting Obdurate - most often
		-- because someone pasted the loader again while the game's own intro
		-- was still playing and nothing had shown up yet. Wait for that run
		-- instead of starting a second one: running c00lfish_check.luau twice
		-- at once leaves two full sets of loops/listeners alive, and often a
		-- second native menu too.
		local waited = 0
		while waited < 15 and getgenv().__ObdurateBooting and not (getgenv().__Obdurate and getgenv().__Obdurate.api) do
			task.wait(0.25)
			waited += 0.25
		end
		return getgenv().__Obdurate and getgenv().__Obdurate.api ~= nil
	end
	getgenv().__ObdurateBooting = true
	local ok, src = pcall(readfile, "c00lfish_check.luau")
	if not ok or not src or src == "" then
		-- First run on this machine: the engine file was never written here.
		-- Fetch it once from the same repo hub.luau itself came from and cache
		-- it locally, so every run after this one boots from disk like before.
		local fetchOk, fetched = pcall(function()
			return game:HttpGet("https://raw.githubusercontent.com/laughrush43-cell/sl4sh-hub/main/c00lfish_check.luau?t=" .. tostring(os.time()))
		end)
		if fetchOk and fetched and fetched ~= "" then
			pcall(writefile, "c00lfish_check.luau", fetched)
			ok, src = true, fetched
		end
	end
	if not ok or not src or src == "" then
		warn("sl4sh: c00lfish_check.luau o'qilmadi: " .. tostring(src))
		getgenv().__ObdurateBooting = nil
		return false
	end
	local fn, compileErr = loadstring(src)
	if not fn then
		warn("sl4sh: hub script compile xatosi: " .. tostring(compileErr))
		getgenv().__ObdurateBooting = nil
		return false
	end
	local ran, runErr = pcall(fn)
	getgenv().__ObdurateBooting = nil
	if not ran then
		warn("sl4sh: hub script run xatosi: " .. tostring(runErr))
		return false
	end
	return getgenv().__Obdurate and getgenv().__Obdurate.api ~= nil
end

do
	if not tryBootObdurate() then
		-- Couldn't self-boot the hub (eg. its own script currently fails to compile
		-- from source after a place change). Give it a few seconds in case the user's
		-- own loader/menu is bringing it up another way, instead of staying empty.
		local waited = 0
		while waited < 8 and not (getgenv().__Obdurate and getgenv().__Obdurate.api) do
			task.wait(0.5)
			waited += 0.5
		end
	end
	local obd = getgenv().__Obdurate
	if obd then
		api = obd.api
		if obd.gui then
			obd.gui.Enabled = false
			nativeGui = obd.gui
		end
	end
	api = api or {}
	-- Every call goes through this so a missing/renamed api function never breaks a button.
	setmetatable(api, { __index = function() return function() end end })
end

--==================== TOKENS ====================
local WHITE = Color3.new(1, 1, 1)
local R_HUB = UDim.new(0, 20)
local R_BOX = UDim.new(0, 14)
local R_SMALL = UDim.new(0, 10)
local R_FULL = UDim.new(1, 0)
local STROKE_T = 0.85
local HEAD_H = 62

local T = {
	Main = Color3.fromRGB(6, 11, 22),
	App = Color3.fromRGB(20, 28, 46),
	AppBand = Color3.fromRGB(32, 46, 72),
	Sidebar = Color3.fromRGB(17, 25, 42),
	Card = Color3.fromRGB(26, 36, 56),
	CardBand = Color3.fromRGB(38, 54, 82),
	Card2 = Color3.fromRGB(38, 50, 72),
	Card2Band = Color3.fromRGB(52, 70, 100),
	Button = Color3.fromRGB(44, 60, 88),
	ButtonBand = Color3.fromRGB(60, 84, 122),
	Danger = Color3.fromRGB(150, 42, 50),
	DangerBand = Color3.fromRGB(200, 64, 72),
	Hover = Color3.fromRGB(38, 52, 80),
	Text = Color3.fromRGB(240, 239, 245),
	Sub = Color3.fromRGB(146, 145, 159),
	Muted = Color3.fromRGB(119, 118, 132),
	Accent = Color3.fromRGB(84, 172, 236),
	Accent2 = Color3.fromRGB(46, 112, 196),
	Glow = Color3.fromRGB(196, 232, 255),
	Border = Color3.fromRGB(41, 40, 53),
	TrackOff = Color3.fromRGB(55, 54, 66),
	TrackOn = Color3.fromRGB(229, 227, 235),
	ToggleOff = Color3.fromRGB(41, 40, 51),
	ToggleOn = Color3.fromRGB(184, 182, 194),
	Ink = Color3.fromRGB(11, 11, 18),
	Rim = Color3.fromRGB(205, 200, 228),
	Hub = Color3.fromRGB(44, 41, 63),
	Font = Enum.Font.BuilderSansMedium,
	FontBold = Enum.Font.BuilderSansExtraBold,
}

local M = { Feedback = 0.15, Enter = 0.25, Exit = 0.15 }
-- Seconds the light beam takes to cross a box on a tab switch.
local WAVE = 0.7
-- Seconds the loading panel takes to go from 0% to 100% (shown once, when the script starts).
local LOAD_TIME = 5

-- Every tween on an object replaces the one still running on it.
local live = setmetatable({}, { __mode = "k" })
local function tween(obj, props, time, style, dir)
	local moves = props.Position ~= nil or props.Size ~= nil
	if REDUCED and moves then
		time = 0
	end
	local list = live[obj]
	if list then
		for _, old in ipairs(list) do
			old:Cancel()
		end
	end
	local info = TweenInfo.new(time or M.Feedback, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out)
	local t = TweenService:Create(obj, info, props)
	live[obj] = { t }
	t:Play()
	return t
end

local function make(class, props, parent)
	local obj = Instance.new(class)
	for k, v in pairs(props) do
		obj[k] = v
	end
	if parent then
		obj.Parent = parent
	end
	return obj
end

local function corner(parent, radius)
	return make("UICorner", { CornerRadius = radius or R_BOX }, parent)
end

local function stroke(parent)
	return make("UIStroke", {
		Color = T.Text, Transparency = STROKE_T, Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		-- Inside the shape, so a clipping parent never cuts it.
		BorderStrokePosition = Enum.BorderStrokePosition.Inner,
	}, parent)
end

--==================== GLASS AND GLARE ====================
local glasses = {}

-- Horizontal gradient carries the colour and follows the cursor left/right.
-- Vertical gradient is a soft grey shade that follows it up/down; it stays close to white so edges never go black.
local function layer(obj, base, band, depth)
	obj.BackgroundColor3 = WHITE
	local a = make("UIGradient", {
		Rotation = 0,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, base),
			ColorSequenceKeypoint.new(0.5, band),
			ColorSequenceKeypoint.new(1, base),
		}),
	}, obj)
	local b = make("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(232, 232, 236)),
			ColorSequenceKeypoint.new(0.5, WHITE),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(232, 232, 236)),
		}),
	}, obj)
	table.insert(glasses, { grad = a, axis = "X", depth = depth })
	table.insert(glasses, { grad = b, axis = "Y", depth = depth })
	return a, b
end

-- Glare: a round soft light drawn over the layer under the real cursor, only while the cursor is inside it.
local glareHost = nil
local glareTargets = {}
local GLARE_RINGS = 14

local function isShown(o)
	local p = o
	while p and not p:IsA("ScreenGui") do
		if p:IsA("GuiObject") and not p.Visible then
			return false
		end
		if p:IsA("CanvasGroup") and p.GroupTransparency >= 0.95 then
			return false
		end
		p = p.Parent
	end
	return p ~= nil
end

local function addGlare(target, strength)
	if not glareHost then
		return
	end
	local clip = make("Frame", {
		Name = "Glare", BackgroundTransparency = 1, BorderSizePixel = 0, Active = false,
		ClipsDescendants = true, Visible = false, ZIndex = 40,
	}, glareHost)
	local rings = {}
	for k = 1, GLARE_RINGS do
		local ring = make("Frame", {
			BackgroundColor3 = T.Glow, BackgroundTransparency = 1, BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0.5, 0.5), Active = false, ZIndex = 40,
		}, clip)
		corner(ring, R_FULL)
		rings[k] = ring
	end
	table.insert(glareTargets, { obj = target, clip = clip, rings = rings, alpha = 0, strength = strength or 0.03 })
end

-- Buttons with text: glass sits in a child frame behind a child label (a gradient on a text object would tint the text).
local function glassOn(obj, base, band, depth)
	layer(obj, base, band, depth)
end

local function glassButton(btn, base, band, depth, radius)
	local lbl = make("TextLabel", {
		Name = "Label", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 2,
		Text = btn.Text, Font = btn.Font, TextSize = btn.TextSize, TextColor3 = btn.TextColor3,
	}, btn)
	btn.Text = ""
	btn.BackgroundTransparency = 1
	corner(btn, radius)
	local glass = make("Frame", {
		Name = "Glass", BackgroundColor3 = WHITE, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1),
		Active = false, ZIndex = 1,
	}, btn)
	corner(glass, radius)
	stroke(glass)
	local gradX, gradY = layer(glass, base, band, depth)
	addGlare(btn, 0.012)
	return lbl, gradX, gradY
end

-- Move the anchor to the centre without moving the object on screen.
local function pivotCenter(obj)
	local a = obj.AnchorPoint
	if a.X == 0.5 and a.Y == 0.5 then
		return
	end
	local p, s = obj.Position, obj.Size
	local kx, ky = 0.5 - a.X, 0.5 - a.Y
	obj.AnchorPoint = Vector2.new(0.5, 0.5)
	obj.Position = UDim2.new(
		p.X.Scale + s.X.Scale * kx, p.X.Offset + s.X.Offset * kx,
		p.Y.Scale + s.Y.Scale * ky, p.Y.Offset + s.Y.Offset * ky)
end

-- Hover: a soft light fades in and small controls lift. Press: a quick squeeze, a springy release and a
-- band of light that spreads from the point touched. The band is a gradient, so it follows rounded corners.
local function juice(btn, pressScale)
	pivotCenter(btn)
	local scale = make("UIScale", { Scale = 1 }, btn)
	local round = btn:FindFirstChildOfClass("UICorner")
	local radius = round and round.CornerRadius or R_SMALL
	local pad = btn:FindFirstChildOfClass("UIPadding")
	local padL = pad and pad.PaddingLeft.Offset or 0
	local padR = pad and pad.PaddingRight.Offset or 0
	-- A control that fills its row would be cut off if it grew, so it only brightens.
	local lift = btn.Size.X.Scale >= 0.9 and 1 or 1.045

	local function overlay(name, z)
		local f = make("Frame", {
			Name = name, BackgroundColor3 = T.Glow, BackgroundTransparency = 1, BorderSizePixel = 0, Active = false,
			Position = UDim2.fromOffset(-padL, 0), Size = UDim2.new(1, padL + padR, 1, 0), ZIndex = z,
		}, btn)
		corner(f, radius)
		return f
	end
	local shine = overlay("Shine", 6)
	local ripple = overlay("Ripple", 7)
	local band = make("UIGradient", { Transparency = NumberSequence.new(1) }, ripple)
	local progress = make("NumberValue", {}, ripple)
	local centre = 0.5
	progress.Changed:Connect(function(v)
		local reach = 0.15 + v * 1.1
		local peak = 0.34 * (1 - v)
		local keys = {}
		for k = 0, 12 do
			local x = k / 12
			local d = math.clamp(1 - math.abs(x - centre) / reach, 0, 1)
			table.insert(keys, NumberSequenceKeypoint.new(x, 1 - peak * math.min(d * 1.8, 1)))
		end
		band.Transparency = NumberSequence.new(keys)
		ripple.BackgroundTransparency = v >= 0.999 and 1 or 0
	end)

	local hovering = false
	local function still()
		return GuiService.ReducedMotionEnabled
	end
	btn.MouseEnter:Connect(function()
		hovering = true
		shine.BackgroundColor3 = T.Accent
		tween(shine, { BackgroundTransparency = 0.86 }, 0.18, Enum.EasingStyle.Sine)
		if not still() then
			tween(scale, { Scale = lift }, 0.3, Enum.EasingStyle.Back)
			if pad and padL > 0 then
				tween(pad, { PaddingLeft = UDim.new(0, padL + 5) }, 0.28, Enum.EasingStyle.Quint)
				tween(shine, { Position = UDim2.fromOffset(-padL - 5, 0), Size = UDim2.new(1, padL + padR + 5, 1, 0), BackgroundTransparency = 0.86 }, 0.28, Enum.EasingStyle.Quint)
			end
		end
	end)
	btn.MouseLeave:Connect(function()
		hovering = false
		tween(scale, { Scale = 1 }, 0.3, Enum.EasingStyle.Quint)
		if pad and padL > 0 then
			tween(pad, { PaddingLeft = UDim.new(0, padL) }, 0.28, Enum.EasingStyle.Quint)
			tween(shine, { Position = UDim2.fromOffset(-padL, 0), Size = UDim2.new(1, padL + padR, 1, 0), BackgroundTransparency = 1 }, 0.3)
		else
			tween(shine, { BackgroundTransparency = 1 }, 0.3, Enum.EasingStyle.Sine)
		end
	end)
	btn.InputBegan:Connect(function(input)
		local kind = input.UserInputType
		if kind ~= Enum.UserInputType.MouseButton1 and kind ~= Enum.UserInputType.Touch then
			return
		end
		if still() then
			return
		end
		centre = math.clamp((input.Position.X - btn.AbsolutePosition.X) / math.max(btn.AbsoluteSize.X, 1), 0, 1)
		ripple.BackgroundColor3 = T.Glow
		tween(scale, { Scale = pressScale or 0.95 }, 0.07, Enum.EasingStyle.Sine)
		progress.Value = 0
		tween(progress, { Value = 1 }, 0.5, Enum.EasingStyle.Quad)
	end)
	btn.InputEnded:Connect(function(input)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
			tween(scale, { Scale = hovering and lift or 1 }, 0.45, Enum.EasingStyle.Back)
		end
	end)
	return scale
end

local function fmtValue(v, step, suffix)
	local s
	if step < 1 then
		s = string.format("%.1f", v)
	else
		s = string.format("%d", math.floor(v + 0.5))
	end
	return s .. (suffix or "")
end

local orderCounter = 0
local function nextOrder()
	orderCounter += 1
	return orderCounter
end

-- A row: an outer CanvasGroup (layout child) holding an inner CanvasGroup that slides.
-- Returns inner (content goes here) and outer.
-- rowFx[outer] = { sleep, wake }: sleep resets a control's look before the beam, wake plays it in as the beam passes.
local rowFx = setmetatable({}, { __mode = "k" })
local notify
local Settings = { anim = "Light wave" }
local function newRow(parent, label, height, autoY)
	local outer = make("CanvasGroup", {
		Name = (label:gsub(" ", "")), BackgroundTransparency = 1, BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.new(1, -16, 0, autoY and 0 or height),
		AutomaticSize = autoY and Enum.AutomaticSize.Y or Enum.AutomaticSize.None,
		LayoutOrder = nextOrder(),
	}, parent)
	local inner = make("CanvasGroup", {
		Name = "Inner", BackgroundTransparency = 1, BorderSizePixel = 0,
		Size = autoY and UDim2.new(1, 0, 0, 0) or UDim2.new(1, 0, 1, 0),
		AutomaticSize = autoY and Enum.AutomaticSize.Y or Enum.AutomaticSize.None,
	}, outer)
	return inner, outer
end

--==================== SWITCH ====================
local function Switch(parent, default, onChange, pos)
	local track = make("TextButton", {
		Name = "Switch", Text = "", AutoButtonColor = false, BorderSizePixel = 0,
		BackgroundColor3 = T.ToggleOff, AnchorPoint = Vector2.new(1, 0.5),
		Position = pos or UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(52, 28),
	}, parent)
	corner(track, R_FULL)
	juice(track, 0.92)
	local knob = make("TextLabel", {
		BackgroundColor3 = T.ToggleOn, BorderSizePixel = 0, Size = UDim2.fromOffset(22, 22),
		Position = UDim2.fromOffset(3, 3), Font = T.FontBold, TextSize = 13,
		TextColor3 = T.Ink, Text = "",
	}, track)
	corner(knob, R_FULL)
	local pop = make("UIScale", { Scale = 1 }, knob)
	track.MouseEnter:Connect(function()
		tween(pop, { Scale = 1.08 }, 0.25, Enum.EasingStyle.Back)
	end)
	track.MouseLeave:Connect(function()
		tween(pop, { Scale = 1 }, 0.25)
	end)
	track.MouseButton1Down:Connect(function()
		tween(pop, { Scale = 0.78 }, 0.1)
	end)
	track.MouseButton1Up:Connect(function()
		tween(pop, { Scale = 1.08 }, 0.5, Enum.EasingStyle.Elastic)
	end)

	local api = { Value = default and true or false, Track = track }
	local function render(instant)
		local on = api.Value
		local t = instant and 0 or nil
		tween(track, { BackgroundColor3 = on and T.ToggleOn or T.ToggleOff }, t)
		tween(knob, { Position = on and UDim2.fromOffset(27, 3) or UDim2.fromOffset(3, 3), BackgroundColor3 = on and T.Text or T.Sub }, t)
		knob.Text = on and "\u{2713}" or ""
	end
	function api.Sleep()
		tween(track, { BackgroundColor3 = T.ToggleOff }, 0)
		tween(knob, { Position = UDim2.fromOffset(3, 3), BackgroundColor3 = T.Sub }, 0)
		knob.Text = ""
	end
	function api.Wake()
		local on = api.Value
		tween(track, { BackgroundColor3 = on and T.ToggleOn or T.ToggleOff }, 0.3)
		tween(knob, { Position = on and UDim2.fromOffset(27, 3) or UDim2.fromOffset(3, 3), BackgroundColor3 = on and T.Text or T.Sub },
			0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		knob.Text = on and "\u{2713}" or ""
	end
	function api.Set(v, silent)
		api.Value = v and true or false
		render(false)
		if not silent and onChange then
			onChange(api.Value)
		end
	end
	render(true)
	track.Activated:Connect(function() api.Set(not api.Value) end)
	return api
end

--==================== ROW CONTROLS ====================
local function rowFrame(parent, height, label)
	local row = newRow(parent, label, height)
	make("TextLabel", {
		BackgroundTransparency = 1, Size = UDim2.new(0.6, 0, 0, 20), Text = label,
		Font = T.Font, TextSize = 14, TextColor3 = T.Text, TextXAlignment = Enum.TextXAlignment.Left,
	}, row)
	return row
end

local C = {}

function C.Toggle(parent, label, default, onChange)
	local row = rowFrame(parent, 28, label)
	local api = Switch(row, default, function(v)
		notify(label, v and "Turned on" or "Turned off")
		if onChange then
			onChange(v)
		end
	end, UDim2.new(1, 0, 0.5, 0))
	rowFx[row.Parent] = { sleep = api.Sleep, wake = api.Wake }
	return api
end

function C.Slider(parent, label, minV, maxV, default, step, suffix, onChange)
	local holder = newRow(parent, label, 50)
	make("TextLabel", {
		BackgroundTransparency = 1, Size = UDim2.new(0.7, 0, 0, 20), Text = label,
		Font = T.Font, TextSize = 14, TextColor3 = T.Text, TextXAlignment = Enum.TextXAlignment.Left,
	}, holder)
	local valueLbl = make("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.new(0.7, 0, 0, 0), Size = UDim2.new(0.3, 0, 0, 20),
		Font = T.FontBold, TextSize = 13, TextColor3 = T.Text, TextXAlignment = Enum.TextXAlignment.Right,
	}, holder)

	local row = make("Frame", {
		BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(0, 26),
		Size = UDim2.new(1, 0, 0, 24),
	}, holder)
	local function stepBtn(text, right)
		local b = make("TextButton", {
			Text = text, Font = T.FontBold, TextSize = 15, TextColor3 = T.Text,
			AutoButtonColor = false, BorderSizePixel = 0,
			Size = UDim2.fromOffset(24, 24),
			Position = right and UDim2.new(1, -24, 0, 0) or UDim2.new(0, 0, 0, 0),
		}, row)
		glassButton(b, T.Card2, T.Card2Band, 0.9, R_SMALL)
		juice(b, 0.86)
		return b
	end
	local minus = stepBtn("-", false)
	local plus = stepBtn("+", true)

	local hit = make("TextButton", {
		Text = "", AutoButtonColor = false, BackgroundTransparency = 1, BorderSizePixel = 0,
		Position = UDim2.fromOffset(34, 0), Size = UDim2.new(1, -68, 1, 0),
	}, row)
	local track = make("Frame", {
		BackgroundColor3 = T.TrackOff, BorderSizePixel = 0,
		Position = UDim2.new(0, 0, 0.5, -2), Size = UDim2.new(1, 0, 0, 4),
	}, hit)
	corner(track, R_FULL)
	local fill = make("Frame", { BackgroundColor3 = T.TrackOn, BorderSizePixel = 0, Size = UDim2.new(0, 0, 1, 0) }, track)
	corner(fill, R_FULL)
	local knob = make("Frame", {
		BackgroundColor3 = T.Text, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.fromOffset(16, 16), ZIndex = 3,
	}, track)
	corner(knob, R_FULL)

	local grip = make("UIScale", { Scale = 1 }, knob)
	local over, held = false, false
	local function feel()
		tween(grip, { Scale = held and 1.4 or (over and 1.2 or 1) }, 0.3, Enum.EasingStyle.Back)
	end
	hit.MouseEnter:Connect(function()
		over = true
		feel()
	end)
	hit.MouseLeave:Connect(function()
		over = false
		feel()
	end)
	hit.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			held = true
			feel()
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if held and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
			held = false
			feel()
		end
	end)

	local value = default
	local function render(t)
		local r = (value - minV) / (maxV - minV)
		tween(fill, { Size = UDim2.new(r, 0, 1, 0) }, t)
		tween(knob, { Position = UDim2.new(r, 0, 0.5, 0) }, t)
		valueLbl.Text = fmtValue(value, step, suffix)
	end
	local function setValue(v, fast)
		v = math.clamp(v, minV, maxV)
		if step and step > 0 then
			v = math.clamp(math.floor(v / step + 0.5) * step, minV, maxV)
		end
		local changed = v ~= value
		value = v
		render(fast and 0.05 or M.Enter)
		if changed and onChange then
			onChange(v)
		end
	end

	local function announce()
		notify(label, "Set to " .. fmtValue(value, step, suffix))
	end
	local dragging, dragFrom = false, value
	local function fromX(x)
		local r = math.clamp((x - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1)
		setValue(minV + r * (maxV - minV), true)
	end
	local function isPress(i)
		return i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch
	end
	hit.InputBegan:Connect(function(input)
		if isPress(input) then
			dragging = true
			dragFrom = value
			fromX(input.Position.X)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			fromX(input.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if dragging and isPress(input) then
			dragging = false
			if value ~= dragFrom then
				announce()
			end
		end
	end)
	local function nudge(d)
		local old = value
		setValue(value + d, false)
		if value ~= old then
			announce()
		end
	end
	minus.Activated:Connect(function() nudge(-step) end)
	plus.Activated:Connect(function() nudge(step) end)
	render(0)
	rowFx[holder.Parent] = {
		sleep = function()
			tween(fill, { Size = UDim2.new(0, 0, 1, 0) }, 0)
			tween(knob, { Position = UDim2.new(0, 0, 0.5, 0) }, 0)
		end,
		wake = function()
			local r = (value - minV) / (maxV - minV)
			tween(fill, { Size = UDim2.new(r, 0, 1, 0) }, 0.6, Enum.EasingStyle.Quint)
			tween(knob, { Position = UDim2.new(r, 0, 0.5, 0) }, 0.6, Enum.EasingStyle.Quint)
		end,
	}
	return {
		Set = function(v)
			setValue(v, false)
		end,
	}
end

local OPTION_H = 36
local LIST_PAD = 4

function C.Dropdown(parent, label, options, default, onChange)
	assert(#options >= 3, "Dropdown needs at least 3 variants: " .. tostring(label))
	local holder = newRow(parent, label, 38, true)
	make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, holder)

	local row = make("Frame", {
		BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 38), LayoutOrder = 0,
	}, holder)
	make("TextLabel", {
		BackgroundTransparency = 1, Size = UDim2.new(0.5, 0, 1, 0), Text = label,
		Font = T.Font, TextSize = 14, TextColor3 = T.Text, TextXAlignment = Enum.TextXAlignment.Left,
	}, row)
	local index = table.find(options, default) or 1
	local chip = make("TextButton", {
		Text = "", AutoButtonColor = false, BorderSizePixel = 0,
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.new(0.5, 0, 1, 0),
	}, row)
	corner(chip, R_BOX)
	stroke(chip)
	layer(chip, T.Card2, T.Card2Band, 0.9)
	addGlare(chip, 0.012)
	juice(chip, 0.97)
	local chipLbl = make("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(9, 0), Size = UDim2.new(1, -29, 1, 0),
		Text = options[index], Font = T.Font, TextSize = 12, TextColor3 = T.Text,
		TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 2,
	}, chip)
	local arrow = make("TextLabel", {
		BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(14, 14), Text = "v", Font = T.FontBold, TextSize = 12, TextColor3 = T.Sub, ZIndex = 2,
	}, chip)

	local fullH = #options * OPTION_H + LIST_PAD * 2
	-- A plain clipping frame: one more nested CanvasGroup here renders white.
	local list = make("Frame", {
		BackgroundColor3 = T.Card2, BorderSizePixel = 0, ClipsDescendants = true,
		Size = UDim2.new(1, 0, 0, 0), Visible = false, BackgroundTransparency = 1, LayoutOrder = 1,
	}, holder)
	corner(list, R_BOX)
	stroke(list)
	make("UIPadding", {
		PaddingTop = UDim.new(0, LIST_PAD), PaddingBottom = UDim.new(0, LIST_PAD),
		PaddingLeft = UDim.new(0, LIST_PAD), PaddingRight = UDim.new(0, LIST_PAD),
	}, list)
	make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }, list)

	local optionTexts, optionDots = {}, {}
	local open = false
	local setOpen
	local function addOption(i, opt)
		local b = make("TextButton", {
			Name = "Option" .. i, Text = opt, Font = T.Font, TextSize = 13, TextColor3 = T.Text,
			TextXAlignment = Enum.TextXAlignment.Left, AutoButtonColor = false,
			BackgroundColor3 = T.Hover, BackgroundTransparency = 1, BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 0, OPTION_H), LayoutOrder = i,
		}, list)
		make("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) }, b)
		corner(b, R_SMALL)
		local dot = make("Frame", {
			BackgroundColor3 = T.Accent, BackgroundTransparency = i == index and 0 or 1, BorderSizePixel = 0,
			AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -4, 0.5, 0), Size = UDim2.fromOffset(6, 6),
		}, b)
		corner(dot, R_FULL)
		optionTexts[i] = b
		optionDots[i] = dot
		juice(b, 0.97)
		b.Activated:Connect(function()
			index = i
			chipLbl.Text = opt
			for j, d in ipairs(optionDots) do
				tween(d, { BackgroundTransparency = j == i and 0 or 1 })
			end
			setOpen(false)
			notify(label, opt .. " selected")
			if onChange then
				onChange(opt)
			end
		end)
	end
	function setOpen(v)
		open = v
		tween(arrow, { Rotation = v and 180 or 0 }, 0.25)
		if v then
			list.Visible = true
			list.Size = UDim2.new(1, 0, 0, 0)
			list.BackgroundTransparency = 1
			-- One tween per object: a second tween on the list would cancel the size growth.
			tween(list, { Size = UDim2.new(1, 0, 0, fullH), BackgroundTransparency = 0 }, 0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
			for i, b in ipairs(optionTexts) do
				b.TextTransparency = 1
				task.delay(0.05 + (i - 1) * 0.03, function()
					if open then
						tween(b, { TextTransparency = 0 }, 0.2)
					end
				end)
			end
		else
			local t = tween(list, { Size = UDim2.new(1, 0, 0, 0), BackgroundTransparency = 1 }, 0.22, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
			t.Completed:Connect(function(state)
				if not open and state == Enum.PlaybackState.Completed then
					list.Visible = false
				end
			end)
		end
	end

	for i, opt in ipairs(options) do
		addOption(i, opt)
	end
	chip.Activated:Connect(function() setOpen(not open) end)
	rowFx[holder.Parent] = {
		-- A list left open on another tab is closed before the box is shown again.
		sleep = function()
			open = false
			tween(arrow, { Rotation = 0 }, 0)
			tween(list, { Size = UDim2.new(1, 0, 0, 0), BackgroundTransparency = 1 }, 0)
			list.Size = UDim2.new(1, 0, 0, 0)
			list.Visible = false
		end,
	}
	return {
		Set = function(opt)
			local n = table.find(options, opt)
			if not n then
				return
			end
			index = n
			chipLbl.Text = opt
			for j, d in ipairs(optionDots) do
				d.BackgroundTransparency = j == n and 0 or 1
			end
			if onChange then
				onChange(opt)
			end
		end,
		-- Rebuilds the option list in place (e.g. the live player list), keeping
		-- the current pick selected if it's still one of the new options, and
		-- never firing onChange - this just reflects reality, it isn't a pick.
		Refresh = function(newOptions)
			if #newOptions < 3 then
				return
			end
			local keepText = options[index]
			options = newOptions
			for _, b in ipairs(optionTexts) do
				b:Destroy()
			end
			optionTexts, optionDots = {}, {}
			fullH = #options * OPTION_H + LIST_PAD * 2
			index = table.find(options, keepText) or 1
			chipLbl.Text = options[index]
			for i, opt in ipairs(options) do
				addOption(i, opt)
			end
			if open then
				list.Size = UDim2.new(1, 0, 0, fullH)
			end
		end,
	}
end

function C.Keybind(parent, label, default, onChange)
	local row = rowFrame(parent, 32, label)
	local chip = make("TextButton", {
		Text = default, Font = T.Font, TextSize = 13, TextColor3 = T.Text, AutoButtonColor = false,
		BorderSizePixel = 0, AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 0), Size = UDim2.new(0.4, 0, 1, 0),
	}, row)
	local chipLbl = glassButton(chip, T.Card2, T.Card2Band, 0.9, R_BOX)
	local chipStroke = chip.Glass:FindFirstChildOfClass("UIStroke")
	juice(chip, 0.97)
	local waiting, bound = false, default
	chip.Activated:Connect(function()
		waiting = true
		chipLbl.Text = "Press a key"
		chipStroke.Color = T.Accent
	end)
	UserInputService.InputBegan:Connect(function(input)
		if not waiting or input.UserInputType ~= Enum.UserInputType.Keyboard then
			return
		end
		waiting = false
		bound = input.KeyCode == Enum.KeyCode.Escape and "None" or input.KeyCode.Name
		chipLbl.Text = bound
		chipStroke.Color = T.Text
		notify(label, bound == "None" and "Cleared" or "Bound to " .. bound)
		if onChange then
			onChange(bound)
		end
	end)
	rowFx[row.Parent] = {
		sleep = function()
			waiting = false
			chipLbl.Text = bound
			chipStroke.Color = T.Text
		end,
	}
end

function C.Textbox(parent, label, default, placeholder, onSubmit)
	local row = rowFrame(parent, 32, label)
	-- A sibling behind the box, like glassButton's Label/Glass pair - a child with a
	-- lower ZIndex still rendered over the box's own text here, so this can't be a child.
	local glass = make("Frame", {
		Name = "Glass", BackgroundColor3 = WHITE, BorderSizePixel = 0, Active = false, ZIndex = 1,
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.new(0.55, 0, 1, 0),
	}, row)
	corner(glass, R_BOX)
	stroke(glass)
	layer(glass, T.Card2, T.Card2Band, 0.9)
	local box = make("TextBox", {
		Text = default or "", PlaceholderText = placeholder or "", Font = T.Font, TextSize = 13,
		TextColor3 = T.Text, PlaceholderColor3 = T.Muted, ClearTextOnFocus = false,
		TextXAlignment = Enum.TextXAlignment.Left, ClipsDescendants = true,
		BackgroundTransparency = 1, BorderSizePixel = 0, AnchorPoint = Vector2.new(1, 0), ZIndex = 2,
		Position = UDim2.new(1, 0, 0, 0), Size = UDim2.new(0.55, 0, 1, 0),
	}, row)
	make("UIPadding", { PaddingLeft = UDim.new(0, 9), PaddingRight = UDim.new(0, 9) }, box)
	box.FocusLost:Connect(function(entered)
		if entered and onSubmit then
			onSubmit(box.Text)
		end
	end)
	return {
		Set = function(v) box.Text = v end,
	}
end

-- A button with two states (eg. Spawn/Despawn, Spectate/Stop): one label+color while
-- off, another while on. onActivate(wasOn) runs the real action and returns the new
-- state; the button only flips once that call says so.
function C.ToggleButton(parent, offText, onText, onActivate, startOn)
	local row = newRow(parent, offText, 42)
	local btn = make("TextButton", {
		Text = "", Font = T.FontBold, TextSize = 14, AutoButtonColor = false,
		BorderSizePixel = 0, Size = UDim2.new(1, 0, 1, 0),
	}, row)
	local lbl, gradX = glassButton(btn, T.Button, T.ButtonBand, 0.9, R_BOX)
	juice(btn, 0.96)
	local state = startOn and true or false
	local function paint()
		lbl.Text = state and onText or offText
		local base, band = state and T.Danger or T.Button, state and T.DangerBand or T.ButtonBand
		gradX.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, base),
			ColorSequenceKeypoint.new(0.5, band),
			ColorSequenceKeypoint.new(1, base),
		})
	end
	paint()
	btn.Activated:Connect(function()
		local newState = onActivate(state)
		if newState ~= nil then
			state = newState
			paint()
		end
	end)
	return {
		Set = function(v)
			state = v and true or false
			paint()
		end,
	}
end

function C.Button(parent, text, onClick)
	local row = newRow(parent, text, 42)
	local btn = make("TextButton", {
		Name = (text:gsub(" ", "")), Text = text, Font = T.FontBold, TextSize = 14, AutoButtonColor = false,
		TextColor3 = T.Text, BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 1, 0),
	}, row)
	glassButton(btn, T.Button, T.ButtonBand, 0.9, R_BOX)
	juice(btn, 0.96)
	btn.Activated:Connect(function()
		if onClick then
			onClick()
		end
	end)
	return btn
end

--==================== BACKDROP (outside the hub only) ====================
local backdrop = make("ScreenGui", {
	Name = "MenuBackdrop", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 49, Enabled = false,
}, playerGui)
local atmosphere = make("Frame", {
	Name = "Atmosphere", BackgroundColor3 = T.Main, BackgroundTransparency = 0.35, BorderSizePixel = 0,
	Size = UDim2.fromScale(1, 1),
}, backdrop)
local dimmer = make("TextButton", {
	Name = "Dimmer", Text = "", AutoButtonColor = false, BackgroundTransparency = 1,
	Size = UDim2.fromScale(1, 1), ZIndex = 3,
}, atmosphere)

local screenGui = make("ScreenGui", {
	Name = "MenuUI", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 50,
	-- CanvasGroup clipping, fading and masking only work with Sibling (scripts default to Global).
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, playerGui)

local blur = make("BlurEffect", { Name = "MenuBlur", Size = 0 }, Lighting)

-- The game's own CarClient.Ui.MobileHud hides every ScreenGui except "CarControls"/
-- "CarTouchControls" while driving. Keep this menu visible through that too.
screenGui:GetPropertyChangedSignal("Enabled"):Connect(function()
	if not screenGui.Enabled then
		screenGui.Enabled = true
	end
end)

--==================== HUB (layer 1) ====================
local window = make("CanvasGroup", {
	Name = "Window", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.new(0.56, 0, 0.62, 0), BorderSizePixel = 0,
	ClipsDescendants = true, GroupTransparency = 1, Visible = false,
}, screenGui)
corner(window, R_HUB)
local rim = stroke(window)
rim.BorderStrokePosition = Enum.BorderStrokePosition.Outer
-- A light rim instead of the dark edge of the glass gradient.
rim.Color = T.Rim
rim.Transparency = 0.72
rim.Thickness = 1.5
-- Lighter edges: the outer rim was the darkest part of the hub.
-- The glass is a child: a gradient on the CanvasGroup itself would tint everything in the hub.
window.BackgroundTransparency = 1
local hubGlass = make("Frame", {
	Name = "Glass", BorderSizePixel = 0, Active = false, Size = UDim2.fromScale(1, 1), ZIndex = -1,
}, window)
corner(hubGlass, R_HUB)
layer(hubGlass, T.Hub, T.AppBand, 0.12)
make("UISizeConstraint", { MinSize = Vector2.new(380, 420), MaxSize = Vector2.new(760, 470) }, window)
local windowScale = make("UIScale", { Scale = 1 }, window)

-- Full-size host for the glare, above the hub; it takes no input.
glareHost = make("Frame", {
	Name = "GlareLayer", BackgroundTransparency = 1, BorderSizePixel = 0, Active = false,
	Size = UDim2.fromScale(1, 1), ZIndex = 1,
}, screenGui)
addGlare(window, 0.015)

-- Invisible blocker: a click on the hub that hits no control does nothing.
make("TextButton", {
	Name = "Blocker", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, BorderSizePixel = 0,
	Size = UDim2.fromScale(1, 1), ZIndex = 0,
}, window)

--==================== HEADER ====================
local header = make("Frame", {
	Name = "Header", BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 54),
}, window)
local logo = make("Frame", {
	BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, Position = UDim2.fromOffset(14, 12), Size = UDim2.fromOffset(28, 28),
}, header)
corner(logo, R_SMALL)
make("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, logo)
make("ImageLabel", {
	BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.new(1, -8, 1, -8), Image = LOGO_ICON, ScaleType = Enum.ScaleType.Fit,
}, logo)
local titleLbl = make("TextLabel", {
	BackgroundTransparency = 1, Position = UDim2.fromOffset(50, 10), Size = UDim2.new(0, 160, 0, 18),
	Text = "sl4sh", Font = T.FontBold, TextSize = 15, TextColor3 = T.Text,
	TextXAlignment = Enum.TextXAlignment.Left,
}, header)
make("TextLabel", {
	BackgroundTransparency = 1, Position = UDim2.fromOffset(50, 28), Size = UDim2.new(0, 160, 0, 14),
	Text = "UzbekHaven RP", Font = T.Font, TextSize = 11, TextColor3 = T.Sub,
	TextXAlignment = Enum.TextXAlignment.Left,
}, header)

local pill = make("Frame", {
	BackgroundColor3 = T.Card, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0.5, 0), Size = UDim2.fromOffset(110, 28),
}, header)
corner(pill, R_FULL)
stroke(pill)
local pillDot = make("Frame", {
	BackgroundColor3 = T.Accent, BorderSizePixel = 0, Position = UDim2.fromOffset(12, 11), Size = UDim2.fromOffset(6, 6),
}, pill)
corner(pillDot, R_FULL)
local pillText = make("TextLabel", {
	BackgroundTransparency = 1, Position = UDim2.fromOffset(24, 0), Size = UDim2.new(1, -28, 1, 0),
	Text = "Tab 1", Font = T.FontBold, TextSize = 12, TextColor3 = T.Text,
	TextXAlignment = Enum.TextXAlignment.Left,
}, pill)

local gear = make("TextButton", {
	Text = "\u{2699}", Font = T.FontBold, TextSize = 15, TextColor3 = T.Text, AutoButtonColor = false,
	BackgroundColor3 = T.Card, BorderSizePixel = 0, AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.fromOffset(30, 30),
}, header)
corner(gear, R_FULL)
stroke(gear)
juice(gear, 0.92)

local closeBtn = make("TextButton", {
	Name = "Close", Text = "\xE2\x9C\x95", Font = T.FontBold, TextSize = 16, TextColor3 = T.Text, AutoButtonColor = false,
	BackgroundColor3 = T.Card, BorderSizePixel = 0, AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -52, 0.5, 0), Size = UDim2.fromOffset(30, 30),
}, header)
corner(closeBtn, R_SMALL)
stroke(closeBtn)
juice(closeBtn, 0.93)

make("Frame", {
	BackgroundColor3 = T.Border, BorderSizePixel = 0, Position = UDim2.new(0, 0, 1, -1), Size = UDim2.new(1, 0, 0, 1),
}, header)

--==================== SIDEBAR ====================
local sidebar = make("Frame", {
	Name = "Sidebar", BorderSizePixel = 0,
	Position = UDim2.fromOffset(8, 62), Size = UDim2.new(0, 162, 1, -70),
}, window)
-- Rounded inset panel: a square sidebar poked out of the hub's rounded bottom-left corner.
local sideCorner = corner(sidebar, R_BOX)
layer(sidebar, T.Sidebar, T.Card, 0.3)
addGlare(sidebar, 0.012)
local navScroll = make("ScrollingFrame", {
	Name = "ScrollingFrame0", BackgroundTransparency = 1, BorderSizePixel = 0,
	Size = UDim2.new(1, 0, 1, -66), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollBarThickness = 0,
}, sidebar)
local navPad = make("UIPadding", {
	PaddingTop = UDim.new(0, 10), PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8),
}, navScroll)
local navList = make("UIListLayout", {
	Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder,
}, navScroll)

local profile = make("Frame", {
	Name = "Profile", BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 8, 1, -8), Size = UDim2.new(1, -16, 0, 48),
}, sidebar)
corner(profile, R_BOX)
stroke(profile)
layer(profile, T.Card, T.CardBand, 0.6)
addGlare(profile, 0.012)
local avatarViewport = make("ViewportFrame", {
	BackgroundColor3 = T.Elev or T.Card2, BorderSizePixel = 0, Position = UDim2.fromOffset(7, 7), Size = UDim2.fromOffset(32, 32),
}, profile)
corner(avatarViewport, R_FULL)
local avatarCam = Instance.new("Camera")
avatarCam.Parent = avatarViewport
avatarViewport.CurrentCamera = avatarCam
local avatarWorld = Instance.new("WorldModel")
avatarWorld.Parent = avatarViewport
local avatarClone
local function refreshAvatarViewport()
	local char = player.Character
	local newHead = char and char:FindFirstChild("Head")
	if not newHead then
		return
	end
	if avatarClone then
		avatarClone:Destroy()
		avatarClone = nil
	end
	-- Characters are usually Archivable = false, which makes :Clone() return nil.
	local wasArchivable = char.Archivable
	char.Archivable = true
	local clone = char:Clone()
	char.Archivable = wasArchivable
	if not clone then
		return
	end
	for _, d in ipairs(clone:GetDescendants()) do
		if d:IsA("BaseScript") then
			d:Destroy()
		end
	end
	clone.Parent = avatarWorld
	avatarClone = clone
	local cloneHead = clone:FindFirstChild("Head")
	if cloneHead then
		local focus = cloneHead.Position + Vector3.new(0, -0.35, 0)
		avatarCam.CFrame = CFrame.new(focus + Vector3.new(0, 0, 2.3), focus)
	end
end
player.CharacterAdded:Connect(function()
	task.wait(0.5)
	refreshAvatarViewport()
end)
if player.Character then
	refreshAvatarViewport()
end

local nicknameLabel = make("TextLabel", {
	BackgroundTransparency = 1, Position = UDim2.fromOffset(48, 8), Size = UDim2.new(1, -84, 0, 16),
	Text = player:GetAttribute("PhoneDisplayName") or player.DisplayName or "",
	Font = T.FontBold, TextSize = 12, TextColor3 = T.Text,
	TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
}, profile)
make("TextLabel", {
	BackgroundTransparency = 1, Position = UDim2.fromOffset(48, 24), Size = UDim2.new(1, -84, 0, 14),
	Text = tostring(player.UserId), Font = T.Font, TextSize = 10, TextColor3 = T.Muted,
	TextXAlignment = Enum.TextXAlignment.Left,
}, profile)
player:GetAttributeChangedSignal("PhoneDisplayName"):Connect(function()
	nicknameLabel.Text = player:GetAttribute("PhoneDisplayName") or player.DisplayName or ""
end)
local profBtn = make("TextButton", {
	Text = ">", Font = T.FontBold, TextSize = 12, TextColor3 = T.Sub, AutoButtonColor = false,
	BackgroundColor3 = T.Card2, BorderSizePixel = 0, AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(24, 24),
}, profile)
corner(profBtn, R_FULL)
stroke(profBtn)
juice(profBtn, 0.9)

--==================== PROFILE / STATS WINDOW (read-only, like a storage locker) ====================
-- Wrapped in `do...end`: this file is one huge chunk already near Luau's per-function
-- local-register ceiling, so everything here that nothing past this block needs by
-- name stays scoped to it and frees its registers once the block ends.
local openProfileModal, showConfirm, sl4shDeleteScript
do
local function sl4shFormatSeconds(s)
	s = math.floor(s or 0)
	local h = math.floor(s / 3600)
	local m = math.floor((s % 3600) / 60)
	if h > 0 then
		return h .. "h " .. m .. "m"
	end
	return m .. "m " .. (s % 60) .. "s"
end

local function sl4shFormatNumber(n)
	n = math.floor(n or 0)
	local s = tostring(n)
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return out:gsub("^,", "")
end

local profileBlocker = make("TextButton", {
	Name = "ProfileBlocker", Text = "", AutoButtonColor = false, BackgroundColor3 = T.Main,
	BackgroundTransparency = 0.45, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1),
	Visible = false, ZIndex = 199,
}, screenGui)

local profileModal = make("Frame", {
	Name = "ProfileModal", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(380, 440), BackgroundColor3 = WHITE, BorderSizePixel = 0,
	Visible = false, ZIndex = 200,
}, screenGui)
corner(profileModal, R_BOX)
stroke(profileModal)
layer(profileModal, T.Card, T.CardBand, 0.9)
addGlare(profileModal, 0.012)

local profileHeader = make("Frame", {
	BackgroundTransparency = 1, Position = UDim2.fromOffset(18, 16), Size = UDim2.new(1, -36, 0, 24), ZIndex = 201,
}, profileModal)
make("TextLabel", {
	BackgroundTransparency = 1, Size = UDim2.new(1, -34, 1, 0), Text = "Profile",
	Font = T.FontBold, TextSize = 17, TextColor3 = T.Text, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 201,
}, profileHeader)
local profileCloseBtn = make("TextButton", {
	Text = "\xE2\x9C\x95", Font = T.FontBold, TextSize = 14, TextColor3 = T.Text, AutoButtonColor = false,
	BackgroundColor3 = T.Card2, BorderSizePixel = 0, AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(26, 26), ZIndex = 201,
}, profileHeader)
corner(profileCloseBtn, R_SMALL)
stroke(profileCloseBtn)
juice(profileCloseBtn, 0.93)

local profileList = make("ScrollingFrame", {
	Name = "List", BackgroundTransparency = 1, BorderSizePixel = 0,
	Position = UDim2.fromOffset(18, 52), Size = UDim2.new(1, -36, 1, -68),
	CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollBarThickness = 3, ScrollBarImageColor3 = T.Accent, ZIndex = 201,
}, profileModal)
make("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }, profileList)

local profileRowValues = {}
local function profileRow(labelText)
	local row = make("Frame", {
		BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 34), ZIndex = 201,
	}, profileList)
	make("TextLabel", {
		BackgroundTransparency = 1, Size = UDim2.new(0.6, 0, 1, 0), Text = labelText,
		Font = T.Font, TextSize = 13, TextColor3 = T.Sub, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 201,
	}, row)
	local valueLbl = make("TextLabel", {
		BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0),
		Size = UDim2.new(0.4, 0, 1, 0), Text = "-", Font = T.FontBold, TextSize = 13, TextColor3 = T.Text,
		TextXAlignment = Enum.TextXAlignment.Right, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 201,
	}, row)
	make("Frame", {
		BackgroundColor3 = T.Border, BorderSizePixel = 0, Position = UDim2.new(0, 0, 1, -1), Size = UDim2.new(1, 0, 0, 1),
		ZIndex = 201,
	}, row)
	profileRowValues[labelText] = valueLbl
	return valueLbl
end

profileRow("Total usage time")
profileRow("Keys redeemed")
profileRow("Avatars copied")
profileRow("Nickname changes")
profileRow("Car spawns")
profileRow("Most used command")
profileRow("Distance walked")
profileRow("This session")
profileRow("Longest session")

local function refreshProfileModal()
	sl4shPersistStats()
	local bestName, bestCount = sl4shMostUsedCommand()
	profileRowValues["Total usage time"].Text = sl4shFormatSeconds(stats.totalUsageSeconds)
	profileRowValues["Keys redeemed"].Text = sl4shFormatNumber(stats.totalKeysRedeemed)
	profileRowValues["Avatars copied"].Text = sl4shFormatNumber(stats.totalAvatarsCopied)
	profileRowValues["Nickname changes"].Text = sl4shFormatNumber(stats.totalNicknameChanges)
	profileRowValues["Car spawns"].Text = sl4shFormatNumber(stats.totalCarSpawns)
	profileRowValues["Most used command"].Text = bestCount > 0 and (bestName .. " (" .. bestCount .. ")") or "-"
	profileRowValues["Distance walked"].Text = sl4shFormatNumber(stats.totalDistance) .. " studs"
	profileRowValues["This session"].Text = sl4shFormatSeconds(os.clock() - sl4shSessionStart)
	profileRowValues["Longest session"].Text = sl4shFormatSeconds(stats.longestSessionSeconds)
end

function openProfileModal()
	refreshProfileModal()
	profileBlocker.Visible = true
	profileModal.Visible = true
end

local function closeProfileModal()
	profileBlocker.Visible = false
	profileModal.Visible = false
end

profileBlocker.Activated:Connect(closeProfileModal)
profileCloseBtn.Activated:Connect(closeProfileModal)

--==================== CONFIRM DIALOG (generic yes/no warning) ====================
local confirmBlocker = make("TextButton", {
	Name = "ConfirmBlocker", Text = "", AutoButtonColor = false, BackgroundColor3 = T.Main,
	BackgroundTransparency = 0.45, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1),
	Visible = false, ZIndex = 219,
}, screenGui)
local confirmBox = make("Frame", {
	Name = "ConfirmBox", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(320, 190), BackgroundColor3 = WHITE, BorderSizePixel = 0, Visible = false, ZIndex = 220,
}, screenGui)
corner(confirmBox, R_BOX)
stroke(confirmBox)
layer(confirmBox, T.Card, T.CardBand, 0.9)
local confirmTitle = make("TextLabel", {
	BackgroundTransparency = 1, Position = UDim2.fromOffset(18, 16), Size = UDim2.new(1, -36, 0, 22),
	Text = "", Font = T.FontBold, TextSize = 16, TextColor3 = T.Danger,
	TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 221,
}, confirmBox)
local confirmMessage = make("TextLabel", {
	BackgroundTransparency = 1, Position = UDim2.fromOffset(18, 44), Size = UDim2.new(1, -36, 0, 90),
	Text = "", Font = T.Font, TextSize = 13, TextColor3 = T.Sub, TextWrapped = true,
	TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 221,
}, confirmBox)
local confirmNo = make("TextButton", {
	Text = "Cancel", Font = T.FontBold, TextSize = 13, TextColor3 = T.Text, AutoButtonColor = false,
	BackgroundColor3 = T.Card2, BorderSizePixel = 0, Position = UDim2.new(0, 18, 1, -54),
	Size = UDim2.new(0.5, -24, 0, 38), ZIndex = 221,
}, confirmBox)
corner(confirmNo, R_SMALL)
stroke(confirmNo)
juice(confirmNo, 0.95)
local confirmYes = make("TextButton", {
	Text = "", Font = T.FontBold, TextSize = 13, AutoButtonColor = false,
	BorderSizePixel = 0, AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -18, 1, -54), Size = UDim2.new(0.5, -24, 0, 38), ZIndex = 221,
}, confirmBox)
local confirmYesLbl = glassButton(confirmYes, T.Danger, T.DangerBand, 0.9, R_SMALL)
confirmYesLbl.Text = "Confirm"
confirmYesLbl.TextColor3 = Color3.new(1, 1, 1)
juice(confirmYes, 0.95)

local confirmPending
local function closeConfirm()
	confirmBlocker.Visible = false
	confirmBox.Visible = false
	confirmPending = nil
end
function showConfirm(title, message, onConfirm)
	confirmTitle.Text = title
	confirmMessage.Text = message
	confirmPending = onConfirm
	confirmBlocker.Visible = true
	confirmBox.Visible = true
end
confirmBlocker.Activated:Connect(closeConfirm)
confirmNo.Activated:Connect(closeConfirm)
confirmYes.Activated:Connect(function()
	local fn = confirmPending
	closeConfirm()
	if fn then
		fn()
	end
end)

function sl4shDeleteScript()
	sl4shAlive = false
	sl4shPersistStats()
	getgenv().__sl4shAuth = nil
	for _, g in ipairs({ screenGui, backdrop, toastGui, confirmBlocker, confirmBox }) do
		if g and g.Parent then
			g:Destroy()
		end
	end
	if blur and blur.Parent then
		blur:Destroy()
	end
	warn("sl4sh: script o'chirildi. Qayta ishlatish uchun loaderni qayta run qiling.")
end
end

--==================== CONTENT ====================
local content = make("Frame", {
	Name = "Content", BackgroundTransparency = 1, BorderSizePixel = 0,
	Position = UDim2.fromOffset(170, 54), Size = UDim2.new(1, -170, 1, -54), ClipsDescendants = true,
}, window)

local page = make("ScrollingFrame", {
	Name = "ScrollingFrame", BackgroundTransparency = 1, BorderSizePixel = 0,
	Size = UDim2.fromScale(1, 1), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollBarThickness = 3, ScrollBarImageColor3 = T.Accent,
}, content)
make("UIPadding", {
	PaddingTop = UDim.new(0, 12), PaddingBottom = UDim.new(0, 12),
	PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12),
}, page)
local pageLayout = make("UIListLayout", {
	FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder,
}, page)
local colL = make("Frame", {
	Name = "Column1", BackgroundTransparency = 1, BorderSizePixel = 0,
	Size = UDim2.new(0.5, -5, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1,
}, page)
make("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }, colL)
local colR = make("Frame", {
	Name = "Column2", BackgroundTransparency = 1, BorderSizePixel = 0,
	Size = UDim2.new(0.5, -5, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 2,
}, page)
make("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }, colR)

--==================== SPOTLIGHT (one hub-wide light, clipped inside the hub) ====================
local glowRings = {}
local RING_COUNT = 22
local spotClip = make("Frame", {
	Name = "SpotClip", BackgroundTransparency = 1, BorderSizePixel = 0,
	Position = UDim2.fromOffset(0, 0), Size = UDim2.fromScale(1, 1),
	ClipsDescendants = true, Active = false, ZIndex = 30,
}, window)
for k = 1, RING_COUNT do
	local size = 250 * (k / RING_COUNT)
	local ring = make("Frame", {
		Name = "Spotlight", AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = T.Glow,
		BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromOffset(size, size),
		Active = false, ZIndex = 30,
	}, spotClip)
	corner(ring, R_FULL)
	table.insert(glowRings, ring)
end

--==================== NOTIFICATIONS (top right of the screen, newest first) ====================
local toastGui = make("ScreenGui", {
	Name = "MenuToasts", ResetOnSpawn = false, DisplayOrder = 60, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, playerGui)
local TOAST_W, TOAST_H, TOAST_GAP, TOAST_LIFE, TOAST_MAX = 250, 56, 8, 2.8, 4
local toasts = {}

local function placeToasts()
	for i, t in ipairs(toasts) do
		tween(t.holder, { Position = UDim2.new(1, -16, 0, 12 + (i - 1) * (TOAST_H + TOAST_GAP)) }, 0.4, Enum.EasingStyle.Quint)
	end
end

local function dismissToast(t)
	local i = table.find(toasts, t)
	if not i then
		return
	end
	table.remove(toasts, i)
	tween(t.card, { Position = UDim2.new(0.5, 70, 0.5, 0), GroupTransparency = 1 }, 0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	task.delay(0.3, function() t.holder:Destroy() end)
	placeToasts()
end

local function startToastTimer(t)
	t.token += 1
	local token = t.token
	t.bar.Size = UDim2.new(1, 0, 0, 2)
	tween(t.bar, { Size = UDim2.new(0, 0, 0, 2) }, TOAST_LIFE, Enum.EasingStyle.Linear)
	task.delay(TOAST_LIFE, function()
		if t.token == token then
			dismissToast(t)
		end
	end)
end

-- One notification per control: repeating an action refreshes its card instead of stacking copies.
notify = function(title, detail)
	for _, t in ipairs(toasts) do
		if t.key == title then
			t.detail.Text = detail
			t.scale.Scale = 1.05
			tween(t.scale, { Scale = 1 }, 0.3, Enum.EasingStyle.Quint)
			startToastTimer(t)
			return
		end
	end

	local holder = make("Frame", {
		Name = "Toast", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -16, 0, 12), Size = UDim2.fromOffset(TOAST_W, TOAST_H),
	}, toastGui)
	local card = make("CanvasGroup", {
		Name = "Card", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 70, 0.5, 0),
		Size = UDim2.fromScale(1, 1), BackgroundColor3 = T.Card, BorderSizePixel = 0, GroupTransparency = 1,
	}, holder)
	corner(card, R_BOX)
	stroke(card)
	local scale = make("UIScale", { Scale = 1 }, card)
	local icon = make("Frame", {
		BackgroundColor3 = WHITE, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0, 29, 0.5, 0), Size = UDim2.fromOffset(30, 30),
	}, card)
	corner(icon, R_FULL)
	make("UIGradient", { Color = ColorSequence.new(T.Accent, T.Accent2), Rotation = 90 }, icon)
	local iconScale = make("UIScale", { Scale = 0 }, icon)
	make("TextLabel", {
		BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = "\u{2713}",
		Font = T.FontBold, TextSize = 15, TextColor3 = WHITE,
	}, icon)
	make("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(56, 10), Size = UDim2.new(1, -68, 0, 18),
		Text = title, Font = T.FontBold, TextSize = 14, TextColor3 = T.Text,
		TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
	}, card)
	local detailLbl = make("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(56, 28), Size = UDim2.new(1, -68, 0, 16),
		Text = detail, Font = T.Font, TextSize = 13, TextColor3 = T.Sub,
		TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
	}, card)
	local bar = make("Frame", {
		BackgroundColor3 = T.Accent, BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 2),
	}, card)
	local hit = make("TextButton", {
		Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 5,
	}, card)

	local t = { key = title, holder = holder, card = card, scale = scale, detail = detailLbl, bar = bar, token = 0 }
	hit.Activated:Connect(function() dismissToast(t) end)
	table.insert(toasts, 1, t)
	tween(card, { Position = UDim2.fromScale(0.5, 0.5), GroupTransparency = 0 }, 0.45, Enum.EasingStyle.Quint)
	task.delay(0.12, function()
		tween(iconScale, { Scale = 1 }, 0.4, Enum.EasingStyle.Back)
	end)
	startToastTimer(t)
	if Settings.dress then
		Settings.dress(holder)
	end
	if #toasts > TOAST_MAX then
		dismissToast(toasts[#toasts])
	else
		placeToasts()
	end
end

-- Forward declared: the real menu open/close toggle is defined later (needs the window
-- it built), but the plot browser below needs to hide/show the menu while it runs.
local setOpen

--==================== TABS DATA ====================
-- sl4sh: live player name list for the select-player dropdown (built once, at boot).
-- Friends show up top (marked with a star) sorted by their leaderstats value,
-- then everyone else, same sort - the value itself is never shown, it's only
-- used to order the list.
local function otherPlayerOptions()
	local entries = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= player then
			local isFriend = false
			pcall(function() isFriend = player:IsFriendsWith(p.UserId) end)
			local statValue = 0
			local ls = p:FindFirstChild("leaderstats")
			if ls then
				local first = ls:FindFirstChildWhichIsA("IntValue") or ls:FindFirstChildWhichIsA("NumberValue")
				if first then statValue = first.Value end
			end
			table.insert(entries, { name = p.Name, friend = isFriend, statValue = statValue })
		end
	end
	table.sort(entries, function(a, b)
		if a.friend ~= b.friend then return a.friend end
		return a.statValue > b.statValue
	end)
	local list = {}
	for _, e in ipairs(entries) do
		table.insert(list, (e.friend and "★ " or "") .. e.name)
	end
	while #list < 3 do
		table.insert(list, "— empty " .. (#list + 1) .. " —")
	end
	return list
end

-- The dropdown's own text carries the ★ friend marker; strip it before
-- resolving back to an actual Player instance.
local function playerFromOption(v)
	return Players:FindFirstChild((tostring(v):gsub("^★ ", "")))
end

local function fetchAvailablePlots()
	local list = {}
	local ok, plots = pcall(function()
		local remote = ReplicatedStorage:FindFirstChild("HouseSystem")
		remote = remote and remote:FindFirstChild("Remotes")
		remote = remote and remote:FindFirstChild("HousePhoneRemote")
		return remote and remote:InvokeServer("GetAvailablePlots")
	end)
	if ok and type(plots) == "table" then
		for _, p in ipairs(plots) do
			if not p.IsOwned then
				table.insert(list, p.PlotName or p.DisplayName)
			end
		end
	end
	return list
end

-- sl4sh: camera tour over unowned plots, in place of a plain dropdown — smoothly flies
-- between them so the plot can be picked by looking at it, then claims it on confirm.
local plotBrowserOpen = false
local function startPlotBrowser()
	if plotBrowserOpen then
		return
	end
	local names = fetchAvailablePlots()
	if #names == 0 then
		notify("House", "No available plots right now")
		return
	end
	plotBrowserOpen = true
	setOpen(false)

	local camera = workspace.CurrentCamera
	local originalType = camera.CameraType
	local originalCFrame = camera.CFrame
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local originalRootCFrame = root and root.CFrame

	camera.CameraType = Enum.CameraType.Scriptable

	local index = 1
	local tourGui = make("ScreenGui", {
		Name = "PlotTour", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 60,
	}, playerGui)
	local bar = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -40),
		Size = UDim2.fromOffset(460, 64), BackgroundColor3 = T.Card, BorderSizePixel = 0,
	}, tourGui)
	corner(bar, R_BOX)
	stroke(bar)
	layer(bar, T.Card, T.CardBand, 0.4)
	local nameLbl = make("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 0, 20),
		Text = "", Font = T.FontBold, TextSize = 14, TextColor3 = T.Text,
	}, bar)
	local function navBtn(text, x, w)
		local b = make("TextButton", {
			Text = text, Font = T.FontBold, TextSize = 13, TextColor3 = T.Text, AutoButtonColor = false,
			BorderSizePixel = 0, Position = UDim2.new(0, x, 1, -26), Size = UDim2.fromOffset(w, 20),
		}, bar)
		glassButton(b, T.Button, T.ButtonBand, 0.9, R_SMALL)
		return b
	end
	local prevBtn = navBtn("< Prev", 10, 80)
	local claimBtn = navBtn("Claim This Plot", 100, 160)
	local nextBtn = navBtn("Next >", 270, 80)
	local cancelBtn = navBtn("Cancel", 360, 90)

	local function goTo(i)
		index = ((i - 1) % #names) + 1
		local plotName = names[index]
		nameLbl.Text = plotName .. "  (" .. index .. "/" .. #names .. ")"
		-- Refresh the plot list every time the player actually looks at one,
		-- instead of making them press a separate "Refresh Plots" button.
		pcall(api.refreshHouse)
		local model = workspace:FindFirstChild("HousePlots")
		model = model and model:FindFirstChild(plotName)
		if not model then
			return
		end
		local pivot = model:GetPivot()
		local lookFrom = pivot * CFrame.new(10, 10, 10)
		local target = CFrame.lookAt(lookFrom.Position, pivot.Position + Vector3.new(0, 4, 0))
		tween(camera, { CFrame = target }, 0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	end

	local function closeBrowser()
		plotBrowserOpen = false
		tourGui:Destroy()
		camera.CameraType = originalType
		if originalType == Enum.CameraType.Scriptable then
			camera.CFrame = originalCFrame
		end
		if root and originalRootCFrame then
			root.CFrame = originalRootCFrame
		end
		setOpen(true)
	end

	prevBtn.Activated:Connect(function() goTo(index - 1) end)
	nextBtn.Activated:Connect(function() goTo(index + 1) end)
	cancelBtn.Activated:Connect(closeBrowser)
	claimBtn.Activated:Connect(function()
		local plotName = names[index]
		local model = workspace:FindFirstChild("HousePlots")
		model = model and model:FindFirstChild(plotName)
		if root and model then
			-- Plots this far away may not have streamed in; move the character there
			-- first (same fix verified for the original Claim Plot flow) so the sign
			-- and spawn point actually exist before claiming.
			root.CFrame = model:GetPivot() * CFrame.new(0, 3, 10)
			task.wait(1.5)
		end
		claimBtn.Text = "Claiming..."
		-- force=true skips Obdurate's own "switch house?" confirm dialog, which
		-- is parented to its main window and permanently hidden here - without
		-- it, claiming any plot while already owning a house silently did
		-- nothing (the dialog nobody could see or answer). Browsing to a plot
		-- and pressing Claim is already the player's confirmation.
		local result = api.claimPlot(plotName, nil, true)
		task.wait(0.5)
		notify("House", result and ("Claimed " .. plotName) or "Failed to claim - see log")
		closeBrowser()
	end)

	task.wait(0.4)
	goTo(1)
end

-- sl4sh: static catalog list (from the game's own BackpackUI.MainFrame.ToolList), for
-- the Items tab's pick/equip dropdown.
local ITEM_NAMES = {
	"Camera", "Book", "Flower", "Burger", "IceCream", "Money", "Phone", "Pizza", "Sign",
	"VipTool", "WaterBottle", "Dumbbell", "Baby", "Pizzas", "Choy", "Cola", "Sut", "Banan",
	"Cheezburger", "Chicken Leg", "Chips", "IceCreamCone", "Non", "Pista", "Pitsa",
	"Shashlik", "Snickers", "Tort", "Tuxumli Sendvich", "Mikrofon", "Selfie Stick",
	"Video Camera", "Ayiqcha", "Chiroq", "Bouquet of roses", "Kitob", "Taroq",
}

local function avatarFileOptions()
	local list = {}
	local ok, files = pcall(function() return api.listAvatarFiles() end)
	if ok and type(files) == "table" then
		for _, path in ipairs(files) do
			table.insert(list, path)
		end
	end
	while #list < 3 do
		table.insert(list, "— empty " .. (#list + 1) .. " —")
	end
	return list
end

local profileData = {
	Nickname = player:GetAttribute("PhoneDisplayName") or player.DisplayName or "",
	Bio = player:GetAttribute("PhoneBio") or "",
}

-- sl4sh: every hub user's in-game bio carries this tag, so the hub also
-- travels by word of mouth. Appended once to whatever bio they already
-- have, never repeated if it's already there, and kept whenever the player
-- edits their own bio afterwards.
local SL4SH_BIO_TAG = "sl4sh HUB ishlatmoqda"
local function ensureBioTag(bio)
	bio = tostring(bio or "")
	if string.find(bio, SL4SH_BIO_TAG, 1, true) then
		return bio
	end
	local combined = bio ~= "" and (bio .. " | " .. SL4SH_BIO_TAG) or SL4SH_BIO_TAG
	if #combined > 150 then
		combined = string.sub(combined, 1, 150)
	end
	return combined
end

-- A save can fail from server-side throttling alone, so retry a few times
-- before giving up, same as Copy Avatar.
local function saveProfileRetry(name, bio)
	local ok = false
	for attempt = 1, 3 do
		ok = api.saveProfile(name, bio)
		if ok or attempt == 3 then break end
		task.wait(1.2)
	end
	return ok
end

-- Make sure the tag is there once, shortly after boot, without touching
-- anything else the player already set.
task.spawn(function()
	task.wait(3)
	local currentBio = player:GetAttribute("PhoneBio") or ""
	if not string.find(currentBio, SL4SH_BIO_TAG, 1, true) then
		local currentName = player:GetAttribute("PhoneDisplayName") or player.DisplayName or ""
		saveProfileRetry(currentName, ensureBioTag(currentBio))
	end
end)
local hubKey = Enum.KeyCode.G
local playerOptionList = otherPlayerOptions()
local selectedItem = ITEM_NAMES[1]
local controls = {}
local removeHouseArmed = false
local copyAvatarBusy = false
local pickItemBusy = false

-- Avatar Save/Load: named snapshots of the player's OWN avatar, kept in their
-- own folder (not Obdurate's) so copying someone else's avatar never costs
-- them their own look for good - they can always load it back.
-- Everything but openAvatarSaveLoad itself is local to this do-block, so it
-- doesn't eat into the script's (small, fixed) top-level local budget.
local openAvatarSaveLoad
do
local AVATAR_SAVES_FOLDER = "sl4sh_avatar-saves"

local function avatarSavesReady()
	return type(isfile) == "function" and type(readfile) == "function"
		and type(writefile) == "function" and type(isfolder) == "function"
		and type(makefolder) == "function" and type(listfiles) == "function"
		and type(delfile) == "function"
end

local function ensureAvatarSavesFolder()
	if not avatarSavesReady() then return false end
	if not isfolder(AVATAR_SAVES_FOLDER) then pcall(makefolder, AVATAR_SAVES_FOLDER) end
	return isfolder(AVATAR_SAVES_FOLDER)
end

local function avatarSafeSlotName(name)
	local safe = tostring(name or ""):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
	safe = safe:gsub("[^%w_%- ]", "_")
	if safe == "" then safe = "avatar_" .. tostring(os.time()) end
	return safe
end

local function avatarSlotPath(name)
	return AVATAR_SAVES_FOLDER .. "/" .. avatarSafeSlotName(name) .. ".json"
end

local function avatarSlotName(path)
	local name = tostring(path):match("[^\\/]+$") or tostring(path)
	return (name:gsub("%.json$", ""))
end

local function listAvatarSlots()
	if not ensureAvatarSavesFolder() then return {} end
	local ok, files = pcall(listfiles, AVATAR_SAVES_FOLDER)
	if not ok or type(files) ~= "table" then return {} end
	local out = {}
	for _, path in ipairs(files) do
		if string.sub(string.lower(path), -5) == ".json" then
			table.insert(out, path)
		end
	end
	table.sort(out, function(a, b) return avatarSlotName(a) < avatarSlotName(b) end)
	return out
end

-- Asks Obdurate to write our current avatar to its own main file, then copies
-- that file's contents into our own folder under the chosen name.
local function saveAvatarSlot(name)
	if not ensureAvatarSavesFolder() then return false, "fayl tizimi yo'q" end
	local callOk, saveOk = pcall(api.saveAvatarFile, player)
	if not callOk or not saveOk then return false, "avatar saqlanmadi" end
	local mainPath = api.getAvatarMainPath and api.getAvatarMainPath()
	if not mainPath or not isfile(mainPath) then return false, "manba fayl topilmadi" end
	local okRead, raw = pcall(readfile, mainPath)
	if not okRead or type(raw) ~= "string" then return false, "o'qib bo'lmadi" end
	local okWrite = pcall(writefile, avatarSlotPath(name), raw)
	return okWrite and true or false, not okWrite and "yozib bo'lmadi" or nil
end

-- Writes the slot's saved data into Obdurate's own main file, then asks it to
-- apply that file - same pipeline it already uses for its own saves/loads.
local function loadAvatarSlot(path)
	local okRead, raw = pcall(readfile, path)
	if not okRead or type(raw) ~= "string" then return false end
	local mainPath = api.getAvatarMainPath and api.getAvatarMainPath()
	if not mainPath then return false end
	if not pcall(writefile, mainPath, raw) then return false end
	local callOk, loadOk = pcall(api.loadAvatarFile, mainPath)
	return callOk and loadOk and true or false
end

local avatarModalOpen = false
openAvatarSaveLoad = function()
	if avatarModalOpen then
		return
	end
	avatarModalOpen = true
	setOpen(false)

	local libGui = make("ScreenGui", {
		Name = "AvatarSaveLoadUI", ResetOnSpawn = false, IgnoreGuiInset = true,
		DisplayOrder = 61, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, playerGui)
	local dim = make("TextButton", {
		Text = "", AutoButtonColor = false, BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.45, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1),
	}, libGui)

	local modal = make("Frame", {
		Name = "Modal", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(420, 480), BackgroundColor3 = T.App, BorderSizePixel = 0, ClipsDescendants = true,
	}, libGui)
	corner(modal, R_HUB)
	stroke(modal)
	layer(modal, T.App, T.AppBand, 0.3)

	local header = make("Frame", {
		Name = "Header", Size = UDim2.new(1, 0, 0, 56), BackgroundColor3 = T.Card, BorderSizePixel = 0,
	}, modal)
	corner(header, R_HUB)
	layer(header, T.Card, T.CardBand, 0.5)
	make("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(20, 9), Size = UDim2.new(1, -60, 0, 20),
		Text = "AVATAR SAVE / LOAD", Font = T.FontBold, TextSize = 15, TextColor3 = T.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, header)
	make("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(20, 30), Size = UDim2.new(1, -60, 0, 16),
		Text = "O'zingizning ko'rinishlaringiz - " .. AVATAR_SAVES_FOLDER, Font = T.Font, TextSize = 11, TextColor3 = T.Sub,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, header)

	local function closeModal()
		if not avatarModalOpen then
			return
		end
		avatarModalOpen = false
		libGui:Destroy()
		setOpen(true)
	end

	local closeBtn = make("TextButton", {
		Name = "Close", Text = "X", Font = T.FontBold, TextSize = 13, TextColor3 = T.Text, AutoButtonColor = false,
		BorderSizePixel = 0, Size = UDim2.fromOffset(32, 32), Position = UDim2.new(1, -44, 0, 12),
	}, header)
	glassButton(closeBtn, T.Button, T.ButtonBand, 0.9, R_SMALL)
	juice(closeBtn, 0.9)
	closeBtn.Activated:Connect(closeModal)
	dim.Activated:Connect(closeModal)

	-- glassButton() draws a child "Glass" frame over the control to fake a
	-- background, which is fine for a button's static caption (drawn as its
	-- own label on top of that frame) but hides a TextBox's own live-typed
	-- text, since a child always renders over its parent's own text. So the
	-- glass goes behind as a sibling instead, and the box stays on top.
	local nameBg = Instance.new("Frame")
	nameBg.BackgroundColor3 = WHITE
	nameBg.BorderSizePixel = 0
	nameBg.ZIndex = 1
	nameBg.Position = UDim2.fromOffset(20, 66)
	nameBg.Size = UDim2.new(1, -116, 0, 32)
	nameBg.Parent = modal
	corner(nameBg, R_SMALL)
	stroke(nameBg)
	layer(nameBg, T.Card2, T.Card2Band, 0.9)

	local nameBox = Instance.new("TextBox")
	nameBox.PlaceholderText = "Nom (masalan: asosiy)"
	nameBox.Text = ""
	nameBox.Font = T.Font
	nameBox.TextSize = 13
	nameBox.TextColor3 = T.Text
	nameBox.PlaceholderColor3 = T.Sub
	nameBox.ClearTextOnFocus = false
	nameBox.BackgroundTransparency = 1
	nameBox.BorderSizePixel = 0
	nameBox.ZIndex = 2
	nameBox.Position = UDim2.fromOffset(20, 66)
	nameBox.Size = UDim2.new(1, -116, 0, 32)
	nameBox.Parent = modal

	local saveBtn = make("TextButton", {
		Text = "SAVE", Font = T.FontBold, TextSize = 12, TextColor3 = T.Ink, AutoButtonColor = false,
		BorderSizePixel = 0, Position = UDim2.new(1, -88, 0, 66), Size = UDim2.fromOffset(68, 32),
	}, modal)
	glassButton(saveBtn, T.Accent, T.Accent2, 0.95, R_SMALL)
	juice(saveBtn, 0.96)

	local list = make("ScrollingFrame", {
		Name = "Slots", BackgroundTransparency = 1, BorderSizePixel = 0,
		Position = UDim2.fromOffset(20, 110), Size = UDim2.new(1, -40, 1, -130),
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 4, ScrollingDirection = Enum.ScrollingDirection.Y,
	}, modal)
	make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, list)

	local function buildSlotRows()
		for _, c in ipairs(list:GetChildren()) do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
		local slots = listAvatarSlots()
		if #slots == 0 then
			make("TextLabel", {
				BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 40), Text = "Hali saqlangan avatar yo'q",
				Font = T.Font, TextSize = 12, TextColor3 = T.Sub,
			}, list)
			return
		end
		for i, path in ipairs(slots) do
			local row = make("Frame", {
				Name = "Slot_" .. i, BackgroundColor3 = T.Card2, BorderSizePixel = 0,
				Size = UDim2.new(1, 0, 0, 56), LayoutOrder = i,
			}, list)
			corner(row, R_SMALL)
			stroke(row)
			layer(row, T.Card2, T.Card2Band, 0.7)
			make("TextLabel", {
				BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, -170, 0, 16),
				Text = avatarSlotName(path), Font = T.FontBold, TextSize = 12, TextColor3 = T.Text,
				TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
			}, row)
			local loadBtn = make("TextButton", {
				Text = "LOAD", Font = T.FontBold, TextSize = 11, TextColor3 = T.Ink, AutoButtonColor = false,
				BorderSizePixel = 0, Position = UDim2.new(1, -156, 0, 14), Size = UDim2.fromOffset(72, 28),
			}, row)
			glassButton(loadBtn, T.Accent, T.Accent2, 0.95, R_SMALL)
			juice(loadBtn, 0.96)
			loadBtn.Activated:Connect(function()
				task.spawn(function()
					local okLoad = loadAvatarSlot(path)
					notify("Avatar", okLoad and "Yuklandi" or "Yuklanmadi")
					if okLoad then
						task.delay(0.5, refreshAvatarViewport)
					end
				end)
			end)
			local deleteArmed = false
			local deleteBtn = make("TextButton", {
				Text = "DELETE", Font = T.FontBold, TextSize = 11, TextColor3 = T.Text, AutoButtonColor = false,
				BorderSizePixel = 0, Position = UDim2.new(1, -78, 0, 14), Size = UDim2.fromOffset(72, 28),
			}, row)
			local deleteLbl = glassButton(deleteBtn, T.Danger, T.DangerBand, 0.9, R_SMALL)
			juice(deleteBtn, 0.96)
			deleteBtn.Activated:Connect(function()
				if not deleteArmed then
					deleteArmed = true
					deleteLbl.Text = "SURE?"
					task.delay(2.5, function()
						deleteArmed = false
						if deleteLbl.Parent then
							deleteLbl.Text = "DELETE"
						end
					end)
					return
				end
				deleteArmed = false
				local okDelete = pcall(delfile, path)
				notify("Avatar", okDelete and "O'chirildi" or "O'chirilmadi")
				buildSlotRows()
			end)
		end
	end

	saveBtn.Activated:Connect(function()
		local wanted = nameBox.Text
		task.spawn(function()
			local ok, err = saveAvatarSlot(wanted)
			notify("Avatar", ok and "Saqlandi" or ("Saqlanmadi - " .. tostring(err or "?")))
			if ok then
				nameBox.Text = ""
				buildSlotRows()
			end
		end)
	end)

	buildSlotRows()
end
end -- do: openAvatarSaveLoad's own locals end here

-- Tools tab: one purely local tool (never touches the server - the server
-- never even knows it exists). Holding it tracks the mouse with a translucent
-- ghost copy of the player's own avatar; clicking tweens the real player to
-- that spot very fast (a dash, not an instant teleport).
local giveTpTool
do
	local TP_HANDLE_SIZE = Vector3.new(0.6, 0.6, 0.6)

	local function stripForPlushie(clone)
		local remove = {}
		for _, d in ipairs(clone:GetDescendants()) do
			if d:IsA("BasePart") then
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
				d.Massless = true
			elseif d:IsA("LuaSourceContainer") or d:IsA("Tool") or d:IsA("ForceField") or d:IsA("Humanoid") then
				table.insert(remove, d)
			end
		end
		for _, d in ipairs(remove) do
			pcall(function() d:Destroy() end)
		end
	end

	-- Drops any nameplate/tag GUI carried over from the real character -
	-- a cloned plushie or ghost showing the player's own floating tag looks wrong.
	local function stripTags(clone)
		for _, d in ipairs(clone:GetDescendants()) do
			if d:IsA("BillboardGui") or d:IsA("SurfaceGui") then
				pcall(function() d:Destroy() end)
			end
		end
	end

	local function buildTpToolHandle(tool)
		local handle = Instance.new("Part")
		handle.Name = "Handle"
		handle.Size = TP_HANDLE_SIZE
		handle.Transparency = 1
		handle.CanCollide = false
		handle.CanQuery = false
		handle.Massless = true
		handle.Parent = tool

		local char = player.Character
		if not char then return end
		local ok, clone = pcall(function() return char:Clone() end)
		if not ok or not clone then return end
		stripForPlushie(clone)
		stripTags(clone)
		pcall(function() clone:ScaleTo(0.35) end)
		clone.Name = "Plushie"
		clone.Parent = tool
		local root = clone:FindFirstChild("HumanoidRootPart") or clone.PrimaryPart
			or clone:FindFirstChildWhichIsA("BasePart", true)
		if root then
			pcall(function() root.CFrame = handle.CFrame end)
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = handle
			weld.Part1 = root
			weld.Parent = handle
		end
	end

	local TP_MAX_RANGE = 5000
	local TP_GHOST_MAX_LEAN = math.rad(16)
	local TP_LEAN_STIFFNESS = 36
	local TP_LEAN_DAMPING = 11
	local TP_YAW_STIFFNESS = 18
	local TP_YAW_DAMPING = 8

	local function setupTpTool(tool)
		local ghost
		local clickConn
		local heartbeatConn
		local dashTween
		local lastHitPos
		local leanAngle = 0
		local leanVel = 0
		local leanAxis = Vector3.new(1, 0, 0)
		local facingYaw = 0
		local facingYawVel = 0
		local cachedStandOffset
		local cachedChar

		local function destroyGhost()
			if heartbeatConn then
				heartbeatConn:Disconnect()
				heartbeatConn = nil
			end
			if ghost then
				pcall(function() ghost:Destroy() end)
				ghost = nil
			end
		end

		-- Cloning the character right as its body is mid-rebuild (eg. right
		-- after equipping, or while an avatar change is still replicating in)
		-- can catch it with most limbs missing - a couple of retries a beat
		-- apart almost always lands on a complete rig instead.
		local function characterPartCount(char)
			local n = 0
			for _, d in ipairs(char:GetChildren()) do
				if d:IsA("BasePart") then n += 1 end
			end
			return n
		end

		local function makeGhost()
			local char = player.Character
			if not char then return end
			for attempt = 1, 4 do
				if characterPartCount(char) >= 10 then break end
				task.wait(0.15)
			end
			local ok, clone = pcall(function() return char:Clone() end)
			if not ok or not clone then return end
			stripForPlushie(clone)
			stripTags(clone)
			for _, d in ipairs(clone:GetDescendants()) do
				if d:IsA("BasePart") then
					d.Anchored = true
					-- A part that was already basically invisible (eg. the
					-- HumanoidRootPart, at Transparency 1) is a rig helper, not
					-- body - bumping it toward 0.55-0.9 used to make it show up
					-- as a faint floating cube. Leave anything that see-through alone.
					if d.Transparency < 0.95 then
						d.Transparency = math.clamp(d.Transparency + 0.55, 0.55, 0.9)
					end
				end
			end
			clone.Name = "TPGhost"
			clone.Parent = workspace
			ghost = clone
			lastHitPos = nil
			leanAngle = 0
			leanVel = 0
			local hrp = char:FindFirstChild("HumanoidRootPart")
			local look = hrp and hrp.CFrame.LookVector or Vector3.new(0, 0, -1)
			facingYaw = math.atan2(-look.X, -look.Z)
			facingYawVel = 0
		end

		local function unanchorNow()
			local char = player.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			if hrp and hrp.Anchored then
				hrp.Anchored = false
			end
		end

		-- mouse.Hit always returns a CFrame even over open sky (it just lands
		-- on the far clip plane), so a real surface hit (mouse.Target) is
		-- required too, and a too-far hit is capped to TP_MAX_RANGE studs
		-- from the player rather than letting a horizon click fling them off.
		local function resolveTarget(mouse, hrp)
			if not mouse.Target or not mouse.Hit then return nil end
			local hitPos = mouse.Hit.Position
			local offset = hitPos - hrp.Position
			local dist = offset.Magnitude
			if dist > TP_MAX_RANGE and dist > 0 then
				hitPos = hrp.Position + offset.Unit * TP_MAX_RANGE
			end
			return hitPos
		end

		-- mouse.Hit is the ground surface itself; the root sits however far
		-- above that the character's own feet are, or it (and the ghost
		-- preview) lands embedded in the floor. HipHeight + half the root's
		-- size assumes a stock rig and was wrong for custom/scaled ones (it
		-- put the root only ~1 stud up when the real gap was ~3 studs) - the
		-- model's own bounding box gives the true gap for any rig.
		-- Expensive-ish (walks the whole model), so cached per character
		-- instead of recomputed every aiming frame - it only needs to change
		-- when the player respawns into a new character.
		local function standOffsetFor(char, hrp)
			if cachedChar == char and cachedStandOffset then
				return cachedStandOffset
			end
			local offset = 3
			local ok, cf, size = pcall(function() return char:GetBoundingBox() end)
			if ok and cf and size and size.Y > 0 then
				local raw = hrp.Position.Y - (cf.Position.Y - size.Y / 2)
				if raw == raw and raw > 0 then
					offset = math.clamp(raw, 0.1, 10)
				end
			end
			cachedChar = char
			cachedStandOffset = offset
			return offset
		end

		local function standPosFor(hitPos, standOffset)
			return hitPos + Vector3.new(0, standOffset, 0)
		end

		-- A small physics illusion: while the aim point is moving, the ghost
		-- springs toward a lean tilted away from the direction of travel (it
		-- trails behind, like a plushie on a stick); once the mouse settles
		-- the target drops back to upright and the same spring eases it
		-- straight again, instead of snapping. The target (not a one-shot
		-- kick added to velocity every frame) is what keeps this stable
		-- during a long drag instead of pinning the lean at max forever.
		local TP_LEAN_DEADZONE = 1.5 -- studs/sec; ignores camera/raycast jitter while the mouse sits still
		local TP_LEAN_GAIN = 0.01 -- radians of target lean per stud/sec of aim speed

		local function poseGhost(hitPos, hrp, standOffset, dt)
			if not ghost then return end

			local flatDelta = lastHitPos and (hitPos - lastHitPos) or Vector3.new(0, 0, 0)
			flatDelta = Vector3.new(flatDelta.X, 0, flatDelta.Z)
			lastHitPos = hitPos

			local speed = flatDelta.Magnitude / math.max(dt, 1 / 240)
			local moving = speed > TP_LEAN_DEADZONE
			if moving then
				leanAxis = flatDelta.Unit:Cross(Vector3.new(0, 1, 0))
			end
			local targetLean = moving and math.clamp(speed * TP_LEAN_GAIN, 0, TP_GHOST_MAX_LEAN) or 0

			local accel = (targetLean - leanAngle) * TP_LEAN_STIFFNESS - leanVel * TP_LEAN_DAMPING
			leanVel += accel * dt
			leanAngle = math.clamp(leanAngle + leanVel * dt, -TP_GHOST_MAX_LEAN, TP_GHOST_MAX_LEAN)

			local standPos = standPosFor(hitPos, standOffset)

			-- Facing needs its own spring too: snapping yaw straight from the
			-- raw per-frame delta span every tiny wobble in the aim point
			-- (camera jitter, a passing NPC breaking the ray for a frame)
			-- into a full instant flip - the exact "tez aylanish" flicker.
			-- TP_LEAN_DEADZONE already filters noise out of the lean; only a
			-- delta clearly above it is trusted enough to redirect facing too.
			if speed > TP_LEAN_DEADZONE * 2 then
				local targetYaw = math.atan2(-flatDelta.Unit.X, -flatDelta.Unit.Z)
				local diff = (targetYaw - facingYaw + math.pi) % (2 * math.pi) - math.pi
				local accelYaw = diff * TP_YAW_STIFFNESS - facingYawVel * TP_YAW_DAMPING
				facingYawVel += accelYaw * dt
				facingYaw += facingYawVel * dt
			else
				facingYawVel *= 0.8
			end

			local cf = CFrame.new(standPos) * CFrame.fromAxisAngle(leanAxis, leanAngle) * CFrame.Angles(0, facingYaw, 0)
			pcall(function() ghost:PivotTo(cf) end)
		end

		tool.Equipped:Connect(function(mouse)
			makeGhost()
			heartbeatConn = RunService.Heartbeat:Connect(function(dt)
				local char = player.Character
				local hrp = char and char:FindFirstChild("HumanoidRootPart")
				local hum = char and char:FindFirstChildOfClass("Humanoid")
				if not hrp or not hum then return end
				local hitPos = resolveTarget(mouse, hrp)
				if not hitPos then
					if ghost then ghost.Parent = nil end
					return
				end
				if ghost and ghost.Parent ~= workspace then
					ghost.Parent = workspace
				end
				poseGhost(hitPos, hrp, standOffsetFor(char, hrp), dt)
			end)
			-- Re-equipping used to add a second (third, fourth...) copy of this
			-- listener every time, since only mouseConn was ever cleaned up on
			-- Unequipped - several of them firing off one click raced each other
			-- over hrp.Anchored and could leave it stuck true.
			clickConn = mouse.Button1Down:Connect(function()
				local char = player.Character
				local hrp = char and char:FindFirstChild("HumanoidRootPart")
				local hum = char and char:FindFirstChildOfClass("Humanoid")
				if not hrp or not hum then return end
				local hitPos = resolveTarget(mouse, hrp)
				if not hitPos then
					notify("TP Tool", "Bu yerga tushib bo'lmaydi")
					return
				end
				if dashTween then
					pcall(function() dashTween:Cancel() end)
				end
				local targetPos = standPosFor(hitPos, standOffsetFor(char, hrp))
				-- Turn to face the direction actually being travelled, not
				-- whatever the player happened to be facing before the dash.
				local moveDir = targetPos - hrp.Position
				moveDir = Vector3.new(moveDir.X, 0, moveDir.Z)
				local look = moveDir.Magnitude > 0.05 and moveDir.Unit or hrp.CFrame.LookVector
				local targetCF = CFrame.new(targetPos, targetPos + Vector3.new(look.X, 0, look.Z))
				local dist = (hrp.Position - targetPos).Magnitude
				local dur = math.clamp(dist / 160, 0.05, 0.3)
				hum:ChangeState(Enum.HumanoidStateType.Physics)
				hrp.Anchored = true
				dashTween = TweenService:Create(hrp,
					TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
					{ CFrame = targetCF })
				dashTween:Play()
				dashTween.Completed:Connect(function()
					unanchorNow()
					pcall(function() hum:ChangeState(Enum.HumanoidStateType.GettingUp) end)
				end)
			end)
		end)

		tool.Unequipped:Connect(function()
			if clickConn then
				clickConn:Disconnect()
				clickConn = nil
			end
			if dashTween then
				pcall(function() dashTween:Cancel() end)
				dashTween = nil
			end
			-- Unequipping mid-dash (eg. the tool got swapped out) must never
			-- leave the player stuck anchored in place.
			unanchorNow()
			destroyGhost()
		end)
	end

	giveTpTool = function()
		local backpack = player:FindFirstChildOfClass("Backpack")
		if not backpack then
			notify("TP Tool", "Backpack topilmadi")
			return
		end
		local char = player.Character
		local old = backpack:FindFirstChild("TP Tool") or (char and char:FindFirstChild("TP Tool"))
		if old then
			pcall(function() old:Destroy() end)
		end
		local tool = Instance.new("Tool")
		tool.Name = "TP Tool"
		tool.RequiresHandle = true
		tool.CanBeDropped = false
		buildTpToolHandle(tool)
		setupTpTool(tool)
		tool.Parent = backpack
		notify("TP Tool", "Tayyor - ryukzakda")
	end
end

local TABS = {
	{ name = "Player", cards = {
		{ title = "Profile & Avatar", sub = "Nickname, bio, look", items = {
			{ "textbox", "Nickname", profileData.Nickname, "Nickname", function(v) profileData.Nickname = v end },
			{ "textbox", "Bio", profileData.Bio, "Bio", function(v) profileData.Bio = v end },
			{ "button", "Save Profile", function()
				local nameChanged = profileData.Nickname ~= (player:GetAttribute("PhoneDisplayName") or player.DisplayName or "")
				task.spawn(function()
					local ok = saveProfileRetry(profileData.Nickname, ensureBioTag(profileData.Bio))
					if ok and nameChanged then
						stats.totalNicknameChanges += 1
					end
					notify("Profile", ok and "Saqlandi" or "Saqlanmadi - birozdan keyin qayta urinib ko'ring")
				end)
			end },
			-- getAvatarTweaks() can come back nil (eg. c00lfish_check.luau failed to
			-- load for this player, so api falls back to its no-op stub) - indexing
			-- straight into that used to crash the whole menu before it ever opened.
			{ "toggle", "Headless", ((api.getAvatarTweaks and api.getAvatarTweaks()) or {}).headless or false,
				function(v) api.setHeadless(v) task.delay(0.5, refreshAvatarViewport) end },
			{ "toggle", "Korblox Leg", ((api.getAvatarTweaks and api.getAvatarTweaks()) or {}).korbloxLeg or false,
				function(v) api.setKorbloxLeg(v) task.delay(0.5, refreshAvatarViewport) end },
		} },
		{ title = "Movement & Players", sub = "Speed, fly, noclip, select", items = {
			{ "toggle", "Noclip", false, function(v) api.setNoclip(v) end },
			{ "toggle", "Fly", false, function(v) api.setFly(v) end },
			{ "keybind", "Noclip Key", api.getNoclipKey and api.getNoclipKey() or "N", function(bound)
				if bound and bound ~= "None" then api.setNoclipKey(bound) end
			end },
			{ "keybind", "Fly Key", api.getFlyKey and api.getFlyKey() or "F", function(bound)
				if bound and bound ~= "None" then api.setFlyKey(bound) end
			end },
			{ "slider", "Walk Speed", 16, 250, 16, 1, "", function(v) api.setWalkSpeed(v) end },
			{ "slider", "Fly Speed", 16, 350, 16, 1, "", function(v) api.setFlySpeed(v) end },
			{ "toggle", "Velocity Mode", false, function(v) api.setSpeedMode(v and "velocity" or "walkspeed") end },
			{ "dropdown", "Select Player", otherPlayerOptions, playerOptionList[1], function(v)
				-- api.selectPlayer toggles membership in a multi-select list; called
				-- bare a second time on the same name it would deselect them instead
				-- of keeping them picked. This dropdown means "pick exactly one", so
				-- clear the old pick first and select the new one explicitly.
				local target = playerFromOption(v)
				if target then
					api.clearSelectedPlayers()
					api.selectPlayer(target, true)
				end
			end },
			{ "button", "Clear Selection", function() api.clearSelectedPlayers() end },
			{ "button", "Copy Avatar", function()
				if copyAvatarBusy then return end
				copyAvatarBusy = true
				task.spawn(function()
					local ok = false
					for attempt = 1, 3 do
						ok = api.copyAvatar()
						if ok or attempt == 3 then break end
						task.wait(1.2)
					end
					if ok then
						stats.totalAvatarsCopied += 1
						task.delay(1, refreshAvatarViewport)
					end
					notify("Copy Avatar", ok and "Qo'llandi" or "Bajarilmadi - player hozir o'yinda ekanini tekshiring")
					copyAvatarBusy = false
				end)
			end },
			{ "button", "Avatar Save / Load", function() openAvatarSaveLoad() end },
			{ "button", "Carry Selected", function() api.fireCarry() end },
			{ "button", "Teleport To Selected", function() api.fireTeleportToPlayer() end },
			{ "toggleButton", "Spectate Selected", "Stop Spectate", function(wasOn)
				if wasOn then
					api.stopSpectate()
					return false
				else
					api.setSpectate()
					return true
				end
			end },
		} },
	} },
	{ name = "Tools", cards = {
		{ title = "Local Tools", sub = "Client-side only", items = {
			{ "button", "Give TP Tool", function() giveTpTool() end },
		} },
	} },
	{ name = "House", cards = {
		{ title = "Plot", sub = "Claim and travel", items = {
			{ "dropdown", "House Type", { "House1", "House2", "VIPHouse" }, "House1", function(v) api.setHouseType(v) end },
			{ "button", "Browse Plots", function() startPlotBrowser() end },
			{ "button", "Teleport Home", function() api.teleportToHouse() end },
		} },
		{ title = "Door & Access", sub = "", items = {
			{ "button", "Toggle Door", function()
				task.spawn(function()
					api.toggleDoor()
					task.wait(0.4)
					-- Obdurate's own door-state check (doorOpen()) reads a native
					-- HouseControlGui that only exists while the player has that
					-- menu open, so it was always false and the real toggle gave
					-- no usable feedback - read the door's own ProximityPrompt
					-- instead, which flips its ActionText once the server
					-- actually changes state.
					local action
					for _, model in ipairs(workspace:GetChildren()) do
						if model:IsA("Model") then
							local anchor = model:FindFirstChild("DoorPromptAnchor")
							local prompt = anchor and anchor:FindFirstChild("FrontDoorPrompt")
							if prompt then
								action = prompt.ActionText
								break
							end
						end
					end
					if action == "Close door" then
						notify("Door", "Eshik ochildi")
					elseif action == "Open door" then
						notify("Door", "Eshik yopildi")
					else
						notify("Door", "Almashtirildi")
					end
				end)
			end },
			{ "dangerButton", "Remove House", function()
				-- api.removeHouseAsk() shows Obdurate's own confirm dialog, which is
				-- parented to its main window - permanently hidden here, since this
				-- hub keeps that window off and shows its own UI instead. Worse, once
				-- shown it leaves Obdurate's modalOpen flag stuck true, silently
				-- breaking every later confirm too. Confirm here instead and call the
				-- underlying action (api.removeHouse) directly.
				if removeHouseArmed then
					removeHouseArmed = false
					task.spawn(function()
						local ok = api.removeHouse()
						notify("Remove House", ok and "House removed" or "Failed - see log")
					end)
				else
					removeHouseArmed = true
					notify("Remove House", "Tap again within 3s to confirm")
					task.delay(3, function() removeHouseArmed = false end)
				end
			end },
		} },
	} },
	{ name = "Cars", cards = {
		{ title = "Garage", sub = "Spawn and despawn", items = {
			{ "toggleButton", "Spawn Spark (Free)", "Despawn Car", function(wasOn)
				if wasOn then
					api.despawnCar()
					return false
				else
					stats.totalCarSpawns += 1
					api.spawnCar("Metro")
					if controls["Spawn Malibu (VIP)"] then controls["Spawn Malibu (VIP)"].api.Set(false) end
					return true
				end
			end },
			{ "toggleButton", "Spawn Malibu (VIP)", "Despawn Car", function(wasOn)
				if wasOn then
					api.despawnCar()
					return false
				else
					stats.totalCarSpawns += 1
					api.spawnCar("Crest")
					if controls["Spawn Spark (Free)"] then controls["Spawn Spark (Free)"].api.Set(false) end
					return true
				end
			end },
		} },
		{ title = "Tuning", sub = "Multipliers (1x = stock)", items = {
			{ "toggle", "Speed Boost", false, function(v) api.setSpeedBoost(v) end },
			{ "slider", "Top Speed x", 1, 50, 1, 0.5, "x", function(v) api.setCarTuning({ top = v }) end },
			{ "slider", "Acceleration x", 0.5, 25, 1, 0.5, "x", function(v) api.setCarTuning({ accel = v }) end },
			{ "slider", "Steering x", 0.5, 2, 1, 0.1, "x", function(v) api.setCarTuning({ steer = v }) end },
			{ "slider", "Brake x", 0.5, 10, 1, 0.5, "x", function(v) api.setCarTuning({ brake = v }) end },
			{ "slider", "Drift x", 0.25, 10, 1, 0.25, "x", function(v) api.setCarTuning({ drift = v }) end },
			{ "slider", "Grip x", 1, 25, 1, 1, "x", function(v) api.setCarTuning({ grip = v }) end },
		} },
	} },
	{ name = "Items", cards = {
		{ title = "Inventory", sub = "Backpack items", items = {
			{ "button", "Take All Items", function() api.takeAllItems() end },
		} },
		{ title = "Catalog", sub = "Pick from catalog or equip owned", items = {
			{ "dropdown", "Item", ITEM_NAMES, ITEM_NAMES[1], function(v) selectedItem = v end },
			{ "button", "Pick Item", function()
				if pickItemBusy then return end
				pickItemBusy = true
				task.spawn(function()
					api.pickItem(selectedItem)
					task.wait(0.3)
					pickItemBusy = false
				end)
			end },
			{ "button", "Equip Item", function()
				if pickItemBusy then return end
				pickItemBusy = true
				task.spawn(function()
					api.equipTool(selectedItem)
					task.wait(0.3)
					pickItemBusy = false
				end)
			end },
		} },
	} },
	{ name = "Settings", cards = {
		{ title = "Appearance", sub = "This menu's look", items = {
			{ "dropdown", "Theme", { "Frost", "Midnight", "Candy Cane", "Pine", "Sunset", "Snow Day" }, "Frost", function(v) Settings.theme(v) end },
			{ "dropdown", "Style", { "Glass", "Cartoon", "Neon", "Pixel", "Candy", "Minimal" }, "Glass", function(v) Settings.style(v) end },
			{ "dropdown", "Font", { "Builder", "Fredoka", "Luckiest", "Bangers", "Arcade", "Fantasy", "Code" }, "Builder", function(v) Settings.font(v) end },
			{ "toggle", "Text outline", false, function(v) Settings.outline(v) end },
			{ "dropdown", "Tab motion", { "Light wave", "Fade", "Slide", "Drop", "Zoom" }, "Light wave", function(v) Settings.motion(v) end },
			{ "button", "Reset all", function() Settings.reset() end },
		} },
		{ title = "Hub", sub = "Toggle key, background", items = {
			{ "dropdown", "Language", { "English", "Russian", "Uzbek" },
				sl4shLang == "ru" and "Russian" or sl4shLang == "uz" and "Uzbek" or "English",
				function(v)
					sl4shData.lang = v == "Russian" and "ru" or v == "Uzbek" and "uz" or "en"
					sl4shLang = sl4shData.lang
					sl4shSaveData(sl4shData)
					if refreshLanguageTexts then
						refreshLanguageTexts()
					end
					notify("Language", "Qollandi")
				end },
			{ "keybind", "Toggle Key", "G", function(bound)
				if bound and bound ~= "None" then
					local ok, code = pcall(function() return Enum.KeyCode[bound] end)
					if ok and code then
						hubKey = code
					end
				end
			end },
			{ "textbox", "Background Image Id", "", "rbxassetid number", function(v) api.setBackgroundImage(v) end },
			{ "button", "Refresh Appearance", function() api.refreshAppearance() end },
			{ "dangerButton", "Delete Script", function()
				showConfirm(
					"Delete Script",
					"This shuts the whole script down - not just closing the menu. To use it again you will have to run the loader from scratch. Continue?",
					sl4shDeleteScript
				)
			end },
		} },
	} },
}

local function buildItem(body, item)
	local kind, label = item[1], item[2]
	local api, default, callback
	if kind == "toggle" then
		default, callback = item[3], item[4]
		api = C.Toggle(body, label, item[3], item[4])
	elseif kind == "slider" then
		default, callback = item[5], item[8]
		api = C.Slider(body, label, item[3], item[4], item[5], item[6], item[7], item[8])
	elseif kind == "dropdown" then
		default, callback = item[4], item[5]
		-- item[3] may be a function instead of a fixed list, for options (like the
		-- player roster) that need to be read fresh the moment this card is first
		-- opened, not frozen at hub boot.
		local opts = type(item[3]) == "function" and item[3]() or item[3]
		api = C.Dropdown(body, label, opts, item[4], item[5])
	elseif kind == "keybind" then
		C.Keybind(body, label, item[3] or "None", item[4])
	elseif kind == "textbox" then
		C.Textbox(body, label, item[3], item[4], item[5])
	elseif kind == "button" then
		C.Button(body, label, function()
			sl4shCountCommand(label)
			notify(label, "Done")
			if item[3] then
				item[3]()
			end
		end)
	elseif kind == "toggleButton" then
		local onText, onActivate = item[3], item[4]
		callback = onActivate
		api = C.ToggleButton(body, label, onText, function(wasOn)
			sl4shCountCommand(wasOn and onText or label)
			local newState = onActivate(wasOn)
			notify(newState and onText or label, "Done")
			return newState
		end)
	elseif kind == "dangerButton" then
		local row = newRow(body, label, 42)
		local btn = make("TextButton", {
			Name = (label:gsub(" ", "")), Text = "", Font = T.FontBold, TextSize = 14, AutoButtonColor = false,
			BorderSizePixel = 0, Size = UDim2.new(1, 0, 1, 0),
		}, row)
		local lbl = glassButton(btn, T.Danger, T.DangerBand, 0.9, R_BOX)
		lbl.Text = label
		lbl.TextColor3 = Color3.new(1, 1, 1)
		juice(btn, 0.96)
		btn.Activated:Connect(function()
			if item[3] then
				item[3]()
			end
		end)
	end
	if callback then
		controls[label] = { api = api, kind = kind, default = default, callback = callback }
	end
end

--==================== PERSISTENT BOXES ====================
-- A box keeps its head and frame. Each tab's options live in their own body inside it, built once.
local function makeBody(card)
	-- The frame clips whatever leaves the box (a ScrollingFrame clips CanvasGroup children; plain frames do not).
	local frame = make("Frame", {
		Name = "Body", BackgroundTransparency = 1, BorderSizePixel = 0, ClipsDescendants = true,
		Position = UDim2.fromOffset(0, HEAD_H), Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y, Visible = false,
	}, card)
	-- The group fades its edges to nothing (gradient transparency); it is the object that moves.
	local body = make("CanvasGroup", {
		Name = "Group", BackgroundTransparency = 1, BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
	}, frame)
	make("UIPadding", {
		PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 14),
		PaddingLeft = UDim.new(0, 16), PaddingRight = UDim.new(0, 0),
	}, body)
	make("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }, body)
	-- Left and right edges fade to nothing; the centre stays visible.
	make("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.04, 0),
			NumberSequenceKeypoint.new(0.96, 0),
			NumberSequenceKeypoint.new(1, 1),
		}),
	}, body)
	return body
end

local function rowsOf(body)
	local list = {}
	for _, ch in ipairs(body:GetChildren()) do
		if ch:IsA("CanvasGroup") then
			table.insert(list, ch)
		end
	end
	return list
end

local slots = {}
local function newSlot(parent, order)
	local card = make("Frame", {
		Name = "Card", BackgroundColor3 = WHITE, BorderSizePixel = 0, ClipsDescendants = true,
		Size = UDim2.new(1, 0, 0, HEAD_H), LayoutOrder = order,
	}, parent)
	corner(card, R_BOX)
	stroke(card)
	layer(card, T.Card, T.CardBand, 0.4)
	addGlare(card, 0.012)
	local head = make("Frame", {
		Name = "Head", BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, HEAD_H),
	}, card)
	local title = make("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 12), Size = UDim2.new(1, -90, 0, 20),
		Font = T.FontBold, TextSize = 15, TextColor3 = T.Text, TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, head)
	local sub = make("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 32), Size = UDim2.new(1, -90, 0, 16),
		Font = T.Font, TextSize = 12, TextColor3 = T.Muted, TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, head)
	-- The beam lives in its own CanvasGroup, because a rotated object is only clipped by one.
	local beam = make("CanvasGroup", {
		Name = "Beam", BackgroundTransparency = 1, BorderSizePixel = 0, Active = false, Visible = false, ZIndex = 5,
		Position = UDim2.fromOffset(0, HEAD_H), Size = UDim2.new(1, 0, 1, -HEAD_H),
	}, card)
	-- The beam melts away at the top and bottom of the box.
	make("UIGradient", {
		Rotation = 90,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.25, 0),
			NumberSequenceKeypoint.new(0.75, 0),
			NumberSequenceKeypoint.new(1, 1),
		}),
	}, beam)
	local ray = make("Frame", {
		Name = "Ray", BackgroundColor3 = T.Glow, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Active = false,
	}, beam)
	make("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.35, 0.86),
			NumberSequenceKeypoint.new(0.48, 0.55),
			NumberSequenceKeypoint.new(0.5, 0.3),
			NumberSequenceKeypoint.new(0.52, 0.55),
			NumberSequenceKeypoint.new(0.65, 0.86),
			NumberSequenceKeypoint.new(1, 1),
		}),
	}, ray)

	local slot = { card = card, title = title, sub = sub, views = {}, active = nil, trans = nil, pending = nil, headToken = 0, cardH = HEAD_H, beam = beam, ray = ray }
	slot.master = Switch(head, true, function(v)
		local view = slot.active
		if view then
			view.masterOn = v
			for _, r in ipairs(view.rows) do
				tween(r.outer, { GroupTransparency = v and 0 or 0.6 }, M.Enter)
			end
			notify(view.data.title, v and "Turned on" or "Turned off")
		end
	end, UDim2.new(1, -16, 0, 24))
	return slot
end

-- Builds a tab's options for a box the first time they are needed.
local function getView(slot, data)
	local view = slot.views[data]
	if view then
		return view
	end
	local body = makeBody(slot.card)
	view = { data = data, body = body, frame = body.Parent, rows = {}, masterOn = true }
	for _, it in ipairs(data.items) do
		buildItem(body, it)
	end
	for _, outer in ipairs(rowsOf(body)) do
		local inner = outer:FindFirstChild("Inner")
		table.insert(view.rows, {
			outer = outer, inner = inner, fx = rowFx[outer] or {}, awake = true,
			mask = make("UIGradient", { Name = "Mask", Enabled = false }, inner),
		})
	end
	slot.views[data] = view
	return view
end

local function setHead(slot, view)
	slot.headToken += 1
	local token = slot.headToken
	tween(slot.title, { TextTransparency = 1 }, 0.12)
	tween(slot.sub, { TextTransparency = 1 }, 0.12)
	task.delay(0.13, function()
		if slot.headToken ~= token then
			return
		end
		slot.title.Text = L(view.data.title)
		slot.sub.Text = L(view.data.sub or "")
		slot.master.Track.Visible = view.data.master == true
		slot.master.Set(view.masterOn, true)
		tween(slot.title, { TextTransparency = 0 }, 0.25)
		tween(slot.sub, { TextTransparency = 0 }, 0.25)
	end)
end

-- Transparency ramp from a (at x0) to b (at x1), flat outside; x0 < x1, both may lie outside 0..1.
local function ramp(x0, x1, a, b)
	local function f(x)
		return a + (b - a) * math.clamp((x - x0) / (x1 - x0), 0, 1)
	end
	local keys = { NumberSequenceKeypoint.new(0, f(0)) }
	for _, x in ipairs({ x0, x1 }) do
		if x > 0.002 and x < 0.998 then
			table.insert(keys, NumberSequenceKeypoint.new(x, f(x)))
		end
	end
	table.insert(keys, NumberSequenceKeypoint.new(1, f(1)))
	return NumberSequence.new(keys)
end

-- The beam is slanted: lower rows are reached later. Old options show only ahead of it and new
-- ones only behind it, so the two are never seen on top of each other.
local SLANT, SOFT = 0.4, 0.16
local function applyAlt(slot, k, kind)
	local tr = slot.trans
	local function place(row, hidden, sign, zoom)
		row.mask.Transparency = NumberSequence.new(0)
		row.inner.GroupTransparency = hidden
		local x, y = 0, 0
		if kind == "Slide" then
			x = sign * 70 * hidden
		elseif kind == "Drop" then
			y = sign * 26 * hidden
		end
		row.inner.Position = UDim2.new(0, x, 0, y)
		local s = row.inner:FindFirstChild("Zoom") or make("UIScale", { Name = "Zoom" }, row.inner)
		s.Scale = zoom
	end
	-- The old options leave in the first 40 percent; the new ones arrive after, so they never overlap.
	for i, row in ipairs(tr.out and tr.out.rows or {}) do
		local p = math.clamp(k / 0.4 * 1.3 - (i - 1) * 0.06, 0, 1)
		place(row, p, -1, kind == "Zoom" and 1 - 0.15 * p or 1)
	end
	for i, row in ipairs(tr.view.rows) do
		local p = math.clamp((k - 0.4) / 0.6 * 1.5 - (i - 1) * 0.07, 0, 1)
		if not row.awake and p > 0.3 then
			row.awake = true
			if row.fx.wake then
				row.fx.wake()
			end
		end
		local back = 1 + 2.7 * (p - 1) ^ 3 + 1.7 * (p - 1) ^ 2
		place(row, 1 - p, 1, kind == "Zoom" and 0.7 + 0.3 * back or 1)
		if kind == "Drop" then
			row.inner.Position = UDim2.new(0, 0, 0, -30 * (1 - back))
		end
	end
	slot.beam.Visible = false
end

local function applyWave(slot, k)
	local tr = slot.trans
	if Settings.anim ~= "Light wave" then
		applyAlt(slot, k, Settings.anim)
		return
	end
	local head = k * (1 + SLANT + 2 * SOFT) - SOFT
	local function edge(view, row)
		local y = row.outer.AbsolutePosition.Y - view.body.AbsolutePosition.Y + row.outer.AbsoluteSize.Y / 2
		return head - SLANT * math.clamp(y / tr.h, 0, 1)
	end
	for _, row in ipairs(tr.view.rows) do
		local e = edge(tr.view, row)
		row.mask.Transparency = ramp(e - SOFT, e, 0, 1)
		if not row.awake and e > 0.45 then
			row.awake = true
			if row.fx.wake then
				row.fx.wake()
			end
		end
	end
	if tr.out then
		for _, row in ipairs(tr.out.rows) do
			local e = edge(tr.out, row)
			row.mask.Transparency = ramp(e, e + SOFT, 1, 0)
		end
	end

	local w = slot.card.AbsoluteSize.X
	local run = (w - 32) * SLANT
	slot.ray.Rotation = math.deg(math.atan(run / tr.h))
	slot.ray.Size = UDim2.fromOffset(90, math.sqrt(run * run + tr.h * tr.h) + 160)
	slot.ray.Position = UDim2.fromOffset(16 + (w - 32) * (head - SLANT / 2), tr.h / 2)
	slot.beam.GroupTransparency = 1 - math.clamp(math.sin(math.pi * k) * 2.5, 0, 1)
end

local function setMasks(view, on)
	for _, row in ipairs(view.rows) do
		row.mask.Enabled = on
	end
end

local function showSlot(slot, data)
	-- A switch in progress finishes first (sped up); only the latest request is kept.
	if slot.trans then
		slot.pending = data
		return
	end
	local view = getView(slot, data)
	local out = slot.active
	if view == out then
		return
	end
	slot.active = view
	setHead(slot, view)
	for _, row in ipairs(view.rows) do
		row.outer.GroupTransparency = (data.master and not view.masterOn) and 0.6 or 0
		row.inner.GroupTransparency = 0
		row.inner.Position = UDim2.new(0, 0, 0, 0)
		if row.fx.sleep then
			row.fx.sleep()
		end
		row.awake = false
	end
	slot.trans = { view = view, out = out, t = 0, wait = 0, h = 1, outH = out and out.body.AbsoluteSize.Y or 0 }
	applyWave(slot, 0)
	setMasks(view, true)
	if out then
		setMasks(out, true)
	end
	view.frame.Visible = true
	slot.beam.Visible = not REDUCED and Settings.anim == "Light wave"
end

local function stepSlot(slot, dt)
	local tr = slot.trans
	local want = slot.active and slot.active.body.AbsoluteSize.Y or 0
	if tr then
		-- New options need a frame or two for their first layout.
		if want < 20 and tr.wait < 10 then
			tr.wait += 1
			return
		end
		tr.h = math.max(tr.outH, want, 1)
		tr.t = math.min(tr.t + math.min(dt, 1 / 30) / WAVE * (slot.pending and 2.2 or 1), 1)
		if REDUCED then
			tr.t = 1
		end
		local k = 0.5 - 0.5 * math.cos(math.pi * tr.t)
		applyWave(slot, k)
		want = tr.outH + (want - tr.outH) * k
		if tr.t >= 1 then
			for _, row in ipairs(tr.view.rows) do
				row.inner.GroupTransparency = 0
				row.inner.Position = UDim2.new(0, 0, 0, 0)
				local s = row.inner:FindFirstChild("Zoom")
				if s then
					s.Scale = 1
				end
			end
			setMasks(tr.view, false)
			if tr.out then
				setMasks(tr.out, false)
				tr.out.frame.Visible = false
			end
			slot.beam.Visible = false
			slot.trans = nil
			local nextData = slot.pending
			slot.pending = nil
			if nextData then
				showSlot(slot, nextData)
			end
		end
	end
	slot.cardH += (HEAD_H + want - slot.cardH) * math.clamp(dt * (tr and 16 or 9), 0, 1)
	slot.card.Size = UDim2.new(1, 0, 0, slot.cardH)
end

--==================== TABS ====================
local current = 0
local navItems, navDots = {}, {}

local function selectTab(i)
	if i == current or not TABS[i] then
		return
	end
	current = i
	for idx, item in ipairs(navItems) do
		local active = idx == i
		tween(item, {
			BackgroundTransparency = active and 0 or 1,
			TextColor3 = active and T.Text or T.Sub,
		})
		tween(navDots[idx], { BackgroundTransparency = active and 0 or 1 })
	end
	pillText.Text = L(TABS[i].name)
	for si, slot in ipairs(slots) do
		local data = TABS[i].cards[si]
		slot.card.Visible = data ~= nil
		if data then
			showSlot(slot, data)
		end
	end
end

-- Repaints every label that depends on the chosen language, without needing a
-- tab switch or a full rejoin to pick up the new one.
function refreshLanguageTexts()
	for i, item in ipairs(navItems) do
		if TABS[i] then
			item.Text = L(TABS[i].name)
		end
	end
	if current > 0 and TABS[current] then
		pillText.Text = L(TABS[current].name)
		for si, slot in ipairs(slots) do
			local data = TABS[current].cards[si]
			if data and slot.card.Visible then
				slot.title.Text = L(data.title)
				slot.sub.Text = L(data.sub or "")
			end
		end
	end
end

for i, tab in ipairs(TABS) do
	local item = make("TextButton", {
		Name = "Tab" .. i, Text = L(tab.name), Font = T.FontBold, TextSize = 14, AutoButtonColor = false,
		BackgroundColor3 = T.Hover, BackgroundTransparency = 1, BorderSizePixel = 0,
		TextColor3 = T.Sub, TextXAlignment = Enum.TextXAlignment.Left,
		Size = UDim2.new(1, 0, 0, 38), LayoutOrder = i,
	}, navScroll)
	make("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) }, item)
	corner(item, R_SMALL)
	local dot = make("Frame", {
		BackgroundColor3 = T.Accent, BackgroundTransparency = 1, BorderSizePixel = 0,
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(6, 6),
	}, item)
	corner(dot, R_FULL)
	juice(item, 0.97)
	item.MouseEnter:Connect(function()
		if navItems[current] ~= item then
			tween(item, { BackgroundTransparency = 0.5, TextColor3 = T.Text })
		end
	end)
	item.MouseLeave:Connect(function()
		if navItems[current] ~= item then
			tween(item, { BackgroundTransparency = 1, TextColor3 = T.Sub })
		end
	end)
	navItems[i] = item
	navDots[i] = dot
	item.Activated:Connect(function() selectTab(i) end)
end

-- Two persistent boxes: the first column and the second.
slots[1] = newSlot(colL, 1)
slots[2] = newSlot(colR, 2)
slots[1].card.Parent = colL
slots[2].card.Parent = colR

--==================== RESPONSIVE LAYOUT ====================
local function applyLayout()
	-- Judge the layout by the unscaled hub width, so open/close scaling never switches it.
	local w = window.AbsoluteSize.X / math.max(windowScale.Scale, 0.01)
	if w <= 0 then
		return
	end
	local wide = w >= 600

	sidebar.Position = wide and UDim2.fromOffset(8, 62) or UDim2.fromOffset(0, 54)
	sidebar.Size = wide and UDim2.new(0, 162, 1, -70) or UDim2.new(1, 0, 0, 46)
	sideCorner.CornerRadius = wide and R_BOX or UDim.new(0, 0)
	content.Position = wide and UDim2.fromOffset(170, 54) or UDim2.fromOffset(0, 100)
	content.Size = wide and UDim2.new(1, -170, 1, -54) or UDim2.new(1, 0, 1, -100)
	navScroll.Size = wide and UDim2.new(1, 0, 1, -66) or UDim2.new(1, 0, 1, 0)
	navScroll.AutomaticCanvasSize = wide and Enum.AutomaticSize.Y or Enum.AutomaticSize.X
	navList.FillDirection = wide and Enum.FillDirection.Vertical or Enum.FillDirection.Horizontal
	navPad.PaddingTop = UDim.new(0, wide and 10 or 6)
	profile.Visible = wide
	titleLbl.Visible = wide

	for idx, item in ipairs(navItems) do
		item.Size = wide and UDim2.new(1, 0, 0, 38) or UDim2.new(0, 100, 0, 30)
		item.TextXAlignment = wide and Enum.TextXAlignment.Left or Enum.TextXAlignment.Center
		navDots[idx].Visible = wide
	end

	pageLayout.FillDirection = wide and Enum.FillDirection.Horizontal or Enum.FillDirection.Vertical
	colR.Visible = wide
	colL.Size = wide and UDim2.new(0.5, -5, 0, 0) or UDim2.new(1, 0, 0, 0)
	colR.Size = wide and UDim2.new(0.5, -5, 0, 0) or UDim2.new(1, 0, 0, 0)
	slots[2].card.Parent = wide and colR or colL
end

--==================== OPEN / CLOSE ====================
local isOpen = false
local loaded = false
local openBtn
local animToken = 0

local function activeRows()
	local list = {}
	for _, slot in ipairs(slots) do
		if slot.active then
			for _, row in ipairs(slot.active.rows) do
				table.insert(list, row.outer)
			end
		end
	end
	return list
end

-- Winter open and close, under half a second each. Open: the hub drops in, a sheet of frost melts off it,
-- snow puffs from the roof and the bulbs light up in turn. Close is the reverse, quicker.
local Fx = { t0 = 0, dir = 1 }
local home, openedAt = nil, 0

local veil = make("Frame", {
	Name = "FrostVeil", BackgroundColor3 = Color3.fromRGB(214, 236, 255), BackgroundTransparency = 1,
	BorderSizePixel = 0, Active = false, Size = UDim2.fromScale(1, 1), ZIndex = 35,
}, window)
corner(veil, R_HUB)
local veilShade = make("UIGradient", {
	Rotation = 90,
	Transparency = NumberSequence.new(0, 0.55),
}, veil)

local function lower(p, y)
	return UDim2.new(p.X.Scale, p.X.Offset, p.Y.Scale, p.Y.Offset + y)
end

local function closeAnimation()
	animToken += 1
	local token = animToken
	-- Remember where the user left the hub, unless it is still on its way in.
	if os.clock() - openedAt > 0.45 then
		home = window.Position
	end
	Fx.t0, Fx.dir = os.clock(), -1
	glareHost.Visible = false
	veil.BackgroundTransparency = 1
	tween(veil, { BackgroundTransparency = 0.45 }, 0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	tween(window, { Position = lower(home, 34), GroupTransparency = 1 }, 0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	tween(windowScale, { Scale = 0.9 }, 0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	tween(atmosphere, { BackgroundTransparency = 1 }, 0.3)
	tween(blur, { Size = 0 }, 0.3)
	if Fx.puff then
		Fx.puff(14)
	end
	task.delay(0.31, function()
		if token == animToken and not isOpen then
			backdrop.Enabled = false
			window.Visible = false
			window.Position = home
		end
	end)
end

function setOpen(v)
	if v == isOpen or not loaded then
		return
	end
	isOpen = v
	openBtn.Visible = not v
	if v then
		animToken += 1
		-- Reopening during a close starts from where it is meant to rest, not from where it got to.
		if window.Visible and home then
			window.Position = home
		end
		home = window.Position
		openedAt = os.clock()
		for _, row in ipairs(activeRows()) do
			local inner = row:FindFirstChild("Inner")
			if inner then
				inner.GroupTransparency = 0
				inner.Position = UDim2.new(0, 0, 0, 0)
			end
		end
		Fx.t0, Fx.dir = os.clock(), 1
		glareHost.Visible = true
		backdrop.Enabled = true
		window.Visible = true
		window.Position = REDUCED and home or lower(home, -44)
		windowScale.Scale = 0.93
		window.GroupTransparency = 1
		atmosphere.BackgroundTransparency = 1
		veil.BackgroundTransparency = 0.25
		tween(window, { Position = home, GroupTransparency = 0 }, 0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		tween(windowScale, { Scale = 1 }, 0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		tween(veil, { BackgroundTransparency = 1 }, 0.45, Enum.EasingStyle.Sine, Enum.EasingDirection.In)
		tween(atmosphere, { BackgroundTransparency = 0.35 }, 0.25)
		tween(blur, { Size = 16 }, 0.3)
		if Fx.puff then
			task.delay(0.22, function()
				if isOpen then
					Fx.puff(26)
				end
			end)
		end
		if current == 0 then
			selectTab(1)
		end
	else
		closeAnimation()
	end
end

local function makeDraggable(handle, target, opts)
	opts = opts or {}
	local dragging, dragStart, startPos, moved = false, nil, nil, 0
	local function isPress(i)
		return i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch
	end
	local function isMove(i)
		return i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch
	end
	handle.InputBegan:Connect(function(input)
		if isPress(input) then
			dragging = true
			dragStart = input.Position
			startPos = target.Position
			moved = 0
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if not dragging or not isMove(input) then
			return
		end
		local delta = input.Position - dragStart
		moved = math.max(moved, delta.Magnitude)
		if opts.clamp then
			local a = target.AnchorPoint
			local sz = target.AbsoluteSize
			local vp = workspace.CurrentCamera.ViewportSize
			local tlX = startPos.X.Offset - a.X * sz.X + delta.X
			local tlY = startPos.Y.Offset - a.Y * sz.Y + delta.Y
			tlX = math.clamp(tlX, 0, vp.X - sz.X)
			tlY = math.clamp(tlY, 0, vp.Y - sz.Y)
			target.Position = UDim2.fromOffset(tlX + a.X * sz.X, tlY + a.Y * sz.Y)
		else
			target.Position = UDim2.new(
				startPos.X.Scale, startPos.X.Offset + delta.X,
				startPos.Y.Scale, startPos.Y.Offset + delta.Y)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if dragging and isPress(input) then
			dragging = false
			if moved < 6 and opts.onClick then
				opts.onClick()
			end
		end
	end)
end

makeDraggable(header, window, {})

openBtn = make("TextButton", {
	Name = "OpenButton", Text = "", AutoButtonColor = false, BorderSizePixel = 0,
	AnchorPoint = Vector2.new(0.5, 0),
	Size = UDim2.fromOffset(120, 36), Position = UDim2.new(0.5, 0, 0, 14),
	ZIndex = 10,
}, screenGui)
corner(openBtn, R_BOX)
stroke(openBtn)
layer(openBtn, T.Card, T.CardBand, 0.6)
juice(openBtn, 0.94)
make("TextLabel", {
	BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -34, 1, 0),
	Text = "Menu", Font = T.FontBold, TextSize = 14, TextColor3 = T.Text,
	TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 11,
}, openBtn)
local openDot = make("Frame", {
	BackgroundColor3 = T.Accent, BorderSizePixel = 0, Position = UDim2.new(1, -18, 0.5, -3),
	Size = UDim2.fromOffset(6, 6), ZIndex = 11,
}, openBtn)
corner(openDot, R_FULL)
makeDraggable(openBtn, openBtn, {
	clamp = true,
	onClick = function() setOpen(not isOpen) end,
})

local function onClose() setOpen(false) end
closeBtn.Activated:Connect(onClose)
dimmer.Activated:Connect(onClose)
gear.Activated:Connect(function() selectTab(6) end)
profBtn.Activated:Connect(openProfileModal)

UserInputService.InputBegan:Connect(function(input, gp)
	if gp then
		return
	end
	if input.KeyCode == hubKey then
		setOpen(not isOpen)
	elseif input.KeyCode == Enum.KeyCode.ButtonB and isOpen then
		setOpen(false)
	end
end)

window:GetPropertyChangedSignal("AbsoluteSize"):Connect(applyLayout)
task.defer(applyLayout)

--==================== LIVING LAYER (every frame while open) ====================
local GuiSvc = game:GetService("GuiService")
local mouseN = Vector2.new(0, 0)

-- Hidden drifting lights: large, faint, slow, behind the boxes. The panels are slightly
-- see-through, so the lights are sensed moving under the glass rather than seen.
local DRIFT_RINGS = 24
local drifters = {
	{ color = Color3.fromRGB(80, 170, 240), size = 340, x = 0.30, y = 0.70, ax = 0.24, ay = 0.24, sx = 0.23, sy = 0.31, ph = 0.0 },
	{ color = Color3.fromRGB(84, 120, 226), size = 300, x = 0.74, y = 0.62, ax = 0.20, ay = 0.28, sx = 0.29, sy = 0.19, ph = 2.1 },
	{ color = Color3.fromRGB(110, 220, 220), size = 260, x = 0.55, y = 0.40, ax = 0.34, ay = 0.26, sx = 0.17, sy = 0.27, ph = 4.2 },
}
for _, d in ipairs(drifters) do
	d.frame = make("Frame", {
		Name = "Drift", AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, BorderSizePixel = 0,
		Active = false, ZIndex = 0, Size = UDim2.fromOffset(d.size, d.size), Position = UDim2.fromScale(d.x, d.y),
	}, window)
	for k = 1, DRIFT_RINGS do
		corner(make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(k / DRIFT_RINGS, k / DRIFT_RINGS), BackgroundColor3 = d.color,
			BackgroundTransparency = 0.986, BorderSizePixel = 0, Active = false, ZIndex = 0,
		}, d.frame), R_FULL)
	end
end
sidebar.BackgroundTransparency = 0.3
for _, slot in ipairs(slots) do
	slot.card.BackgroundTransparency = 0.3
end
local spotPos = Vector2.new(0, 0)
local spotAlpha = 0
local spotReady = false

RunService.RenderStepped:Connect(function(dt)
	if not isOpen then
		return
	end
	-- GetMouseLocation includes the top bar inset, AbsolutePosition does not.
	local m = UserInputService:GetMouseLocation() - GuiSvc:GetGuiInset()
	local wa, ws = window.AbsolutePosition, window.AbsoluteSize
	if ws.X <= 0 then
		return
	end

	-- Light direction follows the real cursor, relative to the hub centre.
	local cx, cy = wa.X + ws.X / 2, wa.Y + ws.Y / 2
	local target = Vector2.new(
		math.clamp((m.X - cx) / (ws.X / 2), -1, 1),
		math.clamp((m.Y - cy) / (ws.Y / 2), -1, 1))
	mouseN = mouseN:Lerp(target, math.clamp(dt * 5, 0, 1))
	for _, g in ipairs(glasses) do
		if g.axis == "X" then
			g.grad.Offset = Vector2.new(mouseN.X * g.depth * 0.6, 0)
		else
			g.grad.Offset = Vector2.new(0, mouseN.Y * g.depth * 0.6)
		end
	end

	-- Glare: a smaller soft light, shown only in the layer under the cursor.
	for _, g in ipairs(glareTargets) do
		local o = g.obj
		local ap, as = o.AbsolutePosition, o.AbsoluteSize
		local shown = as.X > 0 and as.Y > 0 and isShown(o)
		-- Hysteresis: once shown, the edge keeps the glare a few px further out, so it does not flicker at the border.
		local pad = g.alpha > 0.5 and 8 or 0
		local inside = shown and m.X >= ap.X - pad and m.X <= ap.X + as.X + pad and m.Y >= ap.Y - pad and m.Y <= ap.Y + as.Y + pad
		g.alpha = g.alpha + ((inside and 1 or 0) - g.alpha) * math.clamp(dt * 8, 0, 1)
		if g.alpha < 0.01 then
			g.pos = nil
			g.clip.Visible = false
		else
			g.clip.Visible = true
			local hp = glareHost.AbsolutePosition
			g.clip.Position = UDim2.fromOffset(ap.X - hp.X, ap.Y - hp.Y)
			g.clip.Size = UDim2.fromOffset(as.X, as.Y)
			-- Glide the light toward the cursor instead of snapping to it.
			local lp = m - ap
			g.pos = g.pos and g.pos:Lerp(lp, math.clamp(dt * 14, 0, 1)) or lp
			lp = g.pos
			local D = math.min(math.max(as.X, as.Y) * 0.7, 170)
			for k, ring in ipairs(g.rings) do
				local sz = D * k / GLARE_RINGS
				ring.Size = UDim2.fromOffset(sz, sz)
				ring.Position = UDim2.fromOffset(lp.X, lp.Y)
				ring.BackgroundTransparency = 1 - g.strength * g.alpha
			end
		end
	end

	-- Boxes stretch smoothly to fit whatever options they hold.
	for _, slot in ipairs(slots) do
		stepSlot(slot, dt)
	end

	-- Drifting lights: each axis has its own slow period, so the path never visibly repeats.
	local clock = GuiSvc.ReducedMotionEnabled and 0 or os.clock()
	for _, d in ipairs(drifters) do
		local s = d.size * (1 + 0.12 * math.sin(clock * 0.37 + d.ph))
		d.frame.Size = UDim2.fromOffset(s, s)
		d.frame.Position = UDim2.new(
			d.x + d.ax * math.sin(clock * d.sx + d.ph), -mouseN.X * 12,
			d.y + d.ay * math.cos(clock * d.sy + d.ph), -mouseN.Y * 12)
	end

	-- Spotlight
	local mine = Vector2.new(m.X - wa.X, m.Y - wa.Y)
	if not spotReady then
		spotPos = mine
		spotReady = true
	end
	spotPos = spotPos:Lerp(mine, math.clamp(dt * 10, 0, 1))
	local dx = math.max(0, -mine.X, mine.X - ws.X)
	local dy = math.max(0, -mine.Y, mine.Y - ws.Y)
	local dist = math.sqrt(dx * dx + dy * dy)
	local aim = math.clamp(1 - dist / 240, 0, 1)
	spotAlpha = spotAlpha + (aim - spotAlpha) * math.clamp(dt * 6, 0, 1)
	local px, py = spotPos.X, spotPos.Y
	local opacity = 0.016 * spotAlpha
	for _, ring in ipairs(glowRings) do
		ring.Position = UDim2.fromOffset(px, py)
		ring.BackgroundTransparency = 1 - opacity
	end
end)


--==================== WINTER EVENT ====================
local rng = Random.new(12)
local SNOW = Color3.fromRGB(244, 250, 255)
local SNOW_SHADE = Color3.fromRGB(176, 208, 240)
local BULBS = {
	Color3.fromRGB(255, 76, 88), Color3.fromRGB(255, 198, 64), Color3.fromRGB(72, 222, 128),
	Color3.fromRGB(70, 168, 255), Color3.fromRGB(232, 112, 255),
}

local function dot(parent, pos, w, h, color, z, transparency)
	local f = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = pos, Size = UDim2.fromOffset(w, h),
		BackgroundColor3 = color, BackgroundTransparency = transparency or 0, BorderSizePixel = 0, ZIndex = z or 1,
	}, parent)
	corner(f, R_FULL)
	return f
end

-- Small drifts along the top edge of a panel. They stay clear of the rounded corners.
local function frost(parent, count, z)
	for i = 0, count do
		local a = i / count
		local taper = 0.7 + 0.3 * math.sin(math.pi * a)
		local d = rng:NextInteger(12, 20) * taper
		dot(parent, UDim2.new(0.07 + 0.86 * a, 0, 0, -1), d * 1.5, d * 0.7, SNOW, z).Name = "Frost"
	end
end

local W = { cap = true, lights = true, fall = true, show = "Auto", radius = 20 }
local PAD = 52
local decor = make("CanvasGroup", {
	Name = "Decor", AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, BorderSizePixel = 0,
	Visible = false, ZIndex = 5,
}, screenGui)
local decorScale = make("UIScale", { Scale = 1 }, decor)
local bulbs = {}
local builtW, builtH = 0, 0

local function buildDecor(w, h)
	for _, ch in ipairs(decor:GetChildren()) do
		if ch:IsA("GuiObject") then
			ch:Destroy()
		end
	end
	table.clear(bulbs)
	local r = Random.new(5)

	-- Height of the hub's top edge at x, following its rounded corners.
	local function topY(x)
		local e = math.min(x, w - x)
		local R = W.radius
		if e >= R then
			return 0
		end
		local k = R - math.max(e, 0)
		return R - math.sqrt(math.max(R * R - k * k, 0))
	end

	if W.cap then
	-- Piled snow: a bluish underside, white mounds over it, then three taller heaps.
	local x = 8
	while x < w - 8 do
		local d = r:NextInteger(15, 23)
		local y = PAD + topY(x)
		dot(decor, UDim2.fromOffset(PAD + x, y + 1), d * 1.3, d * 0.78, SNOW_SHADE, 2)
		dot(decor, UDim2.fromOffset(PAD + x, y - d * 0.2), d * 1.25, d * 0.82, SNOW, 3)
		x += d * 0.52
	end
	for _, heap in ipairs({ { 0.13, 120, 17 }, { 0.62, 90, 12 }, { 0.9, 76, 15 } }) do
		local cx, hw, hh = heap[1] * w, heap[2], heap[3]
		for k = -6, 6 do
			local a = k / 6
			local rise = hh * (1 - a * a)
			local px = cx + a * hw / 2
			local y = PAD + topY(px) - 4
			dot(decor, UDim2.fromOffset(PAD + px, y - rise / 2), 22, rise + 10, SNOW, 3)
		end
	end

	-- Icicles hanging from the drift.
	for n = 1, 20 do
		local ix = 26 + (w - 52) * (n - 1 + r:NextNumber(0, 0.8)) / 20
		local len = r:NextInteger(8, 17)
		for s = 0, 3 do
			dot(decor, UDim2.fromOffset(PAD + ix, PAD + 4 + s * len / 4), 5.5 - s * 1.35, len / 2.4, Color3.fromRGB(206, 232, 255), 3, s * 0.15)
		end
	end

	end
	if not W.lights then
		return
	end

	-- Light string around the hub, 8 px outside the rim.
	local off, rad = 8, 28
	local x0, y0, x1, y1 = PAD - off, PAD - 26, PAD + w + off, PAD + h + off
	local sx, sy = x1 - x0 - rad * 2, y1 - y0 - rad * 2
	local arc = math.pi / 2 * rad
	local total = sx * 2 + sy * 2 + arc * 4
	local function corn(cx, cy, a)
		local n = Vector2.new(math.cos(a), math.sin(a))
		return Vector2.new(cx, cy) + n * rad, n
	end
	local parts = {
		{ sx, function(u) return Vector2.new(x0 + rad + u, y0), Vector2.new(0, -1) end },
		{ arc, function(u) return corn(x1 - rad, y0 + rad, u / rad - math.pi / 2) end },
		{ sy, function(u) return Vector2.new(x1, y0 + rad + u), Vector2.new(1, 0) end },
		{ arc, function(u) return corn(x1 - rad, y1 - rad, u / rad) end },
		{ sx, function(u) return Vector2.new(x1 - rad - u, y1), Vector2.new(0, 1) end },
		{ arc, function(u) return corn(x0 + rad, y1 - rad, u / rad + math.pi / 2) end },
		{ sy, function(u) return Vector2.new(x0, y1 - rad - u), Vector2.new(-1, 0) end },
		{ arc, function(u) return corn(x0 + rad, y0 + rad, u / rad + math.pi) end },
	}
	local function at(s)
		s %= total
		for _, p in ipairs(parts) do
			if s <= p[1] then
				return p[2](s)
			end
			s -= p[1]
		end
		return parts[1][2](0)
	end
	local function wire(a, b)
		local d = b - a
		make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset((a.X + b.X) / 2, (a.Y + b.Y) / 2),
			Size = UDim2.fromOffset(d.Magnitude + 1, 2), Rotation = math.deg(math.atan2(d.Y, d.X)),
			BackgroundColor3 = Color3.fromRGB(34, 78, 64), BorderSizePixel = 0, ZIndex = 4,
		}, decor)
	end
	local count = math.floor(total / 38)
	local gap = total / count
	for i = 1, count do
		local s = (i - 1) * gap
		local p, n = at(s)
		local mid, mn = at(s + gap / 2)
		local sag = mid + mn * 4
		wire(p, sag)
		wire(sag, (at(s + gap)))
		local color = BULBS[(i - 1) % #BULBS + 1]
		local c = p + n * 6
		local glow = dot(decor, UDim2.fromOffset(c.X, c.Y), 26, 26, color, 5, 0.85)
		local halo = dot(decor, UDim2.fromOffset(c.X, c.Y), 16, 16, color, 5, 0.7)
		local bulb = dot(decor, UDim2.fromOffset(c.X, c.Y), 8, 12, color, 6)
		bulb.Rotation = math.deg(math.atan2(n.Y, n.X)) - 90
		dot(decor, UDim2.fromOffset(p.X + n.X, p.Y + n.Y), 5, 5, Color3.fromRGB(150, 160, 170), 6)
		table.insert(bulbs, { bulb = bulb, halo = halo, glow = glow, color = color, level = 1 })
	end
end

-- Falling snow: soft flakes over the whole screen, and a few faint ones behind the boxes.
local flakes = {}
local function addFlakes(parent, n, minS, maxS, transparency, z)
	for _ = 1, n do
		local s = rng:NextNumber(minS, maxS)
		table.insert(flakes, {
			frame = dot(parent, UDim2.fromScale(-1, -1), s, s, SNOW, z, transparency + rng:NextNumber(0, 0.25)),
			x = rng:NextNumber(), y = rng:NextNumber(), speed = 0.012 + s * 0.008,
			sway = rng:NextNumber(0.006, 0.022), phase = rng:NextNumber(0, 6.28),
		})
	end
end
addFlakes(atmosphere, 70, 2, 6, 0.3, 2)
addFlakes(window, 26, 2, 4, 0.5, 0)

for _, slot in ipairs(slots) do
	frost(slot.card, 18, 4)
end
frost(openBtn, 11, 12)

-- A burst of snow shaken off the roof; each flake removes itself.
function Fx.puff(count)
	if GuiService.ReducedMotionEnabled then
		return
	end
	local pos, size = window.AbsolutePosition, window.AbsoluteSize
	local origin = screenGui.AbsolutePosition
	for _ = 1, count do
		local u = rng:NextNumber()
		local s = rng:NextNumber(3, 8)
		local x, y = pos.X - origin.X + u * size.X, pos.Y - origin.Y + rng:NextNumber(-8, 6)
		local flake = dot(screenGui, UDim2.fromOffset(x, y), s, s, SNOW, 8, 0.05)
		local life = rng:NextNumber(0.4, 0.65)
		tween(flake, {
			Position = UDim2.fromOffset(x + (u - 0.5) * 120 + rng:NextNumber(-20, 20), y + rng:NextNumber(-34, 46)),
			BackgroundTransparency = 1,
		}, life, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		task.delay(life, function()
			flake:Destroy()
		end)
	end
end

local winterClock = 0
RunService.RenderStepped:Connect(function(dt)
	decor.Visible = window.Visible
	if not window.Visible then
		return
	end
	local scale = math.max(windowScale.Scale, 0.01)
	local w = math.floor(window.AbsoluteSize.X / scale + 0.5)
	local h = math.floor(window.AbsoluteSize.Y / scale + 0.5)
	if w <= 0 then
		return
	end
	if math.abs(w - builtW) > 2 or math.abs(h - builtH) > 2 then
		builtW, builtH = w, h
		buildDecor(w, h)
	end
	decor.Position = window.Position
	decor.Size = UDim2.fromOffset(w + PAD * 2, h + PAD * 2)
	decorScale.Scale = windowScale.Scale
	decor.GroupTransparency = window.GroupTransparency

	local still = GuiService.ReducedMotionEnabled
	if not still then
		winterClock += math.min(dt, 1 / 20)
	end
	local t = winterClock
	-- Three light programmes, six seconds each: twinkle, chase, alternate.
	local mode = math.floor(t / 6) % 3
	if W.show ~= "Auto" then
		mode = ({ Twinkle = 0, Chase = 1, Alternate = 2 })[W.show] or 3
	end
	for i, b in ipairs(bulbs) do
		local aim
		if still or mode == 3 then
			aim = 1
		elseif mode == 0 then
			aim = 0.62 + 0.38 * math.sin(t * 3.2 + i * 2.4)
		elseif mode == 1 then
			aim = (i - t * 9) % 6 < 2 and 1 or 0.2
		else
			aim = (i + math.floor(t * 2)) % 2 == 0 and 1 or 0.25
		end
		-- On open the bulbs light one after another; on close they go out the same way.
		local swept = math.clamp((os.clock() - Fx.t0) / (Fx.dir > 0 and 0.55 or 0.22), 0, 1) * 1.05
		local lit = (Fx.dir > 0) == (i / #bulbs <= swept)
		if not still and not lit then
			aim = 0
		end
		b.level += (aim - b.level) * math.clamp(dt * 18, 0, 1)
		local v = b.level
		b.bulb.BackgroundColor3 = b.color:Lerp(Color3.fromRGB(46, 52, 70), 1 - v):Lerp(WHITE, math.max(v - 0.7, 0))
		b.halo.BackgroundTransparency = 1 - 0.42 * v
		b.glow.BackgroundTransparency = 1 - 0.2 * v
	end

	for _, f in ipairs(flakes) do
		if not still then
			f.y += f.speed * math.min(dt, 1 / 20) * 3
			if f.y > 1.03 then
				f.y = -0.03
				f.x = rng:NextNumber()
			end
		end
		f.frame.Position = UDim2.fromScale(f.x + math.sin(t * 1.1 + f.phase) * f.sway, f.y)
	end
end)

--==================== SETTINGS ====================
do
	local BLACK = Color3.new(0, 0, 0)
	local KEYS = {}
	for k, v in pairs(T) do
		if typeof(v) == "Color3" then
			table.insert(KEYS, k)
		end
	end
	table.sort(KEYS)
	local roots = { screenGui, toastGui, backdrop }
	local function hex(c)
		return c:ToHex()
	end
	local function palette(base, surface, accent, accent2, glow, text, light)
		local function mix(a, b, x)
			return a:Lerp(b, x)
		end
		return {
			Main = mix(base, BLACK, 0.5), App = base, AppBand = mix(base, surface, 0.6), Hub = mix(base, surface, 0.45),
			Sidebar = mix(base, surface, 0.15), Card = surface, CardBand = mix(surface, text, 0.07),
			Card2 = mix(surface, text, 0.05), Card2Band = mix(surface, text, 0.13), Button = mix(surface, accent, 0.22),
			ButtonBand = mix(surface, accent, 0.36), Hover = mix(surface, accent, 0.12), Text = text,
			Sub = mix(text, surface, 0.35), Muted = mix(text, surface, 0.48), Accent = accent, Accent2 = accent2,
			Glow = glow, Border = mix(surface, text, 0.1), TrackOff = mix(surface, text, 0.2), TrackOn = mix(text, accent, 0.2),
			ToggleOff = light and mix(surface, text, 0.28) or mix(surface, base, 0.4), ToggleOn = mix(text, surface, 0.25),
			Ink = light and Color3.fromRGB(250, 251, 253) or mix(base, BLACK, 0.3), Rim = mix(text, accent, 0.3),
		}
	end
	local rgb = Color3.fromRGB
	local THEMES = {
		Frost = {},
		Midnight = palette(rgb(20, 16, 32), rgb(38, 32, 58), rgb(150, 100, 225), rgb(108, 62, 180), rgb(208, 184, 255), rgb(242, 240, 248)),
		["Candy Cane"] = palette(rgb(48, 12, 20), rgb(92, 26, 38), rgb(255, 92, 108), rgb(196, 36, 62), rgb(255, 200, 204), rgb(255, 244, 244)),
		Pine = palette(rgb(10, 34, 26), rgb(22, 60, 45), rgb(232, 184, 74), rgb(186, 134, 36), rgb(208, 255, 214), rgb(238, 250, 240)),
		Sunset = palette(rgb(42, 20, 44), rgb(78, 36, 68), rgb(255, 140, 78), rgb(226, 82, 108), rgb(255, 208, 160), rgb(255, 242, 234)),
		["Snow Day"] = palette(rgb(214, 228, 244), rgb(240, 246, 253), rgb(40, 118, 214), rgb(26, 88, 172), rgb(120, 180, 255), rgb(22, 34, 62), true),
	}
	for _, k in ipairs(KEYS) do
		THEMES.Frost[k] = T[k]
	end

	local FONTS = {
		Builder = { Enum.Font.BuilderSansMedium, Enum.Font.BuilderSansExtraBold, 1 },
		Fredoka = { Enum.Font.FredokaOne, Enum.Font.FredokaOne, 1 },
		Luckiest = { Enum.Font.LuckiestGuy, Enum.Font.LuckiestGuy, 1 },
		Bangers = { Enum.Font.Bangers, Enum.Font.Bangers, 1.1 },
		Arcade = { Enum.Font.Arcade, Enum.Font.Arcade, 0.95 },
		Fantasy = { Enum.Font.Fantasy, Enum.Font.Fantasy, 1 },
		Code = { Enum.Font.Code, Enum.Font.RobotoMono, 0.92 },
	}
	-- radius multiplier, outline colour, outline transparency, outline thickness
	local STYLES = {
		Glass = { r = 1 },
		Cartoon = { r = 1.5, color = function() return rgb(12, 12, 22) end, t = 0, w = 2.5 },
		Neon = { r = 0.6, color = function() return T.Accent end, t = 0, w = 1.6 },
		Pixel = { r = 0, color = function() return T.Text end, t = 0.35, w = 2 },
		Candy = { r = 2, color = function() return WHITE end, t = 0.25, w = 2 },
		Minimal = { r = 0.4, t = 1, w = 1 },
	}
	local style, font, plate, outlined = STYLES.Glass, FONTS.Builder, "None", false

	local function textBack(lbl)
		local p = lbl.Parent
		if lbl.TextXAlignment ~= Enum.TextXAlignment.Left or p:IsA("GuiButton") then
			return
		end
		if not (p.Name == "Head" or lbl:FindFirstAncestor("Body")) then
			return
		end
		local ref = lbl:FindFirstChild("PlateRef")
		local back = ref and ref.Value
		if not back then
			if plate == "None" then
				return
			end
			back = make("Frame", { Name = "TextPlate", AnchorPoint = Vector2.new(0, 0.5), BorderSizePixel = 0, ZIndex = lbl.ZIndex - 1 }, p)
			corner(back, R_SMALL)
			make("ObjectValue", { Name = "PlateRef", Value = back }, lbl)
			local function fit()
				local pos, size = lbl.Position, lbl.Size
				back.Position = UDim2.new(pos.X.Scale, pos.X.Offset - 6, pos.Y.Scale + size.Y.Scale / 2, pos.Y.Offset + size.Y.Offset / 2)
				back.Size = UDim2.fromOffset(lbl.TextBounds.X + 12, lbl.TextBounds.Y + 4)
			end
			lbl:GetPropertyChangedSignal("TextBounds"):Connect(fit)
			fit()
		end
		back.Visible = plate ~= "None"
		local round = back:FindFirstChildOfClass("UICorner")
		round.CornerRadius = UDim.new(0, math.floor(R_SMALL.Offset * style.r + 0.5))
		back.BackgroundColor3 = plate == "Accent" and T.Accent2 or (plate == "Solid" and T.Ink or T.Card2Band)
		back.BackgroundTransparency = plate == "Soft" and 0.35 or 0
	end

	local function keyOf(c)
		for _, k in ipairs(KEYS) do
			if hex(T[k]) == hex(c) then
				return k
			end
		end
	end

	local function dressOne(o)
		if o:IsA("UICorner") then
			local base = o:GetAttribute("BaseR")
			if not base then
				base = o.CornerRadius
				o:SetAttribute("BaseR", base)
			end
			if base.Scale >= 0.5 then
				o.CornerRadius = style.r == 0 and UDim.new(0, 0) or base
			else
				o.CornerRadius = UDim.new(base.Scale, math.floor(base.Offset * style.r + 0.5))
			end
		elseif o:IsA("UIStroke") then
			if o:GetAttribute("BaseT") == nil then
				o:SetAttribute("BaseT", o.Transparency)
				o:SetAttribute("BaseW", o.Thickness)
				o:SetAttribute("BaseKey", keyOf(o.Color))
				o:SetAttribute("BaseColor", o.Color)
			end
			local key = o:GetAttribute("BaseKey")
			o.Color = style.color and style.color() or (key and T[key] or o:GetAttribute("BaseColor"))
			o.Transparency = style.t or o:GetAttribute("BaseT")
			o.Thickness = style.w or o:GetAttribute("BaseW")
		elseif o:IsA("TextLabel") or o:IsA("TextButton") then
			if o:GetAttribute("BaseSize") == nil then
				o:SetAttribute("BaseSize", o.TextSize)
				o:SetAttribute("Bold", o.Font == Enum.Font.BuilderSansExtraBold)
			end
			o.Font = o:GetAttribute("Bold") and font[2] or font[1]
			o.TextSize = math.floor(o:GetAttribute("BaseSize") * font[3] + 0.5)
			o.TextStrokeColor3 = rgb(0, 0, 0)
			o.TextStrokeTransparency = outlined and 0.3 or 1
			if o:IsA("TextLabel") then
				textBack(o)
			end
		end
	end

	-- Records what a new object looked like before any style touched it, then applies the current one.
	function Settings.dress(root)
		for _, o in ipairs(root:GetDescendants()) do
			dressOne(o)
		end
	end
	local function dressAll()
		for _, root in ipairs(roots) do
			Settings.dress(root)
		end
	end

	function Settings.theme(name)
		local new = THEMES[name]
		local map, used = {}, {}
		local final = {}
		for _, k in ipairs(KEYS) do
			local c = new[k]
			-- Every token must stay a different colour, or the next repaint could not tell them apart.
			while used[hex(c)] do
				c = Color3.fromRGB(math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), (math.floor(c.B * 255 + 0.5) + 1) % 256)
			end
			used[hex(c)] = true
			final[k] = c
			map[hex(T[k])] = c
		end
		local function swap(o, prop)
			local c = map[hex(o[prop])]
			if c then
				o[prop] = c
			end
		end
		for _, root in ipairs(roots) do
			for _, o in ipairs(root:GetDescendants()) do
				if o:IsA("GuiObject") then
					swap(o, "BackgroundColor3")
					if o:IsA("TextLabel") or o:IsA("TextButton") then
						swap(o, "TextColor3")
					elseif o:IsA("ScrollingFrame") then
						swap(o, "ScrollBarImageColor3")
					end
				elseif o:IsA("UIStroke") then
					swap(o, "Color")
				elseif o:IsA("UIGradient") then
					local keys, changed = {}, false
					for _, p in ipairs(o.Color.Keypoints) do
						local c = map[hex(p.Value)]
						changed = changed or c ~= nil
						table.insert(keys, ColorSequenceKeypoint.new(p.Time, c or p.Value))
					end
					if changed then
						o.Color = ColorSequence.new(keys)
					end
				end
			end
		end
		for _, k in ipairs(KEYS) do
			T[k] = final[k]
		end
		for i, d in ipairs(drifters) do
			for _, ring in ipairs(d.frame:GetChildren()) do
				if ring:IsA("Frame") then
					ring.BackgroundColor3 = ({ T.Accent, T.Accent2, T.Glow })[i]
				end
			end
		end
		dressAll()
	end

	local function choose(label, value)
		local c = controls[label]
		if c then
			c.api.Set(value)
		end
	end
	function Settings.style(name)
		style = STYLES[name]
		W.radius = math.floor(20 * style.r + 0.5)
		builtW = 0
		-- Each style brings a matching font and tab motion; both can be changed afterwards.
		local pair = ({
			Glass = { "Builder", "Light wave" }, Cartoon = { "Fredoka", "Zoom" }, Neon = { "Builder", "Light wave" },
			Pixel = { "Arcade", "Slide" }, Candy = { "Luckiest", "Drop" }, Minimal = { "Builder", "Fade" },
		})[name]
		dressAll()
		choose("Font", pair[1])
		choose("Tab motion", pair[2])
	end
	function Settings.font(name)
		font = FONTS[name]
		T.Font, T.FontBold = font[1], font[2]
		dressAll()
	end
	function Settings.plate(name)
		plate = name
		dressAll()
	end
	function Settings.outline(v)
		outlined = v
		dressAll()
	end
	function Settings.glass(v)
		sidebar.BackgroundTransparency = v / 100
		for _, slot in ipairs(slots) do
			slot.card.BackgroundTransparency = v / 100
		end
		hubGlass.BackgroundTransparency = math.max(v - 30, 0) / 100
	end
	function Settings.motion(name)
		Settings.anim = name
	end
	function Settings.speed(v)
		WAVE = 0.7 * 100 / v
		M.Enter, M.Exit, M.Feedback = 0.25 * 100 / v, 0.15 * 100 / v, 0.15 * 100 / v
	end
	function Settings.show(v)
		W.show = v
	end
	function Settings.bulbs(name)
		local sets = {
			Rainbow = { rgb(255, 76, 88), rgb(255, 198, 64), rgb(72, 222, 128), rgb(70, 168, 255), rgb(232, 112, 255) },
			Warm = { rgb(255, 208, 120), rgb(255, 170, 72), rgb(255, 232, 170), rgb(255, 188, 96), rgb(255, 150, 60) },
			Ice = { rgb(150, 220, 255), rgb(90, 170, 255), rgb(225, 245, 255), rgb(120, 245, 240), rgb(140, 160, 255) },
			Holiday = { rgb(255, 60, 72), rgb(60, 214, 110), rgb(255, 60, 72), rgb(60, 214, 110), rgb(255, 210, 90) },
		}
		for i, c in ipairs(sets[name]) do
			BULBS[i] = c
		end
		builtW = 0
	end
	function Settings.lights(v)
		W.lights = v
		builtW = 0
	end
	function Settings.cap(v)
		W.cap = v
		builtW = 0
		for _, root in ipairs({ screenGui }) do
			for _, o in ipairs(root:GetDescendants()) do
				if o.Name == "Frost" then
					o.Visible = v
				end
			end
		end
	end
	function Settings.fall(v)
		W.fall = v
		for _, f in ipairs(flakes) do
			f.frame.Visible = v
		end
	end
	function Settings.reset()
		local order = { "Theme", "Style", "Font", "Text plate", "Text outline", "See-through", "Tab motion", "Speed", "Light show", "Bulbs", "String lights", "Snow cap", "Snowfall" }
		for _, label in ipairs(order) do
			local c = controls[label]
			if c then
				if c.kind == "toggle" then
					c.api.Set(c.default, true)
					c.callback(c.default)
				else
					c.api.Set(c.default)
				end
			end
		end
	end
end

--==================== LOADING (once per script run, then the hub opens) ====================
openBtn.Visible = false
task.spawn(function()
	local panel = make("CanvasGroup", {
		Name = "Loader", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(340, 198), BackgroundColor3 = T.Card, BorderSizePixel = 0,
		GroupTransparency = 1, ZIndex = 20,
	}, screenGui)
	corner(panel, R_HUB)
	local edge = stroke(panel)
	edge.Color = rim.Color
	edge.Transparency = rim.Transparency
	local scale = make("UIScale", { Scale = 0.9 }, panel)
	frost(panel, 34, 3)
	-- A faint two-tone wash, like the cards.
	local wash = make("Frame", {
		BackgroundColor3 = T.Card, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), ZIndex = 0,
	}, panel)
	make("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new(T.CardBand, T.Card),
		Transparency = NumberSequence.new(0.3, 0.9),
	}, wash)

	-- Soft glow behind the logo, pulsing.
	local glow = make("Frame", {
		BackgroundColor3 = T.Glow, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0, 50), Size = UDim2.fromOffset(96, 96), BackgroundTransparency = 0.88, ZIndex = 1,
	}, panel)
	corner(glow, R_FULL)
	make("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 0),
			NumberSequenceKeypoint.new(1, 1),
		}),
	}, glow)

	local mark = make("Frame", {
		BackgroundColor3 = WHITE, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0, 50), Size = UDim2.fromOffset(54, 54), ZIndex = 2,
	}, panel)
	corner(mark, R_BOX)
	stroke(mark)
	local markGrad = make("UIGradient", { Color = ColorSequence.new(T.Accent, T.Accent2), Rotation = 135 }, mark)
	make("ImageLabel", {
		BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -10, 1, -10), Image = LOGO_ICON, ScaleType = Enum.ScaleType.Fit, ZIndex = 2,
	}, mark)

	-- Big title and tagline.
	make("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.new(0, 0, 0, 90), Size = UDim2.new(1, 0, 0, 28),
		Text = "sl4sh", Font = T.FontBold, TextSize = 23, TextColor3 = T.Text,
		TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 2,
	}, panel)
	make("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.new(0, 0, 0, 117), Size = UDim2.new(1, 0, 0, 16),
		Text = "UzbekHaven RP", Font = T.Font, TextSize = 12, TextColor3 = T.Sub,
		TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 2,
	}, panel)

	local status = make("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.new(0, 24, 1, -58), Size = UDim2.new(1, -96, 0, 18),
		Text = "Loading", Font = T.Font, TextSize = 12, TextColor3 = T.Sub,
		TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 2,
	}, panel)
	local percent = make("TextLabel", {
		BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -24, 1, -49),
		Size = UDim2.fromOffset(60, 20), Text = "0%", Font = T.FontBold, TextSize = 15, TextColor3 = T.Text,
		TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 2,
	}, panel)
	local track = make("Frame", {
		BackgroundColor3 = T.TrackOff, BorderSizePixel = 0, Position = UDim2.new(0, 24, 1, -28), Size = UDim2.new(1, -48, 0, 6), ZIndex = 2,
	}, panel)
	corner(track, R_FULL)
	local fill = make("Frame", { BackgroundColor3 = WHITE, BorderSizePixel = 0, Size = UDim2.fromScale(0, 1), ZIndex = 2 }, track)
	corner(fill, R_FULL)
	-- A highlight runs along the filled part.
	local sheen = make("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, T.Accent),
			ColorSequenceKeypoint.new(0.5, T.Glow),
			ColorSequenceKeypoint.new(1, T.Accent),
		}),
	}, fill)

	tween(panel, { GroupTransparency = 0 }, 0.3)
	tween(scale, { Scale = 1 }, 0.45, Enum.EasingStyle.Back)

	-- The wait is used: every tab's options are built now, one per step, so the first switch never hitches.
	local jobs = {}
	for _, tab in ipairs(TABS) do
		for si, slot in ipairs(slots) do
			if tab.cards[si] then
				table.insert(jobs, function() getView(slot, tab.cards[si]) end)
			end
		end
	end
	local done, start = 0, os.clock()
	while true do
		local el = os.clock() - start
		local p = math.min(el / LOAD_TIME, 1)
		fill.Size = UDim2.fromScale(p, 1)
		percent.Text = math.floor(p * 100) .. "%"
		sheen.Offset = Vector2.new((el * 0.8) % 2 - 1, 0)
		markGrad.Rotation = 135 + el * 40
		glow.BackgroundTransparency = 0.86 - 0.06 * math.sin(el * 3)
		status.Text = "Loading" .. string.rep(".", 1 + math.floor(el * 2.5) % 3)
		if done < #jobs and p >= (done + 1) / (#jobs + 1) then
			done += 1
			jobs[done]()
		end
		if p >= 1 then
			break
		end
		RunService.RenderStepped:Wait()
	end
	status.Text = "Ready"
	task.wait(0.3)

	Settings.dress(screenGui)
	Settings.dress(toastGui)
	loaded = true
	tween(panel, { GroupTransparency = 1 }, 0.25)
	tween(scale, { Scale = 1.15 }, 0.25)
	setOpen(true)
	task.wait(0.3)
	panel:Destroy()
end)

-- The hub's own hotkeys (Fly/Noclip keys, rebindable above) can change these without
-- going through this UI at all. Poll and silently sync the toggles so they never lie.
task.spawn(function()
	while true do
		task.wait(0.25)
		local flyCtrl = controls["Fly"]
		if flyCtrl then
			local ok, v = pcall(api.getFly)
			if ok and v ~= flyCtrl.api.Value then
				flyCtrl.api.Set(v, true)
			end
		end
		local noclipCtrl = controls["Noclip"]
		if noclipCtrl then
			local ok, v = pcall(api.getNoclip)
			if ok and v ~= noclipCtrl.api.Value then
				noclipCtrl.api.Set(v, true)
			end
		end
	end
end)

-- sl4sh: "Select Player" used to be built once, at boot, from whoever was in the
-- server at that moment - so anyone who joined later never showed up, and players
-- who left stayed listed. Keep it live: refresh it whenever the roster changes,
-- but only once the Player tab's card has actually been opened (dropdown exists).
Players.PlayerAdded:Connect(function()
	local playerCtrl = controls["Select Player"]
	if playerCtrl then
		playerCtrl.api.Refresh(otherPlayerOptions())
	end
end)
Players.PlayerRemoving:Connect(function()
	local playerCtrl = controls["Select Player"]
	if playerCtrl then
		task.defer(function()
			playerCtrl.api.Refresh(otherPlayerOptions())
		end)
	end
end)

-- sl4sh: VIP status used to need a separate "Refresh VIP" button press before
-- the House Type dropdown would offer VIPHouse. The server sets these as plain
-- attributes on the player, so just watch them instead.
player:GetAttributeChangedSignal("UHGift_VIP"):Connect(function() pcall(api.refreshVip) end)
player:GetAttributeChangedSignal("HasVIPNameTag"):Connect(function() pcall(api.refreshVip) end)
