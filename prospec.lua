--====================================================
-- AUTO EXECUTE SETELAH REJOIN / TELEPORT
--====================================================
local AUTO_EXECUTE = true
local AUTO_SELL_ON_REJOIN = true -- Auto Sell langsung ON otomatis setelah rejoin/teleport
-- Isi salah satu (URL lebih diutamakan):
local SCRIPT_URL = "https://raw.githubusercontent.com/SMITH9-ux/pospec/refs/heads/main/prospec.lua" -- contoh: "https://raw.githubusercontent.com/user/repo/main/Prospecting.lua"
local SCRIPT_FILE = "" -- nama file di folder workspace executor (dipakai kalau SCRIPT_URL kosong)

if not game:IsLoaded() then
	game.Loaded:Wait()
end

do
	local queueFn = queue_on_teleport
		or queueonteleport
		or (syn and syn.queue_on_teleport)
		or (fluxus and fluxus.queue_on_teleport)
	local env = (getgenv and getgenv()) or _G

	-- Antrekan hanya sekali per server (queue habis terpakai tiap teleport, jadi harus dipasang lagi di server baru)
	if AUTO_EXECUTE and queueFn and env.ProspectingQueuedJob ~= game.JobId then
		local src
		if SCRIPT_URL ~= "" then
			src = string.format("loadstring(game:HttpGet(%q))()", SCRIPT_URL)
		elseif isfile and isfile(SCRIPT_FILE) then
			src = string.format("loadstring(readfile(%q))()", SCRIPT_FILE)
		end

		if src then
			-- Penanda: eksekusi berikutnya berasal dari rejoin/teleport
			src = "(getgenv and getgenv() or _G).ProspectingRejoined = true; " .. src
			local ok, err = pcall(queueFn, src)
			if ok then
				env.ProspectingQueuedJob = game.JobId
			else
				warn("[Prospecting Hub] Gagal queue_on_teleport: " .. tostring(err))
			end
		else
			warn("[Prospecting Hub] Auto execute tidak aktif: isi SCRIPT_URL atau simpan script sebagai '" .. SCRIPT_FILE .. "' di folder workspace executor")
		end
	elseif AUTO_EXECUTE and not queueFn then
		warn("[Prospecting Hub] Executor tidak mendukung queue_on_teleport")
	end
end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local VirtualUser = game:GetService("VirtualUser")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- Remotes
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local sellAllRemote = remotes:WaitForChild("Shop"):WaitForChild("SellAll")
local equipLoadoutRemote = remotes:WaitForChild("Inventory"):WaitForChild("EquipLoadout")

-- Daftar Loadout
local LOADOUTS = { "sizs", "sell", "map", "pury" }

-- State
local autoSellEnabled = false
local antiAfkEnabled = true
local isMinimized = false
local sellDelay = 1
local loopId = 0
local sellCount = 0
local activeLoadout = nil
local sharedEnv = (getgenv and getgenv()) or _G
local connections = {}

local EXPANDED_SIZE = UDim2.new(0, 330, 0, 304)
local MINIMIZED_SIZE = UDim2.new(0, 330, 0, 46)
local TWEEN_INFO = TweenInfo.new(0.22, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)

-- Palet warna
local THEME = {
	Bg = Color3.fromRGB(14, 16, 25),
	Bg2 = Color3.fromRGB(24, 20, 44),
	Header = Color3.fromRGB(19, 21, 33),
	Card = Color3.fromRGB(26, 29, 45),
	Field = Color3.fromRGB(16, 18, 29),
	Stroke = Color3.fromRGB(52, 58, 90),
	Accent = Color3.fromRGB(99, 102, 241),
	Accent2 = Color3.fromRGB(34, 211, 238),
	On = Color3.fromRGB(52, 211, 153),
	Off = Color3.fromRGB(58, 64, 92),
	Text = Color3.fromRGB(236, 239, 255),
	Muted = Color3.fromRGB(138, 147, 178),
	Danger = Color3.fromRGB(239, 68, 68),
}

-- Hapus GUI lama jika script dijalankan ulang
local existingGui = playerGui:FindFirstChild("ProspectingModernGui")
if existingGui then
	existingGui:Destroy()
end

