-- sl4sh loader. This is the only file end users run. It checks the key with
-- our own key-auth backend (Cloudflare Worker), then fetches the real hub
-- (hub.luau) from GitHub and runs it, passing along the proof of a valid key
-- so hub.luau can verify it itself and refuses to run on its own if someone
-- grabs it straight from GitHub.

local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- Where hub.luau lives. raw.githubusercontent.com caches the "main" branch
-- URL hard and ignores cache-busting query strings, so a push can take a
-- long time to actually show up there. Instead, ask the GitHub API (which
-- isn't cached the same way) for main's latest commit SHA, then fetch the
-- raw file pinned to that exact SHA - a per-SHA URL is immutable, so caching
-- it is never stale, and it's always the real latest push.
local function hubSrc()
	local ok, apiResp = pcall(function()
		return game:HttpGet("https://api.github.com/repos/laughrush43-cell/sl4sh-hub/commits/main")
	end)
	local sha
	if ok then
		local okDecode, data = pcall(function() return HttpService:JSONDecode(apiResp) end)
		if okDecode and data and data.sha then
			sha = data.sha
		end
	end
	local url = sha
		and ("https://raw.githubusercontent.com/laughrush43-cell/sl4sh-hub/" .. sha .. "/hub.luau")
		or ("https://raw.githubusercontent.com/laughrush43-cell/sl4sh-hub/main/hub.luau?v=" .. tostring(os.time()))
	local okSrc, src = pcall(function() return game:HttpGet(url) end)
	if okSrc then
		return src
	end
	return nil
end

for _, child in ipairs(playerGui:GetChildren()) do
	if child.Name == "SL4SHKeyGate" then
		child:Destroy()
	end
end

-- Everything saved for this player lives in one file on their own device:
-- their last working key (so they don't have to type it in every run) and,
-- once hub.luau is running, their usage stats.
local DATA_FILE = "sl4sh_data.json"

local function loadData()
	local ok, raw = pcall(readfile, DATA_FILE)
	if not ok or not raw or raw == "" then
		return {}
	end
	local okDecode, data = pcall(function() return HttpService:JSONDecode(raw) end)
	if not okDecode or type(data) ~= "table" then
		return {}
	end
	return data
end

local function saveData(data)
	pcall(writefile, DATA_FILE, HttpService:JSONEncode(data))
end

local diskData = loadData()

-- Runs fn now, then tops the wait up to at least `seconds` total - so a near-
-- instant network check (or a key that's already proven valid this session)
-- still reads on screen as a real "Checking key..." beat, never a flash.
local function waitAtLeast(seconds, fn)
	local start = os.clock()
	local a, b, c = fn()
	local elapsed = os.clock() - start
	if elapsed < seconds then
		task.wait(seconds - elapsed)
	end
	return a, b, c
end

local AUTH_API = "https://sl4sh-auth.laughrush43.workers.dev/license"

local function checkLicense(key, hwid)
	local url = AUTH_API .. "?key=" .. HttpService:UrlEncode(key) .. "&hwid=" .. HttpService:UrlEncode(hwid)
	local ok, resp = pcall(function() return game:HttpGet(url) end)
	if not ok then
		return false, nil, "Internetga ulanishda xatolik"
	end
	local okDecode, data = pcall(function()
		return HttpService:JSONDecode(resp)
	end)
	if not okDecode then
		return false, nil, "Serverdan noto'g'ri javob"
	end
	return true, data
end

--==================== GLASS: matches hub.luau's own tokens/look ====================
-- Same glass pattern as hub.luau (a horizontal colour band + a soft vertical
-- shade), just without its cursor-glare layer - this screen is on-and-gone
-- too quickly to be worth that. Kept self-contained so the loader never
-- depends on hub.luau having run first.
local WHITE = Color3.new(1, 1, 1)
local T = {
	Main = Color3.fromRGB(6, 11, 22),
	Card = Color3.fromRGB(26, 36, 56),
	CardBand = Color3.fromRGB(38, 54, 82),
	Card2 = Color3.fromRGB(38, 50, 72),
	Card2Band = Color3.fromRGB(52, 70, 100),
	Text = Color3.fromRGB(240, 239, 245),
	Sub = Color3.fromRGB(146, 145, 159),
	Accent = Color3.fromRGB(84, 172, 236),
	Accent2 = Color3.fromRGB(46, 112, 196),
	Font = Enum.Font.BuilderSansMedium,
	FontBold = Enum.Font.BuilderSansExtraBold,
}
local R_BOX = UDim.new(0, 14)
local R_SMALL = UDim.new(0, 10)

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
		Color = T.Text, Transparency = 0.85, Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		BorderStrokePosition = Enum.BorderStrokePosition.Inner,
	}, parent)
end

-- Horizontal gradient carries the colour; vertical gradient is a soft grey
-- shade that keeps edges from going black.
local function layer(obj, base, band)
	obj.BackgroundColor3 = WHITE
	make("UIGradient", {
		Rotation = 0,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, base),
			ColorSequenceKeypoint.new(0.5, band),
			ColorSequenceKeypoint.new(1, base),
		}),
	}, obj)
	make("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(232, 232, 236)),
			ColorSequenceKeypoint.new(0.5, WHITE),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(232, 232, 236)),
		}),
	}, obj)
