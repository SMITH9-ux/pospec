--====================================================
-- AUTO EXECUTE SETELAH REJOIN / TELEPORT
--====================================================
local AUTO_EXECUTE = true
local AUTO_SELL_ON_REJOIN = true -- Auto Sell langsung ON otomatis setelah rejoin/teleport
-- Isi salah satu (URL lebih diutamakan):
local SCRIPT_URL = "https://raw.githubusercontent.com/SMITH9-ux/pospec/refs/heads/main/prospec.lua" -- contoh: "https://raw.githubusercontent.com/user/repo/main/Prospecting.lua"
local SCRIPT_FILE = "Prospecting.lua" -- nama file di folder workspace executor (dipakai kalau SCRIPT_URL kosong)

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
local inventoryFolder = remotes:WaitForChild("Inventory")
local toggleLockRemote = inventoryFolder:WaitForChild("ToggleLock", 10) -- timeout 10 detik, GUI tetap muncul
if not toggleLockRemote then
	warn("[Prospecting Hub] Remote ToggleLock tidak ditemukan di Remotes.Inventory")
end

-- Daftar Loadout
local LOADOUTS = { "sizs", "sell", "map", "pury" }

-- Item yang otomatis di-lock
local LOCK_ITEMS = {
	sunstone = true,
	aetherium = true,
}
local LOCK_DEBUG = true -- print atribut item sekali ke console (untuk cek nama atribut lock/favorite)

-- State
local autoSellEnabled = false
local antiAfkEnabled = true
local isMinimized = false
local sellDelay = 1
local loopId = 0
local sellCount = 0
local activeLoadout = nil
local autoLockEnabled = false
local lockLoopId = 0
local lockCount = 0
local lockEnv = (getgenv and getgenv()) or _G
lockEnv.ProspectingLockedIds = lockEnv.ProspectingLockedIds or {}
local lockedIds = lockEnv.ProspectingLockedIds -- DebugId item yang sudah ditangani (ToggleLock itu toggle, jangan dikirim 2x)
local lockProcessing = {}
local lockConns = {}
local lastLockFire = 0
local connections = {}

local EXPANDED_SIZE = UDim2.new(0, 276, 0, 336)
local MINIMIZED_SIZE = UDim2.new(0, 276, 0, 38)
local TWEEN_INFO = TweenInfo.new(0.22, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)

-- Hapus GUI lama jika script dijalankan ulang
local existingGui = playerGui:FindFirstChild("ProspectingModernGui")
if existingGui then
	existingGui:Destroy()
end

--====================================================
-- PEMBUATAN GUI MODERN
--====================================================
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "ProspectingModernGui"
screenGui.ResetOnSpawn = false
screenGui.Parent = playerGui

local mainFrame = Instance.new("Frame")
mainFrame.Name = "MainFrame"
mainFrame.Size = EXPANDED_SIZE
mainFrame.Position = UDim2.new(0.5, -138, 0.35, -138)
mainFrame.BackgroundColor3 = Color3.fromRGB(20, 22, 31)
mainFrame.BorderSizePixel = 0
mainFrame.ClipsDescendants = true
mainFrame.Parent = screenGui

local mainCorner = Instance.new("UICorner")
mainCorner.CornerRadius = UDim.new(0, 12)
mainCorner.Parent = mainFrame

local mainStroke = Instance.new("UIStroke")
mainStroke.Color = Color3.fromRGB(72, 82, 118)
mainStroke.Thickness = 1.5
mainStroke.Transparency = 0.25
mainStroke.Parent = mainFrame

local mainGradient = Instance.new("UIGradient")
mainGradient.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(28, 31, 45)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(16, 18, 26)),
})
mainGradient.Rotation = 135
mainGradient.Parent = mainFrame

-- Header / Title Bar
local titleBar = Instance.new("Frame")
titleBar.Name = "TitleBar"
titleBar.Size = UDim2.new(1, 0, 0, 38)
titleBar.BackgroundColor3 = Color3.fromRGB(28, 32, 46)
titleBar.BorderSizePixel = 0
titleBar.Parent = mainFrame

local titleCorner = Instance.new("UICorner")
titleCorner.CornerRadius = UDim.new(0, 12)
titleCorner.Parent = titleBar

