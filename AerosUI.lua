--[[
	Aeros UI — Roblox LocalScript (Luau)

	Как запустить:
	  Roblox Studio: вставь этот код в LocalScript внутри
	    StarterPlayer > StarterPlayerScripts (или StarterGui).
	  Исполнитель (executor): вставь весь файл как один скрипт.

	Что есть:
	  • Окно в стиле Aeros: сайдбар с разделами, верхняя панель, чипы, поиск,
	    выпадающий список редкости, сетка скинов, 3D-превью выбранного скина.
	  • Вкладка Skins: фильтр Knife / Gun / Avatar, редкость (включая Pulse),
	    поиск, 15 процедурных скинов, 8 PULSE-скинов (жир.lua:30588–30597)
	    и 6 аватар-пресетов (жир.lua:46845–46847). Для PULSE-скина доступно
	    копирование asset id, для аватар-пресета — Wear / Original (одевание
	    через HumanoidDescription текущего персонажа).
	  • Превью вращается перетаскиванием (мышь/палец), колесо или pinch — зум,
	    кнопка ↺ сбрасывает ракурс; после отпускания работает инерция.
	  • Автоадаптация ПК/телефон: на узком/портретном экране превью
	    переносится под основную панель, масштаб и безопасные отступы
	    пересчитываются при повороте экрана; pinch-зум для touch.
	  • Кнопка × скрывает меню; плавающая кнопка Aeros или клавиша
	    (по умолчанию RightShift, меняется в Settings) возвращает его.
	  • Settings работает: UI Scale, Fit to Screen, Accent (палитра из
	    жир.lua:52446 + свой оттенок), громкость и звуки интерфейса,
	    анимации, Launcher, Blur, смена клавиши, сброс и выгрузка UI.
	  • Остальные разделы — контролы (тумблеры, слайдеры, дропдауны, кнопки)
	    со скроллом. Значения пишутся в Aeros.Config, хук Aeros.OnChange
	    вызывается при любом изменении.
	  • Окно перетаскивается за шапку сайдбара («› Aeros»).

	API (глобально): AerosUI
	  AerosUI.Config                       — таблица текущих значений контролов
	  AerosUI.OnChange = function(name, value) end
	  AerosUI:SelectSkin("Blue Emberbow")  — выбрать скин по имени
	  AerosUI:SetPage("Visuals")           — переключить раздел
	  AerosUI:Show() / :Hide() / :Toggle() — показать / скрыть / переключить
	  AerosUI:SetKeybind("RightShift")     — клавиша меню (имя или Enum.KeyCode)
	  AerosUI:WearAvatarPreset("Iysglimt") — надеть аватар-пресет
	  AerosUI:RestoreAvatar()              — вернуть исходного персонажа
	  AerosUI:Destroy()                    — выгрузить меню и снять эффекты

	Названия и asset id скинов/пресетов — из жир.lua, см. комментарии у таблиц.
	Процедурные модели и цвета акцентов Aeros — локальная визуализация UI.
]]

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local SoundService = game:GetService("SoundService")
local VirtualUser = nil
pcall(function()
	VirtualUser = game:GetService("VirtualUser")
end)

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local existing = playerGui:FindFirstChild("AerosUI")
if existing then
	existing:Destroy()
end

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "AerosUI"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.DisplayOrder = 999
screenGui.Parent = playerGui

statusLabel = lbl(screenGui, {
	Name = "Status", Position = UDim2.new(0.5, -180, 1, -52), Size = UDim2.new(0, 360, 0, 20),
	BackgroundTransparency = 0.25, BackgroundColor3 = COL.menu, Text = "", TextColor3 = COL.warn,
	Font = FONT_MED, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 900, TextTransparency = 1,
})
rnd(statusLabel, 8)

---------------------------------------------------------------------------
-- Палитра и константы
---------------------------------------------------------------------------
local COL = {
	main = Color3.fromRGB(78, 101, 113),
	card = Color3.fromRGB(92, 119, 131),
	cardHover = Color3.fromRGB(104, 132, 144),
	cardSelected = Color3.fromRGB(102, 131, 143),
	field = Color3.fromRGB(62, 84, 95),
	chip = Color3.fromRGB(68, 91, 102),
	chipOn = Color3.fromRGB(98, 126, 138),
	preview = Color3.fromRGB(103, 133, 144),
	menu = Color3.fromRGB(56, 77, 88),
	row = Color3.fromRGB(88, 114, 125),
	text = Color3.fromRGB(236, 243, 246),
	dim = Color3.fromRGB(186, 204, 212),
	muted = Color3.fromRGB(150, 171, 181),
	accent = Color3.fromRGB(86, 168, 255),
	trackOff = Color3.fromRGB(62, 84, 95),
	checkInk = Color3.fromRGB(55, 75, 86),
}

local FONT = Enum.Font.Gotham
local FONT_MED = Enum.Font.GothamMedium
local FONT_BOLD = Enum.Font.GothamBold

local MAIN_W = 560
local MAIN_H = 430
local SIDEBAR_W = 140
local CONTENT_W = MAIN_W - SIDEBAR_W -- 420
local PREVIEW_W = 224
local PREVIEW_GAP = 8
local HUB_W = MAIN_W + PREVIEW_GAP + PREVIEW_W -- 792
local CARD_W = 122
local CARD_H = 104
local GRID_PAD = 10
local GRID_COLS = 3
local DEFAULT_POS = UDim2.new(0.5, 0, 0, 24)
local STACK_PREVIEW_H = 210
local previewPanelW, previewPanelH = PREVIEW_W, MAIN_H - 34

-- Настройки меню (значения по умолчанию; часть названий палитры и поведения
-- перенесена из жир.lua:52401–52520, конкретные RGB акцентов — палитра Aeros).
local SETTINGS = {
	uiScale = 1,
	fitToScreen = true,
	motion = true,
	sounds = true,
	volume = 0.5,
	launcher = true,
	blur = false,
	accent = "Ocean",
	menuKey = Enum.KeyCode.RightShift,
	showFpsPing = false,
	showKeybinds = false,
	language = "en",
	antiAfk = false,
	screenStretch = 0,
	trollyNpc = true,
	trollyDances = true,
	trollyVolume = 100,
}
local ACCENTS = {
	Ocean = Color3.fromRGB(86, 168, 255),
	Crimson = Color3.fromRGB(235, 80, 100),
	Ember = Color3.fromRGB(255, 138, 76),
	Gold = Color3.fromRGB(240, 196, 90),
	Mint = Color3.fromRGB(86, 220, 170),
	Violet = Color3.fromRGB(160, 120, 255),
	Rose = Color3.fromRGB(255, 128, 196),
	Ice = Color3.fromRGB(140, 220, 255),
}
local ACCENT_ORDER = { "Ocean", "Crimson", "Ember", "Gold", "Mint", "Violet", "Rose", "Ice" }
local ADAPT = { touch = false, compact = false, portrait = false, vw = 1280, vh = 720, safeLeft = 0, safeTop = 0, safeRight = 0, safeBottom = 0, scale = 1 }
local layoutHooks = {}
local hubUserMoved = false
local menuVisible = true
local destroyed = false

---------------------------------------------------------------------------
-- Базовые хелперы GUI
---------------------------------------------------------------------------
local function new(className, props, parent)
	local inst = Instance.new(className)
	if props then
		for k, v in pairs(props) do
			inst[k] = v
		end
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end

local function corner(obj, radius)
	local r = radius
	if type(r) == "number" then
		r = UDim.new(0, r)
	end
	return new("UICorner", { CornerRadius = r }, obj)
end