end

-- Buttons with text: glass sits in a child frame behind a child label (a
-- gradient applied straight to a text object would tint the text itself,
-- same reason hub.luau splits its own buttons this way).
local function glassButton(btn, base, band, radius)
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
	layer(glass, base, band)
	return lbl
end

local gateGui = Instance.new("ScreenGui")
gateGui.Name = "SL4SHKeyGate"
gateGui.ResetOnSpawn = false
gateGui.IgnoreGuiInset = true
gateGui.DisplayOrder = 100
gateGui.Parent = playerGui

local backdrop = Instance.new("Frame")
backdrop.Name = "Backdrop"
backdrop.BackgroundColor3 = T.Main
backdrop.BackgroundTransparency = 0.4
backdrop.BorderSizePixel = 0
backdrop.Size = UDim2.fromScale(1, 1)
backdrop.Parent = gateGui

local card = Instance.new("Frame")
card.AnchorPoint = Vector2.new(0.5, 0.5)
card.Position = UDim2.fromScale(0.5, 0.5)
card.Size = UDim2.fromOffset(340, 272)
card.BorderSizePixel = 0
card.Parent = gateGui
corner(card, UDim.new(0, 16))
stroke(card)
layer(card, T.Card, T.CardBand)

local logo = Instance.new("Frame")
logo.AnchorPoint = Vector2.new(0.5, 0)
logo.Position = UDim2.fromOffset(170, 20)
logo.Size = UDim2.fromOffset(40, 40)
logo.BackgroundColor3 = T.Accent
logo.BorderSizePixel = 0
logo.Parent = card
local logoCorner = Instance.new("UICorner")
logoCorner.CornerRadius = UDim.new(0, 12)
logoCorner.Parent = logo
local logoGrad = Instance.new("UIGradient")
logoGrad.Rotation = 135
logoGrad.Color = ColorSequence.new(T.Accent, T.Accent2)
logoGrad.Parent = logo
local logoLabel = Instance.new("TextLabel")
logoLabel.BackgroundTransparency = 1
logoLabel.Size = UDim2.fromScale(1, 1)
logoLabel.Text = "S"
logoLabel.Font = T.FontBold
logoLabel.TextSize = 20
logoLabel.TextColor3 = WHITE
logoLabel.Parent = logo

local title = Instance.new("TextLabel")
title.BackgroundTransparency = 1
title.Position = UDim2.fromOffset(0, 66)
title.Size = UDim2.new(1, 0, 0, 24)
title.Text = "sl4sh"
title.Font = T.FontBold
title.TextSize = 20
title.TextColor3 = T.Text
title.Parent = card

local status = Instance.new("TextLabel")
status.BackgroundTransparency = 1
status.Position = UDim2.fromOffset(16, 94)
status.Size = UDim2.new(1, -32, 0, 32)
status.Text = "Tekshirilmoqda..."
status.TextWrapped = true
status.Font = T.Font
status.TextSize = 13
status.TextColor3 = T.Sub
status.Parent = card

-- Key input: a sibling "Glass" frame behind a transparent TextBox, same
-- pairing hub.luau's own C.Textbox uses, so this reads as one of its rows.
local boxGlass = Instance.new("Frame")
boxGlass.Name = "Glass"
boxGlass.BorderSizePixel = 0
boxGlass.Active = false
boxGlass.ZIndex = 1
boxGlass.Position = UDim2.fromOffset(16, 134)
boxGlass.Size = UDim2.new(1, -32, 0, 38)
boxGlass.Visible = false
boxGlass.Parent = card
corner(boxGlass, UDim.new(0, 10))
stroke(boxGlass)
layer(boxGlass, T.Card2, T.Card2Band)

local box = Instance.new("TextBox")
box.BackgroundTransparency = 1
box.ZIndex = 2
box.Position = UDim2.fromOffset(16, 134)
box.Size = UDim2.new(1, -32, 0, 38)
box.PlaceholderText = "Kalitni shu yerga kiriting"
box.Text = ""
box.Font = T.Font
box.TextSize = 14
box.TextColor3 = T.Text
box.PlaceholderColor3 = T.Sub
box.ClearTextOnFocus = false
box.Visible = false
box.Parent = card
local boxPad = Instance.new("UIPadding")
boxPad.PaddingLeft = UDim.new(0, 12)
boxPad.PaddingRight = UDim.new(0, 12)
boxPad.Parent = box

