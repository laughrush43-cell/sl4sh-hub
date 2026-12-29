-- sl4sh loader. This is the only file end users run. It checks the key with
-- our own key-auth backend (Cloudflare Worker), then fetches the real hub
-- (hub.luau) from GitHub and runs it, passing along the proof of a valid key
-- so hub.luau can verify it itself and refuses to run on its own if someone
-- grabs it straight from GitHub.

local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- Where hub.luau (and anything else in the repo) lives. raw.githubusercontent.com
-- caches the "main" branch URL hard and ignores cache-busting query strings, so a
-- push can take a long time to actually show up there. Instead, ask the GitHub API
-- (which isn't cached the same way) for main's latest commit SHA, then fetch the
-- raw file pinned to that exact SHA - a per-SHA URL is immutable, so caching it is
-- never stale, and it's always the real latest push. The SHA is the same for every
-- file in one run, so it's only looked up once and reused.
local repoSha
local function repoSrc(path)
	if repoSha == nil then
		local ok, apiResp = pcall(function()
			return game:HttpGet("https://api.github.com/repos/laughrush43-cell/sl4sh-hub/commits/main")
		end)
		if ok then
			local okDecode, data = pcall(function() return HttpService:JSONDecode(apiResp) end)
			if okDecode and data and data.sha then
				repoSha = data.sha
			end
		end
		repoSha = repoSha or false
	end
	local url = repoSha
		and ("https://raw.githubusercontent.com/laughrush43-cell/sl4sh-hub/" .. repoSha .. "/" .. path)
		or ("https://raw.githubusercontent.com/laughrush43-cell/sl4sh-hub/main/" .. path .. "?v=" .. tostring(os.time()))
	local okSrc, src = pcall(function() return game:HttpGet(url) end)
	if okSrc then
		return src
	end
	return nil
end

local function hubSrc()
	return repoSrc("hub.luau")
end

--==================== HACKER CUTSCENE (inlined, one file with loader) ====================
-- Everything below, down to the matching "end" right before the key-gate UI section,
-- is the cutscene script, wrapped in its own function so none of its own locals
-- (Players, RunService, play(), etc.) touch the loader's own.
local cutsceneDone = false
local function runCutscene()
-- HACKER CUTSCENE (~107 s) - so'zsiz. BITTA avatar, kayfiyat face almashishi bilan.
-- HAMMASI SHU BITTA LocalScript ICHIDA: qahramon ham, xona ham, o'yinlar ham shu yerda yaratiladi.
-- Boshqa o'yinda ishlatish: StarterPlayer > StarterPlayerScripts ichiga yangi LocalScript qo'ying va shu kodni paste qiling.
-- 100% LOCAL: RemoteEvent yo'q, server skripti yo'q.
-- Hikoya: hack yasaydi > ban > yangi akkaunt > ishlaydi > sotadi > bitta yangi qism (monitor, kreslo, PC).

local FACES = {
	neutral = "rbxassetid://73813585336560", lonely = "rbxassetid://95546221849883", sad = "rbxassetid://9250431",
	tired = "rbxassetid://66329524", worried = "rbxassetid://629933140", angry = "rbxassetid://398670843",
	focus = "rbxassetid://17400614915", smirk = "rbxassetid://238984437", shocked = "rbxassetid://22877631",
	happy = "rbxassetid://79175047578893", hurt = "rbxassetid://113212783947660",
}
local LOGO = "rbxassetid://118210378505307" -- hub logosi

local AUTO_PLAY = true
local BPM = 108.3               -- musiqadan o'lchangan
local BEAT = 60 / BPM
local FIRST_BEAT = .31
local START_BEAT = 32           -- lofi kirish kesilgan (18.04 s); drop = 68-beat
local TOTAL = 190
local FADE_FROM, FADE_TO = 190, 213 -- animatsiyadan keyin musiqa o'zi pasaygan joyida (212-beat) tugaydi, keyingi beat boshlanmaydi
local MUSIC_VOLUME = .7
local MUSIC = "rbxassetid://84905694191715"

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local StarterGui = game:GetService("StarterGui")
local SoundService = game:GetService("SoundService")
local ContentProvider = game:GetService("ContentProvider")
--==================== AVATAR (skript ichida yig'iladi) ====================
local Avatar = {}
do
Avatar.__index = Avatar
local V3, CF = Vector3.new, CFrame.new
-- { mesh, o'lcham, meshning asl o'lchami }
local BODY_PARTS = {
	UpperTorso = { 7430071038, V3(1.9432, 1.698, 1.004), V3(2, 1.6, 1) }, LowerTorso = { 7430071109, V3(1.9914, .4007, 1.004), V3(2, .4001, 1) },
	LeftUpperArm = { 7430071044, V3(1.0011, 1.2416, 1.0019), V3(1, 1.1687, 1) }, RightUpperArm = { 7430071041, V3(1.0011, 1.2416, 1.0019), V3(1, 1.1687, 1) },
	LeftLowerArm = { 7430071005, V3(1.0011, 1.1175, 1.0019), V3(1, 1.0519, 1) }, RightLowerArm = { 7430071013, V3(1.0011, 1.1175, 1.0019), V3(1, 1.0519, 1) },
	LeftHand = { 7430070991, V3(.9843, .3158, 1.0283), V3(1, .3001, 1) }, RightHand = { 7430070997, V3(.9843, .3158, 1.0283), V3(1, .3001, 1) },
	LeftUpperLeg = { 7430071065, V3(.9928, 1.3629, .9727), V3(1, 1.2166, 1) }, RightUpperLeg = { 7430071119, V3(.9928, 1.3629, .9727), V3(1, 1.2166, 1) },
	LeftLowerLeg = { 7430071049, V3(.9928, 1.3007, .9728), V3(1, 1.1931, 1) }, RightLowerLeg = { 7430071105, V3(.9928, 1.3007, .9728), V3(1, 1.1931, 1) },
	LeftFoot = { 7430071039, V3(1.0089, .312, 1.0011), V3(1, .3, 1) }, RightFoot = { 7430071082, V3(1.0089, .312, 1.0011), V3(1, .3, 1) },
	Head = { nil, V3(2, 1, 1) },
}

function Avatar.new(scale, faces)
	local self = setmetatable({ s = 0, faceSet = {}, faceName = false, f = {}, snap = true, M = {} }, Avatar)
	local model = Instance.new("Model")
	model.Name = "CutsceneAvatar"
	self.model, self.P = model, {}
	for name, d in BODY_PARTS do
		local p, m = Instance.new("Part"), Instance.new("SpecialMesh")
		p.Name, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = name, true, false, false, false, false
		p.Material, p.TopSurface, p.BottomSurface = Enum.Material.SmoothPlastic, Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		if name == "Head" then m.MeshType, m.Scale = Enum.MeshType.Head, V3(1.25, 1.25, 1.25)
		else m.MeshType, m.MeshId = Enum.MeshType.FileMesh, "rbxassetid://" .. d[1] end
		m.Parent, p.Parent = p, model
		self.P[name], self.M[name] = p, m
	end
	self:size(scale)
	for name, tex in faces do -- hamma face oldindan tayyor
		local d = Instance.new("Decal")
		d.Name, d.Texture, d.Face, d.Transparency = "Face_" .. name, tex, Enum.NormalId.Front, 1
		d.Parent = self.P.Head
		self.faceSet[name] = d
	end
	return self
end

-- HOODIE: tana ustidan kattaroq qobiq; kapyushon alohida 3D: yoy shaklidagi gardish, orqasi va uchi bor
-- up: 0 = orqaga tushirilgan, 1 = boshga kiyilgan (yuz soyada qoladi)
local CLOTH, STRING, INSIDE = Color3.fromRGB(84, 86, 102), Color3.fromRGB(225, 40, 45), Color3.fromRGB(6, 6, 8)
local SHELL = { UpperTorso = V3(1.09, 1.03, 1.14), LowerTorso = V3(1.1, 1.25, 1.16), LeftUpperArm = V3(1.12, 1.04, 1.12), RightUpperArm = V3(1.12, 1.04, 1.12), LeftLowerArm = V3(1.12, 1.03, 1.12), RightLowerArm = V3(1.12, 1.03, 1.12) }
local ARCH = 11
function Avatar:hoodie(on, up)
	if not on then
		if self.worn then for _, p in self.worn do p.Parent = nil end end
		return
	end
	local s, w = self.s, self.worn
	if not w then
		w = {}
		self.worn = w
		for name in SHELL do local c = self.P[name]:Clone() c.Color = CLOTH w[name] = c end
		local function piece(n, c, sphere)
			local p = Instance.new("Part")
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.Material, p.Color = true, false, false, false, false, Enum.Material.SmoothPlastic, c
			if sphere then local m = Instance.new("SpecialMesh") m.MeshType, m.Parent = Enum.MeshType.Sphere, p end
			w[n] = p
		end
		piece("pocket", CLOTH) piece("collar", CLOTH) piece("s1", STRING) piece("s2", STRING)
		piece("back", CLOTH, true) piece("tip", CLOTH, true) piece("dark", INSIDE, true)
		for i = 1, ARCH do piece("arch" .. i, CLOTH) end
		w.mask = self.P.Head:Clone() w.mask.Color = INSIDE
		for _, d in w.mask:GetChildren() do if d:IsA("Decal") then d:Destroy() end end
		w.mask:FindFirstChildOfClass("SpecialMesh").Scale = V3(1.29, 1.27, 1.29)
		for n, p in w do p.Name = "Hoodie_" .. n end
	end
	for name, k in SHELL do
		local d = BODY_PARTS[name]
		w[name].Size, w[name].CFrame = d[2] * k * s, self.P[name].CFrame
		w[name]:FindFirstChildOfClass("SpecialMesh").Scale = d[2] / d[3] * k * s
	end
	local chest, head = self.P.UpperTorso.CFrame, self.P.Head.CFrame
	w.pocket.Size, w.pocket.CFrame = V3(1.25, .5, .1) * s, chest * CF(0, -.5 * s, -.6 * s)
	w.s1.Size, w.s1.CFrame = V3(.07, .62, .06) * s, chest * CF(-.24 * s, .5 * s, -.6 * s)
	w.s2.Size, w.s2.CFrame = V3(.07, .5, .06) * s, chest * CF(.24 * s, .56 * s, -.6 * s)
	w.collar.Size, w.collar.CFrame = V3(1.55, .3, 1.2) * s, chest * CF(0, .88 * s, .1 * s)
	local h = (chest * CF(0, .42 * s, .72 * s) * CFrame.Angles(1.95, 0, 0)):Lerp(head * CF(0, .04 * s, 0), up)
	local k = (.74 + .26 * up) * s
	local deep = .5 + .5 * up -- orqaga tushganda yig'ilib turadi
	local R = .86
	for i = 1, ARCH do -- gardish: yuzdan oldinga chiqib turadi
		local a = math.rad(-132 + (i - 1) * 264 / (ARCH - 1))
		local top = math.cos(a)
		w["arch" .. i].Size = V3(.44, .17, (1.3 + top * .16) * deep) * k
		w["arch" .. i].CFrame = h * CF(math.sin(a) * R * k, top * R * 1.03 * k, (-.2 - top * .1) * k) * CFrame.Angles(0, 0, -a)
	end
	w.back.Size, w.back.CFrame = V3(1.88, 1.94, 1.5 * deep) * k, h * CF(0, 0, .42 * k * deep)
	w.tip.Size, w.tip.CFrame = V3(1.3, 1.2, 1.1 * deep) * k, h * CF(0, .3 * k, .72 * k * deep) * CFrame.Angles(.5, 0, 0)
	w.dark.Size, w.dark.CFrame = V3(1.6, 1.6, .5) * k, h * CF(0, 0, -.12 * k) -- ichi qorong'i
	w.mask.Size, w.mask.CFrame = V3(2, 1, 1) * s, head
	for n, p in w do p.Parent = (n ~= "mask" or up > .55) and self.model or nil end
end

function Avatar:size(s)
	if math.abs(s - self.s) < .001 then return end
	self.s = s
	for name, d in BODY_PARTS do
		self.P[name].Size = d[2] * s
		if d[3] then self.M[name].Scale = d[2] / d[3] * s end
	end
end

local SPREAD = { LeftHand = 0, RightHand = 0, LeftLowerArm = .1, RightLowerArm = .1, LeftUpperArm = .22, RightUpperArm = .22, UpperTorso = .36, LowerTorso = .5,
	LeftUpperLeg = .56, RightUpperLeg = .56, LeftLowerLeg = .64, RightLowerLeg = .64, LeftFoot = .7, RightFoot = .7, Head = .74 }
local WHITE, BLACK, HEAD_DARK = Color3.fromRGB(242, 243, 243), Color3.fromRGB(38, 38, 45), Color3.fromRGB(112, 112, 120)
function Avatar:dark(v)
	if math.abs(v - (self.darkness or -1)) < .002 then return end
	self.darkness = v
	for name, at in SPREAD do
		self.P[name].Color = WHITE:Lerp(name == "Head" and HEAD_DARK or BLACK, math.clamp((v - at) / .26, 0, 1))
	end
end

local function limb(a, target, l1, l2, pole)
	local d = target - a
	local dir = d.Magnitude > 1e-3 and d.Unit or V3(0, -1, 0)
	local dist = math.clamp(d.Magnitude, math.abs(l1 - l2) + .05, (l1 + l2) * .998)
	local x = (l1 * l1 - l2 * l2 + dist * dist) / (2 * dist)
	local h = math.sqrt(math.max(0, l1 * l1 - x * x))
	local perp = pole - dir * pole:Dot(dir)
	perp = perp.Magnitude > 1e-3 and perp.Unit or V3(0, 0, 1)
	local mid, tip = a + dir * x + perp * h, a + dir * dist
	local axis = perp:Cross(dir).Unit
	local function rot(u) return CFrame.fromMatrix(Vector3.zero, axis, -u, axis:Cross(-u)) end
	return mid, tip, rot((mid - a).Unit), rot((tip - mid).Unit), (mid - a).Unit, (tip - mid).Unit
end

-- prujinalar: { tezlik, so'nish }. So'nish < 1 bo'lsa oxirida ozgina "ergashish" qoladi
local BODY, HEAD, HAND, LEG = { 15, .72 }, { 13, .68 }, { 26, .74 }, { 60, 1 }

--[[ p: cf (LowerTorso), face, lean, twist, roll, pitch, yaw, tilt, lhl/rhl (ko'krakka nisbatan qo'l),
 lh/rh (dunyodagi qo'l), lfl/rfl (oyoq), lfoot/rfoot (kaft burchagi), pole, knee ]]
function Avatar:pose(p, dt, t)
	local s, P, f = self.s, self.P, self.f
	local snap = self.snap
	self.snap = false
	local function spring(key, target, k)
		local st = f[key]
		if not st or snap then f[key] = { target, target * 0 } return target end
		local h = math.min(dt, 1 / 20) / 3
		for _ = 1, 3 do
			st[2] += ((target - st[1]) * (k[1] * k[1]) - st[2] * (2 * k[2] * k[1])) * h
			st[1] += st[2] * h
		end
		return st[1]
	end
	-- face: juda tez silliq almashadi, bosh bilan birga kichik turtki
	if p.face ~= self.faceName then
		self.faceName = p.face
		if not snap then
			if f.pitch then f.pitch[2] -= 1.5 end
			if f.lean then f.lean[2] -= .7 end
		end
	end
	for n, d in self.faceSet do
		local goal = n == self.faceName and 0 or 1
		if d.Transparency ~= goal then
			local step = snap and 1 or dt / .07
			d.Transparency += math.clamp(goal - d.Transparency, -step, step)
		end
	end
	-- tiriklik: nafas va mayda harakat
	local br = math.sin(t * 2.3)
	local n1, n2, n3 = math.noise(t * .55, 1.3), math.noise(t * .6, 7.7), math.noise(t * .5, 13.1)

	local root = p.cf * CFrame.Angles(0, 0, n3 * .03)
	P.LowerTorso.CFrame = root
	local lean, twist, roll = spring("lean", p.lean or 0, BODY), spring("twist", p.twist or 0, BODY), spring("roll", p.roll or 0, BODY)
	local chest = root * CF(0, .2 * s, 0) * CFrame.Angles(-(lean - br * .018), twist + n1 * .05, roll) * CF(0, (.849 + br * .012) * s, 0)
	P.UpperTorso.CFrame = chest
	local pitch, yaw, tilt = spring("pitch", p.pitch or 0, HEAD), spring("yaw", p.yaw or 0, HEAD), spring("tilt", p.tilt or 0, HEAD)
	P.Head.CFrame = chest * CF(0, .849 * s, 0) * CFrame.Angles(pitch * .75 + n2 * .09 + br * .012, yaw + n1 * .16, tilt + n3 * .1) * CF(0, .6 * s, 0)
	for _, side in { "Left", "Right" } do
		local L = side == "Left"
		local sx = L and -1 or 1
		local w = L and p.lh or not L and p.rh
		local goal = w and chest:PointToObjectSpace(w) / s or (L and p.lhl or not L and p.rhl) or V3(sx * 1.52, -1.02, -.15)
		local hand = spring(L and "lhl" or "rhl", goal, HAND)
		if not w then hand += V3(n1 * .05 * sx, br * .025, (L and n2 or n3) * .1) end
		local a = chest * V3(sx * 1.47 * s, .6 * s, 0)
		local pole = spring("pole", p.pole or V3(.1, -.4, 1), BODY)
		local mid, tip, r1, r2, u1, u2 = limb(a, chest * (hand * s), .774 * s, .94 * s, chest:VectorToWorldSpace(V3(sx * pole.X, pole.Y, pole.Z)))
		P[side .. "UpperArm"].CFrame = r1 + (a + u1 * .419 * s)
		P[side .. "LowerArm"].CFrame = r2 + (mid + u2 * .275 * s)
		P[side .. "Hand"].CFrame = r2 + tip
		local foot = spring(L and "lfl" or "rfl", (L and p.lfl or not L and p.rfl) or V3(sx * .5, -2.12, 0), LEG)
		local h = root * V3(sx * .498 * s, -.2 * s, 0)
		local knee = p.knee or V3(.06, .25, -1)
		local k, t2, q1, q2, w1, w2 = limb(h, root * (foot * s), .92 * s, 1.01 * s, root:VectorToWorldSpace(V3(sx * knee.X, knee.Y, knee.Z)))
		P[side .. "UpperLeg"].CFrame = q1 + (h + w1 * .471 * s)
		P[side .. "LowerLeg"].CFrame = q2 + (k + w2 * .413 * s)
		local fa = spring(L and "lfoot" or "rfoot", (L and p.lfoot or not L and p.rfoot) or 0, LEG)
		P[side .. "Foot"].CFrame = (root.Rotation * CFrame.Angles(fa, 0, 0) * CF(0, -.106 * s, 0)) + t2
	end
end
end
local player = Players.LocalPlayer
local V3, CF, RGB = Vector3.new, CFrame.new, Color3.fromRGB
local LIFE, GAME, HORROR, ARENA = CF(0, 3000, 0), CF(0, 3000, 3000), CF(0, 3000, 6000), CF(0, 3000, -3000) -- alohida joylar
local O = LIFE

local function clamp01(x) return math.clamp(x, 0, 1) end
local function lerp(a, b, u) return a + (b - a) * u end
local function ease(u) u = clamp01(u) return u * u * (3 - 2 * u) end
local function outBack(u) u = clamp01(u) - 1 return 1 + 2.7 * u ^ 3 + 1.7 * u ^ 2 end
local function span(b, a, c) return clamp01((b - a) / (c - a)) end
local function pulse(b, k) return math.exp(-(b % 1) * (k or 5)) end


local playing = false
local function play()
	if playing then return end
	playing = true
	cutsceneDone = false
	O = LIFE
	local camera = workspace.CurrentCamera
	local conn, bindName = {}, "HackerCutsceneStep"

	--==================== HOLATNI SAQLASH ====================
	local saved = {}
	local function set(obj, prop, value)
		table.insert(saved, { obj, prop, obj[prop] })
		obj[prop] = value
	end
	local oldFov, oldCF = camera.FieldOfView, camera.CFrame
	set(Lighting, "Ambient", RGB(70, 70, 76)) set(Lighting, "OutdoorAmbient", RGB(70, 70, 76))
	set(Lighting, "GlobalShadows", false) set(Lighting, "Brightness", 1.7) set(Lighting, "ExposureCompensation", 0) set(Lighting, "ClockTime", 10) set(Lighting, "GeographicLatitude", 0)
	set(Lighting, "EnvironmentDiffuseScale", 0) set(Lighting, "EnvironmentSpecularScale", 0)
	for _, e in Lighting:GetChildren() do if e:IsA("Atmosphere") then set(e, "Density", 0) end end
	for _, e in Lighting:GetChildren() do if e:IsA("BloomEffect") or e:IsA("DepthOfFieldEffect") or e:IsA("SunRaysEffect") then set(e, "Enabled", false) end end
	set(Lighting, "FogEnd", 1e6) set(Lighting, "FogStart", 1e6) set(Lighting, "ColorShift_Top", RGB(0, 0, 0)) set(Lighting, "ColorShift_Bottom", RGB(0, 0, 0))
	for _, e in Lighting:GetChildren() do if e:IsA("Sky") then set(e, "Parent", nil) end end -- o'yinning osmoni vaqtincha olinadi
	local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds") if clouds then set(clouds, "Enabled", false) end
	local sky = Instance.new("Sky")
	for _, side in { "Bk", "Dn", "Ft", "Lf", "Rt", "Up" } do sky["Skybox" .. side] = "rbxassetid://" .. (side == "Dn" and 6444884785 or side == "Up" and 6412503613 or 6444884337) end
	sky.Name, sky.Parent = "CutsceneSky", Lighting
	local grade = Instance.new("ColorCorrectionEffect") grade.Name = "CutsceneGrade" grade.Parent = Lighting

	local gui = Instance.new("ScreenGui")
	gui.Name, gui.IgnoreGuiInset, gui.ResetOnSpawn, gui.DisplayOrder = "HackerCutsceneGui", true, false, 1000
	local function full(color)
		local f = Instance.new("Frame")
		f.Size, f.BackgroundColor3, f.BackgroundTransparency, f.BorderSizePixel = UDim2.fromScale(1, 1), color, 1, 0
		f.Parent = gui
		return f
	end
	local flash, black = full(RGB(255, 255, 255)), full(RGB(0, 0, 0))
	black.ZIndex = 5
	gui.Parent = player:WaitForChild("PlayerGui")

	local hidden = {}
	local function keepClean()
		for _, g in player.PlayerGui:GetChildren() do
			if g:IsA("ScreenGui") and g ~= gui and g.Enabled then hidden[g] = true g.Enabled = false end
		end
		for _, e in Lighting:GetChildren() do
			if e:IsA("PostEffect") and e ~= grade and e.Enabled then set(e, "Enabled", false) end
		end
	end
	keepClean()
	pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.All, false)
	local frozen
	local function freeze(char)
		local hrp = char and char:WaitForChild("HumanoidRootPart", 5)
		if hrp and playing then frozen = { hrp, hrp.Anchored } hrp.Anchored = true end
	end
	task.spawn(freeze, player.Character)
	table.insert(conn, player.CharacterAdded:Connect(freeze))

	local void = Instance.new("Folder") void.Name = "CutsceneVoid"
	local FAR = CF(0, -4000, 0)
	local function color(c) return typeof(c) == "Color3" and c or RGB(c or 225, c or 225, c or 225) end
	local function newPart(kind, size, cf, c, mat)
		local p = Instance.new(kind == "Wedge" and "WedgePart" or "Part")
		if kind ~= "Wedge" then p.Shape = Enum.PartType[kind] end
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Material, p.Color, p.Size, p.CFrame, p.Parent = mat or Enum.Material.SmoothPlastic, color(c), size, cf, void
		return p
	end
	local NEON = Enum.Material.Neon
	-- HAYOT: qora bo'shliq va kichkina pol; HORROR ham qora quti ichida
	for _, at in { LIFE, HORROR } do
		for _, d in { { V3(400, 1, 400), V3(0, -60, 0) }, { V3(400, 1, 400), V3(0, 140, 0) }, { V3(1, 200, 400), V3(200, 40, 0) }, { V3(1, 200, 400), V3(-200, 40, 0) }, { V3(400, 200, 1), V3(0, 40, 200) }, { V3(400, 200, 1), V3(0, 40, -200) } } do
			newPart("Block", d[1], at + d[2], 0, NEON)
		end
	end
	local disc = newPart("Cylinder", V3(.2, 19, 19), LIFE * CF(0, -.1, 0) * CFrame.Angles(0, 0, math.pi / 2), 62, NEON)

	-- ROBLOX: baseplate, daraxtlar, uylar, bulutlar, lavali obby va yo'l
	local RAINBOW = { RGB(255, 78, 78), RGB(255, 160, 50), RGB(255, 222, 60), RGB(80, 210, 95), RGB(60, 165, 255), RGB(165, 100, 255) }
	local GOLD = RGB(255, 205, 45)
	do
		local function W(kind, x, y, z, sx, sy, sz, c, mat, rot) return newPart(kind, V3(sx, sy, sz), GAME * CF(x, y, z) * (rot or CF()), c, mat) end
		local function studs(p, face, tr)
			local g = Instance.new("Texture")
			g.Texture, g.Face, g.StudsPerTileU, g.StudsPerTileV, g.Transparency, g.Parent = "rbxassetid://6372755229", face, 8, 8, tr, p
		end
		studs(W("Block", 60, -.5, 0, 900, 1, 900, RGB(88, 168, 72)), Enum.NormalId.Top, .72)
		W("Block", 26, -.44, 0, 74, 1, 11, RGB(255, 98, 28)) -- lava
		for _, z in { -5.8, 5.8 } do W("Block", 26, .2, z, 75.5, .7, .8, RGB(120, 122, 130)) end
		for i = -2, 11 do
			studs(W("Block", i * 5, .6, 0, 2.8, 1.2, 2.8, RAINBOW[i % 6 + 1]), Enum.NormalId.Top, .7)
		end
		W("Block", 150, -.46, 0, 170, 1, 8, RGB(214, 196, 150)) -- yo'l
		W("Cylinder", 66, 4, 0, 8, .3, .3, 235, nil, CFrame.Angles(0, 0, math.pi / 2)) W("Block", 67.6, 6.9, 0, 3, 1.9, .15, RAINBOW[1]) -- marra bayrog'i
		local g = Random.new(11)
		for i = 1, 46 do
			local x, z = -50 + i * 6.4 + g:NextNumber(-2, 2), -g:NextNumber(11, 48)
			local k = g:NextNumber(.85, 1.35)
			W("Block", x, 2.4 * k, z, 1.1 * k, 4.8 * k, 1.1 * k, RGB(124, 82, 50))
			local c = i % 3 == 0 and RGB(66, 150, 62) or RGB(84, 184, 74)
			W("Block", x, 6 * k, z, 4.8 * k, 3.4 * k, 4.8 * k, c) W("Block", x, 8.4 * k, z, 3 * k, 2 * k, 3 * k, c)
		end
		for i = 1, 8 do -- uylar
			local x, c = -30 + i * 30, RAINBOW[i % 6 + 1]
			W("Block", x, 4.5, -24, 12, 9, 9, c:Lerp(RGB(255, 255, 255), .45))
			for _, sd in { 1, -1 } do W("Wedge", x + sd * 3.4, 11, -24, 10.4, 4, 6.8, RGB(190, 62, 52), nil, CFrame.Angles(0, sd * -math.pi / 2, 0)) end
			W("Block", x, 2.4, -19.4, 2.2, 4.8, .3, RGB(110, 72, 46)) W("Block", x + 3.7, 5, -19.4, 2.2, 2.2, .3, RGB(170, 225, 255)) W("Block", x - 3.7, 5, -19.4, 2.2, 2.2, .3, RGB(170, 225, 255))
		end
		for i = 1, 14 do W("Ball", -120 + i * 32, -14, -130 - i % 3 * 20, 70, 70, 70, RGB(96, 178, 84)) end
		for i = 1, 16 do
			local x, y, z = -130 + i * 28, 46 + i % 4 * 7, -150 - i % 3 * 24
			W("Block", x, y, z, 26, 6, 9, 255) W("Block", x + 3, y + 4.5, z, 14, 5, 8, 255)
		end
	end
	do -- HORROR: eski uy yo'lagi
		local function W(x, y, z, sx, sy, sz, c, mat, rot) return newPart("Block", V3(sx, sy, sz), HORROR * CF(x, y, z) * (rot or CF()), c, mat) end
		local g = Random.new(5)
		for i = 0, 74 do W(-24 + i * 1.6, -.25, 0, 1.54, .5, 10, RGB(84, 58, 42):Lerp(RGB(52, 36, 28), g:NextNumber())) end
		W(35, 5, -5.2, 122, 10.5, .5, RGB(98, 92, 104)) W(35, 1.2, -4.9, 122, 2.4, .2, RGB(66, 46, 36)) W(35, 2.45, -4.85, 122, .16, .34, RGB(48, 33, 26))
		for i = 0, 14 do
			local x = -22 + i * 8
			W(x, 5, -4.85, .7, 10, .5, RGB(58, 41, 33)) W(x, 9.6, 0, .6, .7, 10, RGB(58, 41, 33))
			if i % 2 == 0 then -- eshik
				W(x + 4, 3.2, -4.86, 3, 6.4, .3, RGB(74, 34, 30)) W(x + 4, 4.6, -4.7, 2, 2, .1, RGB(54, 24, 22)) W(x + 4, 1.8, -4.7, 2, 2, .1, RGB(54, 24, 22)) W(x + 5.1, 3.1, -4.6, .22, .22, .25, GOLD)
			else -- qiyshaygan rasm va taxta qoqilgan deraza
				W(x + 2.4, 5.6, -4.8, 1.7, 2.2, .16, RGB(120, 92, 44), nil, CFrame.Angles(0, 0, .14)) W(x + 2.4, 5.6, -4.7, 1.3, 1.8, .1, 28, nil, CFrame.Angles(0, 0, .14))
				W(x + 5.4, 5.2, -4.85, 2.4, 3.4, .1, RGB(70, 92, 150), NEON) for k = -1, 1 do W(x + 5.4, 5.2 + k * 1.05, -4.7, 3, .5, .14, RGB(80, 56, 42), nil, CFrame.Angles(0, 0, k * .12 + .06)) end
			end
		end
	end
	do -- OTISHMA: poligon
		local function W(x, y, z, sx, sy, sz, c, mat, rot) return newPart("Block", V3(sx, sy, sz), ARENA * CF(x, y, z) * (rot or CF()), c, mat) end
		W(60, -.5, 0, 900, 1, 900, RGB(206, 180, 134))
		W(60, -.46, 0, 260, 1, 16, RGB(150, 152, 158)) for i = 0, 25 do W(-60 + i * 10, .06, 7.4, 5, .04, .3, RGB(250, 215, 70)) end
		local g = Random.new(3)
		for i = 0, 15 do -- konteynerlar
			local x, c = -60 + i * 15, RAINBOW[({ 5, 2, 1, 4 })[i % 4 + 1]]:Lerp(RGB(90, 90, 95), .35)
			W(x, 3.2, -15, 12.5, 6.4, 6, c) for k = -5, 5 do W(x + k * 1.1, 3.2, -11.95, .35, 6, .14, c:Lerp(RGB(0, 0, 0), .22)) end
			if i % 3 == 1 then W(x + 2, 9.6, -16, 12.5, 6.4, 6, RAINBOW[i % 6 + 1]:Lerp(RGB(90, 90, 95), .4)) end
			local cx = x + g:NextNumber(-3, 3)
			W(cx, 1.3, -9.4, 2.6, 2.6, 2.6, RGB(168, 118, 66)) W(cx, 1.3, -8.08, 2.7, .35, .12, RGB(120, 80, 44)) W(cx, 1.3, -8.06, .35, 2.7, .12, RGB(120, 80, 44))
			if i % 2 == 0 then W(cx + 2.9, 1, -9.2, 2, 2, 2, RGB(180, 130, 76)) end
		end
		for i = 0, 5 do W(-40 + i * 40, 11, -24, 4, 22, 4, RGB(120, 122, 130)) W(-40 + i * 40, 22, -24, 7, 2.4, 7, RGB(90, 92, 100)) end
		for i = 1, 12 do W(-130 + i * 32, 44 + i % 4 * 6, -150 - i % 3 * 24, 26, 6, 9, 255) end
	end
	void.Parent = workspace

	-- monitor ramkasi va Roblox ekrani (yozuvsiz)
	local inGame, kicked, lag, wealth = false, 0, 0, 0
	local function fr(parent, x, y, w, h, c, z, radius, px)
		local f = Instance.new("Frame")
		f.AnchorPoint, f.Position = Vector2.new(.5, .5), UDim2.fromScale(x, y)
		f.Size = px and UDim2.fromOffset(w, h) or UDim2.fromScale(w, h)
		f.BackgroundColor3, f.BorderSizePixel, f.ZIndex, f.Parent = color(c), 0, z or 1, parent
		if radius then local u = Instance.new("UICorner") u.CornerRadius = UDim.new(radius, 0) u.Parent = f end
		return f
	end
	local function cross(parent, len, thick, c, z)
		for _, rot in { 45, -45 } do fr(parent, .5, .5, len, thick, c or 240, z or 5, .5, true).Rotation = rot end
	end
	local bezel = Instance.new("Frame")
	bezel.Size, bezel.BackgroundTransparency, bezel.Visible, bezel.Parent = UDim2.fromScale(1, 1), 1, false, gui
	fr(bezel, .5, .0125, 1, .025, 22, 4) fr(bezel, .5, .965, 1, .07, 22, 4) fr(bezel, .008, .5, .016, 1, 22, 4) fr(bezel, .992, .5, .016, 1, 22, 4)
	fr(bezel, .5, .966, 8, 8, RGB(90, 230, 120), 5, 1, true)
	for i = 0, 1 do -- Roblox yuqori tugmalari
		local b = fr(bezel, 0, 0, 44, 44, RGB(24, 25, 30), 2, 1, true)
		b.Position, b.BackgroundTransparency = UDim2.new(.016, 40 + i * 54, .025, 36), .2
		if i == 0 then local q = fr(b, .5, .5, 20, 20, 255, 3, nil, true) q.Rotation = 15 fr(q, .5, .5, 7, 7, RGB(24, 25, 30), 4, nil, true)
		else fr(b, .5, .45, 22, 15, 255, 3, .3, true) fr(b, .42, .66, 7, 7, 255, 3, nil, true).Rotation = 45 end
	end
	local badge = fr(bezel, 0, 0, 44, 44, 150, 2, 1, true) badge.Position = UDim2.new(.016, 148, .025, 36) fr(badge, .5, .4, 16, 16, 255, 3, .4, true) fr(badge, .5, .74, 24, 12, 255, 3, .4, true) -- akkaunt rangi
	local purse = fr(bezel, 0, 0, 190, 40, RGB(24, 25, 30), 2, .5, true) -- tanga hisobi (chiziq)
	purse.Position, purse.BackgroundTransparency = UDim2.new(.984, -115, .025, 36), .2
	fr(fr(purse, .12, .5, 26, 26, GOLD, 3, 1, true), .5, .5, 14, 14, RGB(225, 160, 20), 4, 1, true)
	local track = fr(purse, .59, .5, 130, 12, 70, 3, 1, true)
	local fill = fr(track, 0, .5, 1, 1, GOLD, 4, 1) fill.AnchorPoint = Vector2.new(0, .5)
	for i = 1, 5 do -- hotbar
		local b = fr(bezel, .5, .86, 52, 52, RGB(24, 25, 30), 2, .16, true)
		b.Position, b.BackgroundTransparency = UDim2.new(.5, (i - 3) * 58, .93, -36), .35
		if i == 1 then fr(b, .5, .5, 7, 34, 230, 3, .4, true).Rotation = 40 end
	end
	local net = fr(bezel, .13, .24, 170, 92, RGB(24, 25, 30), 2, .18, true) -- wifi yo'q: aylanma va qizil ustun
	net.BackgroundTransparency = .15
	local dots = {}
	for i = 1, 8 do local a = i / 8 * math.pi * 2 local d = fr(net, .27, .5, 9, 9, 255, 3, 1, true) d.Position = UDim2.new(.27, math.cos(a) * 22, .5, math.sin(a) * 22) dots[i] = d end
	for i = 1, 4 do local h = 10 + i * 10 local d = fr(net, .55 + i * .085, .5, 10, h, i == 1 and RGB(255, 70, 60) or 85, 3, .3, true) d.Position = UDim2.new(.55 + i * .085, 0, .5, 25 - h / 2) end
	local kick = fr(bezel, .5, .5, 1, 1, 0, 3) -- "o'yindan chiqarildi" oynasi
	kick.BackgroundTransparency = .45
	local card = fr(kick, .5, .48, 420, 250, RGB(57, 59, 61), 4, .05, true)
	local ring = fr(card, .5, .3, 84, 84, RGB(235, 70, 60), 5, 1, true) cross(ring, 54, 10, 255, 6)
	fr(card, .5, .6, 300, 10, 190, 5, 1, true) fr(card, .5, .68, 210, 10, 130, 5, 1, true) fr(card, .5, .86, 360, 36, 240, 5, .2, true)

	--==================== AVATAR (bitta) ====================
	local hero = Avatar.new(.68, FACES)
	local visible = false
	local dtNow, tNow = 1 / 60, 0
	task.spawn(function()
		local list = { LOGO }
		for _, d in hero.P.Head:GetChildren() do if d:IsA("Decal") then table.insert(list, d) end end
		ContentProvider:PreloadAsync(list)
	end)
	local shadow = newPart("Cylinder", V3(.03, 2, 2), FAR, 0)

	-- har kadrda kerakli bloklar
	local pool, used = { Block = {}, Cylinder = {}, Ball = {} }, { Block = 0, Cylinder = 0, Ball = 0 }
	local function part(kind, size, cf, c, mat, tr)
		used[kind] += 1
		local p = pool[kind][used[kind]]
		if not p then p = newPart(kind, size, FAR, c) pool[kind][used[kind]] = p end
		p.Size, p.CFrame, p.Color, p.Material, p.Transparency = size, O * cf, color(c), mat or Enum.Material.SmoothPlastic, tr or 0
		return p
	end
	local function box(x, y, z, sx, sy, sz, c, mat, tr) return part("Block", V3(sx, sy, sz), CF(x, y, z), c, mat, tr) end
	local function coin(pos, spin, k)
		k = k or 1
		local cf = CF(pos) * CFrame.Angles(0, spin, 0)
		part("Cylinder", V3(.16, 1, 1) * k, cf, GOLD) part("Cylinder", V3(.2, .62, .62) * k, cf, RGB(235, 165, 20))
	end

	local dim, glow = 1, nil
	local mood, hurtK, party = nil, 0, nil -- horror yorug'ligi 0..1; zarba qizili; RGB rang
	local pain = full(RGB(255, 30, 20)) pain.ZIndex = 1
	local aura = Instance.new("Highlight") -- qoraygan tananing RGB konturi
	aura.FillTransparency, aura.OutlineTransparency, aura.DepthMode, aura.Enabled = 1, .1, Enum.HighlightDepthMode.Occluded, false
	aura.Adornee, aura.Parent = hero.model, gui
	local function rgb(o, s) return Color3.fromHSV((tNow * .22 + (o or 0)) % 1, s or .85, 1) end
	-- har hackdan keyin tana ko'proq qorayadi
	local DARK = { { 0, 0 }, { 60.5, 0 }, { 68, .06 }, { 74, .06 }, { 76.4, .12 }, { 81, .12 }, { 84, .24 }, { 89, .24 }, { 92, .3 }, { 96.6, .3 }, { 99, .38 }, { 101, .38 }, { 104, .5 }, { 109, .5 }, { 111.4, .57 }, { 116.2, .57 }, { 118.6, .64 }, { 124, .64 }, { 128, .8 }, { 144, .8 }, { 160, 1 }, { 999, 1 } }
	local function darkAt(b)
		for i = 2, #DARK do
			local p, q = DARK[i - 1], DARK[i]
			if b < q[1] then return lerp(p[2], q[2], span(b, p[1], q[1])) end
		end
		return 1
	end
	--==================== KOMPYUTER ====================
	local screen = newPart("Block", V3(1.9, 1.4, .05), FAR, 0, NEON)
	local sg = Instance.new("SurfaceGui")
	sg.Face, sg.CanvasSize, sg.SizingMode, sg.LightInfluence, sg.ClipsDescendants = Enum.NormalId.Back, Vector2.new(380, 280), Enum.SurfaceGuiSizingMode.FixedSize, 0, true
	sg.Parent = screen
	local glass = fr(sg, .5, .5, 1, 1, 0, 0)
	local modes = {}
	for _, n in { "game", "play", "code", "x", "logo", "acc", "sell" } do local f = fr(sg, .5, .5, 1, 1, 0, 1) f.BackgroundTransparency, f.ClipsDescendants, f.Visible = 1, true, false modes[n] = f end
	-- kichik Roblox o'yini
	fr(modes.game, .5, .5, 1, 1, RGB(110, 190, 255), 1) fr(modes.game, .5, .8, 1, .16, RGB(92, 176, 76), 1) fr(modes.game, .5, .93, 1, .16, RGB(255, 92, 30), 1)
	local mini = {}
	for i = 1, 5 do mini[i] = fr(modes.game, 0, .82, .17, .2, RAINBOW[i], 2) end
	local man = fr(modes.game, .4, .5, 26, 34, 250, 3, nil, true) fr(man, .5, -.26, 18, 18, 250, 3, .3, true) fr(man, .25, 1.25, 11, 18, 225, 3, nil, true) fr(man, .75, 1.25, 11, 18, 225, 3, nil, true)
	-- dars videosi
	fr(modes.play, .5, .5, 1, 1, 24, 1) fr(modes.play, .5, .92, .9, .03, 90, 2) local seek = fr(modes.play, .05, .92, .3, .03, RGB(255, 50, 45), 3) seek.AnchorPoint = Vector2.new(0, .5)
	local btn = fr(modes.play, .5, .44, 130, 90, RGB(255, 50, 45), 2, .25, true)
	local tri = Instance.new("TextLabel")
	tri.BackgroundTransparency, tri.Size, tri.Text, tri.TextSize, tri.TextColor3, tri.ZIndex, tri.Parent = 1, UDim2.fromScale(1, 1), "▶", 60, RGB(255, 255, 255), 3, btn
	cross(modes.x, 130, 18, RGB(235, 70, 60), 2)
	local sgLogo = Instance.new("ImageLabel")
	sgLogo.Size, sgLogo.BackgroundColor3, sgLogo.BorderSizePixel, sgLogo.Image, sgLogo.ScaleType, sgLogo.Parent = UDim2.fromScale(1, 1), RGB(0, 0, 0), 0, LOGO, Enum.ScaleType.Crop, modes.logo
	local bars, lineRng = {}, Random.new(4) -- kod satrlari (harfsiz), uzluksiz yuqoriga suriladi
	for i = 0, 15 do
		local x = 20 + lineRng:NextInteger(0, 3) * 26
		for k = 1, 2 do
			local w = lineRng:NextInteger(40, 120)
			local f = fr(modes.code, 0, 0, w, 11, k == 1 and RAINBOW[i % 6 + 1] or 200, 2, .4, true)
			f.AnchorPoint = Vector2.zero
			table.insert(bars, { f, x, i, w })
			x += w + 12
		end
	end
	-- akkauntlar: har bandan keyin yangi rangli kepka
	local CAPS = { [0] = RGB(150, 155, 165), RGB(60, 150, 255), RGB(70, 205, 95), RGB(255, 150, 40), RGB(170, 95, 255), RGB(60, 215, 220), RGB(235, 45, 45) }
	local function accOf(b)
		for i, at in { 70.8, 78.4, 94.2, 99.9, 113.7, 121.3 } do if b < at then return i - 1 end end
		return 6
	end
	local function person(parent, x, y, k, c)
		local hold = fr(parent, x, y, 100 * k, 130 * k, 0, 3, nil, true) hold.BackgroundTransparency = 1
		fr(hold, .5, .78, 84 * k, 54 * k, c or 225, 3, .3, true) fr(hold, .5, .36, 54 * k, 54 * k, 245, 4, .4, true)
		return hold, fr(hold, .5, .17, 58 * k, 20 * k, 200, 5, .4, true)
	end
	local function tick(parent, k)
		local g = fr(parent, .92, .08, 58 * k, 58 * k, RGB(60, 200, 90), 6, 1, true)
		fr(g, .36, .58, 9 * k, 20 * k, 255, 7, .4, true).Rotation = -45 fr(g, .58, .48, 9 * k, 34 * k, 255, 7, .4, true).Rotation = 40
		return g
	end
	fr(modes.acc, .5, .5, 1, 1, RGB(28, 32, 44), 1)
	local oldCard, newCard = fr(modes.acc, .5, .5, 170, 200, RGB(58, 64, 82), 2, .08, true), fr(modes.acc, .5, .5, 170, 200, RGB(58, 64, 82), 2, .08, true)
	local _, oldCap = person(oldCard, .5, .5, 1.2) local _, newCap = person(newCard, .5, .5, 1.2)
	local oldX = fr(oldCard, .5, .5, 170, 200, 0, 6, .08, true) oldX.BackgroundTransparency = .45 cross(oldX, 150, 20, RGB(235, 60, 50), 7)
	local newOk = tick(newCard, 1)
	local function accUI(n, u) -- eski akkaunt o'chirilgan, yangisi ochiladi
		local go = ease(span(u, .28, .52))
		oldCard.Position, newCard.Position = UDim2.fromScale(.5 - go * 1.1, .5), UDim2.fromScale(1.6 - go * 1.1, .5)
		oldCap.BackgroundColor3, newCap.BackgroundColor3 = CAPS[n - 1], CAPS[n]
		local k = math.max(0, outBack(span(u, .6, .74)))
		newOk.Visible, newOk.Rotation = u > .6, (1 - k) * 60
	end
	fr(modes.sell, .5, .5, 1, 1, RGB(22, 28, 40), 1)
	local ware = fr(modes.sell, .23, .5, 126, 160, RGB(255, 150, 40), 2, .1, true) -- sotilayotgan hack
	fr(ware, .5, .5, 112, 146, 14, 3, .1, true)
	for i = 0, 5 do local w = 40 + i * 37 % 45 local f = fr(ware, .16, .18 + i * .13, w, 9, RAINBOW[i + 1], 4, .4, true) f.AnchorPoint = Vector2.new(0, .5) end
	local buyers = {}
	for i = 0, 5 do
		local x, y = .53 + i % 3 * .17, i < 3 and .3 or .72
		buyers[i] = { person(modes.sell, x, y, .55, RAINBOW[i + 1]), fr(modes.sell, x, y, 26, 26, GOLD, 8, 1, true), x, y }
		buyers[i][1]:GetChildren()[3].Visible = false
	end
	local function sellUI(u, c)
		ware.BackgroundColor3 = c
		ware.Size = UDim2.fromOffset(126 + pulse(u * 6, 4) * 12, 160 + pulse(u * 6, 4) * 12)
		for i, q in buyers do
			local at = .05 + i * .13
			q[1].Visible = u > at
			local k = ease(span(u, at + .06, at + .26))
			q[2].Visible, q[2].Position = k > 0 and k < 1, UDim2.fromScale(lerp(q[3], .23, k), lerp(q[4], .5, k))
		end
	end

	-- PC qismlari BITTALAB olinadi. AT = qism ochiladigan beat
	local G = { mon = 0, chair = 0, pc = 0, kb = 0, x = 0 }
	local AT = { mon = 87.5, chair = 107, pc = 131.5, kb = 138.5, x = 142.5 }
	local LIFT = .75 -- kreslo balandligi
	local nowB, wall = 0, true
	local function gearAt(b)
		nowB, wall = b, true
		for k, at in AT do G[k] = span(b, at, at + .4) end
		O = LIFE * CF(0, b >= AT.chair and LIFT or 0, 0)
	end
	local function boxed(k) return nowB >= AT[k] - .5 and nowB < AT[k] end -- quti ustiga tushgan
	local LIGHT = { game = .8, play = .5, code = .55, x = .16, logo = .45, acc = .6, sell = .6 }
	local function pc(mode, prog, hide)
		if G.mon > 0 then party = .12 * G.mon + .35 * G.pc + .2 * G.kb + .33 * G.x end
		local old = G.mon <= 0
		screen.CFrame, sg.Enabled = O * CF(0, 1.92, -2.32), not hide and not boxed("mon")
		screen.Transparency = (hide or boxed("mon")) and 1 or 0
		glow = LIGHT[mode] * (1 + math.noise(tNow * 3, 5) * .22)
		for n, f in modes do f.Visible = n == mode end
		if mode == "game" then
			local q = tNow * .55
			for i, f in mini do f.Position = UDim2.fromScale((i * .3 - q) % 1.5 - .2, .82) end
			local h = math.abs(math.sin(q / .3 * math.pi))
			man.Position = UDim2.fromScale(.4, .52 - h * .2)
		elseif mode == "play" then seek.Size = UDim2.fromScale(.9 * clamp01(prog or 0), .03)
			local k = 1 + math.sin(tNow * 5) * .05 btn.Size = UDim2.fromOffset(130 * k, 90 * k)
		elseif mode == "code" then
			local top = math.max(0, (prog or 0) - 9)
			for _, d in bars do
				local row = (d[3] - top) % 16
				local line = top + row
				local typed = clamp01((prog or 0) - line)
				d[1].Position, d[1].Size, d[1].Visible = UDim2.fromOffset(d[2], 18 + row * 25), UDim2.fromOffset(math.max(1, d[4] * typed), 11), typed > 0
			end
		end
		if G.x > 0 and wall then -- orqa devordagi RGB chiroqlar
			for i = -2, 2 do box(i * 3.2, 3.2, 6.5, .12, 5.4 * ease(G.x), .12, rgb(i * .12), NEON) end
		end
		if hide then return end
		-- stol
		local wood, up = 120, nowB >= AT.chair and LIFT or 0
		box(0, .92, -2.05, 5, .14, 2.2, wood) for _, sd in { -2.4, 2.4 } do box(sd, .43 - up / 2, -2.05, .16, .86 + up, 2, wood) end
		if G.x > 0 then box(0, .84, -.96, 4.8, .05, .05, rgb(.6), NEON) box(0, .84, -3.14, 4.8, .05, .05, rgb(.1), NEON) end
		-- monitor
		if boxed("mon") then -- quti ichida
		elseif old then
			box(0, 1.92, -2.8, 2.15, 1.65, .9, RGB(206, 200, 182)) box(0, 1.05, -2.8, 1.1, .14, .8, RGB(206, 200, 182))
		else
			local k, c = outBack(G.mon), RGB(52, 54, 64)
			box(0, 1.92, -2.43, 2.15 * k, 1.65 * k, .14, c) box(0, 1.05, -2.8, 1.1, .14, .8, c) box(0, 1.4, -2.62, .22, .8, .16, c)
			for _, sd in { -1, 1 } do box(sd * .78 * k, 1.92, -2.53, .07, 1.2 * k, .06, rgb(sd * .1), NEON) box(0, 1.92 + sd * .6 * k, -2.53, 1.56 * k, .07, .06, rgb(.25 + sd * .1), NEON) end
		end
		-- klaviatura, sichqoncha
		box(0, 1.03, -1.35, 1.5, .08, .5, G.kb > 0 and 24 or RGB(190, 185, 170))
		if G.kb > 0 then
			local k = outBack(G.kb)
			for r = 0, 2 do for i = 0, 9 do box((i - 4.5) * .145, 1.03 + .06 * k, -1.52 + r * .15, .12, .05 * k, .11, rgb(i * .07 + r * .05), NEON) end end
			box(1.12, 1.04, -1.3, .26 * k, .12, .4 * k, 24) box(1.12, 1.11, -1.42, .07, .03, .16, rgb(.5), NEON)
		end
		-- PC korpusi
		if boxed("pc") then
		elseif G.pc <= 0 then
			local c = RGB(206, 200, 182)
			box(1.86, 1.62, -2.2, .66, 1.26, 1.3, c)
			for _, z in { -2.87, -1.53 } do box(1.86, 2.05, z, .44, .1, .03, 90) box(1.86, 1.85, z, .44, .1, .03, 90) box(1.68, 1.2, z, .08, .08, .04, nowB % 1 < .5 and RGB(90, 220, 110) or 60) end
		else
			local k = outBack(G.pc)
			box(1.86, 1 + .85 * k, -2.2, .85, 1.7 * k, 1.5, RGB(46, 47, 56))
			for _, face in { { V3(0, 0, -2.97), 0 }, { V3(0, 0, -1.43), 0 }, { V3(1.42, 0, 0), 1 } } do
				for i = 0, 2 do
					local y = 1 + (.32 + i * .52) * k
					local at = face[2] == 0 and V3(1.86, y, face[1].Z) or V3(1.42, y, -2.2)
					local cf = CF(at) * (face[2] == 0 and CFrame.Angles(0, math.pi / 2, 0) or CF())
					part("Cylinder", V3(.05, .48 * k, .48 * k), cf, rgb(i * .15 + face[2] * .3), NEON) part("Cylinder", V3(.07, .34 * k, .34 * k), cf, 16)
					for q = 0, 1 do part("Block", V3(.08, .34 * k, .07), cf * CFrame.Angles(tNow * 9 + q * math.pi / 2, 0, 0), 70) end
				end
			end
		end
		if G.x > 0 then -- ikkinchi monitor
			local k = outBack(G.x)
			local cf = CF(-1.8, 1.92, -2.15) * CFrame.Angles(0, .5, 0)
			part("Block", V3(1.5 * k, 1.5 * k, .12), cf, 24) part("Block", V3(1.36 * k, 1.34 * k, .03), cf * CF(0, 0, .07), RGB(12, 14, 24), NEON)
			for i = 0, 8 do local l = .35 + (i * 37 % 9) * .07 part("Block", V3(l * k, .06, .02), cf * CF(-.55 + l / 2, (.52 - i * .13) * k, .1), RAINBOW[i % 6 + 1], NEON) end
			part("Block", V3(1.1 * k, .06, .04), cf * CF(0, .3, -.08), rgb(.4), NEON) part("Block", V3(1.1 * k, .06, .04), cf * CF(0, -.3, -.08), rgb(.7), NEON)
		end
	end
	local function chair(z, turn) -- o'yinchi kreslosi
		local c, red = CF(0, 0, z) * CFrame.Angles(0, turn, 0), RGB(222, 40, 48)
		part("Block", V3(2, .3, 1.7), c * CF(0, -.12, .05), 34) part("Block", V3(2.04, .1, 1.74), c * CF(0, -.2, .05), red)
		local bk = c * CF(0, 0, .82) * CFrame.Angles(.1, 0, 0)
		part("Block", V3(1.7, 2.2, .28), bk * CF(0, 1.1, .05), 34)
		for _, sd in { -1, 1 } do part("Block", V3(.34, 1.5, .42), bk * CF(sd * .98, 1.35, -.02) * CFrame.Angles(0, sd * -.3, 0), red) part("Block", V3(.08, 1.9, .05), bk * CF(sd * .55, 1.1, .21), rgb(.3 + sd * .1), NEON) end
		part("Block", V3(1.5, .26, .34), bk * CF(0, 2.22, .02), red)
		part("Cylinder", V3(.45, .3, .3), c * CF(0, -.45, .05) * CFrame.Angles(0, 0, math.pi / 2), 70)
		for i = 0, 2 do part("Block", V3(2, .1, .2), c * CF(0, -.66, .05) * CFrame.Angles(0, i * math.pi / 3, 0), 50) end
	end

	-- logo plitkasi
	local tile = newPart("Block", V3(1.8, 1.8, .1), FAR, 0)
	local tg = Instance.new("SurfaceGui")
	tg.Face, tg.CanvasSize, tg.SizingMode, tg.LightInfluence, tg.Parent = Enum.NormalId.Front, Vector2.new(512, 512), Enum.SurfaceGuiSizingMode.FixedSize, 0, tile
	local ti = Instance.new("ImageLabel")
	ti.Size, ti.BackgroundTransparency, ti.Image, ti.Parent = UDim2.fromScale(1, 1), 1, LOGO, tg
	local bigLogo = Instance.new("ImageLabel")
	bigLogo.AnchorPoint, bigLogo.Position, bigLogo.Size = Vector2.new(.5, .5), UDim2.fromScale(.5, .5), UDim2.fromScale(1, 1)
	bigLogo.BackgroundTransparency, bigLogo.Image, bigLogo.ScaleType, bigLogo.ZIndex, bigLogo.Visible = 1, LOGO, Enum.ScaleType.Fit, 6, false
	bigLogo.Parent = gui

	--==================== HARAKAT ====================
	local H = 2.39 -- tik turganda tos balandligi
	-- KAYFIYAT borgan sari jahldor: quvonch > istehzo > sovuq nigoh > g'azab
	local function anger() return ease(span(nowB, 90, 150)) end
	local MADDER = {
		{ 94, { neutral = "focus" } },
		{ 101, { neutral = "focus", happy = "smirk" } },
		{ 109, { neutral = "focus", happy = "focus", smirk = "focus", worried = "angry", tired = "angry" } },
		{ 118.6, { neutral = "angry", happy = "angry", smirk = "angry", focus = "angry", worried = "angry", tired = "angry" } },
	}
	local function mad(face)
		for i = #MADDER, 1, -1 do if nowB >= MADDER[i][1] then return MADDER[i][2][face] or face end end
		return face
	end
	-- (x, z) ga qo'yadi, (dx, dz) tomonga qaratadi; ground = oyoq ostidagi balandlik, up = sakrash
	local function put(x, z, dx, dz, p, ground, up)
		visible = true
		p.face = mad(p.face)
		local rage = anger()
		if rage > 0 and p.face ~= "sad" then -- jahldan titraydi, boshini egib qoshi ostidan qaraydi
			local q = rage * rage
			p.lean = (p.lean or 0) + .06 * rage
			p.pitch = (p.pitch or 0) - .1 * rage + math.noise(tNow * 17, 2) * .07 * q
			p.tilt = (p.tilt or 0) + math.noise(tNow * 15, 8) * .08 * q
			p.twist = (p.twist or 0) + math.noise(tNow * 13, 4) * .06 * q
		end
		ground, up = ground or 0, up or 0
		local s = hero.s
		local pos = V3(x, ground + up + (H + (p.y or 0)) * s, z)
		p.cf = O * CFrame.lookAt(pos, pos + V3(dx, 0, dz)) * (p.off or CF())
		hero:pose(p, dtNow, tNow)
		local r = 2.5 * s * math.clamp(1 - up * .16, .35, 1)
		shadow.Size, shadow.CFrame, shadow.Transparency = V3(.03, r, r), O * CF(x, ground + .035, z) * CFrame.Angles(0, 0, math.pi / 2), p.noShadow and 1 or .62
	end
	-- qadam: ph har 1 ga oshganda bitta qadam. S = qadam uzunligi, run = 0 yurish, 1 yugurish
	local function gait(p, ph, S, run)
		run = run or 0
		local drop = .1 + run * .16
		local bob = -math.cos(ph * math.pi * 2) * (.045 + run * .07)
		local function leg(o, sx)
			local f = (ph * .5 + o) % 1
			if f < .5 then
				local k = f * 2
				return V3(sx * .46, -2.12 + drop - bob, lerp(-S, S, k)), lerp(.3, -.35, k)
			end
			local k = (f - .5) * 2
			return V3(sx * .44, -2.12 + drop - bob + math.sin(k * math.pi) * (.38 + run * .55), lerp(S, -S, ease(k))), -.75 * math.sin(k * math.pi) * (1 - k * .6)
		end
		p.lfl, p.lfoot = leg(0, -1)
		p.rfl, p.rfoot = leg(.5, 1)
		local a = math.cos(ph * math.pi)
		local function arm(sx, q) return V3(sx * 1.5, -.98 + math.abs(q) * .1, -.12 - q * .6):Lerp(V3(sx * 1.2, -.25 + q * .5, -.2 - q * .85), run) end
		p.lhl, p.rhl = p.lhl or arm(-1, -a), p.rhl or arm(1, a)
		p.twist = (p.twist or 0) + a * (.1 + run * .14)
		p.yaw = (p.yaw or 0) - a * (.07 + run * .1)
		p.roll = (p.roll or 0) + math.sin(ph * math.pi) * .035
		p.lean = (p.lean or 0) + run * .2
		p.y = -drop + bob
		return p
	end
	-- yoshi: yillar o'tib ulg'ayadi (faqat o'tirgan sahnalarda ko'rinadi)
	local function age(b)
		local s = .68
		for _, k in { { 57.5, .76 }, { 73, .81 }, { 95.8, .91 }, { 106.4, 1 } } do s = lerp(s, k[2], ease(span(b, k[1] - .35, k[1] + .35))) end
		hero:size(s)
	end
	-- o'tirish: avval polda, kreslo olgach kresloda; speed bo'lsa klaviaturada yozadi
	local function sit(p, speed, turn)
		if nowB >= 48 then age(nowB) end
		turn = turn or 0
		local t, s = tNow, hero.s
		local z = (s - .68) * .5
		if nowB >= AT.chair then
			z += .3
			p.lfl, p.rfl, p.knee = V3(-.45, -1.24, -.85), V3(.45, -1.24, -.78), V3(.1, .5, -1)
			chair(z, turn)
		else
			p.lfl, p.rfl, p.knee = V3(.32, -.5, -.62), V3(-.32, -.5, -.86), V3(1, .3, -.5)
		end
		p.lean = (p.lean or .24) + math.sin(t * 1.3) * .02
		p.roll = (p.roll or 0) + math.sin(t * .9) * .025
		if speed then
			local a, d = math.sin(t * 15 * speed), math.sin(t * 19 * speed + 2)
			local w1, w2 = math.noise(t * 1.7, 3) * .5, math.noise(t * 1.7, 9) * .5
			if not p.lhl then p.lh = O * V3(-.45 + w1, 1.17 + math.max(0, a) * (.16 + .3 * anger()), -1.3 + w2 * .3) end
			if not p.rhl then p.rh = O * V3(.45 + w2, 1.17 + math.max(0, d) * (.16 + .3 * anger()), -1.3 + w1 * .3) end
			p.pitch = (p.pitch or 0) + a * .02
			p.yaw = (p.yaw or 0) + w1 * .3
		end
		p.y = -1.64
		p.noShadow = true
		put(0, z, -math.sin(turn), -math.cos(turn), p)
	end


	--==================== KAMERA ====================
	local cam = { from = V3(), to = V3(), fov = 50, shake = 0, punch = 0, roll = 0 }
	local function shot(a, b, c, d, u, fov, fov2)
		cam.from, cam.to = a:Lerp(c or a, u), b:Lerp(d or b, u)
		cam.fov = lerp(fov, fov2 or fov, u)
	end

	--==================== SAHNALAR ====================
	local SHOTS = {}
	local function add(a, b, fn, cont) table.insert(SHOTS, { a, b, fn, cont }) end
	local function game_(where) inGame, O = true, where or GAME end

	-- OTISHMA qismlari
	local function shards(pos, k, c)
		if k <= 0 or k > 1 then return end
		for i = 1, 8 do
			local a = i * 2.4
			local sp = 2.5 + i % 3
			local s = .34 * (1 - k)
			part("Block", V3(s, s, s), CF(pos + V3(math.abs(math.cos(a)) * sp * k, math.sin(a) * sp * k + k * 2 - 5 * k * k, math.cos(a * 1.7) * sp * k)) * CFrame.Angles(k * 9, i, k * 6), c)
		end
	end
	local function target(pos, since, turn) -- since: urilganidan beri beat
		local k = since > 0 and clamp01(since * 2.6) or 0
		local base = CF(pos.X, 0, pos.Z) * CFrame.Angles(0, turn or 0, 0) * CFrame.Angles(0, 0, -1.5 * k * k)
		part("Block", V3(.18, pos.Y, .18), base * CF(0, pos.Y / 2, 0), RGB(96, 70, 48))
		for i, d in { 2.2, 1.6, 1, .42 } do part("Cylinder", V3(.14 + i * .05, d, d), base * CF(0, pos.Y, 0), i % 2 == 1 and RGB(235, 48, 44) or 250) end
		shards(pos, since * 1.6, RGB(255, 190, 60))
	end
	local function gun(at, fire, tracer)
		local hp = O:PointToObjectSpace(hero.P.RightHand.Position)
		local s = hero.s
		local cf = CFrame.lookAt(hp, at) * CFrame.Angles(fire * .16, 0, 0)
		part("Block", V3(.24, .36, 1.7) * s, cf * CF(0, .18 * s, -.55 * s), 44) part("Block", V3(.13, .13, .9) * s, cf * CF(0, .22 * s, -1.7 * s), 28)
		part("Block", V3(.18, .6, .3) * s, cf * CF(0, -.22 * s, -.75 * s), 30) part("Block", V3(.1, .16, .5) * s, cf * CF(0, .44 * s, -.5 * s), RGB(80, 220, 255), NEON)
		if fire > .25 then
			local m = cf * CF(0, .22 * s, -2.25 * s)
			part("Ball", V3(1, 1, 1) * fire * .95 * s, m, RGB(255, 215, 90), NEON)
			if tracer then local d = (at - m.Position).Magnitude part("Block", V3(.09, .09, d), CFrame.lookAt(m.Position, at) * CF(0, 0, -d / 2), RGB(255, 235, 140), NEON, .25) end
		end
	end
	local function rifle(p, fire)
		p.rhl, p.lhl, p.pole = V3(.6, .3, -1.05 + fire * .3), V3(-.3, .25, -1.3 + fire * .3), V3(.5, -.8, .3)
		return p
	end

	-- HORROR qismlari
	local function eyes(pos, size, look)
		local cf = CFrame.lookAt(pos, look or pos + V3(1, 0, 0))
		local blink = (tNow * .7) % 1 < .06 and .15 or 1
		for _, sd in { -1, 1 } do part("Ball", V3(size, size, size) * blink, cf * CF(sd * size * .95, 0, 0) , RGB(255, 24, 16), NEON) end
	end
	local function torch(on)
		local hp = O:PointToObjectSpace(hero.P.RightHand.Position)
		local cf = CF(hp) * CFrame.Angles(0, math.noise(tNow * 1.4, 4) * .35, math.noise(tNow * 1.1, 8) * .25 - .05)
		part("Cylinder", V3(.9, .26, .26), cf * CF(.25, .1, 0), 40)
		if on then
			part("Cylinder", V3(.06, .3, .3), cf * CF(.74, .1, 0), RGB(255, 244, 200), NEON)
			for i = 1, 12 do part("Cylinder", V3(i * .5, .2 + i * .13, .2 + i * .13), cf * CF(.7 + i * .25, .1, 0), RGB(255, 238, 180), NEON, .975) end
		end
	end

	-- 0-4 HAYOT: yolg'iz, boshini egib yuradi
	add(0, 4, function(b, t, u)
		hero:size(.68)
		dim = .75
		local x = 3.4 - b * 1.45
		put(x, 0, -1, 0, gait({ face = "lonely", pitch = -.3, lean = .12, yaw = -.8 }, b * 1.5, .7))
		shot(V3(1.2, 2.3, -8.5), V3(x * .5, 1.7, 0), V3(-1.6, 2.1, -7), nil, u, 46)
	end)
	-- 4-8: kompyuter yonadi va yuzi yorishadi
	add(4, 8, function(b, t, u)
		pc("game", 0, true)
		local on = ease(span(b, 4.8, 5.3))
		glow *= .08 + on * .92
		dim = .2
		sit({ face = b < 5.4 and "lonely" or b < 6.6 and "neutral" or "happy", pitch = lerp(-.28, .04, ease(span(b, 5, 5.8))), lean = lerp(.14, .32, on), tilt = math.sin(b * math.pi * .5) * .06 * on }, .9)
		shot(V3(1.5, 2.1, -4.4), V3(0, 1.75, -.3), V3(.4, 1.95, -3.3), nil, ease(u), 42)
	end)
	-- 8-12: ekranda Roblox; kamera ichiga kiradi
	local function dive(b, a, c, mode, prog, face)
		dim = .22
		pc(mode, prog)
		sit({ face = face, lean = .3 }, 1.3)
		local e = span(b, a, c)
		shot(V3(2.6, 3.3, 1.5):Lerp(V3(2.5, 5, .2), clamp01((hero.s - .68) / .32)), V3(0, 1.95, -2.3), V3(0, 1.92, -.85), V3(0, 1.92, -2.3), e * e * e, 46)
	end

	add(8, 10, function(b, t, u)
		dim = .22
		pc("game")
		sit({ face = "happy", lean = .3, tilt = math.sin(b * math.pi) * .07 }, 1.3)
		shot(V3(-5, 3, -3.6), V3(0, 1.6, -1), V3(-4.2, 2.8, -4.4), nil, u, 46)
	end)
	add(10, 12, function(b) dive(b, 10, 12, "game", 0, "happy") end)

	-- ROBLOX: obby. Balandlik x dan hisoblanadi, shuning uchun yugurish va sakrash uzluksiz
	local function hop(x)
		local f = ((x + .7) / 5) % 1
		local k = (f - .35) / .65
		return k > 0 and 8.4 * k * (1 - k) or 0, k > 0 and math.sin(k * math.pi) or 0
	end
	local function obby(x, b, p, drop)
		local y, air = hop(x)
		gait(p, b * 3, 1.05, 1)
		local w = ease(air * 1.6)
		p.lfl, p.rfl = p.lfl:Lerp(V3(-.46, -1.45, -.75), w), p.rfl:Lerp(V3(.46, -1.95, .55), w)
		p.lfoot, p.rfoot = lerp(p.lfoot, -.3, w), lerp(p.rfoot, -.6, w)
		p.lhl, p.rhl = p.lhl:Lerp(V3(-1.75, 1.95, .1), w), p.rhl:Lerp(V3(1.75, 1.95, .1), w)
		p.lean = p.lean * (1 - w * .6)
		p.noShadow = air > .25
		put(x, 0, 1, 0, p, 1.2, y - (drop or 0))
		return y
	end
	local function coins(x, from, to) -- sakrash cho'qqisidagi tangalar
		for i = from, to do
			local cx = i * 5 + 2.7
			local got = x > cx - .1
			local k = got and clamp01((x - cx) / 2) or 0
			if k < 1 then coin(V3(cx, 5.1 + ease(k) * 2, 0), tNow * 4 + k * 12, 1 - k * .9) end
		end
	end
	-- 12-20: zo'r o'ynaydi, har beatda bitta platforma
	add(12, 16, function(b, t, u)
		game_() hero:size(.68)
		local x = (b - 12) * 5 - .7
		wealth = .1 + u * .25
		coins(x, 0, 9)
		obby(x, b, { face = "happy", yaw = -.35 })
		shot(V3(x + 2.5, 5, 11), V3(x + 1.2, 3.1, 0), V3(x + 5, 4.4, 9.6), nil, ease(u), 46)
	end)
	local SPOT = {}
	for i = 0, 40 do SPOT[i] = V3(i * 3.2 + 8.5, 2.7 + i % 3 * .55, ({ -2.4, .6, -1, 1.6 })[i % 4 + 1]) end
	local function shooter(b, b0, face, tracer) -- yugurib, har beatda bitta nishonni uradi
		local q = b - b0
		local x = q * 3.2
		local e = ease((q + .7) % 1 * 3.2)
		local n = math.floor(q + .7)
		local at = (n > 0 and SPOT[n - 1] or SPOT[n]):Lerp(SPOT[n], e)
		local fire = math.exp(-(q % 1) * 7)
		put(x, 0, 1, 0, gait(rifle({ face = face, yaw = -.3, pitch = -.02 }, fire), b * 2, .95, .45))
		gun(at, fire, tracer ~= false)
		return x, fire
	end
	add(16, 20, function(b, t, u)
		game_(ARENA) hero:size(.68)
		wealth = .35 + u * .25
		local q = b - 16
		for i = 0, 6 do target(SPOT[i], q - i) end
		local x, fire = shooter(b, 16, b < 18 and "focus" or "happy")
		cam.shake = fire * .035
		shot(V3(x + 2, 3.7, 9.5), V3(x + 3.6, 2.3, 0), V3(x + 5.6, 3, 7), V3(x + 2.8, 2.2, 0), ease(u), 48)
	end)

	-- lavaga tushib ketish: q = tusha boshlagandan beri beat
	local function sink(x, q, p)
		local s = q * BEAT
		local y = hop(x)
		gait(p, q * 5, .8, 1)
		p.lhl, p.rhl = V3(-1.75, 1.1 + math.sin(q * 16) * .7, -.3), V3(1.75, 1.1 + math.cos(q * 16) * .7, -.3)
		p.roll, p.lean, p.pitch, p.noShadow = math.sin(q * 9) * .18, -.12, .25, true
		local h = 1.2 + y - 34 * s * s
		put(x, 0, 1, 0, p, 1.2, h - 1.2)
		if h < .2 then
			local ts = s - math.sqrt((1 + y) / 34)
			for i = 1, 9 do
				local a = i * 2.4
				local r, yy = ts * (3 + i % 3), ts * (9 + i % 4 * 2) - 24 * ts * ts
				if yy > -.4 then part("Block", V3(.45, .45, .45), CF(x + math.cos(a) * r, yy + .1, math.sin(a) * r) * CFrame.Angles(ts * 9, i, 0), i % 2 == 0 and RGB(255, 150, 40) or RGB(255, 90, 24), NEON) end
			end
		end
	end
	-- 20-23.4: internet uziladi: uni orqaga tortib tashlaydi, keyin lavaga tushadi
	add(20, 23.4, function(b, t, u)
		game_() hero:size(.68)
		wealth = .6
		lag = b > 20.5 and 1 or 0
		local q = b - 20
		local x0 = 29.3
		local function path(q) -- oldinga 1 sakrash, silliq orqaga; ikki marta
			local f = q % 1.1
			return x0 + (f < .85 and f * 5 or lerp(4.25, 0, ease((f - .85) / .25)))
		end
		if q < 2.75 then obby(path(q), b, { face = q < .8 and "happy" or q < 1.6 and "worried" or "shocked", yaw = -.45 })
		else sink(path(2.75), q - 2.75, { face = "shocked", yaw = -.5 }) end
		shot(V3(35, 4.6, 9.5), V3(31.4, 2.9, 0), V3(34.4, 4, 8), nil, ease(u), 46)
	end)
	-- 23.4-28 HAYOT: ishonmaydi, boshini ushlaydi
	add(23.4, 28, function(b, t, u)
		dim = .2
		pc("x", 0, true) glow = .5
		local p = { face = b < 24.4 and "shocked" or b < 26 and "worried" or "sad", lean = b < 24.4 and -.02 or .22, pitch = b < 24.4 and .1 or -.2 }
		if b > 24.6 then
			p.lhl, p.rhl, p.pole = V3(-.72, 1.35, -.35), V3(.72, 1.35, -.35), V3(1, -.3, -.1)
			p.yaw = math.sin((b - 24.6) * math.pi * 1.1) * .28 * (1 - span(b, 27, 28))
		end
		sit(p, b < 24.6 and 1.2 or 0)
		shot(V3(.9, 2.1, -4.2), V3(0, 1.8, -.3), V3(.2, 1.95, -3.3), nil, ease(u), 42)
	end)
	-- 28-30: horror. Lag bo'lib qotadi, orqasidagi qizil ko'zlar yetib oladi
	add(28, 30, function(b, t, u)
		game_(HORROR) hero:size(.68)
		wealth = .5
		local q = b - 28
		lag = q > .7 and 1 or 0
		mood = q < 1.5 and .1 + math.max(0, math.noise(t * 6, 2)) * .16 or 0
		local x = 6 + q * 1.7
		local back = ease(span(q, .75, 1.1))
		local p = gait({ face = q < .9 and "worried" or "shocked", yaw = -.35 + back * -.9, lean = .08 - back * .16 }, b * 2, .6)
		p.rhl, p.lhl = V3(.95, -.15, -1.15), V3(-1.1, -.2 + back * .5, -.75)
		put(x, 0, 1, 0, p)
		torch(q < 1.45 and math.noise(t * 9, 1) > -.25)
		local a, c = V3(x + 5.4, 2.7, 4.6), V3(x + 4.4, 2.5, 3.8)
		local cp = a:Lerp(c, u)
		local rush = span(q, 1.4, 1.95) ^ 2
		local from = V3(x - 13 + ease(span(q, .2, 1.4)) * 6, 3.7 + math.sin(t * 3) * .12, -1.6)
		eyes(from:Lerp(cp + V3(-1.5, -.1, -1.2), rush), .34 + rush * .3, cp)
		cam.shake = rush * .12
		shot(a, V3(x - .4, 2.1, 0), c, nil, u, 50)
	end)
	-- 30-32: otishma, lekin internet yo'q: uning o'qi tegmaydi, turret esa uradi
	local function turret(x, at, fire)
		local h = V3(x, 2.5, -.6) -- turret boshi
		part("Cylinder", V3(1.6, 1.5, 1.5), CF(x, .8, -.6) * CFrame.Angles(0, 0, math.pi / 2), 70)
		local cf = CFrame.lookAt(h, at)
		part("Block", V3(1.5, 1.2, 1.7), cf, 52) part("Block", V3(.9, .3, .1), cf * CF(0, .2, -.88), RGB(255, 30, 20), NEON)
		for _, sd in { -1, 1 } do part("Block", V3(.24, .24, 1.6), cf * CF(sd * .5, -.25, -1.3 + fire * .3), 30) end
		if fire > .2 then
			local m = (cf * CF(0, -.25, -2.2)).Position
			part("Ball", V3(1, 1, 1) * fire, CF(m), RGB(255, 120, 50), NEON)
			local d = (at - m).Magnitude part("Block", V3(.14, .14, d), CFrame.lookAt(m, at) * CF(0, 0, -d / 2), RGB(255, 60, 40), NEON, .15)
		end
	end
	add(30, 32, function(b, t, u)
		game_(ARENA) hero:size(.68)
		local q = b - 30
		lag = 1
		wealth = .5 - u * .3
		local hit = q >= .9
		local fire = hit and math.exp(-((q - .9) * 4 % 1) * 3) * (q < 1.7 and 1 or 0) or 0
		hurtK = fire
		local x = 60 + math.min(q, .95) * 3
		local k = ease(span(q, 1.05, 1.6))
		if k <= 0 then
			put(x, 0, 1, 0, gait(rifle({ face = "angry", yaw = -.35 }, pulse(q * 2, 7)), b * 2, .95, .45))
			gun(V3(75, 5, -4), pulse(q * 2, 7), false)
		else
			put(x - k * .8, 0, 1, 0, { face = "hurt", off = CFrame.Angles(1.45 * k, 0, 0), y = -1.85 * k + math.sin(k * math.pi) * .15, noShadow = true, yaw = -.3, lhl = V3(-1.9, .8, -.5), rhl = V3(1.9, .6, -.6), lfl = V3(-.6, -2, -.4 * k), rfl = V3(.55, -2.1, .1) })
		end
		turret(69.6, V3(x, 2.1 - k * 1.2, 0), fire)
		cam.shake = fire * .08
		shot(V3(x + 5.5, 3.6, 8.4), V3(x + 3.3, 2, 0), V3(x + 4, 2.8, 7.2), V3(x + 1.4, 1.2, 0), ease(u), 48)
	end)

	-- 32-36 HAYOT: xafa, keyin jahl bilan stolni uradi
	add(32, 36, function(b, t, u)
		dim = .2
		pc("x", 0, true) glow = .5
		local p = { face = b < 34 and "sad" or "angry", lean = b < 34 and .34 or .16, pitch = b < 34 and -.34 or .05 }
		if b < 34 then p.lhl, p.rhl = V3(-1.1, -1, -.75), V3(1.1, -1, -.75) p.yaw = math.sin(b * 2.2) * .1
		else
			local up = ease(span(b, 34.2, 34.8)) * (1 - ease(span(b, 34.95, 35.1)))
			p.lhl, p.rhl = V3(-.95 - up * .75, -.75 + up * 2.1, -.95 + up * .3), V3(.95 + up * .75, -.75 + up * 2.1, -.95 + up * .3)
			p.lean += -up * .2 + (b > 35 and .14 or 0)
			cam.shake = b > 35.08 and math.exp(-(b - 35.08) * 5) * .1 or 0
		end
		sit(p)
		shot(V3(-1, 2.1, -4.6), V3(0, 1.8, -.3), V3(-.2, 2, -3.4), nil, ease(u), 42)
	end)
	-- 36-40: xonada aylanib o'ylaydi
	add(36, 40, function(b, t, u)
		pc("x")
		glow, dim = nil, .6
		local a = lerp(1.25, 3.95, u)
		local x, z = 3.5 * math.sin(a), -1 + 3.3 * math.cos(a)
		local d = V3(3.5 * math.cos(a), 0, -3.3 * math.sin(a)).Unit
		local p = { face = b < 37.7 and "angry" or "neutral", pitch = -.1, lean = .1, yaw = -.75 * ease(span(a, 2, 3)) }
		if b > 37.6 then p.rhl, p.pole = V3(.2, .72, -.95), V3(.6, -.8, .1) end
		put(x, z, d.X, d.Z, gait(p, b * 2, .85))
		shot(V3(1.6, 3.2, -10.5), V3(x * .35, 1.5, -1.5), V3(-1.2, 3, -9.8), nil, u, 46)
	end)

	-- 40-48: yaxshi internet ko'p tanga turadi, unda esa bitta
	local function router()
		box(1.6, 1.25, 0, 3.4, .16, 1.6) box(.1, .6, 0, .16, 1.2, 1.4) box(3.1, .6, 0, .16, 1.2, 1.4)
		box(2.4, 1.52, 0, 1.3, .36, .8, 60) box(1.95, 2.1, .2, .09, .9, .09, 60) box(2.85, 2.1, .2, .09, .9, .09, 60)
		for i = 1, 4 do box(2.85 - i * .18, 2.5 + i * .09 + math.sin(tNow * 2) * .04, -.1, .13, .1 + i * .18, .08, RGB(70, 225, 110), NEON) end
		for i = 0, 11 do part("Cylinder", V3(.12, .62, .62), CF(.8 + math.sin(i * 2.3) * .04, 1.4 + i * .125, -.2) * CFrame.Angles(0, 0, math.pi / 2), i % 2 == 0 and GOLD or RGB(235, 165, 20)) end
	end
	local function flip(p, x, dx, b) -- tangani otib ushlaydi (har 2 beatda)
		p.rhl = V3(.75, -.2 + pulse(b * .5, 9) * .35, -1.1)
	end
	local function flying(b)
		local hp = LIFE:PointToObjectSpace(hero.P.RightHand.Position)
		local k = math.min(1, (b * .5 % 1) * 1.5)
		local pos = hp + V3(0, .42 + 5.2 * k * (1 - k), 0)
		part("Cylinder", V3(.09, .44, .44), CF(pos) * CFrame.Angles(k * math.pi * 4, 0, math.pi / 2), GOLD)
	end
	add(40, 44, function(b, t, u)
		hero:size(.68)
		dim = .85
		router()
		local w = span(b, 40, 41.6)
		local x = lerp(-4.6, -1.5, w)
		local p = { face = b < 42.4 and "neutral" or "lonely", yaw = .85, pitch = b > 42.4 and .1 or 0 }
		if w < 1 then gait(p, b * 2, .7) end
		flip(p, x, 1, b)
		put(x, 0, 1, 0, p)
		flying(b)
		shot(V3(.2, 2.8, -8.6), V3(.1, 1.8, 0), V3(.3, 2.6, -7.2), nil, ease(u), 46)
	end)
	add(44, 48, function(b, t, u)
		dim = .7
		local p = { face = b < 45.6 and "sad" or "tired", pitch = -.32, yaw = b < 46 and math.sin(b * math.pi) * .16 or 0, rhl = V3(.35, -.3, -1.15) }
		put(0, 0, .25, -1, p)
		local hp = LIFE:PointToObjectSpace(hero.P.RightHand.Position)
		part("Cylinder", V3(.09, .44, .44), CF(hp + V3(0, .52 + math.sin(t * 2.3) * .03, -.05)) * CFrame.Angles(0, t * .8, math.pi / 2), GOLD)
		shot(V3(1.3, 3.3, -5.2), V3(.1, 2.2, -.2), V3(.5, 3, -4), nil, ease(u), 44)
	end)

	-- 48-56: bepul dars topadi
	add(48, 52, function(b, t, u)
		dim = .2
		pc("play", 0, true)
		local see = b > 49.6
		sit({ face = b < 49.6 and "tired" or b < 50.8 and "shocked" or "focus", pitch = see and .03 or -.25, lean = see and .38 or .14, lhl = not see and V3(-.55, .75, -.8) or nil, tilt = not see and .16 or 0 }, see and .5 or 0)
		shot(V3(.8, 2, -4.3), V3(0, 1.8, -.3), V3(.2, 1.95, -3.2), nil, ease(u), 42)
	end)
	add(52, 56, function(b, t, u)
		dim = .24
		pc("play", .1 + u * .8)
		sit({ face = "focus", pitch = .04 + pulse(b, 3) * -.08 }, .7)
		shot(V3(3.1, 3.2, 2.4), V3(0, 1.8, -1.7), V3(2.3, 2.8, 1), V3(0, 1.85, -2), ease(u), 46)
	end)
	--==================== SIKL: hack > ban > kod > yangi akkaunt > yana > ishlaydi > sotadi > yangi qism ====================
	-- Havaskordan ustagacha: har o'yinda bir necha urinish. 109-beatdan keyin u asosan ORQADAN ko'rinadi.
	local function behind(x, z, u) shot(V3(x - 8, 6, z + 5), V3(x + 7, 2.2, z - .4), V3(x - 6.8, 5.2, z + 4), V3(x + 7, 2.5, z - .2), ease(u), 54) end
	local function back(u, sx) -- kompyuter oldida orqadan
		glow, dim = nil, 1
		shot(V3(-5.9, 4.7, 1.3 + sx * .5), V3(-.2, 1.8, -1.3), V3(-5.1, 4.4, 1 + sx * .5), V3(-.2, 1.85, -1.4), ease(u), 44) -- chap yelkasi ortidan: ekran ham ko'rinadi
	end
	local function horrorHack(b, t, u) -- horror: chiroqni o'zi yoqadi, devorlardan o'tadi, ko'zlar endi undan qochadi
			local on = ease(span(u, .14, .2))
			mood = lerp(.06, 1, on)
			local x = 10 + u * 23
			for i = 1, 3 do
				local wx = 11.5 + i * 6.2
				local near = math.exp(-((x - wx) / 1.3) ^ 2)
				box(wx, 4.6, -2.1, .8, 9.2, 6, RGB(112, 60, 54), nil, near * .6)
				for k = 1, 6 do box(wx, k * 1.4, -2.1, .84, .07, 6.04, RGB(66, 34, 32), nil, near * .6) end
			end
			local p = gait({ face = u < .14 and "neutral" or "smirk", yaw = -.45 }, b * 2, 1.1, .2)
			put(x, 0, 1, 0, p)
			if u < .8 then eyes(V3(x + lerp(-6, -26, ease(span(u, .16, .6))), 3.8, -2), .4, V3(x + 6, 3, 6)) end
			shot(V3(x + 7, 4, 7.6), V3(x, 2.6, 0), V3(x + 6, 3.5, 6.8), nil, u, 48)
		end
	local function lavaWalk(b, t, u) -- lava
			local x = 38 + u * 12
			local p = gait({ face = "happy", yaw = -.3 }, b * 2, .75)
			p.lhl, p.rhl, p.pole = V3(-.5, 1.25, .55), V3(.5, 1.25, .55), V3(1, .2, 0)
			put(x, 3.4, 1, 0, p, .06)
			for i = 1, 12 do -- lava pufaklari
				local k = (t * (.7 + i % 3 * .2) + i * .37) % 1
				local s = math.sin(k * math.pi) * .7
				box(34 + (i * 5.3) % 24, .05 + k * .5, i % 2 == 0 and 4.9 or 1.9, s, s * .6, s, RGB(255, 165, 50), NEON)
			end
			shot(V3(x + 6, 3.6, 12), V3(x, 2.6, 2.4), V3(x + 4.5, 3.2, 10.5), V3(x, 2.8, 3), u, 48)
		end
	local function coinHack(b, t, u) -- hamma tangalar unga keladi
			local x = 120 + u * 7
			local open = ease(span(u, .08, .3))
			local p = gait({ face = "happy", pitch = .06, twist = -.5, yaw = -.4 }, b * 1.5, .8)
			p.lhl, p.rhl = p.lhl:Lerp(V3(-2.5, .75, -.5), open), p.rhl:Lerp(V3(2.5, .75, -.5), open)
			put(x, 0, 1, 0, p)
			wealth = .2 + u * .8
			for i = 1, 34 do
				local a = i * 2.4
				local r = 3.5 + i % 9 * 1.1
				local go = ease(span(u, .1 + i * .02, .34 + i * .02))
				if go < 1 then
					local home = V3(124 + math.cos(a) * r * 1.2, .9 + math.sin(t * 3 + i) * .12, math.sin(a) * r * .8)
					local swirl = V3(math.cos(go * 5 + a), math.sin(go * math.pi) * 1.4, math.sin(go * 5 + a)) * (math.sin(go * math.pi) * 1.6)
					coin(home:Lerp(V3(x, 2.1, 0), go) + swirl, t * 4 + i, 1.15 - go * .6)
				end
			end
			behind(x, 0, u)
		end
	-- lava ustida uchqur yugurish (obby hack ishlaganda)
	local function lavaRun(b, u)
		local x = 2 + u * 50
		put(x, 3.4, 1, 0, gait({ face = "happy", yaw = -.4, lean = .12 }, b * 4, 1.25, 1), .06)
		for i = 1, 6 do
			local l = 3 + i % 3 * 2
			box(x - 2.2 - l / 2 - i * .5, .7 + i * .75, 3.4 + math.sin(i * 4) * .7, l, .09, .09, RGB(150, 235, 255), NEON, .25 + i * .08)
			local k = (b * 2 + i * .17) % 1
			local s = (1 - k) * .5
			box(x - k * 5, .2 + math.sin(k * math.pi) * 1.4, 3.4 + math.sin(i * 9) * 1.3, s, s, s, RGB(255, 165, 50), NEON)
		end
		shot(V3(x + 4.5, 3.4, 14), V3(x - .2, 2.5, 3), V3(x + 7, 3, 11.5), V3(x + .5, 2.6, 3), ease(u), 54)
	end

	-- birinchi hack: lavaga sekin oyoq uchini tegizib ko'radi
	local function toe(b, t)
		local z, slab = 3.4, 38.45
		box(slab - 2.6, .2, z, 5.2, .5, 2.6, RGB(170, 175, 190))
		local out = math.max(ease(span(b, 61.2, 62.2)) * (1 - ease(span(b, 62.5, 62.7))), ease(span(b, 63, 63.7)) * (1 - ease(span(b, 64.6, 65))))
		local dip = math.max(ease(span(b, 62.1, 62.45)) * (1 - ease(span(b, 62.5, 62.62))), ease(span(b, 63.6, 63.95)) * (1 - ease(span(b, 64.5, 64.7))))
		local go = ease(span(b, 65.1, 66))
		local joy = b >= 66 and math.abs(math.sin((b - 66) * math.pi)) or 0
		local low = lerp(-.18, -.7, out) + go * .1
		local gr = lerp(.45, .06, ease(span(b, 65.4, 65.8)))
		local base = -2.12 - low
		local p = { y = low, yaw = -.35, pitch = -.3 * (1 - go), lean = .22 * (1 - go) + out * .1, noShadow = joy > .4 }
		p.face = b < 62.45 and "worried" or b < 63 and "shocked" or b < 64 and "worried" or "happy"
		if b > 64 then p.pitch = -.1 * (1 - go) end
		p.lfl, p.rfl = V3(-.46, base, .1), V3(.46, base + out * .3 * (1 - dip) - dip * .39, -.8 * out)
		if go > 0 and go < 1 then -- avval bir oyoq, keyin ikkinchisi
			p.rfl += V3(0, math.sin(clamp01(go * 2) * math.pi) * .4, -.5 * math.sin(go * math.pi))
			p.lfl += V3(0, math.sin(clamp01(go * 2 - 1) * math.pi) * .4, .4 * math.sin(go * math.pi))
		end
		local w = math.sin(t * 9) * .12 * (out + go * (1 - joy))
		p.lhl, p.rhl = V3(-1.9, -.1 + w, -.3):Lerp(V3(-1.5, 2, -.1), ease(span(b, 66, 66.4))), V3(1.9, -.1 - w, -.3):Lerp(V3(1.5, 2, -.1), ease(span(b, 66, 66.4)))
		local x = slab - .2 + go * 1.9
		put(x, z, 1, 0, p, gr, joy * 1.1)
		local hit = b > 63.9 and b - 63.9 or b > 62.4 and b - 62.4 or -1
		if b > 65.7 then hit = (b - 65.7) % 1 end
		if hit >= 0 and hit < .8 then for i = 1, 7 do
			local a, s = i * 2.4, .22 * (1 - hit / .8)
			box((b > 65.7 and x or slab + .7) + math.cos(a) * hit * 1.5, .1 + math.sin(hit / .8 * math.pi) * .8, z + math.sin(a) * hit * 1.5, s, s, s, RGB(255, 165, 50), NEON)
		end end
		-- butun bo'yi ko'rinadi > oyog'iga yaqinlashadi > quvonganda yana uzoqlashadi
		local near = ease(span(b, 61.3, 62.3)) * (1 - ease(span(b, 63.9, 64.7)))
		local wide = ease(span(b, 64.9, 66.2))
		shot(V3(44, 3.6, 15):Lerp(V3(46, 3.6, 16), wide), V3(38.9, 2.9, 3.4):Lerp(V3(40.4, 3.4, 3.4), wide), V3(42.4, 2.6, 11.6), V3(39, 1.9, 3.4), near, 38, 40)
	end
	-- birinchi noclip: devorga avval qo'lini kiritib ko'radi, ichida tiqilib qoladi
	local function poke(b, t)
		local q = b - 89
		mood = .5 + math.noise(t * 5, 3) * .12
		local wx = 15
		box(wx, 4.6, -.6, 1, 9.2, 7, RGB(112, 60, 54), nil, .3 * ease(span(q, .4, .8)))
		for k = 1, 6 do box(wx, k * 1.4, -.6, 1.04, .07, 7.04, RGB(66, 34, 32), nil, .3 * ease(span(q, .4, .8))) end
		local arm, go = ease(span(q, .35, .8)) * (1 - ease(span(q, 1, 1.25))), ease(span(q, 1.4, 2.2))
		local x = 13 + go * 1.9
		local p = { face = q < .6 and "worried" or q < 1 and "shocked" or "happy", yaw = -.45, lean = .08 + arm * .15 }
		if go > 0 and go < 1 then gait(p, q * 2, .6) end
		p.rhl = V3(.8, -.3, -.7):Lerp(V3(.55, .45, -1.75), arm)
		put(x, 0, 1, 0, p)
		eyes(V3(x - 11 + q * 1.4, 3.6 + math.sin(t * 3) * .1, -1.4), .34, V3(x, 3, 0))
		shot(V3(18.4, 3.5, 7.4), V3(13.8, 2.4, 0), V3(17.6, 3.2, 6.6), nil, ease(q / 2.4), 48)
	end
	-- SUPER horror: chiroqlar oldinda o'zi yonadi, devorlar o'zi ko'tariladi, maxluq undan qochadi
	local function fear(b, t, u)
		mood = lerp(.4, 1, ease(u * 3))
		local x = 4 + u * 26
		for i = 1, 4 do
			local wx = 8 + i * 7
			local up = ease(span(x, wx - 17, wx - 10))
			box(wx, 4.6 + up * 8.5, 0, .8, 9.2, 9.6, RGB(112, 60, 54))
			for k = 1, 6 do box(wx, k * 1.4 + up * 8.5, 0, .84, .07, 9.62, RGB(66, 34, 32)) end
		end
		put(x, .6, 1, 0, gait({ face = "angry", lean = .06 }, b * 2, 1.1, .1))
		local run = ease(span(u, .15, .8))
		eyes(V3(x + 9 + run * 26, 3.4 + math.sin(t * 14) * .15, -1.2), .5 * (1 - run * .5), V3(x, 3, 0))
		box(x + 14, 5, 5.2, 56, 10.5, .3, RGB(98, 92, 104)) box(x + 14, 1.2, 5, 56, 2.4, .2, RGB(66, 46, 36)) box(x + 14, 10.3, 0, 56, .3, 10.6, RGB(44, 34, 32))
		shot(V3(x - 7.4, 5.2, 3.3), V3(x + 7, 2.4, -.6), V3(x - 6.2, 4.6, 3), V3(x + 7, 2.6, -.5), ease(u), 54)
	end
	-- SUPER obby: lava unga bo'ysunadi, o'tgan joyida ustun bo'lib ko'tariladi
	local function lavaGod(b, t, u)
		local x = 2 + u * 46
		put(x, 3.4, 1, 0, gait({ face = "angry", lean = .1 }, b * 3.5, 1.2, .8), .06)
		for i = 0, 13 do
			local cx = i * 4.4 + 4
			local h = 6.5 * ease(span(x, cx - 9, cx - 4)) * (.8 + .2 * pulse(b + i * .5, 3))
			if h > .05 then for _, z in { -4.4, 7.2 } do box(cx, h / 2, z, 1.5, h, 1.5, i % 2 == 0 and RGB(255, 120, 30) or RGB(255, 70, 24), NEON) end end
		end
		shot(V3(x - 9, 6.6, 4.4), V3(x + 8, 2, 2.8), V3(x - 7.4, 5.4, 4), V3(x + 8, 2.4, 3), ease(u), 58)
		cam.shake = pulse(b, 5) * .05
	end
	-- OTISHMA hacki. level 1: ikki qo'llab mo'ljallaydi, o'qi arang buriladi, yarmi xato.
	-- 2: bir qo'llab, tez. 3-4: qayerga otsa ham (osmonga, orqaga, yelkadan) o'q burilib nishonga boradi
	local WAYS = { V3(.2, 1, .5), V3(-.7, .35, 1), V3(.1, .1, -1), V3(-1, .5, -.3), V3(.6, .9, -.7), V3(-.4, 1, .2), V3(.3, -.35, 1), V3(-.9, .1, .7), V3(.5, .5, -1) }
	local function fly(from, dir, goal, k, tail)
		if k <= 0 or k >= 1 + tail then return end
		local mid = from + dir * 9
		local function at(v) return from:Lerp(mid, v):Lerp(mid:Lerp(goal, v), v) end
		local N = 7
		for j = 1, N do
			local a, c = clamp01(k - tail * (j - 1) / N), clamp01(k - tail * j / N)
			local p, q = at(a), at(c)
			local d = (p - q).Magnitude
			if d > .02 then part("Block", V3(.17, .17, d + .08) * (1 - j * .06), CFrame.lookAt(p, q) * CF(0, 0, -d / 2), RGB(255, 235, 130), NEON, j * .08) end
		end
	end
	local function weapon(side, dir, fire)
		local s = hero.s
		local cf = CFrame.lookAt(O:PointToObjectSpace(hero.P[side .. "Hand"].Position), O:PointToObjectSpace(hero.P[side .. "Hand"].Position) + dir) * CFrame.Angles(fire * .16, 0, 0)
		part("Block", V3(.24, .36, 1.3) * s, cf * CF(0, .18, -.45), 44) part("Block", V3(.13, .13, .7) * s, cf * CF(0, .22, -1.3), 28) part("Block", V3(.1, .16, .5) * s, cf * CF(0, .44, -.4), RGB(80, 220, 255), NEON)
		if fire > .25 then part("Ball", V3(1, 1, 1) * fire * .9, cf * CF(0, .22, -1.8), RGB(255, 215, 90), NEON) end
	end
	local function aim(b, t, b0, len, level, x0)
		local rate = ({ 1.25, 2, 4, 6 })[level]
		local pace = level == 1 and 1.4 or 1.7
		local function X(q) return x0 + q / rate * pace end
		local q = (b - b0) * rate
		local x = X(q)
		local function way(i) -- otish yo'nalishi
			local w = WAYS[i % 9 + 1]
			if level == 1 then return V3(1, .06 + i % 2 * .16, (i % 3 - 1) * .3).Unit end
			if level == 2 then return V3(1, w.Y * .5, w.Z * .8).Unit end
			return w.Unit
		end
		local flight = rate * (level < 3 and .4 or .55)
		local total = math.floor(len * rate)
		for i = 0, total - 1 do
			local goal = V3(x0 + 15 + i % 3 * 4.5, 2.3 + i % 4 * 1.05, ((i * 7) % 11 - 5) * 1.25)
			local miss = level == 1 and i % 2 == 0
			target(goal, miss and 0 or (q - i - flight) / rate, 0)
			local from = V3(X(i), 3.3, level > 3 and i % 2 == 1 and -1 or 1) + way(i) * 2.6
			fly(from, way(i), miss and goal + V3(4, 3.5, 3) or goal, (q - i) / flight, .5)
		end
		local n = math.floor(q + .6)
		local e = ease(((q + .6) % 1) * 2.2)
		local fire = q >= 0 and math.exp(-(q % 1) * 4) or 0
		local p = gait({ face = level < 3 and "focus" or "angry", lean = .04 }, b * 1.5, .75)
		local two = level > 3
		local function hand(k) -- shu qo'l otadigan navbatdagi yo'nalish
			if not two then return way(math.max(0, n - 1)):Lerp(way(n), e).Unit end
			local m = n - (n + k) % 2
			return way(math.max(0, m)) 
		end
		local rd, ld = hand(0), hand(1)
		if rd.Magnitude ~= rd.Magnitude then rd = way(n) end
		p.pole = V3(.5, -.9, .2)
		p.rh = O * (V3(x, 3.95, 1.3) + rd * (1.62 - fire * .2))
		if level == 1 then p.lh = O * (V3(x, 3.75, .5) + rd * 1.55) elseif two then p.lh = O * (V3(x, 3.95, -1.3) + ld * (1.62 - fire * .2)) end
		if level > 2 then p.twist, p.roll = math.sin(q * 1.7) * .16, math.sin(q * 1.1) * .06 end
		put(x, 0, 1, 0, p)
		weapon("Right", rd, two and n % 2 == 1 and 0 or fire) if two then weapon("Left", ld, n % 2 == 1 and fire or 0) end
		wealth = .2 + span(b, b0, b0 + len) * .7
		cam.shake = fire * (level > 2 and .05 or .025)
		behind(x, 0, span(b, b0, b0 + len))
	end

	local function faceY() return lerp(1.8, 2.65, clamp01((hero.s - .68) / .32)) end
	local function closeUp(u, sx) local y = faceY() local s = hero.s shot(V3(sx, y + .3, -3.4 - s * 1.5), V3(0, y, 0), V3(sx * .25, y + .1, -2.5 - s * 1.3), nil, ease(u), 43) end
	local function daylight(b) return .5 - .5 * math.cos(b * math.pi * 2) end -- har beat = bir kun
	-- urinish: ban bo'lsa, harakat davom etayotgan joyida oyna chiqadi
	local function try(a, z, where, fn, ban)
		add(a, z, function(b, t, u) game_(where) hero:size(1) wealth = .2 fn(b, t, u) end)
		if ban then add(z, ban, function(b, t, u) game_(where) hero:size(1) wealth = .2 fn(b, t, (b - a) / (z - a)) cam.shake = 0 kicked = clamp01((b - z) * 2.4) end, true) end
	end
	-- ban: kind = har safar boshqacha qabul qiladi
	local function react(a, z, kind)
		add(a, z, function(b, t, u)
			dim = .2
			local far = b >= 109
			pc("x", 0, not far) glow = .5
			local p
			if kind == "think" then -- hayron > iyagini ushlab o'ylaydi > g'oya
				p = { face = u < .3 and "shocked" or u < .8 and "worried" or "focus", lean = u < .3 and 0 or .24, pitch = u < .3 and .1 or u < .8 and -.12 or .04, tilt = u > .3 and u < .8 and .14 or 0 }
				p.lhl = V3(-1.1, -.95, -.8)
				p.rhl = u < .3 and V3(1.1, -.95, -.8) or V3(.25, .7, -1) p.pole = V3(.6, -.8, .1)
			elseif kind == "tired" then
				p = { face = u < .6 and "tired" or "neutral", lean = u < .6 and .36 or .22, pitch = u < .6 and -.34 or .02, yaw = u < .6 and math.sin(b * math.pi) * .2 or 0, lhl = V3(-1.1, -.95, -.8), rhl = V3(1.1, -.95, -.8) }
			elseif kind == "slam" then
				local up = ease(span(b, a + .1, a + .5)) * (1 - ease(span(b, a + .6, a + .74)))
				p = { face = "angry", lean = .16 - up * .2 + (b > a + .65 and .12 or 0), pitch = .05, lhl = V3(-.95 - up * .75, -.75 + up * 2.1, -.95 + up * .3), rhl = V3(.95 + up * .75, -.75 + up * 2.1, -.95 + up * .3) }
				cam.shake = b > a + .7 and math.exp(-(b - a - .7) * 5) * .1 or 0
			else -- boshini changallaydi, keyin yana ishga
				local k = ease(span(u, .62, .75))
				p = { face = u < .65 and "sad" or "angry", lean = lerp(.3, .26, k), pitch = lerp(-.3, .04, k), yaw = math.sin(b * math.pi) * .16 * (1 - k), pole = V3(1, -.3, -.1) }
				p.lhl, p.rhl = V3(-.72, 1.35, -.35):Lerp(V3(-.9, -.7, -1.1), k), V3(.72, 1.35, -.35):Lerp(V3(.9, -.7, -1.1), k)
			end
			sit(p)
			if far then back(u, kind == "slam" and .8 or -.8) else closeUp(u, b < 90 and .9 or 2.4) end
		end)
	end
	local function newAcc(a, z, n)
		add(a, z, function(b, t, u)
			dim = .25
			pc("acc") accUI(n, u)
			shot(V3(.6, 2.25, -.3), V3(0, 1.9, -2.3), V3(.1, 2, -.65), nil, ease(u), 54) -- uning ko'zi bilan
		end)
	end
	local function code(a, z, prog, face, speed)
		add(a, z, function(b, t, u)
			dim = .22 + .2 * daylight(b)
			pc("code", prog + (b - a) * 7)
			sit({ face = face, lean = .3, pitch = -.02 }, speed)
			if a < 90 then shot(V3(-5.2, 3.5, -5), V3(0, 1.9, -.9), V3(-4.3, 3.2, -5), nil, u, 46)
			elseif a < 109 then shot(V3(-6, 3.4, -1.8), V3(0, 1.9, -1), V3(-5.2, 3.2, -1.2), nil, u, 46)
			else back(u, 1) dim = .8 + .3 * daylight(b) end
		end)
	end
	local PILE = V3(-1.75, 1, -1.5)
	local function pile(k) -- stoldagi pul
		for i = 0, math.floor(k * 21) - 1 do
			local n = i % 3
			part("Cylinder", V3(.09, .42, .42), CF(PILE + V3((n - 1) * .46, .05 + (i // 3) * .095, (n % 2) * .32)) * CFrame.Angles(0, 0, math.pi / 2), i % 2 == 0 and GOLD or RGB(235, 165, 20))
		end
	end
	local function sell(a, color)
		add(a, a + 1.2, function(b, t, u) -- xaridorlar bittalab pul to'laydi
			dim = .25
			pc("sell") sellUI(u * .85, color)
			shot(V3(-.6, 2.25, -.3), V3(0, 1.9, -2.3), V3(-.1, 2, -.65), nil, ease(u), 54)
		end)
		add(a + 1.2, a + 2, function(b, t, u) -- pul ekrandan stolga to'kiladi
			dim = .3
			pc("sell") sellUI(1, color)
			sit({ face = "happy", lean = .2, yaw = .25, tilt = math.sin(b * math.pi * 2) * .06 }, .5)
			pile(u)
			for i = 0, 5 do
				local k = (u * 2.2 + i / 6) % 1
				coin(V3(-.4, 1.6, -2.2):Lerp(PILE + V3(0, .3, 0), k) + V3(0, math.sin(k * math.pi) * .45, 0), t * 9 + i, .36)
			end
			if b < 100 then shot(V3(-4.8, 3.2, -4.4), V3(-.4, 1.8, -1.1), V3(-4.2, 3, -4.2), nil, u, 44)
			elseif b < 109 then shot(V3(-5.6, 3.3, -1.6), V3(-.4, 1.8, -1), V3(-5.1, 3.2, -1.2), nil, u, 44)
			else back(u, -1) shot(V3(-5.8, 4.4, 1), V3(-.6, 1.6, -1.4), V3(-5.3, 4.2, .8), nil, u, 44) end
		end)
	end
	-- xarid: pul ekranga ketadi, quti tushadi va yorilib, bitta yangi qism chiqadi
	local CARD = RGB(176, 128, 78)
	local function parcel(k, pos, size)
		local q = nowB - (AT[k] - 1)
		if q < 0 then return end
		if q < 1 then
			local e = clamp01(q / .5)
			local sq = q > .5 and math.exp(-(q - .5) * 9) * .16 or 0
			local at = CF(pos + V3(0, 5.5 * (1 - e * e) - sq * size.Y * .5, 0)) * CFrame.Angles(0, q > .8 and math.sin(q * 60) * .05 or 0, 0)
			part("Block", V3(size.X * (1 + sq), size.Y * (1 - sq), size.Z * (1 + sq)), at, CARD)
			part("Block", V3(size.X * .22, size.Y * (1 - sq) + .03, size.Z * (1 + sq) + .03), at, RGB(222, 190, 130))
			cam.shake = sq * .25
		elseif k ~= "kb" then
			shards(pos, (q - 1) * 1.1, CARD) shards(pos + V3(0, .4, 0), (q - 1) * .9, RGB(222, 190, 130))
		end
	end
	local function spend(b, a) -- pul yig'indisi ekranga oqadi
		local u = span(b, a, a + .9)
		pile(1 - u)
		if u < 1 then for i = 0, 4 do local k = (u * 2 + i / 5) % 1 coin((PILE + V3(0, .4, 0)):Lerp(V3(0, 1.95, -2.2), k) + V3(0, math.sin(k * math.pi) * .5, 0), tNow * 9 + i, .36) end end
	end

	-- 56-60: yillar o'tadi, eski kompyuterda kod yozadi
	add(56, 59, function(b, t, u)
		dim = .2 + .25 * daylight(b)
		pc("code", (b - 56) * 5)
		local k = ease(span(b, 56.9, 57.3)) * (1 - ease(span(b, 57.8, 58.2)))
		local p = { face = b < 56.8 and "worried" or b < 58 and "tired" or "focus", pitch = -.03 + k * .25, lean = .26 - k * .36 }
		if b > 56.9 and b < 58.2 then p.lhl, p.rhl = V3(-.95, -.7, -1):Lerp(V3(-1.2, 2.15, .15), k), V3(.95, -.7, -1):Lerp(V3(1.2, 2.15, .15), k) end
		sit(p, 1.1)
		shot(V3(-5.6, 3.5, -5.2), V3(0, 1.7, -1), V3(-4.6, 3.2, -5), nil, u, 46)
	end)
	add(59, 60.5, function(b) dive(b, 59, 60.5, "code", 15 + (b - 59) * 5, "smirk") end)

	-- 1-O'YIN: OBBY. Oyoq uchini tegizadi > quvonadi > to'liq chiqadi > ban. 2-urinish: yuradi > ban. 3: uchib yuguradi
	try(60.5, 68, GAME, function(b, t) toe(b, t) end, 69)
	react(69, 70, "think") newAcc(70, 71.5, 1) code(71.5, 73.6, 24, "focus", 1.3)
	try(73.6, 76, GAME, function(b, t, u) lavaWalk(b, t, u * .6) end, 76.9)
	react(76.9, 77.8, "tired") newAcc(77.8, 79.2, 2) code(79.2, 81, 36, "focus", 1.5)
	try(81, 84, GAME, function(b, t, u) wealth = .2 + u * .8 lavaRun(b, u) end)
	sell(84, RGB(255, 150, 40))
	add(86, 89, function(b, t, u)
		dim = .3
		pc(b < 87 and "sell" or "game")
		sit({ face = b < 87.5 and "neutral" or "happy", lean = b < 87.5 and .1 or .28, pitch = b < 87.2 and .16 or .02 }, b > 87.8 and 1 or .3)
		spend(b, 86) parcel("mon", V3(0, 1.85, -2.6), V3(2.4, 1.75, 1.2))
		shot(V3(4.9, 3.6, -5.6), V3(0, 1.8, -1.5), V3(3.6, 3.1, -5.8), nil, ease(u), 44)
	end)

	-- 2-O'YIN: HORROR. Qo'lini devorga kiritadi > ban > chiroq va noclip > ban > maxluq qochadi
	try(89, 91.4, HORROR, function(b, t) poke(b, t) end, 92.3)
	react(92.3, 93.6, "tired") newAcc(93.6, 95, 3) code(95, 96.6, 48, "focus", 1.7)
	try(96.6, 98, HORROR, function(b, t, u) horrorHack(b, t, .1 + u * .3) end, 98.8)
	react(98.8, 100, "think") newAcc(100, 101.2, 4)
	try(101.2, 104, HORROR, function(b, t, u) horrorHack(b, t, .12 + u * .88) end)
	sell(104, RGB(235, 50, 45))
	add(106, 107, function(b, t, u)
		dim = .3
		pc("sell")
		sit({ face = "happy", lean = .1, yaw = .75, pitch = .04 }, .3)
		spend(b, 105.9) parcel("chair", V3(-2.9, 1.3, 1.1), V3(2, 2.6, 2))
		shot(V3(-4.4, 3.9, -6.8), V3(-1, 1.6, -.3), V3(-4, 3.8, -6.5), nil, u, 48)
	end)
	add(107, 109, function(b, t, u) -- yangi kresloda aylanadi va orqasini o'girib qoladi
		dim = .75
		pc("game")
		glow = nil
		local spin = ease(span(b, 107.1, 108.5)) * math.pi * 2
		local k = ease(span(b, 108.3, 108.7))
		sit({ face = "happy", lean = lerp(-.08, .26, k), pitch = .06, lhl = V3(-1.5, .1, -.8):Lerp(V3(-.6, -.6, -1.25), k), rhl = V3(1.5, .1, -.8):Lerp(V3(.6, -.6, -1.25), k) }, nil, spin)
		shards(V3(0, 1.6, .4), (b - 107) * 1.1, CARD)
		shot(V3(-5.8, 3.8, 1), V3(0, 1.8, -.6), V3(-3.6, 3.8, 4.6), nil, ease(u), 46)
	end)

	-- 3-O'YIN: OTISHMA. Endi faqat orqadan
	try(109, 111.4, ARENA, function(b, t) aim(b, t, 109, 2.4, 1, 50) end, 112.2)
	react(112.2, 113.1, "slam") newAcc(113.1, 114.5, 5) code(114.5, 116.2, 60, "angry", 1.9)
	try(116.2, 118.6, ARENA, function(b, t) aim(b, t, 116.2, 2.4, 2, 50) end, 119.4)
	react(119.4, 120.7, "hands") newAcc(120.7, 122, 6) code(122, 124, 72, "angry", 2.1)
	try(124, 128, ARENA, function(b, t) aim(b, t, 124, 3.4, 3, 50) end)
	sell(128, RGB(70, 150, 255))
	add(130, 133, function(b, t, u)
		pc(b < 131 and "sell" or "code", 84 + (b - 130) * 6)
		sit({ face = "focus", lean = b < 131.5 and .12 or .26, yaw = b < 132 and -.5 or 0 }, b > 132 and 1.6 or .3)
		spend(b, 130) parcel("pc", V3(1.86, 1.9, -2.2), V3(1.3, 1.8, 1.8))
		back(u, 1) shot(V3(5.6, 5, 3.4), V3(.7, 1.8, -1.6), V3(4.8, 4.6, 2.8), nil, ease(u), 46)
	end)

	-- 133-160: kapyushonni kiyadi. Endi hech kim uni to'xtata olmaydi
	add(133, 135, function(b, t, u)
		pc("code", 100 + u * 10)
		local k = ease(span(b, 133.2, 133.7)) * (1 - ease(span(b, 134.3, 134.7)))
		local p = { face = "angry", lean = .26 - k * .16, pitch = -k * .12, pole = V3(1, -.2, .1) }
		if k > .01 then
			local h = ease(span(b, 133.7, 134.4))
			p.lhl, p.rhl = V3(-.9, -.7, -1.1):Lerp(V3(-1.02, lerp(1.2, 1.95, h), lerp(.75, -.5, h)), k), V3(.9, -.7, -1.1):Lerp(V3(1.02, lerp(1.2, 1.95, h), lerp(.75, -.5, h)), k)
		end
		sit(p, b > 134.7 and 1.8 or nil)
		back(u, -1)
		shot(V3(-4.4, 4.6, 5), V3(0, 2.2, -.6), V3(-3.4, 4.2, 4.6), nil, ease(u), 46)
	end)
	try(135, 137.5, GAME, function(b, t, u) coinHack(b, t, .05 + u * .75) end)
	add(137.5, 139.5, function(b, t, u)
		dim = .3
		pc("code", 110 + u * 14)
		parcel("kb", V3(0, 1.3, -1.35), V3(1.7, .45, .75))
		shot(V3(.9, 3.1, -.1), V3(.1, 1.3, -1.75), V3(.5, 2.8, -.2), nil, u, 50)
	end)
	try(139.5, 141.5, HORROR, function(b, t, u) fear(b, t, u * .6) end)
	add(141.5, 143.5, function(b, t, u)
		pc("code", 124 + u * 14)
		sit({ face = "angry", lean = .28 }, 2)
		parcel("x", V3(-1.8, 1.9, -2.15), V3(1.6, 1.7, .6))
		back(u, -1) shot(V3(-6.2, 4.9, 1.6), V3(-.5, 1.8, -1.5), V3(-5.4, 4.5, 1.8), nil, ease(u), 46)
	end)
	try(143.5, 148, GAME, function(b, t, u) lavaGod(b, t, u) end)
	try(148, 152, ARENA, function(b, t) aim(b, t, 148, 3.4, 4, 90) end)
	try(152, 156, HORROR, function(b, t, u) fear(b, t, u) end)
	add(156, 160, function(b, t, u)
		pc("code", 140 + (b - 156) * 14)
		sit({ face = "angry", lean = .32 }, 2.6)
		back(u, 1) shot(V3(-6.6, 5.4, 3.4), V3(-.1, 1.8, -1.3), V3(-5.2, 4.6, 2), nil, ease(u), 48)
	end)

	-- 160-178: orqadan ko'rinadi; 164 dagi dropda qizil chiroqlar portlaydi. Keyin buriladi: yuzi kapyushon soyasida, faqat qizil ko'zlar
	add(160, 178, function(b, t, u)
		wall = false
		pc("logo")
		glow, dim = nil, lerp(.35, 1.15, ease(span(b, 163.9, 164.2)))
		local beat = b >= 164 and pulse(b, 4) or 0
		for i = -4, 4 do -- orqada beatga sakraydigan qizil chiroqlar
			local h = 2.2 + 6.8 * math.abs(math.noise(i * 3.3, math.floor(b * 2) * .7)) * pulse(b * 2, 1.6) * ease(span(b, 163.8, 164.1)) + .02
			box(i * 2.6, h / 2 - LIFT, -8, .5, h, .12, RGB(255, 34, 24), NEON)
		end
		local turn = ease(span(b, 168, 169.4)) * math.pi
		local up, rush = ease(span(b, 170, 170.6)), ease(span(b, 174, 174.5))
		local tremble = V3(math.noise(t * 22, 1), math.noise(t * 22, 5), math.noise(t * 22, 9)) * .09 * clamp01((b - 169) * .5)
		local p = { face = "angry", pitch = b < 169 and -.12 or -.1 + beat * .14, lean = (b < 168 and .28 or .16) + beat * .14 + math.sin(t * 7) * .03, yaw = up * -.12, tilt = up * .07 }
		if b >= 167.9 then
			p.lhl = V3(-1.35, -.55, -1.05) + tremble
			p.rhl = V3(1.35, -.55, -1.05):Lerp(V3(1.75, .05, -1.05), up):Lerp(V3(1.5, .25, -1.5), rush) + tremble
		end
		sit(p, b < 167.9 and (b < 164 and 1.2 or 2.2) or nil, turn)
		if up > 0 then
			local hp = O:PointToObjectSpace(hero.P.RightHand.Position)
			local k = math.max(.05, outBack(up)) * (1 + beat * .07)
			local cf = CF(hp + V3(-.55, .5 + .5 * up, .3) + tremble) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(-.06, -.1 + tremble.X, tremble.Y * .6)
			tile.Size, tile.CFrame = V3(1.8, 1.8, .1) * k, O * cf
			part("Block", V3(1.94, 1.94, .08) * k, cf * CF(0, 0, .04), RGB(255, 40, 28), NEON)
		end
		if b > 168.4 then -- ko'zlari qizarib yonadi
			local g = clamp01((b - 168.4) * 2)
			local hc = O:ToObjectSpace(hero.P.Head.CFrame)
			for _, sd in { -1, 1 } do part("Block", V3(.15, .2 * g, .05), hc * CF(sd * .16, .12, -.68) * CFrame.Angles(0, 0, sd * -.2), RGB(255, 30, 20), NEON) end
		end
		cam.shake = beat * .09 + (b > 169 and .012 or 0)
		if b < 167.6 then shot(V3(1.6, 4.4, 9.5), V3(0, 2, -.5), V3(-.6, 3.1, 6.4), V3(0, 2.2, -.5), ease(span(b, 160, 167.6)), 46)
		else shot(V3(-.6, 3.1, 6.4), V3(0, 2.2, -.5), V3(-1, 2.7, 7), V3(-1.05, 2.5, 0), ease(span(b, 167.6, 170)), 46, 46) cam.fov = lerp(46, 40, rush) end
	end)
	-- 178-182: monitorida ham shu logo: bu sahnani ham u yasagan
	add(178, 182, function(b) dive(b, 178.3, 181, "logo", 0, "angry") local e = span(b, 178.3, 181) shot(V3(-4.4, 4.1, .2), V3(-.1, 1.95, -2.1), V3(-.3, 2, -1.1), V3(0, 1.92, -2.3), e * e, 46) end)


	--==================== OVOZ ====================
	local old = SoundService:FindFirstChild("CutsceneAudio") if old then old:Destroy() end -- qayta boshlansa, eski musiqa qolmasin
	local audio = Instance.new("Folder") audio.Name = "CutsceneAudio" audio.Parent = SoundService
	local out = Instance.new("AudioDeviceOutput") out.Parent = audio
	local function sound(id, vol)
		local a = Instance.new("AudioPlayer") a.Asset, a.Volume = id, vol
		local w = Instance.new("Wire") w.SourceInstance, w.TargetInstance, w.Parent = a, out, a
		a.Parent = audio
		return a
	end
	for _, s in workspace:GetDescendants() do if s:IsA("Sound") and s.Playing and s.SoundId == MUSIC then s:Stop() end end -- ikki marta chalinmasin
	local music = sound(MUSIC, MUSIC_VOLUME)
	local FLASH = { { 12, .5 }, { 68, .5 }, { 124, .35 }, { 164, .6 } }


	--==================== IJRO ====================
	pcall(function()
		local limit = os.clock() + 6
		while not music.IsReady and os.clock() < limit do task.wait() end
	end)
	camera.CameraType = Enum.CameraType.Scriptable
	local startAt = FIRST_BEAT + START_BEAT * BEAT
	local clock, finished = 0, false
	local rng = Random.new(7)
	music.TimePosition = startAt
	music:Play()

	local function volumeAt(b) return MUSIC_VOLUME * (1 - span(b, FADE_FROM, FADE_TO)) end
	local function tail() -- animatsiya tugadi, musiqa asta pasayib boradi
		while audio.Parent and music.IsPlaying do
			local b = (music.TimePosition - startAt) / BEAT
			if b >= FADE_TO then break end
			music.Volume = volumeAt(b)
			RunService.Heartbeat:Wait()
		end
		audio:Destroy()
	end

	local function stop()
		if finished then return end
		finished = true
		-- sl4sh: the loader waits on this to know the cutscene itself is over
		-- and it's safe to bring the hub up, even though the music keeps
		-- fading out underneath for a few more seconds (see tail() below).
		cutsceneDone = true
		RunService:UnbindFromRenderStep(bindName)
		for _, c in conn do c:Disconnect() end
		void:Destroy() task.spawn(tail) grade:Destroy() sky:Destroy()
		-- qora ekran asta ochilib, o'yinga qaytadi
		black.BackgroundTransparency = 0
		bigLogo.Visible, bezel.Visible, flash.Visible = false, false, false
		local out = game:GetService("TweenService"):Create(black, TweenInfo.new(2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { BackgroundTransparency = 1 })
		out.Completed:Once(function() gui:Destroy() end)
		out:Play()
		hero.model:Destroy()
		for i = #saved, 1, -1 do local s = saved[i] s[1][s[2]] = s[3] end
		if frozen and frozen[1].Parent then frozen[1].Anchored = frozen[2] end
		camera.CameraType, camera.FieldOfView, camera.CFrame = Enum.CameraType.Custom, oldFov, oldCF
		for g in hidden do if g.Parent then g.Enabled = true end end
		pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.All, true)
		playing = false
	end

	local shotNow
	local function render(sb, t)
		for i, s in SHOTS do
			if sb >= s[1] and sb < s[2] then
				if shotNow ~= i then
					local continues = shotNow == i - 1 and s[4] -- harakat davom etadi
					shotNow = i
					if not continues then hero.snap = true end
				end -- yangi kadr: pozadan boshlaydi
				s[3](sb, t, (sb - s[1]) / (s[2] - s[1]))
				return
			end
		end
	end

	RunService:BindToRenderStep(bindName, Enum.RenderPriority.Last.Value, function(dt)
		local preview = nil -- bitta kadrni muzlatib ko'rish uchun (loader ichida ishlatilmaydi)
		clock += dt
		if preview then
			clock = preview * BEAT
			if music.IsPlaying then music:Stop() end
		elseif music.IsPlaying then
			local err = (music.TimePosition - startAt) - clock
			clock += math.abs(err) > .25 and err or err * math.min(1, dt * 3)
		end
		local t = math.max(0, clock)
		local b = t / BEAT
		if b >= TOTAL then stop() return end
		if not preview then
			music.Volume = volumeAt(b)
		end

		keepClean()
		cam.shake, cam.punch, cam.roll, dim = 0, 0, 0, 1
		visible, used.Block, used.Cylinder, used.Ball = false, 0, 0, 0
		mood, hurtK, party = nil, 0, nil
		screen.CFrame, tile.CFrame, shadow.CFrame, glow = FAR, FAR, FAR, nil
		inGame, kicked, lag = false, 0, 0
		gearAt(b)
		dtNow, tNow = dt, t
		if preview then hero.snap = true end
		render(b, t)
		badge.Visible = b >= 60
		if visible then hero:hoodie(b >= 114.5, ease(span(b, 133.7, 134.4))) end -- oxirlarida hoodie, keyin kapyushon ham
		if inGame and visible and b >= 60 then -- akkaunt kepkasi
			local n = b < 133 and accOf(b) or 0 -- kapyushon kiygan, kepka yo'q
			badge.BackgroundColor3 = CAPS[accOf(b)]
			if n > 0 then
				local h, s = O:ToObjectSpace(hero.P.Head.CFrame), hero.s
				part("Cylinder", V3(.36, 1.34, 1.34) * s, h * CF(0, .5 * s, 0) * CFrame.Angles(0, 0, math.pi / 2), CAPS[n])
				part("Block", V3(1.05, .1, .7) * s, h * CF(0, .37 * s, -.8 * s), CAPS[n])
			end
		end
		for kind, list in pool do for i = used[kind] + 1, #list do list[i].CFrame = FAR end end
		bezel.Visible = inGame
		local dk = darkAt(b)
		hero:dark(dk)
		aura.Enabled = dk > .15 and not inGame
		aura.OutlineColor = b >= 160 and RGB(255, 40 + pulse(b, 3) * 40, 30) or rgb(0, .7)
		disc.Color = b >= 160 and RGB(44, 8, 7):Lerp(RGB(84, 12, 9), pulse(b, 4)) or party and RGB(44, 44, 46):Lerp(rgb(.3, .8):Lerp(RGB(0, 0, 0), .72), party) or RGB(44, 44, 46)
		pain.BackgroundTransparency = 1 - hurtK * .45
		kick.Visible, net.Visible = kicked > 0, lag > 0
		if kicked > 0 then
			local k = outBack(kicked)
			card.Size = UDim2.fromOffset(420, 250) card.Position = UDim2.new(.5, 0, .48, (1 - k) * 260)
			kick.BackgroundTransparency = 1 - .55 * ease(kicked)
		end
		for i, d in dots do d.BackgroundTransparency = ((i / 8 - t * 1.4) % 1) * .9 end
		fill.Size = UDim2.fromScale(math.clamp(wealth, .02, 1), 1)
		if visible then if hero.model.Parent ~= workspace then hero.model.Parent = workspace end elseif hero.model.Parent then hero.model.Parent = nil end

		local loud = b < 48 or b >= 68
		local con = loud and .08 + pulse(b, 6) * .1 or 0
		grade.Contrast = con * .4
		grade.Saturation = inGame and .12 or 0
		grade.Brightness = 0
		grade.TintColor = (inGame or b >= 160) and RGB(255, 255, 255) or RGB(255, 255, 255):Lerp(RGB(255, 196, 188), anger()) -- xona ham qizarib boradi
		Lighting.Brightness = mood and lerp(.22, 2.2, mood) or inGame and 2.6 or glow and .12 + 1.05 * glow or 1.7 * dim
		Lighting.GeographicLatitude, Lighting.ClockTime = glow and -50 or 0, glow and 10.5 or 10
		local am = inGame and 165 or math.floor(128 * dim)
		local amb = Color3.fromRGB(am, am, am + 4)
		if mood then amb = RGB(44, 48, 74):Lerp(RGB(170, 170, 176), mood) elseif party and not inGame then amb = amb:Lerp(rgb(.15, .75):Lerp(RGB(0, 0, 0), .45), party * .38) end
		Lighting.Ambient, Lighting.OutdoorAmbient = amb, amb
		if loud then cam.roll += (math.floor(b) % 2 == 0 and 1 or -1) * pulse(b, 7) * .012 end

		local j = V3(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), 0) * cam.shake
		local drift = V3(math.noise(t * .35, 2), math.noise(t * .4, 5), 0) * .16 -- qo'lda ushlangandek kamera
		camera.CFrame = O * CFrame.lookAt(cam.from + drift, cam.to + drift * .4) * CF(j) * CFrame.Angles(0, 0, cam.roll)
		local aspect = camera.ViewportSize.X / math.max(1, camera.ViewportSize.Y)
		local fov = cam.fov - cam.punch * pulse(b, 5)
		if aspect < 1.5 then fov = math.deg(2 * math.atan(math.tan(math.rad(fov / 2)) * math.min(1.9, 1.5 / aspect))) end
		camera.FieldOfView = math.clamp(fov, 20, 100)

		black.BackgroundTransparency = 1 - ease(span(b, 179, 181.3))
		bigLogo.Visible = b < 2 or b >= 181.2 -- boshida deyarli ko'rinmas: rasm oldindan yuklanadi
		bigLogo.ImageTransparency = b < 2 and .995 or 1 - ease(span(b, 181.2, 183.2)) * (1 - ease(span(b, 184.5, 189.3)))
		local fl = 0
		for _, f in FLASH do if b >= f[1] then fl = math.max(fl, f[2] * math.exp(-(b - f[1]) * 6)) end end
		flash.BackgroundTransparency = 1 - fl
	end)
end

if AUTO_PLAY then
	if not game:IsLoaded() then game.Loaded:Wait() end
	play()
end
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

-- Small winter touches matching hub.luau's own festive look: a frosted snow
-- cap along the top edge and a string of colored bulbs just above it. A
-- lighter, self-contained version of hub.luau's own WINTER EVENT decor -
-- this screen is on-and-gone too quickly to need snowfall or icicles too.
local WINTER_SNOW = Color3.fromRGB(244, 250, 255)
local WINTER_BULBS = {
	Color3.fromRGB(255, 76, 88), Color3.fromRGB(255, 198, 64), Color3.fromRGB(72, 222, 128),
	Color3.fromRGB(70, 168, 255), Color3.fromRGB(232, 112, 255),
}
local function winterDot(parent, x, y, w, h, c, z)
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromOffset(x, y)
	f.Size = UDim2.fromOffset(w, h)
	f.BackgroundColor3 = c
	f.BorderSizePixel = 0
	f.ZIndex = z or 6
	f.Parent = parent
	local u = Instance.new("UICorner")
	u.CornerRadius = UDim.new(1, 0)
	u.Parent = f
	return f
end
do
	local cardW = 340
	local snowRng = Random.new(7)
	local x = 14
	while x < cardW - 14 do
		local d = snowRng:NextInteger(14, 22)
		winterDot(card, x, -2, d * 1.3, d * 0.7, WINTER_SNOW)
		x += d * 0.55
	end
	local lightCount = 9
	for i = 0, lightCount - 1 do
		local lx = 20 + (cardW - 40) * (i / (lightCount - 1))
		winterDot(card, lx, -16, 7, 7, WINTER_BULBS[i % #WINTER_BULBS + 1])
	end
end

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
-- Same logo image the cutscene uses, not a plain "S" letter.
local LOADER_LOGO_ICON = "rbxassetid://118210378505307"
local logoImage = Instance.new("ImageLabel")
logoImage.BackgroundTransparency = 1
logoImage.AnchorPoint = Vector2.new(0.5, 0.5)
logoImage.Position = UDim2.fromScale(0.5, 0.5)
logoImage.Size = UDim2.new(1, -12, 1, -12)
logoImage.Image = LOADER_LOGO_ICON
logoImage.ScaleType = Enum.ScaleType.Fit
logoImage.Parent = logo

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
getKeyBtn.Text = "Kalit yo'qmi? Havolani nusxalash"
getKeyBtn.Font = T.FontBold
getKeyBtn.TextSize = 13
getKeyBtn.TextColor3 = T.Text
getKeyBtn.BorderSizePixel = 0
getKeyBtn.Position = UDim2.fromOffset(16, 230)
getKeyBtn.Size = UDim2.new(1, -32, 0, 34)
getKeyBtn.Visible = false
getKeyBtn.Parent = card
local getKeyLbl = glassButton(getKeyBtn, T.Card2, T.Card2Band, R_SMALL)
getKeyBtn.MouseButton1Click:Connect(function()
	local ok = pcall(setclipboard, GET_KEY_URL)
	getKeyLbl.Text = ok and "Nusxalandi! Brauzerda oching" or GET_KEY_URL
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

-- The one-time hacker cutscene: plays once per Roblox account, the very first
-- time that account ever gets a validated key (fresh typed, disk-cached or
-- session-cached all count - this only tracks whether they've seen it before).
-- Stored on disk by UserId, not by device, so a second account on the same PC
-- still gets its own first run.
diskData.cutsceneSeen = diskData.cutsceneSeen or {}
local seenKey = tostring(player.UserId)
if not diskData.cutsceneSeen[seenKey] then
	diskData.cutsceneSeen[seenKey] = true
	saveData(diskData)

	local cutRan, cutRunErr = pcall(runCutscene)
	if cutRan then
		-- The cutscene flips this the moment its own animation/logo reveal ends,
		-- while its music is still fading out behind it - that's exactly when the
		-- hub should come up. A generous timeout keeps the loader from hanging if
		-- something in the cutscene itself goes wrong.
		local waited = 0
		while not cutsceneDone and waited < 130 do
			task.wait(0.25)
			waited += 0.25
		end
	else
		warn("sl4sh loader: cutscene run xatosi: " .. tostring(cutRunErr))
	end
end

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