local function stroke(obj, color, thickness, transparency)
	return new("UIStroke", {
		Color = color or Color3.new(1, 1, 1),
		Thickness = thickness or 1,
		Transparency = transparency or 0,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, obj)
end

local function label(parent, props)
	local o = {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Font = FONT,
		TextColor3 = COL.text,
		TextSize = 11,
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		RichText = false,
		AutoLocalize = false,
	}
	for k, v in pairs(props or {}) do
		o[k] = v
	end
	return new("TextLabel", o, parent)
end

local function button(parent, props)
	local o = {
		BackgroundColor3 = COL.field,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		AutoLocalize = false,
		Text = "",
		Font = FONT,
		TextColor3 = COL.text,
		TextSize = 11,
	}
	for k, v in pairs(props or {}) do
		o[k] = v
	end
	return new("TextButton", o, parent)
end

local function frame(parent, props)
	local o = {
		BackgroundColor3 = COL.row,
		BorderSizePixel = 0,
	}
	for k, v in pairs(props or {}) do
		o[k] = v
	end
	return new("Frame", o, parent)
end

local function tween(obj, time, props)
	if not SETTINGS.motion then
		for k, v in pairs(props) do
			obj[k] = v
		end
		return nil
	end
	local t = TweenService:Create(obj, TweenInfo.new(time, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props)
	t:Play()
	return t
end

-- Звуки интерфейса: id из GAME_SOUND_LIBRARY (жир.lua:30175–30181).
local UI_SOUNDS = {
	click = "rbxasset://sounds/clickfast.wav",
	switch = "rbxasset://sounds/SWITCH3.wav",
	soft = "rbxassetid://16480568148",
	tick = "rbxassetid://9120658649",
}

local function playUiSound(kind)
	if not SETTINGS.sounds or destroyed then
		return
	end
	local id = UI_SOUNDS[kind or "click"]
	if not id then
		return
	end
	pcall(function()
		local s = Instance.new("Sound")
		s.Name = "AerosUiSound"
		s.SoundId = id
		s.Volume = 0.35 * SETTINGS.volume
		s.Parent = SoundService
		s:Play()
		task.delay(2, function()
			if s then
				s:Destroy()
			end
		end)
	end)
end

local function setPlaceholder(textBox, text)
	textBox.PlaceholderText = text
end

---------------------------------------------------------------------------
-- Глобальное состояние / API-заготовка
---------------------------------------------------------------------------
local Aeros = {
	Config = {},
	OnChange = nil,
}
_G.AerosUI = Aeros
pcall(function()
	if getgenv then
		getgenv().AerosUI = Aeros
	end
end)

-- Status label created after screenGui init (will be moved there)
statusLabel = nil

-- Status label created after screenGui init (will be moved there)

local function fireChange(name, value)
	Aeros.Config[name] = value
	if type(Aeros.OnChange) == "function" then
		local ok, err = pcall(Aeros.OnChange, name, value)
		if not ok then
			warn("[AerosUI] OnChange: " .. tostring(err))
		end
	end
end

---------------------------------------------------------------------------
-- Данные скинов (замени на свои)
-- category: "Gun" | "Knife"
-- model:    "gun" | "bow" | "bomb" | "knife"
---------------------------------------------------------------------------
local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local SKINS = {
	-- Верхние 9 — как на референсе
	{ name = "Blaster", rarity = "Godly", category = "Gun", model = "gun", primary = rgb(235, 98, 64), secondary = rgb(58, 38, 36), accent = rgb(255, 180, 96) },
	{ name = "Blizzard", rarity = "Godly", category = "Gun", model = "gun", primary = rgb(160, 216, 248), secondary = rgb(52, 84, 118), accent = rgb(232, 248, 255) },
	{ name = "Blossom", rarity = "Godly", category = "Gun", model = "gun", primary = rgb(255, 152, 200), secondary = rgb(116, 56, 92), accent = rgb(255, 224, 240) },
	{ name = "Blue Emberbow", rarity = "Unique", category = "Gun", model = "bow", primary = rgb(38, 70, 132), secondary = rgb(18, 28, 58), accent = rgb(64, 156, 255) },
	{ name = "Bombs", rarity = "Common", category = "Gun", model = "bomb", primary = rgb(70, 72, 82), secondary = rgb(38, 40, 48), accent = rgb(255, 140, 60) },
	{ name = "Borealis", rarity = "Godly", category = "Gun", model = "gun", primary = rgb(74, 214, 184), secondary = rgb(28, 78, 94), accent = rgb(186, 255, 236) },
	{ name = "Butterflies", rarity = "Rare", category = "Knife", model = "knife", primary = rgb(232, 140, 214), secondary = rgb(92, 52, 102), accent = rgb(255, 200, 240) },
	{ name = "Candied", rarity = "Rare", category = "Knife", model = "knife", primary = rgb(238, 92, 96), secondary = rgb(104, 44, 48), accent = rgb(255, 226, 226) },
	{ name = "Candleflame", rarity = "Rare", category = "Knife", model = "knife", primary = rgb(136, 92, 220), secondary = rgb(54, 38, 92), accent = rgb(255, 176, 84) },
	-- Дополнительные примеры (прокрутка и вкладка Knife)
	{ name = "Thunderbolt", rarity = "Godly", category = "Gun", model = "gun", primary = rgb(250, 210, 80), secondary = rgb(70, 58, 30), accent = rgb(255, 250, 200) },
	{ name = "Obsidian", rarity = "Unique", category = "Gun", model = "gun", primary = rgb(58, 58, 72), secondary = rgb(26, 26, 36), accent = rgb(168, 120, 255) },
	{ name = "Frostbite", rarity = "Godly", category = "Knife", model = "knife", primary = rgb(150, 226, 255), secondary = rgb(42, 82, 112), accent = rgb(236, 250, 255) },
	{ name = "Nightfall", rarity = "Unique", category = "Knife", model = "knife", primary = rgb(64, 58, 122), secondary = rgb(26, 24, 56), accent = rgb(150, 120, 255) },
	{ name = "Sunburst", rarity = "Rare", category = "Knife", model = "knife", primary = rgb(255, 176, 72), secondary = rgb(104, 62, 30), accent = rgb(255, 238, 160) },
}

local function shade(c, k)
	return Color3.new(math.clamp(c.R * k, 0, 1), math.clamp(c.G * k, 0, 1), math.clamp(c.B * k, 0, 1))
end

-- PULSE-скины из жир.lua:30588–30597 (key, nm, t, asset, icon, draw, rig, col, col2).
-- Модель в нашем UI процедурная; цвета col/col2 взяты из исходника.
local PULSE_SKINS = {
	{ key = "Pulse_Oni", nm = "Oni Katana", t = "Knife", asset = 102752176236150, icon = "oni", draw = "iai",
		col = { 255, 140, 215 }, col2 = { 255, 255, 255 } },
	{ key = "Pulse_Enma", nm = "Enma", t = "Knife", asset = 132111895049988, icon = "enma", draw = "twirl",
		col = { 160, 95, 255 }, col2 = { 60, 20, 140 } },
	{ key = "Pulse_PinkRoyale", nm = "Pink Royale", t = "Gun", asset = 18930306534, icon = "pinkdeagle", draw = "toss",
		col = { 255, 130, 220 }, col2 = { 255, 235, 250 } },
	{ key = "Pulse_KawaiiPop", nm = "Kawaii Pop", t = "Gun", asset = 17241926751, icon = "kawaiib", draw = "spin",
		col = { 150, 215, 255 }, col2 = { 255, 255, 255 } },
	{ key = "Pulse_DragonLore", nm = "Dragon Lore", t = "Gun", asset = 127059994564492, icon = "awpdragon", draw = "raise", rig = "sniper",
		col = { 255, 190, 80 }, col2 = { 255, 90, 30 } },
	{ key = "Pulse_HydraKRNL", nm = "Hydra KRNL", t = "Gun", asset = 13997931944, icon = "krnl", draw = "sideroll", rig = "rifle",
		col = { 110, 255, 120 }, col2 = { 150, 80, 255 } },
	{ key = "Pulse_EjderVandal", nm = "Ejder Vandal", t = "Gun", asset = 13889045485, icon = "vandal", draw = "aktilt", rig = "rifle",
		col = { 255, 80, 40 }, col2 = { 255, 210, 60 } },
	{ key = "Pulse_BoneReaper", nm = "Bone Reaper", t = "Gun", asset = 127237945887338, icon = "demonsniper", draw = "heavy", rig = "sniper",
		col = { 235, 225, 175 }, col2 = { 200, 30, 45 } },
}

for _, spec in ipairs(PULSE_SKINS) do
	local c1 = rgb(spec.col[1], spec.col[2], spec.col[3])
	local c2 = rgb(spec.col2[1], spec.col2[2], spec.col2[3])
	SKINS[#SKINS + 1] = {
		name = spec.nm,
		rarity = "Pulse",
		category = spec.t,
		model = spec.t == "Knife" and "knife" or "gun",
		primary = c1,
		secondary = shade(c1, 0.3),
		accent = c2,
		pulse = true,
		pulseKey = spec.key,
		asset = spec.asset,
		icon = spec.icon,
		drawAnim = spec.draw,
		rig = spec.rig,
	}
end

-- Аватар-пресеты из жир.lua:46845–46847 (code — user ID, label — имя пресета).
local AVATAR_SKINS = {
	{ code = "163620952", label = "Iysglimt" },
	{ code = "8990346215", label = "runeaid" },
	{ code = "89003145", label = "7788s" },
	{ code = "1219722", label = "coldness" },
	{ code = "1195061435", label = "reaizsym" },
	{ code = "887330563", label = "aurqzv" },
}

for _, preset in ipairs(AVATAR_SKINS) do
	SKINS[#SKINS + 1] = {
		name = preset.label,
		rarity = "Avatar",
		category = "Avatar",
		kind = "avatar",
		userId = tonumber(preset.code),
		sourceCode = preset.code,
	}
end

local RARITIES = { "All rarities", "Common", "Rare", "Unique", "Godly", "Pulse" }
local RARITY_COLORS = {
	Common = Color3.fromRGB(176, 190, 196),
	Rare = Color3.fromRGB(104, 176, 255),
	Unique = Color3.fromRGB(190, 136, 255),
	Godly = Color3.fromRGB(255, 204, 112),
	Pulse = Color3.fromRGB(110, 255, 230),
	Avatar = Color3.fromRGB(164, 224, 255),
}

local function rarityColor(rarity)
	return RARITY_COLORS[rarity] or COL.dim
end

---------------------------------------------------------------------------
-- 3D-модели для карточек и превью (ViewportFrame, без внешних ассетов)
---------------------------------------------------------------------------
local function setupViewport(vp)
	vp.BackgroundTransparency = 1
	vp.Ambient = Color3.fromRGB(175, 182, 190)
	vp.LightColor = Color3.fromRGB(255, 255, 255)
	vp.LightDirection = Vector3.new(-0.5, -1, -0.6)
end

local function modelPart(parent, size, cf, color, material, shape)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Parent = parent
	return p
end

local MAT = Enum.Material.SmoothPlastic
local NEON = Enum.Material.Neon
local METAL = Enum.Material.Metal
local BALL = Enum.PartType.Ball
local CYL = Enum.PartType.Cylinder
local WHITE = Color3.fromRGB(236, 243, 246)
local DARK = Color3.fromRGB(34, 40, 48)

local function buildGun(parent, item, detailed)
	local P, S, A = item.primary, item.secondary, item.accent
	-- корпус и планка
	modelPart(parent, Vector3.new(1.25, 0.42, 0.30), CFrame.new(0, 0, 0), P, MAT)
	modelPart(parent, Vector3.new(0.80, 0.24, 0.335), CFrame.new(-0.08, -0.02, 0), S, MAT)
	modelPart(parent, Vector3.new(0.92, 0.075, 0.34), CFrame.new(-0.05, 0.115, 0), A, NEON)
	modelPart(parent, Vector3.new(0.92, 0.05, 0.13), CFrame.new(-0.05, 0.245, 0), S, METAL)
	for i = 0, 7 do
		modelPart(parent, Vector3.new(0.055, 0.05, 0.17), CFrame.new(-0.46 + i * 0.115, 0.292, 0), S, METAL)
	end
	-- ствол, кожух, тормоз
	modelPart(parent, Vector3.new(0.85, 0.20, 0.20), CFrame.new(0.92, 0.07, 0), S, MAT)
	modelPart(parent, Vector3.new(0.42, 0.27, 0.27), CFrame.new(0.74, 0.07, 0), P, METAL)
	if detailed then
		for i = 0, 2 do
			modelPart(parent, Vector3.new(0.06, 0.065, 0.285), CFrame.new(0.63 + i * 0.11, 0.07, 0), A, NEON)
		end
	end
	modelPart(parent, Vector3.new(0.17, 0.25, 0.25), CFrame.new(1.35, 0.07, 0), P, METAL, CYL)
	modelPart(parent, Vector3.new(0.06, 0.265, 0.265), CFrame.new(1.45, 0.07, 0), A, NEON, CYL)
	if detailed then
		modelPart(parent, Vector3.new(0.10, 0.13, 0.13), CFrame.new(1.49, 0.07, 0), DARK, MAT, BALL)
	end
	-- оптика
	modelPart(parent, Vector3.new(0.44, 0.16, 0.16), CFrame.new(-0.12, 0.42, 0), S, METAL, CYL)
	modelPart(parent, Vector3.new(0.11, 0.14, 0.14), CFrame.new(0.12, 0.42, 0), A, NEON, BALL)
	modelPart(parent, Vector3.new(0.045, 0.17, 0.17), CFrame.new(0.135, 0.42, 0), P, MAT, CYL)
	if detailed then
		modelPart(parent, Vector3.new(0.045, 0.17, 0.17), CFrame.new(-0.345, 0.42, 0), P, MAT, CYL)
		modelPart(parent, Vector3.new(0.07, 0.15, 0.11), CFrame.new(-0.26, 0.30, 0), S, MAT)
		modelPart(parent, Vector3.new(0.07, 0.15, 0.11), CFrame.new(0.05, 0.30, 0), S, MAT)
	end
	-- рукоять, спуск, магазин
	local gripCf = CFrame.new(-0.40, -0.46, 0) * CFrame.Angles(0, 0, math.rad(-14))
	modelPart(parent, Vector3.new(0.32, 0.66, 0.28), gripCf, S, MAT)
	modelPart(parent, Vector3.new(0.35, 0.09, 0.31), gripCf * CFrame.new(0, -0.30, 0), A, NEON)
	if detailed then
		modelPart(parent, Vector3.new(0.335, 0.045, 0.295), gripCf * CFrame.new(0, -0.10, 0), P, MAT)
		modelPart(parent, Vector3.new(0.335, 0.045, 0.295), gripCf * CFrame.new(0, -0.19, 0), P, MAT)
	end
	local magCf = CFrame.new(0.02, -0.45, 0) * CFrame.Angles(0, 0, math.rad(8))
	modelPart(parent, Vector3.new(0.24, 0.55, 0.24), magCf, S, MAT)
	modelPart(parent, Vector3.new(0.10, 0.26, 0.26), magCf * CFrame.new(0, 0.04, 0), A, NEON)
	modelPart(parent, Vector3.new(0.28, 0.085, 0.28), magCf * CFrame.new(0, -0.30, 0), P, METAL)
	modelPart(parent, Vector3.new(0.26, 0.05, 0.12), CFrame.new(-0.19, -0.30, 0), S, METAL)
	modelPart(parent, Vector3.new(0.06, 0.17, 0.08), CFrame.new(-0.16, -0.235, 0) * CFrame.Angles(0, 0, math.rad(18)), A, NEON)
	-- цевьё
	modelPart(parent, Vector3.new(0.52, 0.12, 0.22), CFrame.new(0.40, -0.185, 0), P, MAT)
	-- приклад
	modelPart(parent, Vector3.new(0.22, 0.32, 0.26), CFrame.new(-0.70, -0.06, 0), P, MAT)
	modelPart(parent, Vector3.new(0.11, 0.48, 0.32), CFrame.new(-0.89, -0.09, 0), S, MAT)
	modelPart(parent, Vector3.new(0.32, 0.09, 0.24), CFrame.new(-0.66, 0.17, 0), S, MAT)
	if detailed then
		modelPart(parent, Vector3.new(0.30, 0.04, 0.24), CFrame.new(0.40, -0.245, 0), S, NEON)
		modelPart(parent, Vector3.new(0.22, 0.075, 0.28), CFrame.new(-0.70, -0.13, 0), A, NEON)
		modelPart(parent, Vector3.new(0.17, 0.075, 0.36), CFrame.new(0.20, 0.16, 0), S, MAT)
		for _, side in ipairs({ -1, 1 }) do
			for _, rx in ipairs({ -0.44, -0.24, 0.16, 0.36 }) do
				modelPart(parent, Vector3.new(0.06, 0.06, 0.06), CFrame.new(rx, -0.02, side * 0.168), S, METAL, BALL)
			end
		end
	end
end

local function buildBow(parent, item, detailed)
	local P, S, A = item.primary, item.secondary, item.accent
	local segs = 16
	local cx, R = -0.80, 1.05
	local a0, a1 = math.rad(-62), math.rad(62)
	local prev
	for i = 0, segs do
		local a = a0 + (a1 - a0) * (i / segs)
		local p = Vector3.new(cx + R * math.cos(a), R * math.sin(a), 0)
		if prev then
			local mid = (prev + p) * 0.5
			local d = p - prev
			local ang = math.atan2(d.Y, d.X)
			local core = (i >= 6 and i <= 11)
			modelPart(parent, Vector3.new(d.Magnitude + 0.05, 0.125, 0.125), CFrame.new(mid.X, mid.Y, mid.Z) * CFrame.Angles(0, 0, ang), core and A or P, core and NEON or MAT)
			if detailed and (i == 5 or i == 12) then
				modelPart(parent, Vector3.new(d.Magnitude + 0.02, 0.17, 0.17), CFrame.new(mid.X, mid.Y, mid.Z) * CFrame.Angles(0, 0, ang), S, METAL)
			end
		end
		prev = p
	end
	local tipY = R * math.sin(a1)
	local tipX = cx + R * math.cos(a1)
	for _, sy in ipairs({ -1, 1 }) do
		modelPart(parent, Vector3.new(0.17, 0.17, 0.17), CFrame.new(tipX, tipY * sy, 0), A, NEON, BALL)
		if detailed then
			local ca = math.rad(50) * sy
			local cpos = Vector3.new(cx + R * math.cos(ca), R * math.sin(ca), 0)
			modelPart(parent, Vector3.new(0.15, 0.20, 0.20), CFrame.new(cpos.X, cpos.Y, cpos.Z) * CFrame.Angles(0, 0, ca + math.pi / 2), S, METAL)
		end
	end
	-- рукоять в центре дуги
	modelPart(parent, Vector3.new(0.20, 0.50, 0.20), CFrame.new(0.25, 0, 0), S, MAT)
	modelPart(parent, Vector3.new(0.24, 0.20, 0.24), CFrame.new(0.25, 0, 0), A, NEON)
	if detailed then
		modelPart(parent, Vector3.new(0.225, 0.055, 0.225), CFrame.new(0.25, 0.18, 0), S, METAL)
		modelPart(parent, Vector3.new(0.225, 0.055, 0.225), CFrame.new(0.25, -0.18, 0), S, METAL)
		for _, side in ipairs({ -1, 1 }) do
			modelPart(parent, Vector3.new(0.20, 0.36, 0.05), CFrame.new(0.24, 0, side * 0.125), P, METAL)
		end
		modelPart(parent, Vector3.new(0.18, 0.05, 0.05), CFrame.new(0.37, 0.02, 0.12), S, METAL)
		modelPart(parent, Vector3.new(0.06, 0.07, 0.07), CFrame.new(0.46, 0.02, 0.14), A, NEON, BALL)
	end
	-- тетива
	modelPart(parent, Vector3.new(0.04, tipY * 2, 0.04), CFrame.new(tipX, 0, 0), Color3.fromRGB(210, 235, 255), NEON)
	-- стрела
	local arrowColor = Color3.fromRGB(214, 238, 255)
	modelPart(parent, Vector3.new(1.02, 0.055, 0.055), CFrame.new(0.25, 0, 0.16), arrowColor, MAT)
	modelPart(parent, Vector3.new(0.20, 0.20, 0.065), CFrame.new(0.78, 0, 0.16) * CFrame.Angles(0, 0, math.rad(45)), A, NEON)
	modelPart(parent, Vector3.new(0.22, 0.10, 0.03), CFrame.new(-0.22, 0.075, 0.16), A, NEON)
	modelPart(parent, Vector3.new(0.22, 0.10, 0.03), CFrame.new(-0.22, -0.075, 0.16), A, NEON)
	modelPart(parent, Vector3.new(0.07, 0.07, 0.07), CFrame.new(-0.28, 0, 0.16), S, METAL, BALL)
	if detailed then
		modelPart(parent, Vector3.new(0.05, 0.085, 0.085), CFrame.new(0.46, 0, 0.16), S, METAL, CYL)
		modelPart(parent, Vector3.new(0.06, 0.085, 0.085), CFrame.new(-0.04, 0, 0.16), S, METAL, CYL)
		modelPart(parent, Vector3.new(0.12, 0.12, 0.075), CFrame.new(0.79, 0, 0.16) * CFrame.Angles(0, 0, math.rad(45)), WHITE, METAL)
		local embers = {
			{ 0.10, 0.62, 0.26, 0.11 },
			{ 0.42, 0.74, -0.14, 0.08 },
			{ -0.12, -0.66, -0.20, 0.10 },
			{ 0.38, -0.52, 0.22, 0.075 },
			{ -0.20, 0.34, -0.26, 0.06 },
		}
		for _, e in ipairs(embers) do
			modelPart(parent, Vector3.new(e[4], e[4], e[4]), CFrame.new(e[1], e[2], e[3]), A, NEON, BALL)
		end
	end
end

local function buildKnife(parent, item, detailed)
	local P, S, A = item.primary, item.secondary, item.accent
	-- рукоять
	modelPart(parent, Vector3.new(0.66, 0.17, 0.15), CFrame.new(-0.37, 0, 0), S, MAT)
	modelPart(parent, Vector3.new(0.05, 0.19, 0.17), CFrame.new(-0.16, 0, 0), P, MAT)
	modelPart(parent, Vector3.new(0.05, 0.19, 0.17), CFrame.new(-0.37, 0, 0), P, MAT)
	if detailed then
		modelPart(parent, Vector3.new(0.05, 0.19, 0.17), CFrame.new(-0.58, 0, 0), P, MAT)
	end
	modelPart(parent, Vector3.new(0.12, 0.21, 0.19), CFrame.new(-0.74, 0, 0), P, METAL)
	modelPart(parent, Vector3.new(0.10, 0.10, 0.10), CFrame.new(-0.82, 0, 0), A, NEON, BALL)
	if detailed then
		for _, z in ipairs({ -0.078, 0.078 }) do
			for _, rx in ipairs({ -0.265, -0.475, -0.65 }) do
				modelPart(parent, Vector3.new(0.055, 0.055, 0.055), CFrame.new(rx, 0, z), A, NEON, BALL)
			end
		end
	end
	-- гарда
	modelPart(parent, Vector3.new(0.09, 0.40, 0.22), CFrame.new(0.03, 0, 0), S, METAL)
	modelPart(parent, Vector3.new(0.12, 0.12, 0.12), CFrame.new(0.03, 0.215, 0), P, METAL, BALL)
	modelPart(parent, Vector3.new(0.12, 0.12, 0.12), CFrame.new(0.03, -0.215, 0), P, METAL, BALL)
	if detailed then
		modelPart(parent, Vector3.new(0.09, 0.09, 0.09), CFrame.new(0.03, 0.275, 0), A, NEON, BALL)
		modelPart(parent, Vector3.new(0.09, 0.09, 0.09), CFrame.new(0.03, -0.275, 0), A, NEON, BALL)
		modelPart(parent, Vector3.new(0.09, 0.235, 0.10), CFrame.new(0.125, 0.01, 0), S, METAL)
	end
	-- клинок
	modelPart(parent, Vector3.new(0.76, 0.21, 0.07), CFrame.new(0.46, 0.01, 0), P, METAL)
	modelPart(parent, Vector3.new(0.74, 0.06, 0.084), CFrame.new(0.46, 0.095, 0), S, MAT)
	modelPart(parent, Vector3.new(0.74, 0.035, 0.076), CFrame.new(0.46, -0.088, 0), WHITE, METAL)
	modelPart(parent, Vector3.new(0.58, 0.05, 0.084), CFrame.new(0.40, 0.01, 0), A, NEON)
	modelPart(parent, Vector3.new(0.26, 0.15, 0.068), CFrame.new(0.97, 0.04, 0), P, METAL)
	modelPart(parent, Vector3.new(0.20, 0.09, 0.06), CFrame.new(1.18, 0.065, 0), P, METAL)
	if detailed then
		modelPart(parent, Vector3.new(0.14, 0.05, 0.055), CFrame.new(1.29, 0.075, 0), P, METAL)
		modelPart(parent, Vector3.new(0.20, 0.035, 0.07), CFrame.new(0.97, 0.10, 0), WHITE, METAL)
	end
end

local function buildBomb(parent, item, detailed)
	local P, S, A = item.primary, item.secondary, item.accent
	modelPart(parent, Vector3.new(1.0, 1.0, 1.0), CFrame.new(0, 0, 0), P, MAT, BALL)
	modelPart(parent, Vector3.new(0.16, 1.06, 1.06), CFrame.new(0, 0, 0) * CFrame.Angles(0, 0, math.rad(32)), A, NEON, CYL)
	modelPart(parent, Vector3.new(0.09, 1.045, 1.045), CFrame.new(0, 0, 0) * CFrame.Angles(0, 0, math.rad(-42)), S, METAL, CYL)
	-- горловина
	modelPart(parent, Vector3.new(0.18, 0.44, 0.44), CFrame.new(0, 0.52, 0) * CFrame.Angles(0, 0, math.rad(90)), S, MAT, CYL)
	modelPart(parent, Vector3.new(0.05, 0.37, 0.37), CFrame.new(0, 0.63, 0) * CFrame.Angles(0, 0, math.rad(90)), A, NEON, CYL)
	modelPart(parent, Vector3.new(0.10, 0.30, 0.30), CFrame.new(0, 0.70, 0) * CFrame.Angles(0, 0, math.rad(90)), S, METAL, CYL)
	-- фитиль
	local fuseCol = Color3.fromRGB(196, 178, 140)
	modelPart(parent, Vector3.new(0.07, 0.28, 0.07), CFrame.new(0.04, 0.85, 0) * CFrame.Angles(0, 0, math.rad(-20)), fuseCol, MAT)
	modelPart(parent, Vector3.new(0.065, 0.22, 0.065), CFrame.new(0.15, 1.01, 0) * CFrame.Angles(0, 0, math.rad(-48)), fuseCol, MAT)
	modelPart(parent, Vector3.new(0.15, 0.15, 0.15), CFrame.new(0.23, 1.10, 0), A, NEON, BALL)
	if detailed then
		-- эмблема на «лице» шара (+Z)
		local face = CFrame.new(0, 0, 0.50) * CFrame.Angles(0, math.rad(-90), 0)
		modelPart(parent, Vector3.new(0.07, 0.54, 0.54), face, S, METAL, CYL)
		modelPart(parent, Vector3.new(0.06, 0.32, 0.32), face * CFrame.new(0.03, 0, 0), A, NEON, CYL)
		modelPart(parent, Vector3.new(0.05, 0.15, 0.15), face * CFrame.new(0.085, 0, 0) * CFrame.Angles(math.rad(45), 0, 0), P, METAL)
		-- заклёпки
		local rivets = {
			{ 0.294, 0, 0.392 }, { 0.2205, 0.1715, 0.4018 }, { 0.122, 0.269, 0.391 },
			{ 0.3675, -0.098, 0.3087 }, { -0.295, 0.118, 0.392 },
		}
		for _, rpos in ipairs(rivets) do
			modelPart(parent, Vector3.new(0.07, 0.07, 0.07), CFrame.new(rpos[1], rpos[2], rpos[3]), S, METAL, BALL)
		end
		-- искры
		modelPart(parent, Vector3.new(0.07, 0.07, 0.07), CFrame.new(0.33, 1.16, 0.04), A, NEON, BALL)
		modelPart(parent, Vector3.new(0.05, 0.05, 0.05), CFrame.new(0.19, 1.21, -0.05), A, NEON, BALL)
		modelPart(parent, Vector3.new(0.055, 0.055, 0.055), CFrame.new(0.30, 1.01, -0.05), A, NEON, BALL)
	end
end

local function buildItemModel(parent, item, detailed)
	if item.model == "bow" then
		buildBow(parent, item, detailed)
	elseif item.model == "bomb" then
		buildBomb(parent, item, detailed)
	elseif item.model == "knife" then
		buildKnife(parent, item, detailed)
	else
		buildGun(parent, item, detailed)
	end
end

-- Камера подбирается под тип модели. Доп. аргументы (yawOffset, pitchOffset, zoom, bob)
-- используются превью для вращения, зума и лёгкого покачивания.
local function setupCamera(cam, modelType, isPreview, yawOffset, pitchOffset, zoom, bob)
	local center, distance, fov, yawDeg, pitchDeg
	if modelType == "bomb" then
		center = Vector3.new(0, 0.32, 0)
		distance = isPreview and 5.8 or 4.2
		fov = isPreview and 26 or 30
		yawDeg, pitchDeg = 38, 20
	elseif modelType == "bow" then
		center = Vector3.new(0.30, 0, 0)
		distance = isPreview and 5.0 or 4.7
		fov = isPreview and 26 or 30
		yawDeg = isPreview and 64 or 26
		pitchDeg = isPreview and 12 or 16
	elseif modelType == "knife" then
		center = Vector3.new(0.24, 0.01, 0)
		distance = isPreview and 5.6 or 2.5
		fov = isPreview and 26 or 30
		yawDeg = isPreview and 60 or 30
		pitchDeg = isPreview and 15 or 18
	else
		center = Vector3.new(0.27, -0.155, 0)
		distance = isPreview and 5.2 or 3.35
		fov = isPreview and 26 or 30
		yawDeg = isPreview and 64 or 28
		pitchDeg = isPreview and 15 or 18
	end
	local yaw = math.rad(yawDeg + (yawOffset or 0))
	local pitch = math.rad(math.clamp(pitchDeg + (pitchOffset or 0), -80, 80))
	local dist = distance
	if isPreview then
		-- автоподгон: при вращении модель любой длины остаётся в узком окне превью
		local hx, hy, hz
		if modelType == "bomb" then
			hx, hy, hz = 0.55, 0.86, 0.62
		elseif modelType == "bow" then
			hx, hy, hz = 0.69, 1.01, 0.29
		elseif modelType == "knife" then
			hx, hy, hz = 1.12, 0.32, 0.12
		else
			hx, hy, hz = 1.29, 0.66, 0.20
		end
		local halfW = math.abs(math.cos(yaw)) * hx + math.abs(math.sin(yaw)) * hz
		local halfD = math.abs(math.sin(yaw)) * hx + math.abs(math.cos(yaw)) * hz
		local halfH = hy * math.abs(math.cos(pitch)) + halfD * math.abs(math.sin(pitch))
		local tanHalfV = math.tan(math.rad(fov) * 0.5)
		local tanHalfH = tanHalfV * (previewPanelW / previewPanelH)
		local fit = math.max(halfW / (tanHalfH * 0.93), halfH / (tanHalfV * 0.93))
		dist = math.max(distance, fit)
	end
	dist = dist * (zoom or 1)
	center = center + Vector3.new(0, bob or 0, 0)
	local dir = Vector3.new(math.sin(yaw) * math.cos(pitch), math.sin(pitch), math.cos(yaw) * math.cos(pitch))
	cam.FieldOfView = fov
	cam.CFrame = CFrame.lookAt(center + dir * dist, center)
end

local function makeItemViewport(parent, item, width, height, isPreview)
	local vp = Instance.new("ViewportFrame")
	vp.Active = false
	vp.BorderSizePixel = 0
	vp.Size = UDim2.new(0, width, 0, height)
	setupViewport(vp)
	local cam = Instance.new("Camera")
	cam.Parent = vp
	vp.CurrentCamera = cam
	setupCamera(cam, item.model, isPreview)
	local world = Instance.new("WorldModel")
	world.Parent = vp
	buildItemModel(world, item, isPreview)
	vp.Parent = parent
	return vp, cam, world
end

---------------------------------------------------------------------------
-- Корень: окно, основная панель, превью, верхняя строка
---------------------------------------------------------------------------
local hub = frame(screenGui, {
	Name = "Hub",
	BackgroundTransparency = 1,
	Size = UDim2.new(0, HUB_W, 0, MAIN_H),
	Position = DEFAULT_POS,
	AnchorPoint = Vector2.new(0.5, 0),
})
local hubScale = new("UIScale", { Scale = 1 }, hub)

local main = frame(hub, {
	Name = "Main",
	BackgroundColor3 = COL.main,
	BackgroundTransparency = 0.06,
	Size = UDim2.new(0, MAIN_W, 0, MAIN_H),
	Position = UDim2.new(0, 0, 0, 0),
})
corner(main, 14)

local sidebar = frame(main, {
	Name = "Sidebar",
	BackgroundTransparency = 1,
	Size = UDim2.new(0, SIDEBAR_W, 0, MAIN_H),
	Position = UDim2.new(0, 0, 0, 0),
})

local content = frame(main, {
	Name = "Content",
	BackgroundTransparency = 1,
	Size = UDim2.new(0, CONTENT_W, 0, MAIN_H),
	Position = UDim2.new(0, SIDEBAR_W, 0, 0),
})

local topbar = frame(content, {
	Name = "TopBar",
	BackgroundTransparency = 1,
	Size = UDim2.new(1, 0, 0, 36),
	Position = UDim2.new(0, 0, 0, 0),
})

local titleIcon = label(topbar, {
	Name = "TitleIcon",
	Position = UDim2.new(0, 12, 0, 8),
	Size = UDim2.new(0, 14, 0, 20),
	Text = "◆",
	TextSize = 11,
	TextColor3 = COL.dim,
	TextXAlignment = Enum.TextXAlignment.Center,
})

local pageTitle = label(topbar, {
	Name = "Title",
	Position = UDim2.new(0, 30, 0, 7),
	Size = UDim2.new(0, 140, 0, 22),
	Text = "Skins",
	Font = FONT_MED,
	TextSize = 14,
})

-- Плашка пользователя (аватар + DisplayName + @username)
local userChip = frame(topbar, {
	Name = "UserChip",
	Position = UDim2.new(1, -150, 0, 5),
	Size = UDim2.new(0, 110, 0, 24),
	BackgroundColor3 = COL.chip,
	BackgroundTransparency = 0.35,
})
corner(userChip, 12)

local avatar = new("ImageLabel", {
	Name = "Avatar",
	BackgroundColor3 = COL.chipOn,
	BackgroundTransparency = 0,
	BorderSizePixel = 0,
	Position = UDim2.new(0, 3, 0, 3),
	Size = UDim2.new(0, 18, 0, 18),
	Image = "",
	ImageTransparency = 1,
	ClipsDescendants = true,
}, userChip)
corner(avatar, UDim.new(1, 0))

local avatarInitial = label(avatar, {
	Name = "Initial",
	Size = UDim2.new(1, 0, 1, 0),
	Text = string.upper(string.sub(player.DisplayName, 1, 1)),
	Font = FONT_MED,
	TextSize = 10,
	TextXAlignment = Enum.TextXAlignment.Center,
	ZIndex = 2,
})

label(userChip, {
	Name = "DisplayName",
	Position = UDim2.new(0, 24, 0, 2),
	Size = UDim2.new(0, 82, 0, 11),
	Text = player.DisplayName,
	Font = FONT_MED,
	TextSize = 10,
	TextTruncate = Enum.TextTruncate.AtEnd,
})

label(userChip, {
	Name = "Handle",
	Position = UDim2.new(0, 24, 0, 12),
	Size = UDim2.new(0, 82, 0, 10),
	Text = "@" .. player.Name,
	Font = FONT,
	TextSize = 9,
	TextColor3 = COL.muted,
	TextTruncate = Enum.TextTruncate.AtEnd,
})

-- Кнопка закрытия меню (скрывает окно; вернуть можно кнопкой Aeros или клавишей)
local closeButton = button(topbar, {
	Name = "Close",
	Position = UDim2.new(1, -28, 0, 7),
	Size = UDim2.new(0, 22, 0, 22),
	BackgroundColor3 = COL.field,
	BackgroundTransparency = 0.2,
	Text = "×",
	Font = FONT_MED,
	TextSize = 15,
	TextColor3 = COL.dim,
	ZIndex = 5,
})
corner(closeButton, UDim.new(1, 0))
closeButton.MouseEnter:Connect(function()
	closeButton.BackgroundTransparency = 0.02
	closeButton.TextColor3 = COL.text
end)
closeButton.MouseLeave:Connect(function()
	closeButton.BackgroundTransparency = 0.2
	closeButton.TextColor3 = COL.dim
end)

task.spawn(function()
	local ok, thumbnail = pcall(function()
		return Players:GetUserThumbnailAsync(player.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size48x48)
	end)
	if ok and thumbnail and avatar.Parent then
		avatar.Image = thumbnail
		avatar.ImageTransparency = 0
		avatarInitial.Visible = false
	end
end)

-- Панель превью выбранного скина
local preview = frame(hub, {
	Name = "Preview",
	BackgroundColor3 = COL.preview,
	BackgroundTransparency = 0.05,
	Position = UDim2.new(0, MAIN_W + PREVIEW_GAP, 0, 0),
	Size = UDim2.new(0, PREVIEW_W, 0, MAIN_H),
})
corner(preview, 14)

local previewViewport = Instance.new("ViewportFrame")
previewViewport.Name = "Viewport"
previewViewport.Active = true
previewViewport.BorderSizePixel = 0
previewViewport.BackgroundTransparency = 1
previewViewport.Position = UDim2.new(0, 0, 0, 0)
previewViewport.Size = UDim2.new(0, PREVIEW_W, 0, MAIN_H - 34)
setupViewport(previewViewport)
local previewCam = Instance.new("Camera")
previewCam.Parent = previewViewport
previewViewport.CurrentCamera = previewCam
local previewWorld = Instance.new("WorldModel")
previewWorld.Parent = previewViewport
previewViewport.Parent = preview

local previewName = label(preview, {
	Name = "ItemName",
	Position = UDim2.new(0, 0, 1, -32),
	Size = UDim2.new(1, 0, 0, 28),
	Text = "",
	Font = FONT_MED,
	TextSize = 13,
	TextXAlignment = Enum.TextXAlignment.Center,
	TextYAlignment = Enum.TextYAlignment.Center,
	ZIndex = 2,
})

local previewHint = label(preview, {
	Name = "DragHint",
	Position = UDim2.new(0, 0, 0, 8),
	Size = UDim2.new(1, 0, 0, 14),
	Text = "Drag to rotate",
	Font = FONT,
	TextSize = 9,
	TextColor3 = COL.muted,
	TextXAlignment = Enum.TextXAlignment.Center,
	TextTransparency = 0.25,
	ZIndex = 2,
})

local previewReset = button(preview, {
	Name = "ResetView",
	Position = UDim2.new(1, -28, 0, 6),
	Size = UDim2.new(0, 22, 0, 22),
	BackgroundColor3 = COL.field,
	BackgroundTransparency = 0.25,
	Text = "↺",
	Font = FONT_MED,
	TextSize = 13,
	TextColor3 = COL.dim,
	ZIndex = 3,
})
corner(previewReset, UDim.new(1, 0))
previewReset.MouseEnter:Connect(function()
	previewReset.BackgroundTransparency = 0.05
end)
previewReset.MouseLeave:Connect(function()
	previewReset.BackgroundTransparency = 0.25
end)

-- Крупный портрет для аватар-пресетов (вместо 3D-модели)
local previewAvatarImage = new("ImageLabel", {
	Name = "AvatarPreview",
	Visible = false,
	BackgroundColor3 = COL.field,
	BackgroundTransparency = 0.05,
	BorderSizePixel = 0,
	Position = UDim2.new(0.5, -75, 0, 10),
	Size = UDim2.new(0, 150, 0, 150),
	Image = "",
	ImageTransparency = 1,
	ScaleType = Enum.ScaleType.Fit,
	ZIndex = 2,
}, preview)
corner(previewAvatarImage, 12)
stroke(previewAvatarImage, Color3.new(1, 1, 1), 1, 0.8)
local previewAvatarInitial = label(previewAvatarImage, {
	Name = "Initial",
	Size = UDim2.new(1, 0, 1, 0),
	Text = "A",
	Font = FONT_BOLD,
	TextSize = 44,
	TextColor3 = COL.dim,
	TextXAlignment = Enum.TextXAlignment.Center,
	ZIndex = 3,
})

-- Кнопки действия под превью: Copy asset ID для PULSE-скинов, Wear/Original для аватаров
local previewPrimary = button(preview, {
	Name = "PrimaryAction",
	Visible = false,
	Position = UDim2.new(0, 8, 1, -58),
	Size = UDim2.new(1, -16, 0, 22),
	BackgroundColor3 = COL.field,
	BackgroundTransparency = 0.1,
	Text = "",
	Font = FONT_MED,
	TextSize = 10,
	TextColor3 = COL.text,
	ZIndex = 4,
})
corner(previewPrimary, 7)
local previewSecondary = button(preview, {
	Name = "SecondaryAction",
	Visible = false,
	Position = UDim2.new(0, 16, 1, -58),
	Size = UDim2.new(0, 77, 0, 22),
	BackgroundColor3 = COL.field,
	BackgroundTransparency = 0.1,
	Text = "Original",
	Font = FONT_MED,
	TextSize = 10,
	TextColor3 = COL.dim,
	ZIndex = 4,
})
corner(previewSecondary, 7)
local avatarIdBox = new("TextBox", {
	Name = "AvatarIdBox",
	Visible = false,
	Position = UDim2.new(0, 8, 1, -86),
	Size = UDim2.new(1, -16, 0, 22),
	BackgroundColor3 = COL.field,
	BackgroundTransparency = 0.1,
	BorderSizePixel = 0,
	Font = FONT,
	TextSize = 10,
	TextColor3 = COL.text,
	PlaceholderText = "User ID / username (жир.lua avatar)",
	PlaceholderColor3 = COL.muted,
	Text = "",
	ClearTextOnFocus = false,
	AutoLocalize = false,
	TextXAlignment = Enum.TextXAlignment.Left,
	ZIndex = 4,
}, preview)
corner(avatarIdBox, 7)
new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, avatarIdBox)
for _, actionButton in ipairs({ previewPrimary, previewSecondary }) do
	actionButton.MouseEnter:Connect(function()
		actionButton.BackgroundTransparency = 0
	end)
	actionButton.MouseLeave:Connect(function()
		actionButton.BackgroundTransparency = 0.1
	end)
end

local function refreshPreviewActionLayout()
	local singleW = math.clamp(previewPanelW - 24, 58, 240)
	local bw = math.clamp((previewPanelW - 32) / 2, 58, 132)
	if previewSecondary.Visible then
		local startX = (previewPanelW - (bw * 2 + 8)) / 2
		avatarIdBox.Position = UDim2.new(0, (previewPanelW - singleW) / 2, 1, -86)
		avatarIdBox.Size = UDim2.new(0, singleW, 0, 22)
		previewPrimary.Position = UDim2.new(0, startX, 1, -58)
		previewPrimary.Size = UDim2.new(0, bw, 0, 22)
		previewSecondary.Position = UDim2.new(0, startX + bw + 8, 1, -58)
		previewSecondary.Size = UDim2.new(0, bw, 0, 22)
	else
		avatarIdBox.Position = UDim2.new(0, (previewPanelW - singleW) / 2, 1, -86)
		avatarIdBox.Size = UDim2.new(0, singleW, 0, 22)
		previewPrimary.Position = UDim2.new(0, (previewPanelW - singleW) / 2, 1, -58)
		previewPrimary.Size = UDim2.new(0, singleW, 0, 22)
	end
end

local function copyToClipboard(text)
	local copied = false
	local env = _G
	pcall(function()
		if type(getgenv) == "function" then
			env = getgenv()
		end
	end)
	if type(env) == "table" then
		if type(env.setclipboard) == "function" then
			copied = pcall(env.setclipboard, text)
		elseif type(env.toclipboard) == "function" then
			copied = pcall(env.toclipboard, text)
		end
	end
	if not copied then
		pcall(function()
			if type(setclipboard) == "function" then
				setclipboard(text)
				copied = true
			end
		end)
	end
	return copied
end

-- Одевание аватар-пресета: упрощённый аналог AvatarSkins.applyUser из жир.lua
-- (жир.lua:45224–45229, 46851–46862) через HumanoidDescription текущего персонажа.
local originalAvatarDescription = nil

local function resolveAvatarPreset(value)
	local text = tostring(value or "")
	local lower = string.lower(text)
	for _, preset in ipairs(AVATAR_SKINS) do
		if preset.label == text or preset.code == text or string.lower(preset.label) == lower then
			return preset
		end
	end
	local numeric = tonumber(text)
	if numeric and numeric >= 1 and numeric < 10000000000000 then
		return { code = tostring(math.floor(numeric)), label = "User " .. tostring(math.floor(numeric)) }
	end
	return nil
end

local function getLocalHumanoid()
	local character = player.Character
	return character and character:FindFirstChildOfClass("Humanoid") or nil
end

local function wearAvatarPreset(preset)
	if not preset then
		return false, "Unknown avatar preset"
	end
	local hum = getLocalHumanoid()
	if not hum then
		return false, "No character"
	end
	local userId = tonumber(preset.code)
	if not userId then
		return false, "Invalid user ID"
	end
	local okDesc, description = pcall(function()
		return Players:GetHumanoidDescriptionFromUserId(userId)
	end)
	if not okDesc or not description then
		return false, "Avatar unavailable"
	end
	local okClone, cloned = pcall(function()
		return description:Clone()
	end)
	if not okClone or not cloned then
		return false, "Avatar clone failed"
	end
	if not originalAvatarDescription then
		local okOrig, saved = pcall(function()
			local current = hum:GetAppliedDescription()
			return current and current:Clone() or nil
		end)
		if okOrig and saved then
			originalAvatarDescription = saved
		end
	end
	if not originalAvatarDescription then
		return false, "Cannot save original avatar"
	end
	local okApply, err = pcall(function()
		hum:ApplyDescription(cloned)
	end)
	if not okApply then
		return false, "Apply failed"
	end
	Aeros.Config["Avatar Skin"] = preset.label
	return true, "Avatar: " .. preset.label
end

local function restoreAvatar()
	local hum = getLocalHumanoid()
	if not hum then
		return false, "No character"
	end
	if not originalAvatarDescription then
		Aeros.Config["Avatar Skin"] = "Original"
		return true, "Original avatar"
	end
	local okApply = pcall(function()
		local copy = originalAvatarDescription:Clone()
		hum:ApplyDescription(copy)
	end)
	if not okApply then
		return false, "Restore failed"
	end
	Aeros.Config["Avatar Skin"] = "Original"
	return true, "Original avatar restored"
end

local function loadAvatarThumb(item, imageLabel, useBust)
	if not item or not imageLabel then
		return
	end
	local cacheKey = useBust and "thumbBust" or "thumbHead"
	if item[cacheKey] then
		imageLabel.Image = item[cacheKey]
		imageLabel.ImageTransparency = 0
		local initial = imageLabel:FindFirstChild("Initial")
		if initial then
			initial.Visible = false
		end
		return
	end
	task.spawn(function()
		local thumbType = useBust and Enum.ThumbnailType.AvatarBust or Enum.ThumbnailType.HeadShot
		local ok, thumb = pcall(function()
			return Players:GetUserThumbnailAsync(item.userId, thumbType, Enum.ThumbnailSize.Size150x150)
		end)
		if ok and thumb and imageLabel.Parent then
			item[cacheKey] = thumb
			imageLabel.Image = thumb
			imageLabel.ImageTransparency = 0
			local initial = imageLabel:FindFirstChild("Initial")
			if initial then
				initial.Visible = false
			end
		end
	end)
end

local selectedItem = nil
local previewYaw, previewPitch = 0, 0
local previewZoom = 1
local previewVelYaw, previewVelPitch = 0, 0
local previewDragging = false
local previewLastX, previewLastY, previewLastTime = 0, 0, 0
local previewPinchDist = nil

local function previewHintDefault()
	if selectedItem and selectedItem.kind == "avatar" then
		return "Avatar preset · Wear"
	end
	return ADAPT.touch and "Drag · Pinch to zoom" or "Drag to rotate"
end

local function refreshPreviewCamera(bob)
	if selectedItem then
		setupCamera(previewCam, selectedItem.model, true, previewYaw, previewPitch, previewZoom, bob or 0)
	end
end

local function resetPreviewView()
	previewYaw, previewPitch = 0, 0
	previewZoom = 1
	previewVelYaw, previewVelPitch = 0, 0
	previewDragging = false
	previewPinchDist = nil
	refreshPreviewCamera(0)
end

local previewPulseImage = new("ImageLabel", {
	Name = "PulsePreview",
	Visible = false,
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Position = UDim2.new(0.5, -90, 0, 8),
	Size = UDim2.new(0, 180, 0, 180),
	Image = "",
	ImageTransparency = 0,
	ScaleType = Enum.ScaleType.Fit,
	ZIndex = 2,
}, preview)

local function updatePreview(item)
	for _, child in ipairs(previewWorld:GetChildren()) do
		child:Destroy()
	end
	previewHint.Text = previewHintDefault()
	if not item then
		previewName.Text = "No skin selected"
		previewViewport.Visible = false
		previewAvatarImage.Visible = false
		previewPulseImage.Visible = false
		avatarIdBox.Visible = false
		previewReset.Visible = false
		previewPrimary.Visible = false
		previewSecondary.Visible = false
		return
	end
	if item.kind == "avatar" then
		previewViewport.Visible = false
		previewAvatarImage.Visible = true
		previewPulseImage.Visible = false
		previewReset.Visible = false
		avatarIdBox.Visible = true
		avatarIdBox.Text = tostring(item.sourceCode or item.userId or "")
		previewAvatarImage.Image = ""
		previewAvatarImage.ImageTransparency = 1
		previewAvatarInitial.Text = string.upper(string.sub(item.name, 1, 1))
		previewAvatarInitial.Visible = true
		loadAvatarThumb(item, previewAvatarImage, true)
		previewPrimary.Visible = true
		previewPrimary.Text = "Wear"
		previewSecondary.Visible = true
		previewSecondary.Text = "Original"
		previewName.Text = item.name .. " · avatar"
		refreshPreviewActionLayout()
		return
	end
	avatarIdBox.Visible = false
	previewAvatarImage.Visible = false
	if item.pulse and item.asset then
		previewViewport.Visible = false
		previewPulseImage.Visible = true
		previewPulseImage.Image = "rbxthumb://type=Asset&w=420&h=420&id=" .. tostring(item.asset)
		previewReset.Visible = false
		previewPrimary.Visible = true
		previewPrimary.Text = "Copy asset ID"
		previewSecondary.Visible = false
		previewName.Text = item.name .. " · " .. tostring(item.category)
		refreshPreviewActionLayout()
		return
	end
	previewViewport.Visible = true
	previewPulseImage.Visible = false
	previewReset.Visible = true
	buildItemModel(previewWorld, item, true)
	previewName.Text = item.name
	previewPrimary.Visible = false
	previewSecondary.Visible = false
	refreshPreviewActionLayout()
	resetPreviewView()
end

-- Действия в превью: PULSE asset id в буфер обмена, Wear/Original для аватаров
previewPrimary.MouseButton1Click:Connect(function()
	local item = selectedItem
	if not item then
		return
	end
	playUiSound("click")
	if item.kind == "avatar" then
		previewPrimary.Text = "Applying..."
		task.spawn(function()
			local ok, message = wearAvatarPreset(resolveAvatarPreset(item.sourceCode or item.userId or item.name))
			if previewPrimary.Parent and selectedItem == item then
				previewPrimary.Text = ok and "Applied ✓" or "Failed"
				previewHint.Text = message
				task.delay(1.8, function()
					if previewPrimary.Parent and selectedItem == item then
						previewPrimary.Text = "Wear"
						previewHint.Text = previewHintDefault()
					end
				end)
			end
		end)
	elseif item.pulse and item.asset then
		local link = "rbxassetid://" .. tostring(item.asset)
		local copied = copyToClipboard(link)
		previewPrimary.Text = copied and "Copied ✓" or "Clipboard N/A"
		task.delay(1.2, function()
			if previewPrimary.Parent and selectedItem == item then
				previewPrimary.Text = "Copy asset ID"
			end
		end)
	end
end)

previewSecondary.MouseButton1Click:Connect(function()
	playUiSound("click")
	task.spawn(function()
		local ok, message = restoreAvatar()
		if previewHint.Parent then
			previewHint.Text = message
			task.delay(1.8, function()
				if previewHint.Parent then
					previewHint.Text = previewHintDefault()
				end
			end)
		end
		if not ok then
			warn("[AerosUI] " .. tostring(message))
		end
	end)
end)

-- Вращение превью: тянем мышью/пальцем, колесо — зум, инерция после отпускания
previewViewport.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		previewDragging = true
		previewVelYaw, previewVelPitch = 0, 0
		previewLastX, previewLastY = input.Position.X, input.Position.Y
		previewLastTime = os.clock()
		previewHint.TextTransparency = 0.6
		if input.UserInputType == Enum.UserInputType.Touch then
			previewPinchDist = nil
		end
	end
end)