--====================================================
-- HELPER GUI
--====================================================
local function create(class, props)
	local inst = Instance.new(class)
	local parent = props.Parent
	for key, value in pairs(props) do
		if key ~= "Parent" then
			inst[key] = value
		end
	end
	inst.Parent = parent
	return inst
end

local function round(inst, radius)
	return create("UICorner", { CornerRadius = UDim.new(0, radius), Parent = inst })
end

local function stroke(inst, color, thickness, transparency)
	return create("UIStroke", {
		Color = color,
		Thickness = thickness,
		Transparency = transparency or 0,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = inst,
	})
end

local function addHover(btn, normal, hover)
	btn.MouseEnter:Connect(function()
		TweenService:Create(btn, TWEEN_INFO, { BackgroundColor3 = hover }):Play()
	end)
	btn.MouseLeave:Connect(function()
		TweenService:Create(btn, TWEEN_INFO, { BackgroundColor3 = normal }):Play()
	end)
end

-- Kartu fitur dengan judul + deskripsi
local function makeCard(parent, y, height, title, desc)
	local card = create("Frame", {
		Size = UDim2.new(1, 0, 0, height),
		Position = UDim2.new(0, 0, 0, y),
		BackgroundColor3 = THEME.Card,
		BorderSizePixel = 0,
		Parent = parent,
	})
	round(card, 10)
	stroke(card, THEME.Stroke, 1, 0.5)

	create("TextLabel", {
		Size = UDim2.new(1, -100, 0, 18),
		Position = UDim2.new(0, 14, 0, 10),
		BackgroundTransparency = 1,
		Text = title,
		TextColor3 = THEME.Text,
		Font = Enum.Font.GothamBold,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = card,
	})
	create("TextLabel", {
		Size = UDim2.new(1, -100, 0, 16),
		Position = UDim2.new(0, 14, 0, 30),
		BackgroundTransparency = 1,
		Text = desc,
		TextColor3 = THEME.Muted,
		Font = Enum.Font.Gotham,
		TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = card,
	})
	return card
end

-- Switch geser (return: tombol, fungsi set(state))
local function makeSwitch(parent)
	local btn = create("TextButton", {
		Size = UDim2.new(0, 46, 0, 24),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		BackgroundColor3 = THEME.Off,
		Text = "",
		AutoButtonColor = false,
		Parent = parent,
	})
	round(btn, 12)

	local knob = create("Frame", {
		Size = UDim2.new(0, 18, 0, 18),
		Position = UDim2.new(0, 3, 0.5, -9),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BorderSizePixel = 0,
		Parent = btn,
	})
	round(knob, 9)

	local function set(state)
		TweenService:Create(btn, TWEEN_INFO, { BackgroundColor3 = state and THEME.On or THEME.Off }):Play()
		TweenService:Create(knob, TWEEN_INFO, {
			Position = state and UDim2.new(1, -21, 0.5, -9) or UDim2.new(0, 3, 0.5, -9),
		}):Play()
	end

	return btn, set
end

--====================================================
-- WINDOW UTAMA
--====================================================
local screenGui = create("ScreenGui", {
	Name = "ProspectingModernGui",
	ResetOnSpawn = false,
	Parent = playerGui,
})

local mainFrame = create("Frame", {
	Name = "MainFrame",
	Size = EXPANDED_SIZE,
	Position = UDim2.new(0.5, -165, 0.4, -152),
	BackgroundColor3 = Color3.fromRGB(255, 255, 255),
	BorderSizePixel = 0,
	ClipsDescendants = true,
	Parent = screenGui,
})
round(mainFrame, 14)
create("UIGradient", {
	Color = ColorSequence.new(THEME.Bg2, THEME.Bg),
	Rotation = 125,
	Parent = mainFrame,
})
local mainStroke = stroke(mainFrame, Color3.fromRGB(255, 255, 255), 1.5, 0.15)
create("UIGradient", {
	Color = ColorSequence.new(THEME.Accent, THEME.Accent2),
	Rotation = 45,
	Parent = mainStroke,
})

-- Header
local titleBar = create("Frame", {
	Name = "TitleBar",
	Size = UDim2.new(1, 0, 0, 46),
	BackgroundColor3 = THEME.Header,
	BorderSizePixel = 0,
	Parent = mainFrame,
})
round(titleBar, 14)
create("Frame", {
	Size = UDim2.new(1, 0, 0, 14),
	Position = UDim2.new(0, 0, 1, -14),
	BackgroundColor3 = THEME.Header,
	BorderSizePixel = 0,
	Parent = titleBar,
})

