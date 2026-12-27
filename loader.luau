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
-- instant network check still reads on screen as a real "Checking key..." beat.
local function waitAtLeast(seconds, fn)
	local start = os.clock()
	local a, b, c = fn()
	local elapsed = os.clock() - start
	if elapsed < seconds then
		task.wait(seconds - elapsed)
	end
	return a, b, c
end

-- A cached, still-unexpired key from an earlier run this session skips the
-- whole gate and goes straight to fetching hub.luau.
local sessionCached = getgenv().__sl4shKey
if sessionCached and sessionCached.validUntil and os.time() < sessionCached.validUntil and sessionCached.key then
	getgenv().__sl4shAuth = { key = sessionCached.key, hwid = gethwid() }
	local src = hubSrc()
	if src and src ~= "" then
		local fn = loadstring(src)
		if fn then
			pcall(fn)
		end
	end
	return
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

-- Matches hub.luau's own palette/fonts so the key screen feels native to it.
local GT_MAIN = Color3.fromRGB(6, 11, 22)
local GT_CARD = Color3.fromRGB(26, 36, 56)
local GT_CARD_BAND = Color3.fromRGB(38, 54, 82)
local GT_CARD2 = Color3.fromRGB(38, 50, 72)
local GT_TEXT = Color3.fromRGB(240, 239, 245)
local GT_SUB = Color3.fromRGB(146, 145, 159)
local GT_ACCENT = Color3.fromRGB(84, 172, 236)
local GT_ACCENT2 = Color3.fromRGB(46, 112, 196)
local GT_FONT = Enum.Font.BuilderSansMedium
local GT_FONT_BOLD = Enum.Font.BuilderSansExtraBold

local gateGui = Instance.new("ScreenGui")
gateGui.Name = "SL4SHKeyGate"
gateGui.ResetOnSpawn = false
gateGui.IgnoreGuiInset = true
gateGui.DisplayOrder = 100
gateGui.Parent = playerGui

local backdrop = Instance.new("Frame")
backdrop.Name = "Backdrop"
backdrop.BackgroundColor3 = GT_MAIN
backdrop.BackgroundTransparency = 0.4
backdrop.BorderSizePixel = 0
backdrop.Size = UDim2.fromScale(1, 1)
backdrop.Parent = gateGui

local card = Instance.new("Frame")
card.AnchorPoint = Vector2.new(0.5, 0.5)
card.Position = UDim2.fromScale(0.5, 0.5)
card.Size = UDim2.fromOffset(340, 272)
card.BackgroundColor3 = Color3.new(1, 1, 1)
card.BorderSizePixel = 0
card.Parent = gateGui
local cardCorner = Instance.new("UICorner")
cardCorner.CornerRadius = UDim.new(0, 16)
cardCorner.Parent = card
local cardStroke = Instance.new("UIStroke")
cardStroke.Color = GT_TEXT
cardStroke.Transparency = 0.85
cardStroke.Parent = card
local cardGradX = Instance.new("UIGradient")
cardGradX.Rotation = 0
cardGradX.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, GT_CARD),
	ColorSequenceKeypoint.new(0.5, GT_CARD_BAND),
	ColorSequenceKeypoint.new(1, GT_CARD),
})
cardGradX.Parent = card

local logo = Instance.new("Frame")
logo.AnchorPoint = Vector2.new(0.5, 0)
logo.Position = UDim2.fromOffset(170, 20)
logo.Size = UDim2.fromOffset(40, 40)
logo.BackgroundColor3 = GT_ACCENT
logo.BorderSizePixel = 0
logo.Parent = card
local logoCorner = Instance.new("UICorner")
logoCorner.CornerRadius = UDim.new(0, 12)
logoCorner.Parent = logo
local logoGrad = Instance.new("UIGradient")
logoGrad.Rotation = 135
logoGrad.Color = ColorSequence.new(GT_ACCENT, GT_ACCENT2)
logoGrad.Parent = logo
local logoLabel = Instance.new("TextLabel")
logoLabel.BackgroundTransparency = 1
logoLabel.Size = UDim2.fromScale(1, 1)
logoLabel.Text = "S"
logoLabel.Font = GT_FONT_BOLD
logoLabel.TextSize = 20
logoLabel.TextColor3 = Color3.new(1, 1, 1)
logoLabel.Parent = logo

local title = Instance.new("TextLabel")
title.BackgroundTransparency = 1
title.Position = UDim2.fromOffset(0, 66)
title.Size = UDim2.new(1, 0, 0, 24)
title.Text = "sl4sh"
title.Font = GT_FONT_BOLD
title.TextSize = 20
title.TextColor3 = GT_TEXT
title.Parent = card