local function updateTouchPinch()
	local touches = UserInputService:GetTouches()
	if #touches >= 2 and preview.Visible and selectedItem and selectedItem.kind ~= "avatar" then
		local dist = (touches[1].Position - touches[2].Position).Magnitude
		if previewPinchDist and previewPinchDist > 1 and dist > 1 then
			local newZoom = math.clamp(previewZoom * (previewPinchDist / dist), 0.62, 1.35)
			if math.abs(newZoom - previewZoom) > 0.0005 then
				previewZoom = newZoom
				refreshPreviewCamera(0)
			end
		end
		previewPinchDist = dist
		previewDragging = false
		return true
	end
	previewPinchDist = nil
	return false
end

UserInputService.InputChanged:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch then
		if updateTouchPinch() then
			return
		end
	end
	if not previewDragging then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
		local now = os.clock()
		local dx = input.Position.X - previewLastX
		local dy = input.Position.Y - previewLastY
		previewLastX, previewLastY = input.Position.X, input.Position.Y
		local dYaw = -dx * 0.65
		local dPitch = dy * 0.45
		previewYaw = previewYaw + dYaw
		previewPitch = math.clamp(previewPitch + dPitch, -55, 55)
		local dt = math.max(now - previewLastTime, 0.001)
		previewVelYaw = math.clamp(dYaw / dt, -540, 540) * 0.55
		previewVelPitch = math.clamp(dPitch / dt, -360, 360) * 0.55
		previewLastTime = now
		refreshPreviewCamera(0)
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch then
		previewPinchDist = nil
	end
	if not previewDragging then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		previewDragging = false
		if os.clock() - previewLastTime > 0.08 then
			previewVelYaw, previewVelPitch = 0, 0
		end
	end