local submit = Instance.new("TextButton")
submit.Text = "Ochish"
submit.Font = T.FontBold
submit.TextSize = 14
submit.TextColor3 = WHITE
submit.BorderSizePixel = 0
submit.Position = UDim2.fromOffset(16, 182)
submit.Size = UDim2.new(1, -32, 0, 40)
submit.Visible = false
submit.Parent = card
local submitLbl = glassButton(submit, T.Accent, T.Accent2, R_SMALL)
local submitGrad = submit.Glass:FindFirstChildOfClass("UIGradient")
submit.MouseEnter:Connect(function()
	submitGrad.Rotation = 270
end)
submit.MouseLeave:Connect(function()
	submitGrad.Rotation = 90
end)

-- Where a player gets a key if they don't have one: a LootLabs ad-wall link
-- that lands on the backend's own /getkey page after they clear the tasks.
local GET_KEY_URL = "https://loot-link.com/s?nqSqUPsB"

local getKeyBtn = Instance.new("TextButton")
getKeyBtn.AutoButtonColor = false
getKeyBtn.BackgroundTransparency = 1
getKeyBtn.Position = UDim2.fromOffset(16, 230)
getKeyBtn.Size = UDim2.new(1, -32, 0, 26)
getKeyBtn.Text = "Kalit yo'qmi? Havolani nusxalash"
getKeyBtn.Font = T.Font
getKeyBtn.TextSize = 13
getKeyBtn.TextColor3 = T.Accent
getKeyBtn.Visible = false
getKeyBtn.Parent = card
getKeyBtn.MouseButton1Click:Connect(function()
	local ok = pcall(setclipboard, GET_KEY_URL)
	getKeyBtn.Text = ok and "Nusxalandi! Brauzerda oching" or GET_KEY_URL
end)

local validated = false
local validKey, validHwid

-- A key already proven valid earlier this same session (re-running/live-
-- reloading the loader) skips straight to the hub - but the gate above still
-- shows first, with a real short "Checking key..." beat, so it never looks
-- like the loader silently skipped a step.
local sessionCached = getgenv().__sl4shKey
if sessionCached and sessionCached.validUntil and os.time() < sessionCached.validUntil and sessionCached.key then
	waitAtLeast(1.2, function() return true end)
	validKey, validHwid = sessionCached.key, gethwid()
	validated = true
	status.Text = "Ochildi!"
elseif type(diskData.key) == "string" and diskData.key ~= "" then
	-- A key saved on this device from an earlier run: show "Checking key..." for
	-- a real 3 seconds while it's re-verified live, then skip straight in.
	local savedHwid = gethwid()
	local ok, data = waitAtLeast(3, function()
		return checkLicense(diskData.key, savedHwid)
	end)
	if ok and data and data.success then
		validKey, validHwid = diskData.key, savedHwid
		local timeleft = tonumber(data.timeleft) or 86400
		getgenv().__sl4shKey = { validUntil = os.time() + timeleft, key = diskData.key }
		validated = true
		status.Text = "Ochildi!"
	else
		diskData.key = nil
		saveData(diskData)
	end
end

if not validated then
	status.Text = "Kalitingizni kiriting"
	boxGlass.Visible = true
	box.Visible = true
	submit.Visible = true
	getKeyBtn.Visible = true

	local function tryKey()
		local key = box.Text
		if key == "" then
			return
		end
		submitLbl.Text = "Tekshirilmoqda..."
		local hwid = gethwid()
		local ok, data, err = checkLicense(key, hwid)
		if ok and data and data.success then
			local timeleft = tonumber(data.timeleft) or 86400
			getgenv().__sl4shKey = { validUntil = os.time() + timeleft, key = key }
			diskData.key = key
			diskData.stats = diskData.stats or {}
			diskData.stats.totalKeysRedeemed = (diskData.stats.totalKeysRedeemed or 0) + 1
			saveData(diskData)
			validKey, validHwid = key, hwid
			validated = true
			status.Text = "Ochildi!"
			boxGlass.Visible = false
			box.Visible = false
			submit.Visible = false
			getKeyBtn.Visible = false
		else
			submitLbl.Text = "Ochish"
			status.Text = tostring((data and data.message) or err or "Kalit noto'g'ri")
		end
	end

	submit.MouseButton1Click:Connect(tryKey)
	box.FocusLost:Connect(function(entered)
		if entered then
			tryKey()
		end
	end)
end

while not validated do
	task.wait(0.2)
end
task.wait(0.4)
gateGui:Destroy()

-- Proof hub.luau re-checks live against the backend before it boots, so pulling
-- hub.luau straight off GitHub and running it without a valid key does nothing.
getgenv().__sl4shAuth = { key = validKey, hwid = validHwid }

local src = hubSrc()
if not src or src == "" then
	warn("sl4sh loader: hub.luau'ni yuklab bo'lmadi")
	return
end
local fn, compileErr = loadstring(src)
if not fn then
	warn("sl4sh loader: hub.luau compile xatosi: " .. tostring(compileErr))
	return
end
local ran, runErr = pcall(fn)
if not ran then
	warn("sl4sh loader: hub.luau run xatosi: " .. tostring(runErr))
end
