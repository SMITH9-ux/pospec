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
local connections = {}

local EXPANDED_SIZE = UDim2.new(0, 276, 0, 276)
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

-- Pengaturan anti-macet
local SELL_TIMEOUT = 5        -- detik: batas tunggu balasan server
local WATCHDOG_INTERVAL = 3   -- detik: seberapa sering watchdog cek
local STALL_MARGIN = 10       -- detik: toleransi tambahan sebelum loop dianggap macet
local lastBeat = os.clock()
local failStreak = 0

-- Jual sekali dengan timeout, supaya InvokeServer yang menggantung tidak bikin loop berhenti
local function sellOnce()
	local finished, success, result = false, false, nil

	local worker = task.spawn(function()
		local ok, res = pcall(function()
			return sellAllRemote:InvokeServer()
		end)
		success, result = ok, res
		finished = true
	end)

	local startTime = os.clock()
	while not finished and (os.clock() - startTime) < SELL_TIMEOUT do
		task.wait(0.05)
	end

	if not finished then
		pcall(task.cancel, worker)
		return false, "timeout"
	end

	return success, result
end

local function startAutoSell()
	loopId += 1 -- loop lama otomatis berhenti
	local currentId = loopId
	lastBeat = os.clock()

	task.spawn(function()
		while autoSellEnabled and currentId == loopId do
			lastBeat = os.clock()

			-- pcall luar: error apa pun (termasuk di UI) tidak boleh mematikan loop
			local iterOk, iterErr = pcall(function()
				local ok, err = sellOnce()

				if not autoSellEnabled or currentId ~= loopId then
					return
				end

				if ok then
					failStreak = 0
					sellCount += 1
					statusLabel.Text = "Status: Berhasil jual!"
					countLabel.Text = "Sold: " .. tostring(sellCount) .. "x"
				else
					failStreak += 1
					statusLabel.Text = "Status: Gagal x" .. failStreak .. " (" .. tostring(err) .. ") - retry"
				end
			end)

			if not iterOk then
				failStreak += 1
				warn("[AutoSell] loop error: " .. tostring(iterErr))
			end

			lastBeat = os.clock()

			-- Kalau gagal berturut-turut, jeda sedikit lebih lama (maks 5 detik) lalu coba lagi
			local waitTime = sellDelay
			if failStreak > 0 then
				waitTime = math.min(sellDelay + failStreak * 0.5, 5)
			end
			task.wait(waitTime)
		end
	end)
end

-- Watchdog: kalau loop berhenti berdetak terlalu lama, restart otomatis
task.spawn(function()
	while screenGui.Parent do
		task.wait(WATCHDOG_INTERVAL)
		if autoSellEnabled then
			local limit = sellDelay + SELL_TIMEOUT + STALL_MARGIN
			if (os.clock() - lastBeat) > limit then
				statusLabel.Text = "Status: Macet terdeteksi, restart loop..."
				startAutoSell()
			end
		end
	end
end)

toggleButton.MouseButton1Click:Connect(function()
	autoSellEnabled = not autoSellEnabled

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