end)

previewReset.MouseButton1Click:Connect(resetPreviewView)

previewViewport.MouseWheelForward:Connect(function()
	previewZoom = math.clamp(previewZoom - 0.08, 0.62, 1.35)
	refreshPreviewCamera(0)
end)

previewViewport.MouseWheelBackward:Connect(function()
	previewZoom = math.clamp(previewZoom + 0.08, 0.62, 1.35)
	refreshPreviewCamera(0)
end)

local renderConn = RunService.RenderStepped:Connect(function(dt)
	if destroyed or not (preview.Visible and selectedItem) or selectedItem.kind == "avatar" then
		return
	end
	if SETTINGS.motion and not previewDragging and (math.abs(previewVelYaw) > 0.5 or math.abs(previewVelPitch) > 0.5) then
		local decay = math.exp(-4.2 * dt)
		previewYaw = previewYaw + previewVelYaw * dt
		previewPitch = math.clamp(previewPitch + previewVelPitch * dt, -55, 55)
		previewVelYaw = previewVelYaw * decay
		previewVelPitch = previewVelPitch * decay
	end
	refreshPreviewCamera(SETTINGS.motion and math.sin(os.clock() * 1.7) * 0.03 or 0)
end)

-- Страницы
local pagesHolder = frame(content, {
	Name = "Pages",
	BackgroundTransparency = 1,
	Size = UDim2.new(1, 0, 1, -36),
	Position = UDim2.new(0, 0, 0, 36),
})
local pages = {}

---------------------------------------------------------------------------
-- Страница Skins: фильтры, поиск, сетка карточек, выбор
---------------------------------------------------------------------------
local skinsPage = frame(pagesHolder, {
	Name = "Skins",
	BackgroundTransparency = 1,
	Size = UDim2.new(1, 0, 1, 0),
})
pages.Skins = skinsPage