local titleBottomFix = Instance.new("Frame")
titleBottomFix.Size = UDim2.new(1, 0, 0, 10)
titleBottomFix.Position = UDim2.new(0, 0, 1, -10)
titleBottomFix.BackgroundColor3 = Color3.fromRGB(28, 32, 46)
titleBottomFix.BorderSizePixel = 0
titleBottomFix.Parent = titleBar

local headerLine = Instance.new("Frame")
headerLine.Size = UDim2.new(1, 0, 0, 1)
headerLine.Position = UDim2.new(0, 0, 1, 0)
headerLine.BackgroundColor3 = Color3.fromRGB(75, 110, 220)
headerLine.BackgroundTransparency = 0.45
headerLine.BorderSizePixel = 0
headerLine.Parent = titleBar

local statusDot = Instance.new("Frame")
statusDot.Size = UDim2.new(0, 9, 0, 9)
statusDot.Position = UDim2.new(0, 12, 0.5, -4.5)
statusDot.BackgroundColor3 = Color3.fromRGB(220, 75, 75)
statusDot.BorderSizePixel = 0
statusDot.Parent = titleBar

local dotCorner = Instance.new("UICorner")
dotCorner.CornerRadius = UDim.new(1, 0)
dotCorner.Parent = statusDot

local titleLabel = Instance.new("TextLabel")
titleLabel.Size = UDim2.new(1, -90, 1, 0)
titleLabel.Position = UDim2.new(0, 28, 0, 0)
titleLabel.BackgroundTransparency = 1
titleLabel.Text = "Prospecting  |  Hub"
titleLabel.TextColor3 = Color3.fromRGB(240, 244, 255)
titleLabel.Font = Enum.Font.GothamBold
titleLabel.TextSize = 13
titleLabel.TextXAlignment = Enum.TextXAlignment.Left
titleLabel.Parent = titleBar

local minimizeButton = Instance.new("TextButton")
minimizeButton.Size = UDim2.new(0, 24, 0, 24)
minimizeButton.Position = UDim2.new(1, -58, 0.5, -12)
minimizeButton.BackgroundColor3 = Color3.fromRGB(48, 54, 76)
minimizeButton.Text = "-"
minimizeButton.TextColor3 = Color3.fromRGB(230, 235, 250)
minimizeButton.Font = Enum.Font.GothamBold
minimizeButton.TextSize = 15
minimizeButton.AutoButtonColor = false
minimizeButton.Parent = titleBar

local minCorner = Instance.new("UICorner")
minCorner.CornerRadius = UDim.new(0, 6)
minCorner.Parent = minimizeButton

local closeButton = Instance.new("TextButton")
closeButton.Size = UDim2.new(0, 24, 0, 24)
closeButton.Position = UDim2.new(1, -30, 0.5, -12)
closeButton.BackgroundColor3 = Color3.fromRGB(185, 60, 70)
closeButton.Text = "X"
closeButton.TextColor3 = Color3.fromRGB(255, 255, 255)
closeButton.Font = Enum.Font.GothamBold
closeButton.TextSize = 12
closeButton.AutoButtonColor = false
closeButton.Parent = titleBar

local closeCorner = Instance.new("UICorner")
closeCorner.CornerRadius = UDim.new(0, 6)
closeCorner.Parent = closeButton

-- Container Konten
local contentFrame = Instance.new("Frame")
contentFrame.Name = "ContentFrame"
contentFrame.Size = UDim2.new(1, 0, 1, -38)
contentFrame.Position = UDim2.new(0, 0, 0, 38)
contentFrame.BackgroundTransparency = 1
contentFrame.Parent = mainFrame

--====================================================
-- BAGIAN 1: AUTO SELL & ANTI AFK
--====================================================
local toggleButton = Instance.new("TextButton")
toggleButton.Size = UDim2.new(1, -28, 0, 36)
toggleButton.Position = UDim2.new(0, 14, 0, 12)
toggleButton.BackgroundColor3 = Color3.fromRGB(175, 55, 65)
toggleButton.Text = "AUTO SELL: OFF"
toggleButton.TextColor3 = Color3.fromRGB(255, 255, 255)
toggleButton.Font = Enum.Font.GothamBold
toggleButton.TextSize = 13
toggleButton.AutoButtonColor = false
toggleButton.Parent = contentFrame