local status = Instance.new("TextLabel")
status.BackgroundTransparency = 1
status.Position = UDim2.fromOffset(16, 94)
status.Size = UDim2.new(1, -32, 0, 32)
status.Text = "Ishga tushirilmoqda..."
status.TextWrapped = true
status.Font = GT_FONT
status.TextSize = 13
status.TextColor3 = GT_SUB
status.Parent = card

local box = Instance.new("TextBox")
box.BackgroundColor3 = GT_CARD2
box.BorderSizePixel = 0
box.Position = UDim2.fromOffset(16, 134)
box.Size = UDim2.new(1, -32, 0, 38)
box.PlaceholderText = "Kalitni shu yerga kiriting"
box.Text = ""
box.Font = GT_FONT
box.TextSize = 14
box.TextColor3 = GT_TEXT
box.PlaceholderColor3 = GT_SUB
box.ClearTextOnFocus = false
box.Visible = false
box.Parent = card
local boxCorner = Instance.new("UICorner")
boxCorner.CornerRadius = UDim.new(0, 10)
boxCorner.Parent = box
local boxStroke = Instance.new("UIStroke")
boxStroke.Color = GT_TEXT
boxStroke.Transparency = 0.9
boxStroke.Parent = box
local boxPad = Instance.new("UIPadding")
boxPad.PaddingLeft = UDim.new(0, 12)
boxPad.PaddingRight = UDim.new(0, 12)
boxPad.Parent = box

local submit = Instance.new("TextButton")
submit.AutoButtonColor = false
submit.BackgroundColor3 = GT_ACCENT
submit.BorderSizePixel = 0
submit.Position = UDim2.fromOffset(16, 182)
submit.Size = UDim2.new(1, -32, 0, 40)
submit.Text = "Ochish"
submit.Font = GT_FONT_BOLD
submit.TextSize = 14
submit.TextColor3 = Color3.new(1, 1, 1)
submit.Visible = false
submit.Parent = card
local submitCorner = Instance.new("UICorner")
submitCorner.CornerRadius = UDim.new(0, 10)
submitCorner.Parent = submit
local submitGrad = Instance.new("UIGradient")
submitGrad.Rotation = 90
submitGrad.Color = ColorSequence.new(GT_ACCENT, GT_ACCENT2)
submitGrad.Parent = submit
submit.MouseEnter:Connect(function()
	submitGrad.Rotation = 270
end)
submit.MouseLeave:Connect(function()
	submitGrad.Rotation = 90
end)

-- Where a player gets a key if they don't have one: a LootLabs ad-wall link
-- that lands on the backend's own /getkey page. Swap this for the real
-- LootLabs smart-link once it's set up; for now it points straight at the
-- key page so the flow can be tested end to end.
local GET_KEY_URL = "https://sl4sh-auth.laughrush43.workers.dev/getkey"

local getKeyBtn = Instance.new("TextButton")
getKeyBtn.AutoButtonColor = false
getKeyBtn.BackgroundTransparency = 1
getKeyBtn.Position = UDim2.fromOffset(16, 230)
getKeyBtn.Size = UDim2.new(1, -32, 0, 26)
getKeyBtn.Text = "Kalit yo'qmi? Havolani nusxalash"
getKeyBtn.Font = GT_FONT
getKeyBtn.TextSize = 13
getKeyBtn.TextColor3 = GT_ACCENT
getKeyBtn.Visible = false
getKeyBtn.Parent = card
getKeyBtn.MouseButton1Click:Connect(function()
	local ok = pcall(setclipboard, GET_KEY_URL)
	getKeyBtn.Text = ok and "Nusxalandi! Brauzerda oching" or GET_KEY_URL
end)

local validated = false
local validKey, validHwid

-- A key saved on this device from an earlier run: show "Checking key..." for
-- a real 3 seconds while it's re-verified live, then skip straight in.
if type(diskData.key) == "string" and diskData.key ~= "" then
	status.Text = "Kalit tekshirilmoqda..."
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
	box.Visible = true
	submit.Visible = true
	getKeyBtn.Visible = true

	local function tryKey()
		local key = box.Text
		if key == "" then
			return
		end
		submit.Text = "Tekshirilmoqda..."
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
			box.Visible = false
			submit.Visible = false
			getKeyBtn.Visible = false
		else
			submit.Text = "Ochish"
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