local activeCategory = nil -- nil = все, иначе "Knife" / "Gun"
local activeRarity = "All rarities"
local searchText = ""
local cardRefs = {}
local renderSkins
local selectItem

local controls = frame(skinsPage, {
	Name = "Controls",
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 10, 0, 0),
	Size = UDim2.new(0, 314, 0, 58),
})

local function styleChip(chip, on)
	chip.BackgroundColor3 = on and COL.chipOn or COL.chip
	chip.TextColor3 = on and COL.text or COL.dim
end

local knifeChip = button(controls, {
	Name = "Knife",
	Position = UDim2.new(0, 0, 0, 0),
	Size = UDim2.new(0, 54, 0, 28),
	Text = "Knife",
	Font = FONT_MED,
	TextSize = 11,
	BackgroundColor3 = COL.chip,
	TextColor3 = COL.dim,
})
corner(knifeChip, 7)

local gunChip = button(controls, {
	Name = "Gun",
	Position = UDim2.new(0, 60, 0, 0),
	Size = UDim2.new(0, 54, 0, 28),
	Text = "Gun",
	Font = FONT_MED,
	TextSize = 11,
	BackgroundColor3 = COL.chip,
	TextColor3 = COL.dim,
})
corner(gunChip, 7)

local avatarChip = button(controls, {
	Name = "Avatar",
	Position = UDim2.new(0, 120, 0, 0),
	Size = UDim2.new(0, 66, 0, 28),
	Text = "Avatar",
	Font = FONT_MED,
	TextSize = 11,
	BackgroundColor3 = COL.chip,
	TextColor3 = COL.dim,
})
corner(avatarChip, 7)

-- Кнопка-выпадающий список редкости
local rarityButton = button(controls, {
	Name = "RarityButton",
	Position = UDim2.new(0, 192, 0, 0),
	Size = UDim2.new(0, 122, 0, 28),
	BackgroundColor3 = COL.field,
})
corner(rarityButton, 7)

local rarityText = label(rarityButton, {
	Name = "Value",
	Position = UDim2.new(0, 8, 0, 0),
	Size = UDim2.new(1, -28, 0, 28),
	Text = activeRarity,
	Font = FONT_MED,
	TextSize = 10,
	TextColor3 = COL.dim,
	TextTruncate = Enum.TextTruncate.AtEnd,
})

label(rarityButton, {
	Name = "Arrow",
	Position = UDim2.new(1, -18, 0, 0),
	Size = UDim2.new(0, 12, 0, 28),
	Text = "▾",
	TextSize = 11,
	TextColor3 = COL.dim,
	TextXAlignment = Enum.TextXAlignment.Center,
})

-- Поле поиска
local searchBox = frame(controls, {
	Name = "SearchBox",
	Position = UDim2.new(0, 0, 0, 34),
	Size = UDim2.new(0, 314, 0, 24),
	BackgroundColor3 = COL.field,
	ClipsDescendants = true,
})
corner(searchBox, 7)

local lens = frame(searchBox, {
	Name = "Lens",
	Position = UDim2.new(0, 8, 0, 8),
	Size = UDim2.new(0, 8, 0, 8),
	BackgroundTransparency = 1,
})
corner(lens, UDim.new(1, 0))
stroke(lens, COL.muted, 1, 0.25)

frame(searchBox, {
	Name = "LensHandle",
	Position = UDim2.new(0, 15, 0, 15),
	Size = UDim2.new(0, 4, 0, 1),
	BackgroundColor3 = COL.muted,
	BackgroundTransparency = 0.25,
	Rotation = 45,
})

local searchInput = new("TextBox", {
	Name = "SearchInput",
	Position = UDim2.new(0, 20, 0, 0),
	Size = UDim2.new(1, -24, 0, 24),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Font = FONT,
	TextSize = 11,
	TextColor3 = COL.text,
	PlaceholderText = "Search",
	PlaceholderColor3 = COL.muted,
	Text = "",
	ClearTextOnFocus = false,
	AutoLocalize = false,
	TextXAlignment = Enum.TextXAlignment.Left,
}, searchBox)

searchInput:GetPropertyChangedSignal("Text"):Connect(function()
	searchText = searchInput.Text
	if renderSkins then
		renderSkins()
	end
end)

-- Подложка-перехватчик клика для закрытия меню редкости
local overlay = button(skinsPage, {
	Name = "MenuOverlay",
	Visible = false,
	BackgroundTransparency = 1,
	Position = UDim2.new(0, 0, 0, 0),
	Size = UDim2.new(1, 0, 1, 0),
	Text = "",
	ZIndex = 90,
})