local toggleCorner = Instance.new("UICorner")
toggleCorner.CornerRadius = UDim.new(0, 9)
toggleCorner.Parent = toggleButton

local toggleStroke = Instance.new("UIStroke")
toggleStroke.Color = Color3.fromRGB(255, 255, 255)
toggleStroke.Thickness = 1
toggleStroke.Transparency = 0.85
toggleStroke.Parent = toggleButton

local delayCard = Instance.new("Frame")
delayCard.Size = UDim2.new(1, -28, 0, 34)
delayCard.Position = UDim2.new(0, 14, 0, 54)
delayCard.BackgroundColor3 = Color3.fromRGB(28, 32, 46)
delayCard.BorderSizePixel = 0
delayCard.Parent = contentFrame

local delayCardCorner = Instance.new("UICorner")
delayCardCorner.CornerRadius = UDim.new(0, 8)
delayCardCorner.Parent = delayCard

local delayLabel = Instance.new("TextLabel")
delayLabel.Size = UDim2.new(0, 120, 1, 0)
delayLabel.Position = UDim2.new(0, 10, 0, 0)
delayLabel.BackgroundTransparency = 1
delayLabel.Text = "Delay (detik)"
delayLabel.TextColor3 = Color3.fromRGB(190, 200, 225)
delayLabel.Font = Enum.Font.GothamSemibold
delayLabel.TextSize = 12
delayLabel.TextXAlignment = Enum.TextXAlignment.Left
delayLabel.Parent = delayCard

local delayBox = Instance.new("TextBox")
delayBox.Size = UDim2.new(0, 78, 0, 24)
delayBox.Position = UDim2.new(1, -86, 0.5, -12)
delayBox.BackgroundColor3 = Color3.fromRGB(18, 20, 30)
delayBox.Text = tostring(sellDelay)
delayBox.TextColor3 = Color3.fromRGB(240, 245, 255)
delayBox.Font = Enum.Font.GothamBold
delayBox.TextSize = 12
delayBox.ClearTextOnFocus = false
delayBox.Parent = delayCard

local delayBoxCorner = Instance.new("UICorner")
delayBoxCorner.CornerRadius = UDim.new(0, 6)
delayBoxCorner.Parent = delayBox

local delayBoxStroke = Instance.new("UIStroke")
delayBoxStroke.Color = Color3.fromRGB(65, 75, 105)
delayBoxStroke.Thickness = 1
delayBoxStroke.Parent = delayBox

-- Tombol Anti-AFK
local antiAfkButton = Instance.new("TextButton")
antiAfkButton.Size = UDim2.new(1, -28, 0, 32)
antiAfkButton.Position = UDim2.new(0, 14, 0, 94)
antiAfkButton.BackgroundColor3 = Color3.fromRGB(45, 170, 95)
antiAfkButton.Text = "ANTI-AFK: ON"
antiAfkButton.TextColor3 = Color3.fromRGB(255, 255, 255)
antiAfkButton.Font = Enum.Font.GothamBold
antiAfkButton.TextSize = 12
antiAfkButton.AutoButtonColor = false
antiAfkButton.Parent = contentFrame

local antiAfkCorner = Instance.new("UICorner")
antiAfkCorner.CornerRadius = UDim.new(0, 8)
antiAfkCorner.Parent = antiAfkButton

--====================================================
-- PEMISAH & BAGIAN 2: EQUIP LOADOUT
--====================================================
local divider = Instance.new("Frame")
divider.Size = UDim2.new(1, -28, 0, 1)
divider.Position = UDim2.new(0, 14, 0, 134)
divider.BackgroundColor3 = Color3.fromRGB(65, 75, 110)
divider.BackgroundTransparency = 0.5
divider.BorderSizePixel = 0
divider.Parent = contentFrame

local loadoutTitle = Instance.new("TextLabel")
loadoutTitle.Size = UDim2.new(1, -28, 0, 18)
loadoutTitle.Position = UDim2.new(0, 14, 0, 141)
loadoutTitle.BackgroundTransparency = 1
loadoutTitle.Text = "Equip Loadout"
loadoutTitle.TextColor3 = Color3.fromRGB(175, 185, 215)
loadoutTitle.Font = Enum.Font.GothamBold
loadoutTitle.TextSize = 11
loadoutTitle.TextXAlignment = Enum.TextXAlignment.Left
loadoutTitle.Parent = contentFrame