-- Garis aksen animasi di bawah header
local accentLine = create("Frame", {
	Size = UDim2.new(1, 0, 0, 2),
	Position = UDim2.new(0, 0, 1, -2),
	BackgroundColor3 = Color3.fromRGB(255, 255, 255),
	BorderSizePixel = 0,
	Parent = titleBar,
})
local accentGradient = create("UIGradient", {
	Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, THEME.Accent),
		ColorSequenceKeypoint.new(0.5, THEME.Accent2),
		ColorSequenceKeypoint.new(1, THEME.Accent),
	}),
	Offset = Vector2.new(-1, 0),
	Parent = accentLine,
})
TweenService:Create(
	accentGradient,
	TweenInfo.new(2.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
	{ Offset = Vector2.new(1, 0) }
):Play()

-- Logo
local logo = create("Frame", {
	Size = UDim2.new(0, 30, 0, 30),
	Position = UDim2.new(0, 12, 0.5, -15),
	BackgroundColor3 = Color3.fromRGB(255, 255, 255),
	BorderSizePixel = 0,
	Parent = titleBar,
})
round(logo, 9)
create("UIGradient", {
	Color = ColorSequence.new(THEME.Accent, THEME.Accent2),
	Rotation = 45,
	Parent = logo,
})
create("TextLabel", {
	Size = UDim2.new(1, 0, 1, 0),
	BackgroundTransparency = 1,
	Text = "P",
	TextColor3 = Color3.fromRGB(255, 255, 255),
	Font = Enum.Font.GothamBlack,
	TextSize = 17,
	Parent = logo,
})

local titleLabel = create("TextLabel", {
	Size = UDim2.new(1, -150, 0, 18),
	Position = UDim2.new(0, 52, 0, 7),
	BackgroundTransparency = 1,
	Text = "Prospecting Hub",
	TextColor3 = THEME.Text,
	Font = Enum.Font.GothamBold,
	TextSize = 14,
	TextXAlignment = Enum.TextXAlignment.Left,
	Parent = titleBar,
})
create("TextLabel", {
	Size = UDim2.new(1, -150, 0, 14),
	Position = UDim2.new(0, 52, 0, 24),
	BackgroundTransparency = 1,
	Text = "auto sell  -  anti-afk  -  loadout",
	TextColor3 = THEME.Muted,
	Font = Enum.Font.Gotham,
	TextSize = 10,
	TextXAlignment = Enum.TextXAlignment.Left,
	Parent = titleBar,
})

local statusDot = create("Frame", {
	Size = UDim2.new(0, 8, 0, 8),
	Position = UDim2.new(1, -86, 0.5, -4),
	BackgroundColor3 = Color3.fromRGB(220, 75, 75),
	BorderSizePixel = 0,
	Parent = titleBar,
})
round(statusDot, 4)

local minimizeButton = create("TextButton", {
	Size = UDim2.new(0, 24, 0, 24),
	Position = UDim2.new(1, -62, 0.5, -12),
	BackgroundColor3 = Color3.fromRGB(38, 42, 64),
	Text = "-",
	TextColor3 = THEME.Text,
	Font = Enum.Font.GothamBold,
	TextSize = 15,
	AutoButtonColor = false,
	Parent = titleBar,
})
round(minimizeButton, 7)
addHover(minimizeButton, Color3.fromRGB(38, 42, 64), Color3.fromRGB(58, 64, 96))

local closeButton = create("TextButton", {
	Size = UDim2.new(0, 24, 0, 24),
	Position = UDim2.new(1, -34, 0.5, -12),
	BackgroundColor3 = Color3.fromRGB(38, 42, 64),
	Text = "X",
	TextColor3 = THEME.Text,
	Font = Enum.Font.GothamBold,
	TextSize = 11,
	AutoButtonColor = false,
	Parent = titleBar,
})
round(closeButton, 7)
addHover(closeButton, Color3.fromRGB(38, 42, 64), THEME.Danger)

-- Container konten
local contentFrame = create("Frame", {
	Name = "ContentFrame",
	Size = UDim2.new(1, 0, 1, -46),
	Position = UDim2.new(0, 0, 0, 46),
	BackgroundTransparency = 1,
	Parent = mainFrame,
})

--====================================================
-- TAB BAR
--====================================================
local tabBar = create("Frame", {
	Size = UDim2.new(1, -24, 0, 30),
	Position = UDim2.new(0, 12, 0, 6),
	BackgroundColor3 = THEME.Header,
	BorderSizePixel = 0,
	Parent = contentFrame,
})
round(tabBar, 10)
stroke(tabBar, THEME.Stroke, 1, 0.6)
create("UIPadding", {
	PaddingLeft = UDim.new(0, 3),
	PaddingRight = UDim.new(0, 3),
	PaddingTop = UDim.new(0, 3),
	PaddingBottom = UDim.new(0, 3),
	Parent = tabBar,
})
create("UIListLayout", {
	FillDirection = Enum.FillDirection.Horizontal,
	Padding = UDim.new(0, 4),
	SortOrder = Enum.SortOrder.LayoutOrder,
	Parent = tabBar,
})

local TAB_NAMES = { "FARM", "LOADOUT" }
local tabButtons = {}
local tabPages = {}

local function selectTab(name)
	for tabName, page in pairs(tabPages) do
		page.Visible = (tabName == name)
	end
	for tabName, btn in pairs(tabButtons) do
		local active = tabName == name
		TweenService:Create(btn, TWEEN_INFO, {
			BackgroundTransparency = active and 0 or 1,
			TextColor3 = active and Color3.fromRGB(255, 255, 255) or THEME.Muted,
		}):Play()
	end
end

for index, tabName in ipairs(TAB_NAMES) do
	local tabBtn = create("TextButton", {
		Size = UDim2.new(1 / #TAB_NAMES, -4, 1, 0),
		BackgroundColor3 = THEME.Accent,
		BackgroundTransparency = 1,
		Text = tabName,
		TextColor3 = THEME.Muted,
		Font = Enum.Font.GothamBold,
		TextSize = 11,
		AutoButtonColor = false,
		LayoutOrder = index,
		Parent = tabBar,
	})
	round(tabBtn, 8)
	tabButtons[tabName] = tabBtn

	tabPages[tabName] = create("Frame", {
		Size = UDim2.new(1, -24, 0, 180),
		Position = UDim2.new(0, 12, 0, 44),
		BackgroundTransparency = 1,
		Visible = false,
		Parent = contentFrame,
	})

	tabBtn.MouseButton1Click:Connect(function()
		selectTab(tabName)
	end)
end

--====================================================
-- TAB 1: FARM (Auto Sell, Delay, Anti-AFK)
--====================================================
local farmPage = tabPages["FARM"]

local sellCard = makeCard(farmPage, 0, 56, "Auto Sell", "Jual semua item secara otomatis")
local toggleButton, setSellSwitch = makeSwitch(sellCard)

local delayCard = makeCard(farmPage, 62, 56, "Delay Jual", "Jeda antar penjualan (detik)")
local delayBox = create("TextBox", {
	Size = UDim2.new(0, 70, 0, 28),
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -14, 0.5, 0),
	BackgroundColor3 = THEME.Field,
	Text = tostring(sellDelay),
	TextColor3 = THEME.Text,
	Font = Enum.Font.GothamBold,
	TextSize = 13,
	ClearTextOnFocus = false,
	Parent = delayCard,
})
round(delayBox, 8)
local delayBoxStroke = stroke(delayBox, Color3.fromRGB(65, 75, 105), 1, 0)

local afkCard = makeCard(farmPage, 124, 56, "Anti-AFK", "Cegah kick karena idle")
local antiAfkButton, setAntiAfkSwitch = makeSwitch(afkCard)
setAntiAfkSwitch(antiAfkEnabled)

--====================================================
-- TAB 2: LOADOUT
--====================================================
local loadoutPage = tabPages["LOADOUT"]

create("TextLabel", {
	Size = UDim2.new(1, 0, 0, 16),
	BackgroundTransparency = 1,
	Text = "PILIH LOADOUT",
	TextColor3 = THEME.Muted,
	Font = Enum.Font.GothamBold,
	TextSize = 10,
	TextXAlignment = Enum.TextXAlignment.Left,
	Parent = loadoutPage,
})

local loadoutRow = create("Frame", {
	Size = UDim2.new(1, 0, 0, 112),
	Position = UDim2.new(0, 0, 0, 22),
	BackgroundTransparency = 1,
	Parent = loadoutPage,
})
create("UIGridLayout", {
	CellSize = UDim2.new(0.5, -4, 0, 52),
	CellPadding = UDim2.new(0, 8, 0, 8),
	SortOrder = Enum.SortOrder.LayoutOrder,
	Parent = loadoutRow,
})

local loadoutActiveLabel = create("TextLabel", {
	Size = UDim2.new(1, 0, 0, 20),
	Position = UDim2.new(0, 0, 0, 148),
	BackgroundTransparency = 1,
	Text = "Aktif: -",
	TextColor3 = THEME.Accent2,
	Font = Enum.Font.GothamSemibold,
	TextSize = 12,
	TextXAlignment = Enum.TextXAlignment.Left,
	Parent = loadoutPage,
})

--====================================================
-- FOOTER: STATUS & COUNTER
--====================================================
create("Frame", {
	Size = UDim2.new(1, -24, 0, 1),
	Position = UDim2.new(0, 12, 1, -34),
	BackgroundColor3 = THEME.Stroke,
	BackgroundTransparency = 0.5,
	BorderSizePixel = 0,
	Parent = contentFrame,
})

local statusLabel = create("TextLabel", {
	Size = UDim2.new(0.66, -14, 0, 30),
	Position = UDim2.new(0, 14, 1, -32),
	BackgroundTransparency = 1,
	Text = "Status: Idle (Anti-AFK ON)",
	TextColor3 = THEME.Muted,
	Font = Enum.Font.Gotham,
	TextSize = 11,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextTruncate = Enum.TextTruncate.AtEnd,
	Parent = contentFrame,
})

local countLabel = create("TextLabel", {
	Size = UDim2.new(0.34, -14, 0, 30),
	Position = UDim2.new(0.66, 0, 1, -32),
	BackgroundTransparency = 1,
	Text = "Sold: 0x",
	TextColor3 = THEME.Accent2,
	Font = Enum.Font.GothamSemibold,
	TextSize = 11,
	TextXAlignment = Enum.TextXAlignment.Right,
	Parent = contentFrame,
})

selectTab("FARM")

--====================================================
-- LOGIKA ANTI-AFK
--====================================================
table.insert(connections, player.Idled:Connect(function()
	if not antiAfkEnabled then
		return
	end
	local ok = pcall(function()
		VirtualUser:CaptureController()
		VirtualUser:ClickButton2(Vector2.new())
	end)
	if ok then
		statusLabel.Text = "Status: Anti-AFK mencegah kick!"
	end
end))

antiAfkButton.MouseButton1Click:Connect(function()
	antiAfkEnabled = not antiAfkEnabled
	setAntiAfkSwitch(antiAfkEnabled)
	statusLabel.Text = antiAfkEnabled and "Status: Anti-AFK ON" or "Status: Anti-AFK OFF"
end)

--====================================================
-- LOGIKA EQUIP LOADOUT
--====================================================
local loadoutButtons = {}

local function updateLoadoutHighlight(selectedName)
	activeLoadout = selectedName
	for name, btn in pairs(loadoutButtons) do
		local targetColor = (name == selectedName) and THEME.Accent or THEME.Card
		TweenService:Create(btn, TWEEN_INFO, { BackgroundColor3 = targetColor }):Play()
	end
	loadoutActiveLabel.Text = "Aktif: " .. string.upper(selectedName)
end

for index, loadoutName in ipairs(LOADOUTS) do
	local btn = create("TextButton", {
		BackgroundColor3 = THEME.Card,
		Text = string.upper(loadoutName),
		TextColor3 = THEME.Text,
		Font = Enum.Font.GothamBold,
		TextSize = 14,
		AutoButtonColor = false,
		LayoutOrder = index,
		Parent = loadoutRow,
	})
	round(btn, 10)
	stroke(btn, THEME.Stroke, 1, 0.4)

	loadoutButtons[loadoutName] = btn

	btn.MouseButton1Click:Connect(function()
		statusLabel.Text = "Equipping: " .. loadoutName .. "..."
		task.spawn(function()
			local ok, err = pcall(function()
				return equipLoadoutRemote:InvokeServer(loadoutName)
			end)
			if ok then
				updateLoadoutHighlight(loadoutName)
				statusLabel.Text = "Loadout: " .. loadoutName
			else
				statusLabel.Text = "Loadout Error: " .. tostring(err)
			end
		end)
	end)
end

--====================================================
-- LOGIKA INPUT DELAY & AUTO SELL
--====================================================
delayBox.Focused:Connect(function()
	TweenService:Create(delayBoxStroke, TWEEN_INFO, { Color = Color3.fromRGB(95, 145, 255) }):Play()
end)

delayBox.FocusLost:Connect(function()
	TweenService:Create(delayBoxStroke, TWEEN_INFO, { Color = Color3.fromRGB(65, 75, 105) }):Play()
	local num = tonumber(delayBox.Text)
	if num and num >= 0.1 then
		sellDelay = num
	else
		sellDelay = 1
		delayBox.Text = "1"
	end
end)

local function startAutoSell()
	loopId += 1
	local currentId = loopId

	task.spawn(function()
		while autoSellEnabled and currentId == loopId do
			local ok, err = pcall(function()
				return table.pack(sellAllRemote:InvokeServer())
			end)

			if not autoSellEnabled or currentId ~= loopId then
				break
			end

			if ok then
				sellCount += 1
				statusLabel.Text = "Status: Berhasil jual!"
				countLabel.Text = "Sold: " .. tostring(sellCount) .. "x"
			else
				statusLabel.Text = "Status: Error (" .. tostring(err) .. ")"
			end

			task.wait(sellDelay)
		end
	end)
end

local function setAutoSell(state)
	autoSellEnabled = state

	if autoSellEnabled then
		setSellSwitch(true)
		TweenService:Create(statusDot, TWEEN_INFO, { BackgroundColor3 = Color3.fromRGB(70, 235, 130) }):Play()
		statusLabel.Text = "Status: Berjalan..."
		startAutoSell()
	else
		loopId += 1
		setSellSwitch(false)
		TweenService:Create(statusDot, TWEEN_INFO, { BackgroundColor3 = Color3.fromRGB(220, 75, 75) }):Play()
		statusLabel.Text = "Status: Idle"
	end
end

toggleButton.MouseButton1Click:Connect(function()
	setAutoSell(not autoSellEnabled)
end)

-- Otomatis nyalakan Auto Sell kalau script berjalan setelah rejoin/teleport
if AUTO_SELL_ON_REJOIN and sharedEnv.ProspectingRejoined then
	sharedEnv.ProspectingRejoined = nil -- hanya dipakai sekali
	task.spawn(function()
		if not player.Character then
			player.CharacterAdded:Wait()
		end
		task.wait(2) -- beri waktu game selesai memuat data pemain
		if not autoSellEnabled then
			setAutoSell(true)
		end
	end)
end

--====================================================
-- MINIMIZE & CLOSE
--====================================================
minimizeButton.MouseButton1Click:Connect(function()
	isMinimized = not isMinimized

	if isMinimized then
		minimizeButton.Text = "+"
		contentFrame.Visible = false
		TweenService:Create(mainFrame, TWEEN_INFO, { Size = MINIMIZED_SIZE }):Play()
	else
		minimizeButton.Text = "-"
		local tween = TweenService:Create(mainFrame, TWEEN_INFO, { Size = EXPANDED_SIZE })
		tween:Play()
		tween.Completed:Connect(function()
			if not isMinimized then
				contentFrame.Visible = true
			end
		end)
	end
end)

closeButton.MouseButton1Click:Connect(function()
	autoSellEnabled = false
	antiAfkEnabled = false
	loopId += 1
	for _, conn in ipairs(connections) do
		if conn.Connected then
			conn:Disconnect()
		end
	end
	screenGui:Destroy()
end)

--====================================================
-- DRAG GUI
--====================================================
local dragging = false
local dragStart
local startPos

titleBar.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragging = true
		dragStart = input.Position
		startPos = mainFrame.Position

		input.Changed:Connect(function()
			if input.UserInputState == Enum.UserInputState.End then
				dragging = false
			end
		end)
	end
end)

table.insert(connections, UserInputService.InputChanged:Connect(function(input)
	if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
		local delta = input.Position - dragStart
		mainFrame.Position = UDim2.new(
			startPos.X.Scale,
			startPos.X.Offset + delta.X,
			startPos.Y.Scale,
			startPos.Y.Offset + delta.Y
		)
	end
end))