local rarityMenu = frame(skinsPage, {
	Name = "RarityMenu",
	Visible = false,
	BackgroundColor3 = COL.menu,
	Position = UDim2.new(0, 192, 0, 58),
	Size = UDim2.new(0, 122, 0, 8 + #RARITIES * 22),
	ZIndex = 100,
})
corner(rarityMenu, 8)
stroke(rarityMenu, Color3.new(1, 1, 1), 1, 0.85)

for i, rarityName in ipairs(RARITIES) do
	local opt = button(rarityMenu, {
		Name = rarityName,
		Position = UDim2.new(0, 4, 0, 4 + (i - 1) * 22),
		Size = UDim2.new(0, 114, 0, 22),
		BackgroundColor3 = COL.chipOn,
		BackgroundTransparency = 0.55,
		Text = "",
		ZIndex = 101,
	})
	corner(opt, 5)
	opt.BackgroundTransparency = 1
	label(opt, {
		Position = UDim2.new(0, 8, 0, 0),
		Size = UDim2.new(1, -8, 1, 0),
		Text = rarityName,
		TextSize = 10,
		Font = FONT,
		TextColor3 = rarityName == "All rarities" and COL.dim or rarityColor(rarityName),
		ZIndex = 102,
	})
	opt.MouseEnter:Connect(function()
		opt.BackgroundTransparency = 0.55
	end)
	opt.MouseLeave:Connect(function()
		opt.BackgroundTransparency = 1
	end)
	opt.MouseButton1Click:Connect(function()
		playUiSound("click")
		activeRarity = rarityName
		rarityText.Text = rarityName
		rarityMenu.Visible = false
		overlay.Visible = false
		renderSkins()
	end)
end

local function closeRarityMenu()
	rarityMenu.Visible = false
	overlay.Visible = false
end

rarityButton.MouseButton1Click:Connect(function()
	local open = not rarityMenu.Visible
	rarityMenu.Visible = open
	overlay.Visible = open
end)
overlay.MouseButton1Click:Connect(closeRarityMenu)

-- Сетка карточек
local grid = new("ScrollingFrame", {
	Name = "Grid",
	Position = UDim2.new(0, 10, 0, 62),
	Size = UDim2.new(0, 314, 0, 246),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	CanvasSize = UDim2.new(0, 0, 0, 0),
	ScrollBarThickness = 0,
	ScrollBarImageColor3 = COL.dim,
	ScrollBarImageTransparency = 0.35,
	ScrollingDirection = Enum.ScrollingDirection.Y,
	ClipsDescendants = true,
}, skinsPage)

new("UIGridLayout", {
	CellSize = UDim2.new(0, CARD_W, 0, CARD_H),
	CellPadding = UDim2.new(0, GRID_PAD, 0, GRID_PAD),
	FillDirection = Enum.FillDirection.Horizontal,
	HorizontalAlignment = Enum.HorizontalAlignment.Center,
	VerticalAlignment = Enum.VerticalAlignment.Top,
	SortOrder = Enum.SortOrder.LayoutOrder,
}, grid)

local emptyLabel = label(skinsPage, {
	Name = "Empty",
	Visible = false,
	Position = UDim2.new(0, 0, 0, 150),
	Size = UDim2.new(1, 0, 0, 24),
	Text = "No skins found",
	TextSize = 11,
	TextColor3 = COL.muted,
	TextXAlignment = Enum.TextXAlignment.Center,
})

local function createCard(item, order)
	local isSelected = (item == selectedItem)

	local card = button(grid, {
		Name = "Card",
		Size = UDim2.new(0, CARD_W, 0, CARD_H),
		BackgroundColor3 = isSelected and COL.cardSelected or COL.card,
		LayoutOrder = order,
		Text = "",
	})
	corner(card, 9)

	local cardStroke = stroke(card, Color3.new(1, 1, 1), 1.5, isSelected and 0.25 or 1)

	if item.kind == "avatar" then
		local avatarArt = new("ImageLabel", {
			Name = "AvatarArt",
			Position = UDim2.new(0.5, -22, 0, 2),
			Size = UDim2.new(0, 44, 0, 44),
			BackgroundColor3 = COL.field,
			BackgroundTransparency = 0.1,
			BorderSizePixel = 0,
			Image = "",
			ImageTransparency = 1,
			ScaleType = Enum.ScaleType.Fit,
			ZIndex = 2,
		}, card)
		corner(avatarArt, UDim.new(1, 0))
		label(avatarArt, {
			Name = "Initial",
			Size = UDim2.new(1, 0, 1, 0),
			Text = string.upper(string.sub(item.name, 1, 1)),
			Font = FONT_BOLD,
			TextSize = 18,
			TextColor3 = COL.dim,
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 3,
		})
		loadAvatarThumb(item, avatarArt, false)
	else
		local vp = makeItemViewport(card, item, CARD_W - 2, 48, false)
		vp.Position = UDim2.new(0, 1, 0, 1)
		vp.ZIndex = 2
	end

	label(card, {
		Name = "Name",
		Position = UDim2.new(0, 2, 0, 50),
		Size = UDim2.new(1, -4, 0, 15),
		Text = item.name,
		Font = FONT_MED,
		TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 2,
	})

	label(card, {
		Name = "Rarity",
		Position = UDim2.new(0, 2, 0, 65),
		Size = UDim2.new(1, -4, 0, 13),
		Text = item.rarity,
		Font = FONT,
		TextSize = 10,
		TextColor3 = rarityColor(item.rarity),
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 2,
	})

	local badge = frame(card, {
		Name = "Check",
		Visible = isSelected,
		Position = UDim2.new(1, -22, 0, 5),
		Size = UDim2.new(0, 16, 0, 16),
		BackgroundColor3 = Color3.new(1, 1, 1),
		ZIndex = 3,
	})
	corner(badge, UDim.new(1, 0))

	label(badge, {
		Name = "Mark",
		Size = UDim2.new(1, 0, 1, 0),
		Text = "✓",
		Font = FONT_BOLD,
		TextSize = 11,
		TextColor3 = COL.checkInk,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 4,
	})

	card.MouseEnter:Connect(function()
		if item == selectedItem then
			card.BackgroundColor3 = COL.cardSelected
		else
			card.BackgroundColor3 = COL.cardHover
		end
	end)
	card.MouseLeave:Connect(function()
		card.BackgroundColor3 = (item == selectedItem) and COL.cardSelected or COL.card
	end)
	card.MouseButton1Click:Connect(function()
		playUiSound("click")
		if selectItem then
			selectItem(item)
		end
	end)

	cardRefs[item] = { card = card, check = badge, stroke = cardStroke }
end

local function refreshCardSelection()
	for it, ref in pairs(cardRefs) do
		local sel = (it == selectedItem)
		ref.check.Visible = sel
		ref.stroke.Transparency = sel and 0.25 or 1
		ref.card.BackgroundColor3 = sel and COL.cardSelected or COL.card
	end
end

-- Назначаем forward-объявленные функции
selectItem = function(item)
	selectedItem = item
	refreshCardSelection()
	updatePreview(item)
end

renderSkins = function()
	for _, child in ipairs(grid:GetChildren()) do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end
	cardRefs = {}

	local query = string.lower(searchText)
	local list = {}
	for _, item in ipairs(SKINS) do
		local okCat = (activeCategory == nil) or (item.category == activeCategory)
		local okRar = (activeRarity == "All rarities") or (item.rarity == activeRarity)
		local hay = string.lower(item.name .. " " .. tostring(item.category) .. " " .. tostring(item.rarity) .. " " .. tostring(item.pulseKey or ""))
		local okSearch = (query == "") or (string.find(hay, query, 1, true) ~= nil)
		if okCat and okRar and okSearch then
			list[#list + 1] = item
		end
	end

	for i, item in ipairs(list) do
		createCard(item, i)
	end

	local rows = math.ceil(#list / GRID_COLS)
	local height = 0
	if rows > 0 then
		height = rows * CARD_H + (rows - 1) * GRID_PAD + 6
	end
	grid.CanvasSize = UDim2.new(0, 0, 0, height)
	emptyLabel.Visible = (#list == 0)
end

local function refreshChips()
	styleChip(knifeChip, activeCategory == "Knife")
	styleChip(gunChip, activeCategory == "Gun")
	styleChip(avatarChip, activeCategory == "Avatar")
end

local function toggleCategory(category)
	playUiSound("switch")
	activeCategory = (activeCategory == category) and nil or category
	if activeCategory == "Avatar" then
		activeRarity = "All rarities"
		rarityText.Text = activeRarity
	end
	closeRarityMenu()
	refreshChips()
	renderSkins()
end

knifeChip.MouseButton1Click:Connect(function()
	toggleCategory("Knife")
end)

gunChip.MouseButton1Click:Connect(function()
	toggleCategory("Gun")
end)

avatarChip.MouseButton1Click:Connect(function()
	toggleCategory("Avatar")
end)

refreshChips()

---------------------------------------------------------------------------
-- Простые страницы: контролы для остальных разделов
---------------------------------------------------------------------------
local controlSetters = {}
local controlRefs = {}

local function buildToggle(row, ctrl)
	local state = ctrl.value and true or false
	local width = 34
	local track = button(row, {
		Name = "Toggle",
		Position = UDim2.new(1, -12 - width, 0, 9),
		Size = UDim2.new(0, width, 0, 16),
		BackgroundColor3 = state and COL.accent or COL.trackOff,
		Text = "",
	})
	corner(track, UDim.new(1, 0))
	track:SetAttribute("AerosAccentRole", "toggle")
	track:SetAttribute("AerosToggleOn", state)

	local knob = frame(track, {
		Name = "Knob",
		Position = UDim2.new(0, state and (width - 14) or 2, 0, 2),
		Size = UDim2.new(0, 12, 0, 12),
		BackgroundColor3 = Color3.new(1, 1, 1),
		ZIndex = 2,
	})
	corner(knob, UDim.new(1, 0))

	Aeros.Config[ctrl.name] = state

	local function apply(v, animate)
		state = v and true or false
		local pos = UDim2.new(0, state and (width - 14) or 2, 0, 2)
		local col = state and COL.accent or COL.trackOff
		track:SetAttribute("AerosToggleOn", state)
		if animate and SETTINGS.motion then
			tween(knob, 0.14, { Position = pos })
			tween(track, 0.14, { BackgroundColor3 = col })
		else
			knob.Position = pos
			track.BackgroundColor3 = col
		end
		Aeros.Config[ctrl.name] = state
	end

	track.MouseButton1Click:Connect(function()
		apply(not state, true)
		playUiSound("click")
		fireChange(ctrl.name, state)
		if type(ctrl.onChange) == "function" then
			local ok, err = pcall(ctrl.onChange, state, ctrl)
			if not ok then
				warn("[AerosUI] onChange " .. tostring(ctrl.name) .. ": " .. tostring(err))
			end
		end
	end)
	return apply
end

local function formatSliderValue(ctrl, v)
	if (ctrl.step or 1) >= 1 then
		return tostring(math.floor(v + 0.5)) .. (ctrl.suffix or "")
	end
	local rounded = math.floor(v * 100 + 0.5) / 100
	return tostring(rounded) .. (ctrl.suffix or "")
end

local function buildSlider(row, rowW, ctrl)
	local minV, maxV = ctrl.min, ctrl.max
	local value = ctrl.value
	local barW = 96
	local bar = frame(row, {
		Name = "Slider",
		Position = UDim2.new(0, rowW - 12 - 38 - 8 - barW, 0, 15),
		Size = UDim2.new(0, barW, 0, 4),
		BackgroundColor3 = COL.trackOff,
		Active = true,
	})
	corner(bar, UDim.new(1, 0))

	local fill = frame(bar, {
		Name = "Fill",
		Size = UDim2.new(0, 0, 0, 4),
		BackgroundColor3 = COL.accent,
	})
	corner(fill, UDim.new(1, 0))
	fill:SetAttribute("AerosAccentRole", "fill")

	local knob = frame(bar, {
		Name = "Knob",
		Size = UDim2.new(0, 10, 0, 10),
		Position = UDim2.new(0, -5, 0, -3),
		BackgroundColor3 = Color3.new(1, 1, 1),
		ZIndex = 2,
	})
	corner(knob, UDim.new(1, 0))

	local valueLabel = label(row, {
		Name = "Value",
		Position = UDim2.new(1, -12 - 38, 0, 0),
		Size = UDim2.new(0, 38, 0, 34),
		Text = "",
		Font = FONT,
		TextSize = 10,
		TextColor3 = COL.dim,
		TextXAlignment = Enum.TextXAlignment.Right,
	})

	local function round(v)
		if ctrl.step then
			v = math.floor((v / ctrl.step) + 0.5) * ctrl.step
		end
		return math.clamp(v, minV, maxV)
	end

	local function apply(v)
		value = round(v)
		local frac = (value - minV) / (maxV - minV)
		fill.Size = UDim2.new(0, frac * barW, 0, 4)
		knob.Position = UDim2.new(0, frac * barW - 5, 0, -3)
		valueLabel.Text = formatSliderValue(ctrl, value)
		Aeros.Config[ctrl.name] = value
	end

	apply(value)

	local dragging = false
	local function setFromInput(input)
		local rel = math.clamp((input.Position.X - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1), 0, 1)
		local before = value
		apply(minV + rel * (maxV - minV))
		if value ~= before then
			fireChange(ctrl.name, value)
			if type(ctrl.onChange) == "function" then
				local ok, err = pcall(ctrl.onChange, value, ctrl)
				if not ok then
					warn("[AerosUI] onChange " .. tostring(ctrl.name) .. ": " .. tostring(err))
				end
			end
		end
	end

	bar.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			setFromInput(input)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			setFromInput(input)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)

	return apply
end

local function buildDropdown(row, rowW, ctrl)
	local options = ctrl.options
	local index = 1
	for i, v in ipairs(options) do
		if v == ctrl.value then
			index = i
		end
	end

	local btnW = 104
	local btn = button(row, {
		Name = "Dropdown",
		Position = UDim2.new(1, -12 - btnW, 0, 6),
		Size = UDim2.new(0, btnW, 0, 22),
		BackgroundColor3 = COL.field,
		Text = "",
	})
	corner(btn, 6)

	local valueText = label(btn, {
		Name = "Value",
		Position = UDim2.new(0, 8, 0, 0),
		Size = UDim2.new(1, -24, 0, 22),
		Text = options[index],
		Font = FONT,
		TextSize = 10,
		TextColor3 = COL.dim,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	label(btn, {
		Name = "Arrow",
		Position = UDim2.new(1, -18, 0, 0),
		Size = UDim2.new(0, 12, 0, 22),
		Text = "▾",
		TextSize = 10,
		TextColor3 = COL.dim,
		TextXAlignment = Enum.TextXAlignment.Center,
	})

	Aeros.Config[ctrl.name] = options[index]

	local function apply(value)
		for i, optionValue in ipairs(options) do
			if optionValue == value then
				index = i
				valueText.Text = options[index]
				Aeros.Config[ctrl.name] = options[index]
				return true
			end
		end
		return false
	end

	btn.MouseButton1Click:Connect(function()
		if #options == 0 then
			return
		end
		index = (index % #options) + 1
		valueText.Text = options[index]
		playUiSound("click")
		fireChange(ctrl.name, options[index])
		if type(ctrl.onChange) == "function" then
			local ok, err = pcall(ctrl.onChange, options[index], ctrl)
			if not ok then
				warn("[AerosUI] onChange " .. tostring(ctrl.name) .. ": " .. tostring(err))
			end
		end
	end)
	return apply
end

local PAGE_DEFS = {
	{ id = "Sheriff", icon = "🛡", items = {
		{ type = "toggle", name = "Silent Aim", value = false },
		{ type = "toggle", name = "Aimbot", value = false },
		{ type = "toggle", name = "Gun FOV", value = false },
		{ type = "slider", name = "FOV Size", value = 220, min = 20, max = 800, step = 5 },
		{ type = "toggle", name = "Auto Shoot", value = false },
		{ type = "toggle", name = "Wall Check", value = true },
		{ type = "dropdown", name = "Prediction", options = { "Off", "Basic", "Advanced" }, value = "Basic" },
		{ type = "button", name = "Status: needs MM2 runtime (AimEngine/GunFeature)", status = "Info" },
	} },
	{ id = "Murderer", icon = "⚔", items = {
		{ type = "toggle", name = "Kill Aura", value = false },
		{ type = "slider", name = "Aura Range", value = 20, min = 5, max = 60, step = 1 },
		{ type = "toggle", name = "Auto Knife Throw", value = false },
		{ type = "toggle", name = "Knife Aimbot", value = false },
		{ type = "toggle", name = "Kill All (loop)", value = false },
		{ type = "dropdown", name = "Target", options = { "Closest", "Sheriff", "All" }, value = "Closest" },
		{ type = "button", name = "Status: needs MM2 runtime (MurderFeature/KnifeAim)", status = "Info" },
	} },
	{ id = "Player", icon = "◉", items = {
		{ type = "slider", name = "WalkSpeed", value = 16, min = 8, max = 200, step = 1 },
		{ type = "slider", name = "JumpPower", value = 50, min = 20, max = 300, step = 1 },
		{ type = "toggle", name = "Infinite Jump", value = false },
		{ type = "toggle", name = "NoClip", value = false },
		{ type = "slider", name = "Camera FOV", value = 70, min = 60, max = 120, step = 1 },
		{ type = "slider", name = "Gravity", value = 196, min = 0, max = 400, step = 1 },
		{ type = "button", name = "Apply Local Movement", status = "Run ›", action = function() if layoutHooks.applyLocalMovement then layoutHooks.applyLocalMovement() end end },
		{ type = "button", name = "Status: generic Roblox (Movement MM2 parts need runtime)", status = "Info" },
	} },
	{ id = "Visuals", icon = "◎", items = {
		{ type = "toggle", name = "ESP Enabled", value = false },
		{ type = "toggle", name = "Boxes", value = false },
		{ type = "toggle", name = "Names", value = false },
		{ type = "toggle", name = "Tracers", value = false },
		{ type = "toggle", name = "Chams", value = false },
		{ type = "slider", name = "Max Distance", value = 500, min = 50, max = 5000, step = 50 },
		{ type = "dropdown", name = "Subtab", options = { "ESP", "World", "Weather", "Sky", "Effects", "Auras", "Skins" }, value = "ESP" },
		{ type = "button", name = "Status: needs MM2 runtime (EspFeature/VisualWorld/Weather/SkyFx)", status = "Info" },
	} },
	{ id = "Farm", icon = "↻", items = {
		{ type = "toggle", name = "Auto Farm Coins", value = false },
		{ type = "toggle", name = "Auto Role Farm", value = false },
		{ type = "toggle", name = "Auto Boxes", value = false },
		{ type = "dropdown", name = "Mode", options = { "Coin", "Role", "Boxes", "Webhook" }, value = "Coin" },
		{ type = "slider", name = "Farm Delay", value = 0.5, min = 0.1, max = 5, step = 0.1, suffix = "s" },
		{ type = "button", name = "Status: needs MM2 runtime (FarmRuntime/RoleFarm/BoxFarm)", status = "Info" },
	} },
	{ id = "Teleport", icon = "⌖", items = {
		{ type = "dropdown", name = "Target", options = { "Lobby", "Map", "Murderer", "Sheriff", "Gun Drop" }, value = "Lobby" },
		{ type = "button", name = "Teleport (needs MM2 map/roles)", status = "Run ›", action = function()
			notify("Телепорт к ролям/дропу требует MM2 runtime (RoleData/GunDrop). Без выдуманных путей не выполняю.")
		end },
		{ type = "button", name = "Save Position", status = "Run ›", action = function()
			local char = player.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			if hrp then
				Aeros.Config["_savedCFrame"] = hrp.CFrame
				notify("Позиция сохранена")
			else
				notify("Нет HumanoidRootPart")
			end
		end },
		{ type = "button", name = "Teleport to Saved", status = "Run ›", action = function()
			local cf = Aeros.Config["_savedCFrame"]
			local char = player.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			if cf and hrp then
				pcall(function() hrp.CFrame = cf end)
				notify("Телепорт на сохранённую позицию")
			else
				notify("Нет сохранённой позиции/персонажа")
			end
		end },
		{ type = "button", name = "Status: needs MM2 runtime (TeleportFeature)", status = "Info", action = function() notify("Роли/Map/GunDrop из жир.lua требуют игровой runtime.") end },
	} },
	{ id = "Troll", icon = "☻", items = {
		{ type = "toggle", name = "Fling", value = false },
		{ type = "toggle", name = "Touch Fling", value = false },
		{ type = "toggle", name = "Fake Lag", value = false },
		{ type = "toggle", name = "Spin", value = false },
		{ type = "button", name = "Status: needs MM2 runtime (FlingFeature)", status = "Info" },
	} },
	{ id = "Animations", icon = "☺", items = {
		{ type = "dropdown", name = "Tab", options = { "Bundles", "Emotes", "Skins", "Favorites" }, value = "Bundles" },
		{ type = "toggle", name = "Auto Emote", value = false },
		{ type = "slider", name = "Emote Speed", value = 1, min = 0.1, max = 3, step = 0.1 },
		{ type = "button", name = "Status: needs MM2 runtime (AnimationFeature)", status = "Info" },
	} },
	{ id = "Music", icon = "♪", items = {
		{ type = "dropdown", name = "Tab", options = { "Boombox", "Sounds", "SoundCloud" }, value = "Boombox" },
		{ type = "toggle", name = "Music Player", value = false },
		{ type = "slider", name = "Volume", value = 50, min = 0, max = 100, step = 1, suffix = "%" },
		{ type = "button", name = "Status: needs MM2 runtime (Boombox/Music)", status = "Info" },
	} },
	{ id = "Skins", icon = "◈" },
	{ id = "Chat", icon = "💬", items = {
		{ type = "toggle", name = "Enable Chat Relay", value = false },
		{ type = "button", name = "Status: needs MM2 runtime (Chat relay)", status = "Info" },
	} },
	{ id = "Pulse Users", icon = "👥", items = {
		{ type = "button", name = "Refresh users (needs runtime)", status = "Run ›" },
		{ type = "button", name = "Status: needs MM2 runtime (Pulse Users)", status = "Info" },
	} },
	{ id = "Mobile", icon = "📱", items = {
		{ type = "toggle", name = "Mobile Buttons", value = true },
		{ type = "dropdown", name = "Style", options = { "Pulse", "Glass", "Compact" }, value = "Pulse" },
		{ type = "button", name = "Status: needs MM2 runtime (Mobile HUD)", status = "Info" },
	} },
	{ id = "Config Hub", icon = "☰", items = {
		{ type = "button", name = "Save Config (local)", status = "Run ›", action = function()
			local ok, encoded = pcall(function() return game:GetService("HttpService"):JSONEncode(Aeros.Config) end)
			if ok and type(writefile) == "function" then
				pcall(writefile, "AerosUI_config.json", encoded)
				notify("Конфиг сохранён: AerosUI_config.json")
			else
				notify("Сохранение недоступно (нет writefile/JSON)")
			end
		end },
		{ type = "button", name = "Load Config (local)", status = "Run ›", action = function()
			if type(readfile) ~= "function" or type(isfile) ~= "function" then notify("Загрузка недоступна (нет readfile)") return end
			local ok, data = pcall(function()
				if not isfile("AerosUI_config.json") then return nil end
				return game:GetService("HttpService"):JSONDecode(readfile("AerosUI_config.json"))
			end)
			if ok and type(data) == "table" then
				for k,v in pairs(data) do Aeros.Config[k]=v end
				notify("Конфиг загружен (значения в Aeros.Config)")
			else
				notify("Файл конфига не найден/битый")
			end
		end },
		{ type = "button", name = "Status: local config only; cloud hub needs runtime", status = "Info", action = function() notify("Cloud Config Hub из жир.lua требует runtime/сервер. Локальный конфиг работает.") end },
	} },
	{ id = "Settings", icon = "⚙", items = {
		{ type = "slider", name = "UI Scale", value = SETTINGS.uiScale, min = 0.6, max = 1.6, step = 0.05, suffix = "x",
			onChange = function(v) if layoutHooks.applySettings then layoutHooks.applySettings("UI Scale", v) end end },
		{ type = "toggle", name = "Fit to Screen", value = SETTINGS.fitToScreen,
			onChange = function(v) if layoutHooks.applySettings then layoutHooks.applySettings("Fit to Screen", v) end end },
		{ type = "dropdown", name = "Accent", value = SETTINGS.accent, options = { "Ocean", "Crimson", "Ember", "Gold", "Mint", "Violet", "Rose", "Ice", "Custom" },
			onChange = function(v) if layoutHooks.applySettings then layoutHooks.applySettings("Accent", v) end end },
		{ type = "slider", name = "Accent Hue", value = 205, min = 0, max = 360, step = 5, suffix = "°",
			onChange = function(v) if layoutHooks.applySettings then layoutHooks.applySettings("Accent Hue", v) end end },
		{ type = "slider", name = "Interface Volume", value = SETTINGS.volume, min = 0, max = 1, step = 0.05,
			onChange = function(v) if layoutHooks.applySettings then layoutHooks.applySettings("Interface Volume", v) end end },
		{ type = "toggle", name = "Animations", value = SETTINGS.motion,
			onChange = function(v) if layoutHooks.applySettings then layoutHooks.applySettings("Animations", v) end end },
		{ type = "toggle", name = "Interface Sounds", value = SETTINGS.sounds,
			onChange = function(v) if layoutHooks.applySettings then layoutHooks.applySettings("Interface Sounds", v) end end },
		{ type = "toggle", name = "Launcher Button", value = SETTINGS.launcher,
			onChange = function(v) if layoutHooks.applySettings then layoutHooks.applySettings("Launcher Button", v) end end },
		{ type = "toggle", name = "Blur Background", value = SETTINGS.blur,
			onChange = function(v) if layoutHooks.applySettings then layoutHooks.applySettings("Blur Background", v) end end },
		{ type = "toggle", name = "Show FPS / Ping", value = SETTINGS.showFpsPing,
			onChange = function(v) if layoutHooks.applySettings then layoutHooks.applySettings("Show FPS / Ping", v) end end },
		{ type = "toggle", name = "Show Keybinds", value = SETTINGS.showKeybinds,
			onChange = function(v) if layoutHooks.applySettings then layoutHooks.applySettings("Show Keybinds", v) end end },
		{ type = "dropdown", name = "Language", value = SETTINGS.language == "ru" and "Русский" or "English", options = { "English", "Русский" },
			onChange = function(v) if layoutHooks.applySettings then layoutHooks.applySettings("Language", v) end end },
		{ type = "button", id = "MenuKey", name = "Menu Key: RightShift", status = "Change ›",
			action = function(ctrl) if layoutHooks.startKeybindCapture then layoutHooks.startKeybindCapture(ctrl) end end },
		{ type = "toggle", name = "Anti AFK", value = SETTINGS.antiAfk,
			onChange = function(v) if layoutHooks.applySettings then layoutHooks.applySettings("Anti AFK", v) end end },
		{ type = "slider", name = "Screen Stretch", value = SETTINGS.screenStretch, min = 0, max = 100, step = 1, suffix = "%",
			onChange = function(v) if layoutHooks.applySettings then layoutHooks.applySettings("Screen Stretch", tonumber(v)) end end },
		{ type = "toggle", name = "Trolly NPC", value = SETTINGS.trollyNpc,
			onChange = function(v) SETTINGS.trollyNpc=v if type(__pulseNpc)=="table" then __pulseNpc.setOn(v) end end },
		{ type = "toggle", name = "Trolly Dances", value = SETTINGS.trollyDances,
			onChange = function(v) SETTINGS.trollyDances=v if type(__pulseNpc)=="table" then __pulseNpc.setDances(v) end end },
		{ type = "slider", name = "Trolly Volume", value = SETTINGS.trollyVolume, min = 0, max = 100, step = 1, suffix = "%",
			onChange = function(v) SETTINGS.trollyVolume=tonumber(v) if type(__pulseNpc)=="table" then __pulseNpc.setVolume(tonumber(v)) end end },
		{ type = "button", name = "Reset Appearance & Position", status = "Reset ›",
			action = function() if layoutHooks.resetAppearance then layoutHooks.resetAppearance() end end },
		{ type = "button", name = "Unload Aeros UI", status = "Unload ›",
			action = function() if layoutHooks.unload then layoutHooks.unload() end end },
	} },
	{ id = "Server", icon = "🌐", items = {
		{ type = "button", name = "Rejoin Server", status = "Run ›", action = function()
			local ts = game:GetService("TeleportService")
			local ok, err = pcall(function() ts:Teleport(game.PlaceId, player) end)
			notify(ok and "Rejoin запущен" or ("Rejoin ошибка: " .. tostring(err)))
		end },
		{ type = "button", name = "Server Hop", status = "Run ›", action = function()
			notify("Server Hop требует API списка серверов (MM2/runtime). Не выдумываю endpoint.")
		end },
		{ type = "button", name = "Copy Job ID", status = "Run ›", action = function()
			local ok = copyToClipboard(game.JobId)
			notify(ok and ("JobId скопирован: " .. tostring(game.JobId)) or ("JobId: " .. tostring(game.JobId)))
		end },
		{ type = "button", name = "Status: needs MM2/runtime services", status = "Info", action = function() notify("Rejoin/JobId локальные; Hop/MapVote из жир.lua требуют runtime.") end },
	} },
}

local function buildSimplePage(def)
	local page = new("ScrollingFrame", {
		Name = def.id,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 1, 0),
		Position = UDim2.new(0, 0, 0, 0),
		Visible = false,
		CanvasSize = UDim2.new(0, 0, 0, 0),
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = COL.dim,
		ScrollBarImageTransparency = 0.45,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ClipsDescendants = true,
	}, pagesHolder)
	pages[def.id] = page

	local rowW = 314
	local rowH = 34
	local y = 8

	for _, ctrl in ipairs(def.items) do
		local refKey = ctrl.id or ctrl.name
		controlRefs[refKey] = ctrl
		if ctrl.type == "button" then
			local row = button(page, {
				Name = ctrl.name,
				Position = UDim2.new(0, 10, 0, y),
				Size = UDim2.new(0, rowW, 0, rowH),
				BackgroundColor3 = COL.row,
				BackgroundTransparency = 0.25,
				Text = "",
			})
			corner(row, 8)
			local nameLabel = label(row, {
				Position = UDim2.new(0, 12, 0, 0),
				Size = UDim2.new(0, 220, 0, rowH),
				Text = ctrl.name,
				Font = FONT_MED,
				TextSize = 12,
				TextTruncate = Enum.TextTruncate.AtEnd,
			})
			local valueLabel = label(row, {
				Position = UDim2.new(1, -86, 0, 0),
				Size = UDim2.new(0, 74, 0, rowH),
				Text = ctrl.status or "Run ›",
				Font = FONT,
				TextSize = 11,
				TextColor3 = COL.dim,
				TextXAlignment = Enum.TextXAlignment.Right,
			})
			ctrl._nameLabel = nameLabel
			ctrl._valueLabel = valueLabel
			row.MouseEnter:Connect(function()
				row.BackgroundTransparency = 0.12
			end)
			row.MouseLeave:Connect(function()
				row.BackgroundTransparency = 0.25
			end)
			row.MouseButton1Click:Connect(function()
				playUiSound("click")
				if type(ctrl.action) == "function" then
					local ok, err = pcall(ctrl.action, ctrl)
					if not ok then
						warn("[AerosUI] action " .. tostring(ctrl.name) .. ": " .. tostring(err))
					end
				end
				fireChange(ctrl.name, true)
			end)
		else
			local row = frame(page, {
				Name = ctrl.name,
				Position = UDim2.new(0, 10, 0, y),
				Size = UDim2.new(0, rowW, 0, rowH),
				BackgroundColor3 = COL.row,
				BackgroundTransparency = 0.25,
			})
			corner(row, 8)
			label(row, {
				Position = UDim2.new(0, 12, 0, 0),
				Size = UDim2.new(0, 150, 0, rowH),
				Text = ctrl.name,
				Font = FONT_MED,
				TextSize = 12,
				TextTruncate = Enum.TextTruncate.AtEnd,
			})
			local setter = nil
			if ctrl.type == "toggle" then
				setter = buildToggle(row, ctrl)
			elseif ctrl.type == "slider" then
				setter = buildSlider(row, rowW, ctrl)
			elseif ctrl.type == "dropdown" then
				setter = buildDropdown(row, rowW, ctrl)
			end
			if setter then
				controlSetters[refKey] = setter
			end
		end
		y = y + rowH + 6
	end

	page.CanvasSize = UDim2.new(0, 0, 0, y + 8)
	return page
end

for _, def in ipairs(PAGE_DEFS) do
	if def.id ~= "Skins" then
		buildSimplePage(def)
	end
end

---------------------------------------------------------------------------
-- Сайдбар: шапка, навигация, переключение страниц
---------------------------------------------------------------------------
local dragHandle = button(sidebar, {
	Name = "DragHandle",
	Position = UDim2.new(0, 0, 0, 0),
	Size = UDim2.new(0, SIDEBAR_W, 0, 36),
	BackgroundTransparency = 1,
	Text = "",
})
label(dragHandle, {
	Position = UDim2.new(0, 12, 0, 0),
	Size = UDim2.new(0, 16, 0, 36),
	Text = "›",
	Font = FONT_BOLD,
	TextSize = 16,
	TextColor3 = COL.dim,
	TextXAlignment = Enum.TextXAlignment.Center,
})
label(dragHandle, {
	Position = UDim2.new(0, 30, 0, 0),
	Size = UDim2.new(0, 78, 0, 36),
	Text = "Aeros",
	Font = FONT_BOLD,
	TextSize = 14,
})

local navItems = {}
local activePage = nil
local selectPage

for i, def in ipairs(PAGE_DEFS) do
	local item = button(sidebar, {
		Name = "Nav_" .. def.id,
		Position = UDim2.new(0, 6, 0, 38 + (i - 1) * 31),
		Size = UDim2.new(0, SIDEBAR_W - 12, 0, 28),
		BackgroundColor3 = COL.chipOn,
		BackgroundTransparency = 1,
		Text = "",
	})
	corner(item, 8)

	local icon = label(item, {
		Name = "Icon",
		Position = UDim2.new(0, 8, 0, 0),
		Size = UDim2.new(0, 18, 0, 28),
		Text = def.icon,
		TextSize = 12,
		TextColor3 = COL.dim,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	local text = label(item, {
		Name = "Text",
		Position = UDim2.new(0, 28, 0, 0),
		Size = UDim2.new(0, SIDEBAR_W - 12 - 32, 0, 28),
		Text = def.id,
		Font = FONT,
		TextSize = 12,
		TextColor3 = COL.dim,
	})

	item.MouseEnter:Connect(function()
		if activePage ~= def.id then
			item.BackgroundTransparency = 0.9
		end
	end)
	item.MouseLeave:Connect(function()
		if activePage ~= def.id then
			item.BackgroundTransparency = 1
		end
	end)
	item.MouseButton1Click:Connect(function()
		playUiSound("switch")
		if selectPage then
			selectPage(def.id)
		end
	end)

	navItems[def.id] = { button = item, icon = icon, text = text }
end

local pageIcons = {}
for _, def in ipairs(PAGE_DEFS) do
	pageIcons[def.id] = def.icon
end

selectPage = function(id)
	if not pages[id] then
		return
	end
	activePage = id

	for pid, page in pairs(pages) do
		page.Visible = (pid == id)
	end

	for pid, nav in pairs(navItems) do
		local on = (pid == id)
		nav.button.BackgroundTransparency = on and 0.25 or 1
		nav.icon.TextColor3 = on and COL.text or COL.dim
		nav.text.TextColor3 = on and COL.text or COL.dim
		nav.text.Font = on and FONT_MED or FONT
	end

	pageTitle.Text = id
	if titleIcon then
		titleIcon.Text = pageIcons[id] or "◆"
	end
	closeRarityMenu()
	if layoutHooks.applyPageLayout then
		layoutHooks.applyPageLayout(id)
	else
		preview.Visible = (id == "Skins")
		hub.Size = UDim2.new(0, (id == "Skins") and HUB_W or MAIN_W, 0, MAIN_H)
	end
end

---------------------------------------------------------------------------
-- Перетаскивание за шапку сайдбара
---------------------------------------------------------------------------
local dragging = false
local dragStartX, dragStartY = 0, 0
local startPos = DEFAULT_POS

dragHandle.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragging = true
		hubUserMoved = true
		dragStartX, dragStartY = input.Position.X, input.Position.Y
		startPos = hub.Position
	end
end)

UserInputService.InputChanged:Connect(function(input)
	if not dragging then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
		local dx = input.Position.X - dragStartX
		local dy = input.Position.Y - dragStartY
		hub.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + dx, startPos.Y.Scale, startPos.Y.Offset + dy)
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragging = false
	end
end)

---------------------------------------------------------------------------
-- Адаптация под ПК/телефон, настройки, клавиша меню, launcher и скрытие окна
---------------------------------------------------------------------------
local apiConnections = {}
local function trackConnection(conn)
	if conn then
		table.insert(apiConnections, conn)
	end
	return conn
end

local menuBlur = new("BlurEffect", {
	Name = "AerosUI_Blur",
	Size = 14,
	Enabled = false,
}, Lighting)

local launcher = button(screenGui, {
	Name = "AerosLauncher",
	Visible = false,
	Position = UDim2.new(0, 12, 1, -48),
	Size = UDim2.new(0, 108, 0, 32),
	BackgroundColor3 = COL.main,
	BackgroundTransparency = 0.05,
	Text = "◆ Aeros",
	Font = FONT_BOLD,
	TextSize = 12,
	TextColor3 = COL.text,
	ZIndex = 600,
})
corner(launcher, UDim.new(1, 0))
stroke(launcher, Color3.new(1, 1, 1), 1, 0.78)
launcher.MouseEnter:Connect(function()
	launcher.BackgroundTransparency = 0
end)
launcher.MouseLeave:Connect(function()
	launcher.BackgroundTransparency = 0.05
end)

local keybindCapture = nil

local function syncControl(key, value)
	local setter = controlSetters[key]
	if setter then
		local ok, err = pcall(setter, value)
		if not ok then
			warn("[AerosUI] sync " .. tostring(key) .. ": " .. tostring(err))
		end
	end
end

local function applyAccentColor(color, name)
	COL.accent = color
	SETTINGS.accent = name or "Custom"
	for _, descendant in ipairs(screenGui:GetDescendants()) do
		local role = descendant:GetAttribute("AerosAccentRole")
		if role == "fill" then
			descendant.BackgroundColor3 = color
		elseif role == "toggle" then
			descendant.BackgroundColor3 = descendant:GetAttribute("AerosToggleOn") and color or COL.trackOff
		end
	end
end

local function applyAccentPreset(name)
	if name == "Custom" then
		local hue = math.clamp(layoutHooks._customHue or 205, 0, 360)
		applyAccentColor(Color3.fromHSV(hue / 360, 0.62, 1), "Custom")
		return
	end
	local color = ACCENTS[name]
	if color then
		applyAccentColor(color, name)
	end
end

local function applyAccentHue(hue)
	layoutHooks._customHue = math.clamp(hue, 0, 360)
	applyAccentColor(Color3.fromHSV(layoutHooks._customHue / 360, 0.62, 1), "Custom")
	syncControl("Accent", "Custom")
end

local function refreshBlur()
	if menuBlur then
		menuBlur.Enabled = SETTINGS.blur and menuVisible and not destroyed
	end
end

local function updateLauncherVisibility()
	launcher.Visible = (not destroyed) and (not menuVisible) and SETTINGS.launcher
end

local function applyResponsiveLayout(pageId)
	if destroyed then
		return
	end
	local camera = Workspace.CurrentCamera
	local vs = camera and camera.ViewportSize or Vector2.new(1280, 720)
	local touch = UserInputService.TouchEnabled and (not UserInputService.KeyboardEnabled or not UserInputService.MouseEnabled or vs.X < 720)
	local compact = (vs.X < 690) and (vs.Y >= vs.X * 0.85 or vs.X < 520)

	local safeLeft, safeTop, safeRight, safeBottom = 0, 0, 0, 0
	pcall(function()
		local tl, br = GuiService:GetGuiInset()
		if typeof(tl) == "Vector2" and typeof(br) == "Vector2" then
			safeLeft = math.max(safeLeft, tl.X)
			safeTop = math.max(safeTop, tl.Y)
			safeRight = math.max(safeRight, br.X)
			safeBottom = math.max(safeBottom, br.Y)
		end
	end)
	pcall(function()
		local inset = GuiService.TopbarInset
		if typeof(inset) == "Rect" then
			safeLeft = math.max(safeLeft, inset.Min.X)
			safeTop = math.max(safeTop, inset.Min.Y)
			safeRight = math.max(safeRight, vs.X - inset.Max.X)
			safeBottom = math.max(safeBottom, vs.Y - inset.Max.Y)
		end
	end)

	ADAPT.touch = touch and true or false
	ADAPT.compact = compact and true or false
	ADAPT.portrait = vs.Y > vs.X
	ADAPT.vw, ADAPT.vh = vs.X, vs.Y
	ADAPT.safeLeft, ADAPT.safeTop, ADAPT.safeRight, ADAPT.safeBottom = safeLeft, safeTop, safeRight, safeBottom

	local page = pageId or activePage
	local isSkins = (page == "Skins")
	local hubW, hubH = MAIN_W, MAIN_H

	if not isSkins then
		preview.Visible = false
	else
		preview.Visible = true
		if compact then
			hubW, hubH = MAIN_W, MAIN_H + PREVIEW_GAP + STACK_PREVIEW_H
			preview.Position = UDim2.new(0, 0, 0, MAIN_H + PREVIEW_GAP)
			preview.Size = UDim2.new(0, MAIN_W, 0, STACK_PREVIEW_H)
			previewViewport.Size = UDim2.new(0, MAIN_W, 0, STACK_PREVIEW_H)
			previewPanelW, previewPanelH = MAIN_W, STACK_PREVIEW_H
			previewAvatarImage.Position = UDim2.new(0.5, -52, 0, 8)
			previewAvatarImage.Size = UDim2.new(0, 104, 0, 104)
		else
			hubW, hubH = HUB_W, MAIN_H
			preview.Position = UDim2.new(0, MAIN_W + PREVIEW_GAP, 0, 0)
			preview.Size = UDim2.new(0, PREVIEW_W, 0, MAIN_H)
			previewViewport.Size = UDim2.new(0, PREVIEW_W, 0, MAIN_H - 34)
			previewPanelW, previewPanelH = PREVIEW_W, MAIN_H - 34
			previewAvatarImage.Position = UDim2.new(0.5, -75, 0, 10)
			previewAvatarImage.Size = UDim2.new(0, 150, 0, 150)
		end
		refreshPreviewActionLayout()
		if selectedItem and selectedItem.kind ~= "avatar" then
			refreshPreviewCamera(0)
		end
		previewHint.Text = previewHintDefault()
	end

	hub.Size = UDim2.new(0, hubW, 0, hubH)

	local pad = compact and 8 or 12
	local availW = math.max(vs.X - safeLeft - safeRight - pad * 2, 80)
	local availH = math.max(vs.Y - safeTop - safeBottom - pad * 2, 80)
	local fit = math.clamp(math.min(availW / hubW, availH / hubH), 0.3, 1.6)
	local effective = SETTINGS.uiScale
	if SETTINGS.fitToScreen then
		effective = math.min(effective, fit)
	end
	effective = math.clamp(effective, 0.25, 2.5)
	hubScale.Scale = effective
	ADAPT.scale = effective

	if not hubUserMoved then
		local topOffset = safeTop + ((compact or touch) and 8 or 48)
		local xShift = (safeLeft - safeRight) / 2
		hub.Position = UDim2.new(0.5, xShift, 0, topOffset)
	end

	launcher.Position = UDim2.new(0, safeLeft + 12, 1, -(safeBottom + 18 + 32))
	updateLauncherVisibility()
	refreshBlur()
end

local function applySettings(name, value)
	if name == "UI Scale" then
		SETTINGS.uiScale = tonumber(value) or 1
		applyResponsiveLayout()
	elseif name == "Fit to Screen" then
		SETTINGS.fitToScreen = value and true or false
		applyResponsiveLayout()
	elseif name == "Accent" then
		applyAccentPreset(value)
	elseif name == "Accent Hue" then
		applyAccentHue(tonumber(value) or 205)
	elseif name == "Interface Volume" then
		SETTINGS.volume = math.clamp(tonumber(value) or 0.5, 0, 1)
	elseif name == "Animations" then
		SETTINGS.motion = value and true or false
		if not SETTINGS.motion then
			previewVelYaw, previewVelPitch = 0, 0
		end
	elseif name == "Interface Sounds" then
		SETTINGS.sounds = value and true or false
		if SETTINGS.sounds then
			playUiSound("click")
		end
	elseif name == "Launcher Button" then
		local requested = value and true or false
		if not requested and UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
			requested = true
			syncControl("Launcher Button", true)
		end
		SETTINGS.launcher = requested
		updateLauncherVisibility()
	elseif name == "Blur Background" then
		SETTINGS.blur = value and true or false
		refreshBlur()
	elseif name == "Show FPS / Ping" then
		SETTINGS.showFpsPing = value and true or false
		if layoutHooks.setFpsPing then layoutHooks.setFpsPing(SETTINGS.showFpsPing) end
	elseif name == "Show Keybinds" then
		SETTINGS.showKeybinds = value and true or false
		if layoutHooks.setKeybinds then layoutHooks.setKeybinds(SETTINGS.showKeybinds) end
	elseif name == "Language" then
		SETTINGS.language = (value == "Русский" or value == "ru") and "ru" or "en"
	elseif name == "Anti AFK" then
		SETTINGS.antiAfk = value and true or false
	elseif name == "Screen Stretch" then
		SETTINGS.screenStretch = math.clamp(tonumber(value) or 0, 0, 100)
	elseif name == "Trolly NPC" then
		SETTINGS.trollyNpc = value and true or false
		if type(__pulseNpc) ~= "table" then return end
		__pulseNpc.setOn(value)
	elseif name == "Trolly Dances" then
		SETTINGS.trollyDances = value and true or false
		if type(__pulseNpc) ~= "table" then return end
		__pulseNpc.setDances(value)
	elseif name == "Trolly Volume" then
		SETTINGS.trollyVolume = math.clamp(tonumber(value) or 100, 0, 100)
		if type(__pulseNpc) ~= "table" then return end
		__pulseNpc.setVolume(tonumber(value))
	end
end

local function resetAppearance()
	SETTINGS.uiScale = 1
	SETTINGS.fitToScreen = true
	SETTINGS.motion = true
	SETTINGS.sounds = true
	SETTINGS.volume = 0.5
	SETTINGS.launcher = true
	SETTINGS.blur = false
	SETTINGS.accent = "Ocean"
	SETTINGS.showFpsPing = false
	SETTINGS.showKeybinds = false
	SETTINGS.language = "en"
	SETTINGS.antiAfk = false
	SETTINGS.screenStretch = 0
	SETTINGS.trollyNpc = true
	SETTINGS.trollyDances = true
	SETTINGS.trollyVolume = 100
	layoutHooks._customHue = 205
	syncControl("UI Scale", 1)
	syncControl("Fit to Screen", true)
	syncControl("Accent", "Ocean")
	syncControl("Accent Hue", 205)
	syncControl("Interface Volume", 0.5)
	syncControl("Animations", true)
	syncControl("Interface Sounds", true)
	syncControl("Launcher Button", true)
	syncControl("Blur Background", false)
	syncControl("Show FPS / Ping", false)
	syncControl("Show Keybinds", false)
	syncControl("Language", "en")
	syncControl("Anti AFK", false)
	syncControl("Screen Stretch", 0)
	syncControl("Trolly NPC", true)
	syncControl("Trolly Dances", true)
	syncControl("Trolly Volume", 100)
	applyAccentPreset("Ocean")
	hubUserMoved = false
	applyResponsiveLayout()
	updateLauncherVisibility()
	refreshBlur()
end

local function applyMenuKey(key)
	if typeof(key) ~= "EnumItem" or key.EnumType ~= Enum.KeyCode then
		return false
	end
	SETTINGS.menuKey = key
	fireChange("Menu Key", key.Name)
	local ctrl = controlRefs["MenuKey"]
	if ctrl and ctrl._nameLabel then
		ctrl._nameLabel.Text = "Menu Key: " .. key.Name
		if ctrl._valueLabel then
			ctrl._valueLabel.Text = "Change ›"
		end
	end
	return true
end

function layoutHooks.startKeybindCapture(ctrl)
	if not ctrl then
		return
	end
	keybindCapture = ctrl
	if ctrl._nameLabel then
		ctrl._nameLabel.Text = "Menu Key: press a key..."
	end
	if ctrl._valueLabel then
		ctrl._valueLabel.Text = "Esc — отмена"
	end
	playUiSound("click")
end

layoutHooks.applySettings = applySettings
layoutHooks.applyPageLayout = applyResponsiveLayout
layoutHooks.resetPosition = function()
	hubUserMoved = false
	applyResponsiveLayout()
end
layoutHooks.resetAppearance = resetAppearance
layoutHooks.unload = function()
	if Aeros and Aeros.Destroy then
		Aeros:Destroy()
	end
end
layoutHooks._customHue = 205

-- ===== Runtime: local movement (generic Roblox) =====
local noclipConn = nil
local infJumpConn = nil
local function getHumanoid()
	local char = player.Character
	return char and char:FindFirstChildOfClass("Humanoid") or nil
end
layoutHooks.applyLocalMovement = function()
	local hum = getHumanoid()
	if hum then
		local ws = tonumber(Aeros.Config["WalkSpeed"]) or 16
		local jp = tonumber(Aeros.Config["JumpPower"]) or 50
		pcall(function() hum.WalkSpeed = ws end)
		pcall(function() hum.UseJumpPower = true hum.JumpPower = jp end)
	end
	local cam = Workspace.CurrentCamera
	if cam then
		local fov = tonumber(Aeros.Config["Camera FOV"]) or 70
		pcall(function() cam.FieldOfView = fov end)
	end
	local g = tonumber(Aeros.Config["Gravity"])
	if g then pcall(function() Workspace.Gravity = g end) end
	notify("Локальные параметры применены (WalkSpeed/Jump/FOV/Gravity)")
end

local function setNoClip(on)
	if noclipConn then noclipConn:Disconnect() noclipConn = nil end
	if not on then return end
	noclipConn = RunService.Stepped:Connect(function()
		if destroyed then return end
		local char = player.Character
		if not char then return end
		for _, part in ipairs(char:GetDescendants()) do
			if part:IsA("BasePart") then part.CanCollide = false end
		end
	end)
	trackConnection(noclipConn)
end
local function setInfiniteJump(on)
	if infJumpConn then infJumpConn:Disconnect() infJumpConn = nil end
	if not on then return end
	infJumpConn = UserInputService.JumpRequest:Connect(function()
		if destroyed then return end
		local hum = getHumanoid()
		if hum then pcall(function() hum:ChangeState(Enum.HumanoidStateType.Jumping) end) end
	end)
	trackConnection(infJumpConn)
end

-- hook config changes for local movement toggles
local _oldFireChange = fireChange
fireChange = function(name, value)
	Aeros.Config[name] = value
	if name == "NoClip" then setNoClip(value and true or false) end
	if name == "Infinite Jump" then setInfiniteJump(value and true or false) end
	if name == "Camera FOV" then local cam=Workspace.CurrentCamera if cam then pcall(function() cam.FieldOfView = tonumber(value) or 70 end) end end
	if name == "WalkSpeed" then local hum=getHumanoid() if hum then pcall(function() hum.WalkSpeed = tonumber(value) or 16 end) end end
	if name == "JumpPower" then local hum=getHumanoid() if hum then pcall(function() hum.UseJumpPower=true hum.JumpPower = tonumber(value) or 50 end) end end
	if name == "Gravity" then pcall(function() Workspace.Gravity = tonumber(value) or 196 end) end
	if type(Aeros.OnChange) == "function" then pcall(Aeros.OnChange, name, value) end
end

-- ===== Runtime: Anti AFK / Screen Stretch / FPS-Ping / Keybinds (жир.lua:52562-52620, 52546-52553) =====
local fpsPingLabel = label(screenGui, {
	Name = "AerosFpsPing", Visible = false, Position = UDim2.new(0, 12, 0, 8), Size = UDim2.new(0, 220, 0, 20),
	Text = "FPS: -- | Ping: --", Font = FONT_MED, TextSize = 12, TextColor3 = COL.text, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 700,
})
local keybindsLabel = label(screenGui, {
	Name = "AerosKeybinds", Visible = false, Position = UDim2.new(1, -220, 0, 8), Size = UDim2.new(0, 210, 0, 90),
	Text = "", Font = FONT, TextSize = 11, TextColor3 = COL.dim, TextXAlignment = Enum.TextXAlignment.Right, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 700,
})
local function refreshKeybindsLabel()
	local lines = { "Menu: " .. tostring(SETTINGS.menuKey.Name) }
	for name, value in pairs(Aeros.Config) do
		if type(value) == "boolean" and value == true and #lines < 8 then
			-- show only a few active toggles to avoid noise
		end
	end
	keybindsLabel.Text = table.concat(lines, "\n")
end
layoutHooks.setFpsPing = function(on)
	SETTINGS.showFpsPing = on and true or false
	fpsPingLabel.Visible = SETTINGS.showFpsPing
end
layoutHooks.setKeybinds = function(on)
	SETTINGS.showKeybinds = on and true or false
	keybindsLabel.Visible = SETTINGS.showKeybinds
	refreshKeybindsLabel()
end

-- fps/ping + screen stretch (жир.lua:52578-52619, 52546-52553)
do
	local accum, frames = 0, 0
	trackConnection(RunService.RenderStepped:Connect(function(dt)
		if destroyed then return end
		accum += dt
		frames += 1
		-- Screen Stretch
		local stretch = tonumber(SETTINGS.screenStretch) or 0
		if stretch > 0 then
			local cam = Workspace.CurrentCamera
			if cam then
				local scale = 1 - (stretch / 100) * 0.6
				pcall(function()
					cam.CFrame = cam.CFrame * CFrame.new(0, 0, 0, 1, 0, 0, 0, scale, 0, 0, 0, 1)
				end)
			end
		end
		if accum >= 0.5 then
			local fps = math.floor(frames / math.max(accum, 0.001) + 0.5)
			local pingMs = 0
			pcall(function()
				local stats = game:GetService("Stats")
				local item = stats.Network.ServerStatsItem["Data Ping"]
				pingMs = math.floor(item:GetValue() + 0.5)
			end)
			if SETTINGS.showFpsPing then
				fpsPingLabel.Text = "FPS: " .. tostring(fps) .. " | Ping: " .. tostring(pingMs) .. "ms"
			end
			if SETTINGS.showKeybinds then refreshKeybindsLabel() end
			accum, frames = 0, 0
		end
	end))
end

-- Anti AFK (жир.lua:52568-52574)
trackConnection(player.Idled:Connect(function()
	if destroyed then return end
	if not SETTINGS.antiAfk then return end
	pcall(function()
		if VirtualUser then
			VirtualUser:CaptureController()
			VirtualUser:ClickButton2(Vector2.new())
		end
	end)
end))

local function setMenuVisible(visible)
	if destroyed then
		return
	end
	menuVisible = visible and true or false
	hub.Visible = menuVisible
	if menuVisible then
		applyResponsiveLayout()
	else
		closeRarityMenu()
	end
	fireChange("Menu Visible", menuVisible)
	updateLauncherVisibility()
	refreshBlur()
end

closeButton.MouseButton1Click:Connect(function()
	playUiSound("click")
	setMenuVisible(false)
end)

launcher.MouseButton1Click:Connect(function()
	playUiSound("click")
	setMenuVisible(true)
end)

trackConnection(UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if destroyed or input.UserInputType ~= Enum.UserInputType.Keyboard then
		return
	end
	if keybindCapture then
		local ctrl = keybindCapture
		if input.KeyCode == Enum.KeyCode.Escape then
			keybindCapture = nil
			if ctrl._nameLabel then
				ctrl._nameLabel.Text = "Menu Key: " .. SETTINGS.menuKey.Name
			end
			if ctrl._valueLabel then
				ctrl._valueLabel.Text = "Change ›"
			end
			return
		end
		keybindCapture = nil
		applyMenuKey(input.KeyCode)
		playUiSound("switch")
		return
	end
	if not gameProcessed and input.KeyCode == SETTINGS.menuKey then
		setMenuVisible(not menuVisible)
		playUiSound("click")
	end
end))

local cameraConn = nil
local function watchCamera()
	if cameraConn then
		pcall(function()
			cameraConn:Disconnect()
		end)
		cameraConn = nil
	end
	local cam = Workspace.CurrentCamera
	if cam then
		cameraConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			applyResponsiveLayout()
		end)
	end
end
watchCamera()
trackConnection(Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
	watchCamera()
	applyResponsiveLayout()
end))
trackConnection(UserInputService.LastInputTypeChanged:Connect(function()
	applyResponsiveLayout()
end))

Aeros.Config["Menu Key"] = SETTINGS.menuKey.Name
Aeros.Config["Menu Visible"] = true

---------------------------------------------------------------------------
-- Стартовое состояние + публичное API
---------------------------------------------------------------------------
local function findSkin(name)
	local query = string.lower(tostring(name or ""))
	for _, item in ipairs(SKINS) do
		if string.lower(item.name) == query or (item.pulseKey and string.lower(item.pulseKey) == query) then
			return item
		end
	end
	return nil
end

selectedItem = findSkin("Blue Emberbow") or SKINS[1]
updatePreview(selectedItem)
renderSkins()
selectPage("Skins")

function Aeros:SetPage(id)
	selectPage(id)
end

function Aeros:SelectSkin(nameOrItem)
	local item = nameOrItem
	if type(nameOrItem) == "string" then
		item = findSkin(nameOrItem)
	end
	if item then
		selectItem(item)
	end
	return item
end

function Aeros:GetSelectedItem()
	return selectedItem
end

function Aeros:SetVisible(visible)
	setMenuVisible(visible and true or false)
end

function Aeros:Show()
	setMenuVisible(true)
end

function Aeros:Hide()
	setMenuVisible(false)
end

function Aeros:Toggle()
	setMenuVisible(not menuVisible)
end

function Aeros:SetKeybind(keyOrName)
	local key = keyOrName
	if type(keyOrName) == "string" then
		local ok, resolved = pcall(function()
			return Enum.KeyCode[keyOrName]
		end)
		if not ok then
			resolved = nil
		end
		key = resolved
	end
	return applyMenuKey(key)
end

function Aeros:GetKeybind()
	return SETTINGS.menuKey
end

function Aeros:WearAvatarPreset(value)
	return wearAvatarPreset(resolveAvatarPreset(value))
end

function Aeros:RestoreAvatar()
	return restoreAvatar()
end

function Aeros:Destroy()
	if destroyed then
		return
	end
	destroyed = true
	if renderConn then
		pcall(function()
			renderConn:Disconnect()
		end)
	end
	if cameraConn then
		pcall(function()
			cameraConn:Disconnect()
		end)
		cameraConn = nil
	end
	for _, conn in ipairs(apiConnections) do
		pcall(function()
			conn:Disconnect()
		end)
	end
	table.clear(apiConnections)
	if menuBlur then
		pcall(function()
			menuBlur:Destroy()
		end)
		menuBlur = nil
	end
	if screenGui then
		pcall(function()
			screenGui:Destroy()
		end)
	end
	if _G.AerosUI == Aeros then
		_G.AerosUI = nil
	end
	pcall(function()
		if type(getgenv) == "function" and getgenv().AerosUI == Aeros then
			getgenv().AerosUI = nil
		end
	end)
end

print("[AerosUI] loaded")