local loadoutRow = Instance.new("Frame")
loadoutRow.Size = UDim2.new(1, -28, 0, 32)
loadoutRow.Position = UDim2.new(0, 14, 0, 163)
loadoutRow.BackgroundTransparency = 1
loadoutRow.Parent = contentFrame

local rowLayout = Instance.new("UIListLayout")
rowLayout.FillDirection = Enum.FillDirection.Horizontal
rowLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
rowLayout.Padding = UDim.new(0, 6)
rowLayout.Parent = loadoutRow

--====================================================
-- PEMISAH & BAGIAN 3: AUTO LOCK (Sunstone & Aetherium)
--====================================================
local divider2 = Instance.new("Frame")
divider2.Size = UDim2.new(1, -28, 0, 1)
divider2.Position = UDim2.new(0, 14, 0, 203)
divider2.BackgroundColor3 = Color3.fromRGB(65, 75, 110)
divider2.BackgroundTransparency = 0.5
divider2.BorderSizePixel = 0
divider2.Parent = contentFrame

local lockTitle = Instance.new("TextLabel")
lockTitle.Size = UDim2.new(1, -28, 0, 18)
lockTitle.Position = UDim2.new(0, 14, 0, 210)
lockTitle.BackgroundTransparency = 1
lockTitle.Text = "Auto Lock  (Sunstone, Aetherium)"
lockTitle.TextColor3 = Color3.fromRGB(175, 185, 215)
lockTitle.Font = Enum.Font.GothamBold
lockTitle.TextSize = 11
lockTitle.TextXAlignment = Enum.TextXAlignment.Left
lockTitle.Parent = contentFrame

local lockButton = Instance.new("TextButton")
lockButton.Size = UDim2.new(1, -28, 0, 32)
lockButton.Position = UDim2.new(0, 14, 0, 232)
lockButton.BackgroundColor3 = Color3.fromRGB(95, 100, 120)
lockButton.Text = "AUTO LOCK: OFF"
lockButton.TextColor3 = Color3.fromRGB(255, 255, 255)
lockButton.Font = Enum.Font.GothamBold
lockButton.TextSize = 12
lockButton.AutoButtonColor = false
lockButton.Parent = contentFrame

local lockCorner = Instance.new("UICorner")
lockCorner.CornerRadius = UDim.new(0, 8)
lockCorner.Parent = lockButton

-- Footer Status & Counter
local statusLabel = Instance.new("TextLabel")
statusLabel.Size = UDim2.new(0.64, -14, 0, 20)
statusLabel.Position = UDim2.new(0, 14, 1, -26)
statusLabel.BackgroundTransparency = 1
statusLabel.Text = "Status: Idle (Anti-AFK ON)"
statusLabel.TextColor3 = Color3.fromRGB(145, 155, 180)
statusLabel.Font = Enum.Font.Gotham
statusLabel.TextSize = 11
statusLabel.TextXAlignment = Enum.TextXAlignment.Left
statusLabel.Parent = contentFrame

local countLabel = Instance.new("TextLabel")
countLabel.Size = UDim2.new(0.36, -14, 0, 20)
countLabel.Position = UDim2.new(0.64, 0, 1, -26)
countLabel.BackgroundTransparency = 1
countLabel.Text = "Sold: 0x"
countLabel.TextColor3 = Color3.fromRGB(120, 190, 255)
countLabel.Font = Enum.Font.GothamSemibold
countLabel.TextSize = 11
countLabel.TextXAlignment = Enum.TextXAlignment.Right
countLabel.Parent = contentFrame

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
	if antiAfkEnabled then
		antiAfkButton.Text = "ANTI-AFK: ON"
		TweenService:Create(antiAfkButton, TWEEN_INFO, { BackgroundColor3 = Color3.fromRGB(45, 170, 95) }):Play()
		statusLabel.Text = "Status: Anti-AFK ON"
	else
		antiAfkButton.Text = "ANTI-AFK: OFF"
		TweenService:Create(antiAfkButton, TWEEN_INFO, { BackgroundColor3 = Color3.fromRGB(95, 100, 120) }):Play()
		statusLabel.Text = "Status: Anti-AFK OFF"
	end
end)

--====================================================
-- LOGIKA EQUIP LOADOUT
--====================================================
local loadoutButtons = {}

local function updateLoadoutHighlight(selectedName)
	activeLoadout = selectedName
	for name, btn in pairs(loadoutButtons) do
		local targetColor = (name == selectedName)
			and Color3.fromRGB(65, 120, 230)
			or Color3.fromRGB(36, 41, 60)
		TweenService:Create(btn, TWEEN_INFO, { BackgroundColor3 = targetColor }):Play()
	end
end

local btnWidth = (248 - (#LOADOUTS - 1) * 6) / #LOADOUTS
for _, loadoutName in ipairs(LOADOUTS) do
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(0, btnWidth, 1, 0)
	btn.BackgroundColor3 = Color3.fromRGB(36, 41, 60)
	btn.Text = string.upper(loadoutName)
	btn.TextColor3 = Color3.fromRGB(235, 240, 255)
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 11
	btn.AutoButtonColor = false
	btn.Parent = loadoutRow

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 7)
	corner.Parent = btn

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(75, 90, 130)
	stroke.Thickness = 1
	stroke.Transparency = 0.4
	stroke.Parent = btn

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
		toggleButton.Text = "AUTO SELL: ON"
		TweenService:Create(toggleButton, TWEEN_INFO, { BackgroundColor3 = Color3.fromRGB(45, 170, 95) }):Play()
		TweenService:Create(statusDot, TWEEN_INFO, { BackgroundColor3 = Color3.fromRGB(70, 235, 130) }):Play()
		statusLabel.Text = "Status: Berjalan..."
		startAutoSell()
	else
		loopId += 1
		toggleButton.Text = "AUTO SELL: OFF"
		TweenService:Create(toggleButton, TWEEN_INFO, { BackgroundColor3 = Color3.fromRGB(175, 55, 65) }):Play()
		TweenService:Create(statusDot, TWEEN_INFO, { BackgroundColor3 = Color3.fromRGB(220, 75, 75) }):Play()
		statusLabel.Text = "Status: Idle"
	end
end

toggleButton.MouseButton1Click:Connect(function()
	setAutoSell(not autoSellEnabled)
end)

-- Otomatis nyalakan Auto Sell kalau script berjalan setelah rejoin/teleport
if AUTO_SELL_ON_REJOIN and lockEnv.ProspectingRejoined then
	lockEnv.ProspectingRejoined = nil -- hanya dipakai sekali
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
-- LOGIKA AUTO LOCK
--====================================================
local function isTarget(obj)
	local ok, name = pcall(function()
		return obj.Name
	end)
	return ok and type(name) == "string" and LOCK_ITEMS[string.lower(name)] == true
end

local function collectLockTargets()
	local found = {}

	-- Item yang berada di nil (cara yang sama seperti script GetNil)
	if getnilinstances then
		local ok, list = pcall(getnilinstances)
		if ok and type(list) == "table" then
			for _, obj in pairs(list) do
				if isTarget(obj) then
					table.insert(found, obj)
				end
			end
		end
	end

	-- Cadangan: Backpack dan Character
	for _, container in ipairs({ player:FindFirstChild("Backpack"), player.Character }) do
		if container then
			for _, obj in ipairs(container:GetDescendants()) do
				if isTarget(obj) then
					table.insert(found, obj)
				end
			end
		end
	end

	return found
end

local function disconnectLockConns()
	for _, conn in ipairs(lockConns) do
		if conn.Connected then
			conn:Disconnect()
		end
	end
	table.clear(lockConns)
end

local function getDebugIdSafe(obj)
	local ok, id = pcall(function()
		return obj:GetDebugId()
	end)
	if ok then
		return id
	end
end

-- Deteksi item yang SUDAH terkunci/favorite lewat atribut atau BoolValue
local function isAlreadyLocked(obj)
	local locked = false
	pcall(function()
		for name, value in pairs(obj:GetAttributes()) do
			local n = string.lower(name)
			if (n:find("lock") or n:find("fav")) and not n:find("unlock") and value == true then
				locked = true
			end
		end
		for _, child in ipairs(obj:GetChildren()) do
			if child:IsA("BoolValue") then
				local n = string.lower(child.Name)
				if (n:find("lock") or n:find("fav")) and not n:find("unlock") and child.Value == true then
					locked = true
				end
			end
		end
	end)
	return locked
end

local function debugItem(obj)
	if not LOCK_DEBUG then
		return
	end
	local parts = {}
	pcall(function()
		for k, v in pairs(obj:GetAttributes()) do
			table.insert(parts, tostring(k) .. "=" .. tostring(v))
		end
	end)
	print("[AutoLock] " .. obj.Name .. " | atribut: " .. (#parts > 0 and table.concat(parts, ", ") or "(tidak ada)"))
end

local function fireLock(obj)
	if not toggleLockRemote then
		return false, "remote ToggleLock tidak ada"
	end

	-- jeda minimal antar pengiriman supaya tidak spam
	local wait = 0.4 - (os.clock() - lastLockFire)
	if wait > 0 then
		task.wait(wait)
	end
	lastLockFire = os.clock()

	return pcall(function()
		if toggleLockRemote:IsA("RemoteFunction") then
			toggleLockRemote:InvokeServer(obj)
		else
			toggleLockRemote:FireServer(obj)
		end
	end)
end

-- Tangani satu item: hanya sekali per item, lewati kalau sudah terkunci
local function processItem(obj)
	if not autoLockEnabled or not isTarget(obj) then
		return
	end

	local id = getDebugIdSafe(obj)
	if not id or lockedIds[id] or lockProcessing[id] then
		return
	end
	lockProcessing[id] = true

	task.wait(0.6) -- tunggu atribut item selesai direplikasi
	if autoLockEnabled then
		debugItem(obj)
		if isAlreadyLocked(obj) then
			lockedIds[id] = true
			statusLabel.Text = obj.Name .. " sudah terkunci, dilewati"
		else
			local ok, err = fireLock(obj)
			if ok then
				lockedIds[id] = true
				lockCount += 1
				statusLabel.Text = "Locked: " .. obj.Name .. " (total " .. lockCount .. ")"
			else
				statusLabel.Text = "Lock error: " .. tostring(err)
			end
		end
	end

	lockProcessing[id] = nil
end

local function bindBackpack(backpack)
	table.insert(lockConns, backpack.DescendantAdded:Connect(function(obj)
		task.spawn(processItem, obj)
	end))
end

local function startAutoLock()
	disconnectLockConns()
	lockLoopId += 1
	local currentId = lockLoopId

	-- Deteksi item baru yang masuk ke Backpack (tanpa polling)
	local backpack = player:FindFirstChild("Backpack")
	if backpack then
		bindBackpack(backpack)
	end
	table.insert(lockConns, player.ChildAdded:Connect(function(child)
		if child.Name == "Backpack" and autoLockEnabled then
			bindBackpack(child)
		end
	end))

	-- Scan sekali untuk item yang sudah ada
	task.spawn(function()
		local ok, targets = pcall(collectLockTargets)
		if not ok then
			statusLabel.Text = "Lock error: " .. tostring(targets)
			return
		end
		for _, obj in ipairs(targets) do
			if not autoLockEnabled or currentId ~= lockLoopId then
				return
			end
			processItem(obj)
		end
		if autoLockEnabled and currentId == lockLoopId then
			statusLabel.Text = "Auto Lock aktif (" .. #targets .. " item dipindai)"
		end
	end)
end

lockButton.MouseButton1Click:Connect(function()
	autoLockEnabled = not autoLockEnabled

	if autoLockEnabled then
		lockButton.Text = "AUTO LOCK: ON"
		TweenService:Create(lockButton, TWEEN_INFO, { BackgroundColor3 = Color3.fromRGB(65, 120, 230) }):Play()
		statusLabel.Text = "Auto Lock: scanning..."
		startAutoLock()
	else
		lockLoopId += 1
		disconnectLockConns()
		lockButton.Text = "AUTO LOCK: OFF"
		TweenService:Create(lockButton, TWEEN_INFO, { BackgroundColor3 = Color3.fromRGB(95, 100, 120) }):Play()
		statusLabel.Text = "Auto Lock OFF"
	end
end)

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
	autoLockEnabled = false
	loopId += 1
	lockLoopId += 1
	disconnectLockConns()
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
