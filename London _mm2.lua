-- LocalScript -> StarterPlayer > StarterPlayerScripts
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local TITLE = "Mendo Hub"
local LOGO = "L"
local LOGO_ID = ""

local C = {
	bg = Color3.fromRGB(16, 17, 21),
	card = Color3.fromRGB(22, 23, 29),
	line = Color3.fromRGB(34, 36, 45),
	text = Color3.fromRGB(170, 174, 186),
	dim = Color3.fromRGB(92, 96, 110),
	white = Color3.fromRGB(236, 239, 250),
	accent = Color3.fromRGB(122, 162, 247),
}

-- Grade B (unverified): recovered feature names mapped from vm strings/factories
local Actions = {}

function Actions.formatNumber(n)
	if not n or n == 0 then return "0" end
	if n >= 1000000 then return string.format("%.1fM", n / 1000000) end
	if n >= 1000 then return string.format("%.1fK", n / 1000) end
	return tostring(n)
end

function Actions.teleportToOrigin()
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if hrp then
		hrp.CFrame = CFrame.new(14.4, 504.6, -48.3)
	end
end

function Actions.teleportToPlayer(name)
	local target = Players:FindFirstChild(name)
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local tHrp = target and target.Character and target.Character:FindFirstChild("HumanoidRootPart")
	if hrp and tHrp then
		hrp.CFrame = tHrp.CFrame + Vector3.new(0, 5, 0)
	end
end

function Actions.setFog(enabled)
	if enabled then
		Lighting.FogStart = 0
		Lighting.FogEnd = 80
		Lighting.FogColor = Color3.fromRGB(180, 180, 190)
	else
		Lighting.FogStart = 0
		Lighting.FogEnd = 100000
	end
end

function Actions.setKorblox(enabled)
	local env = (getgenv and getgenv()) or _G
	if type(env.KITI_SetKorblox) == "function" then
		pcall(env.KITI_SetKorblox, enabled)
	end
end

function Actions.setChinaHat(enabled)
	local char = player.Character
	local hat = char and char:FindFirstChild("KITI_ChinaHat")
	if hat and hat:IsA("BasePart") then
		hat.Transparency = enabled and 0 or 1
	end
end

function Actions.setFlight(enabled)
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hrp or not hum then return end
	local bv = hrp:FindFirstChild("PlumbFlightBV")
	local bg = hrp:FindFirstChild("PlumbFlightBG")
	if enabled then
		hum.PlatformStand = true
		if not bv then
			bv = Instance.new("BodyVelocity")
			bv.Name = "PlumbFlightBV"
			bv.MaxForce = Vector3.new(1e5, 1e5, 1e5)
			bv.Velocity = Vector3.zero
			bv.Parent = hrp
		end
		if not bg then
			bg = Instance.new("BodyGyro")
			bg.Name = "PlumbFlightBG"
			bg.MaxTorque = Vector3.new(1e5, 1e5, 1e5)
			bg.P = 10000
			bg.Parent = hrp
		end
	else
		if bv then bv:Destroy() end
		if bg then bg:Destroy() end
		hum.PlatformStand = false
	end
end

function Actions.setTradeHelper(enabled)
	local env = (getgenv and getgenv()) or _G
	if env.TH then
		if enabled and env.TH.Start then pcall(env.TH.Start) end
		if not enabled and env.TH.Stop then pcall(env.TH.Stop) end
	end
end

function Actions.setAutoFarmReset(enabled)
	local env = (getgenv and getgenv()) or _G
	if type(env.AutoFarmSettings) == "table" then
		env.AutoFarmSettings.AutoReset = enabled
	end
end

function Actions.toggleAura(auraName)
	local env = (getgenv and getgenv()) or _G
	if env.activeAuraName == auraName then
		env.activeAuraName = nil
		env.pendingAura = nil
	else
		env.activeAuraName = auraName
		env.pendingAura = {name = auraName}
	end
end

local FEATURE_BINDINGS = {
	["Attack Aura"] = function(on) Actions.toggleAura("Attack Aura") end,
	["Custom Sky"] = function(on) Actions.setFog(on) end,
	["Full Bright"] = function(on)
		Lighting.GlobalShadows = not on
		Lighting.Brightness = on and 3 or 1
	end,
	["Anti AFK"] = function(on)
		local env = (getgenv and getgenv()) or _G
		env.PlumbAntiAfk = on
	end,
	["Auto Respawn"] = function(on) Actions.setAutoFarmReset(on) end,
	["Notifications"] = function(on) Actions.setTradeHelper(on) end,
	["Speed"] = function(on) Actions.setFlight(on) end,
	["Hide Name"] = function(on) Actions.setKorblox(on) end,
	["Streamer Mode"] = function(on) Actions.setChinaHat(on) end,
	["Default"] = function(on) if on then Actions.teleportToOrigin() end end,
}

local TABS = {
	{name = "Combat", icon = "×", y = 76,
		left = {
			{"Fighting", "Attack Aura", "No Velocity", "Trigger Bot", "Aim Assist", "Auto Explosion"},
			{"Base", "Auto Swap", "Item Release"},
		},
		right = {
			{"Tools", "Sprint Reset", "Tape Mouse", "Backtrack", "Web Trap"},
			{"Other", "No Slot Change", "Anti Bot", "No Friend Damage"},
		}},
	{name = "Movement", icon = "+", y = 108,
		left = {{"Movement", "Speed", "High Jump", "Long Jump"}},
		right = {{"Extra", "Auto Sprint", "Safe Walk"}}},
	{name = "Visuals", icon = "◉", y = 140,
		left = {{"Render", "ESP", "Tracers", "Name Tags"}},
		right = {{"World", "Full Bright", "Custom Sky"}}},
	{name = "Player", icon = "●", y = 172,
		left = {{"Player", "Auto Tool", "Fast Use"}},
		right = {{"Utility", "Anti AFK", "Auto Respawn"}}},
	{name = "Misc", icon = "≡", y = 204,
		left = {{"Misc", "Chat Logger", "Notifications"}}, right = {}},
	{name = "Presets", icon = "◇", y = 264,
		left = {{"Presets", "Default", "Legit", "Custom"}}, right = {}},
	{name = "Auto Buy", icon = "□", y = 296,
		left = {{"Shop", "Auto Knife", "Auto Gun"}}, right = {}},
	{name = "Accounts", icon = "∞", y = 328,
		left = {{"Accounts", "Hide Name", "Streamer Mode"}}, right = {}},
}
local function new(class, props, parent)
	local obj = Instance.new(class)
	for key, value in pairs(props) do obj[key] = value end
	obj.Parent = parent
	return obj
end

local function corner(obj, radius)
	new("UICorner", {CornerRadius = UDim.new(0, radius)}, obj)
end

local function stroke(obj, color)
	return new("UIStroke", {Color = color, ApplyStrokeMode = Enum.ApplyStrokeMode.Border}, obj)
end

local function tween(obj, props)
	TweenService:Create(obj, TweenInfo.new(0.15), props):Play()
end

local function frame(parent, x, y, w, h, color)
	return new("Frame", {
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, h),
		BackgroundColor3 = color or C.bg,
		BackgroundTransparency = color and 0 or 1,
		BorderSizePixel = 0,
	}, parent)
end

local function text(class, parent, str, x, y, w, h, size, color, centered)
	local obj = new(class, {
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, h),
		BackgroundColor3 = C.card,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Font = Enum.Font.GothamMedium,
		Text = str,
		TextSize = size,
		TextColor3 = color,
		TextXAlignment = centered and Enum.TextXAlignment.Center or Enum.TextXAlignment.Left,
	}, parent)
	if class == "TextButton" then obj.AutoButtonColor = false end
	return obj
end

local waited = 0
while not shared.HubDrawLogo and waited < 3 do
	waited += task.wait()
end

local function addLogo(button, k)
	if LOGO_ID ~= "" then
		button.Text = ""
		new("ImageLabel", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ScaleType = Enum.ScaleType.Fit,
			Image = LOGO_ID,
		}, button)
	elseif shared.HubDrawLogo then
		button.Text = ""
		shared.HubDrawLogo(button, k)
	end
end

local function draggable(handle, target)
	local state = {moved = false}
	local active, start, origin
	handle.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			active, state.moved = input, false
			start, origin = input.Position, target.Position
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if not active then return end
		local mouse = active.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseMovement
		if input == active or mouse then
			local d = input.Position - start
			if d.Magnitude > 6 then state.moved = true end
			if state.moved then
				target.Position = UDim2.new(origin.X.Scale, origin.X.Offset + d.X, origin.Y.Scale, origin.Y.Offset + d.Y)
			end
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if active and (input == active or input.UserInputType == Enum.UserInputType.MouseButton1) then
			active = nil
		end
	end)
	return state
end

local old = playerGui:FindFirstChild("HubGui")
if old then old:Destroy() end

local gui = new("ScreenGui", {
	Name = "HubGui",
	ResetOnSpawn = false,
	AutoLocalize = false,
	DisplayOrder = 10,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, playerGui)

local window = frame(gui, 0, 0, 660, 420, C.bg)
window.AnchorPoint = Vector2.new(0.5, 0.5)
window.Position = UDim2.fromScale(0.5, 0.5)
window.Active = true
corner(window, 10)
stroke(window, C.line)

local scale = new("UIScale", {}, window)
local camera = workspace.CurrentCamera
local function fit()
	local view = camera.ViewportSize
	scale.Scale = math.min(1, (view.X - 20) / 660, (view.Y - 70) / 420)
end
fit()
camera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)

local logo = text("TextButton", window, LOGO, 0, 0, 150, 56, 32, C.accent, true)
logo.Font = Enum.Font.GothamBlack
draggable(logo, window)
addLogo(logo, 1)
frame(window, 150, 0, 1, 420, C.line)
text("TextLabel", window, "FEATURES", 16, 56, 120, 16, 10, C.dim)
text("TextLabel", window, "MANAGER", 16, 244, 120, 16, 10, C.dim)
text("TextLabel", window, TITLE, 16, 394, 120, 16, 11, C.dim)

local searchBg = frame(window, 160, 10, 452, 30, C.card)
corner(searchBg, 6)
local lens = frame(searchBg, 11, 10, 8, 8)
corner(lens, 4)
stroke(lens, C.dim)
local search = text("TextBox", searchBg, "", 28, 0, 416, 30, 12, C.white)
search.PlaceholderText = "Search something"
search.PlaceholderColor3 = C.dim
search.ClearTextOnFocus = false
local burger = text("TextButton", window, "≡", 620, 10, 30, 30, 20, C.text, true)

local scroll = new("ScrollingFrame", {
	Position = UDim2.fromOffset(159, 49),
	Size = UDim2.fromOffset(494, 362),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 2,
	ScrollBarImageColor3 = C.accent,
	ScrollingDirection = Enum.ScrollingDirection.Y,
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	CanvasSize = UDim2.new(),
}, window)
local cards = {}

local function refresh()
	local query = string.lower(search.Text)
	for _, card in ipairs(cards) do
		local found = false
		for _, row in ipairs(card.rows) do
			local match = string.find(row.name, query, 1, true) ~= nil
			row.frame.Visible = match and not card.closed
			found = found or match
		end
		card.frame.Visible = found
	end
end
search:GetPropertyChangedSignal("Text"):Connect(refresh)

local function makeToggle(row, label, featureName)
	local track = text("TextButton", row, "", 200, 8, 30, 16, 1, C.text)
	track.BackgroundTransparency = 0
	track.BackgroundColor3 = C.line
	corner(track, 8)
	local knob = frame(track, 2, 2, 12, 12, C.dim)
	corner(knob, 6)
	local on = false
	track.Activated:Connect(function()
		on = not on
		tween(track, {BackgroundColor3 = on and C.accent or C.line})
		tween(knob, {Position = UDim2.fromOffset(on and 16 or 2, 2), BackgroundColor3 = on and C.white or C.dim})
		label.TextColor3 = on and C.white or C.text
		local fn = FEATURE_BINDINGS[featureName]
		if fn then pcall(fn, on) end
	end)
end

local function makeCard(column, order, info)
	local card = frame(column, 0, 0, 240, 0, C.card)
	card.LayoutOrder = order
	card.AutomaticSize = Enum.AutomaticSize.Y
	corner(card, 6)
	stroke(card, C.line)
	new("UIListLayout", {SortOrder = Enum.SortOrder.LayoutOrder}, card)

	local header = frame(card, 0, 0, 240, 30)
	text("TextLabel", header, info[1], 10, 0, 180, 30, 13, C.accent).Font = Enum.Font.GothamBold
	local fold = text("TextButton", header, "−", 204, 0, 30, 30, 16, C.accent, true)

	local data = {frame = card, rows = {}, closed = false}
	for i = 2, #info do
		local row = frame(card, 0, 0, 240, 32)
		row.LayoutOrder = i
		frame(row, 0, 0, 240, 1, C.line)
		local label = text("TextLabel", row, info[i], 10, 0, 150, 32, 12, C.text)
		local more = text("TextButton", row, "•••", 164, 0, 28, 32, 12, C.text, true)
		makeToggle(row, label, info[i])
		more.Activated:Connect(function()
			if info[i] == "Default" then Actions.teleportToOrigin() end
		end)
		table.insert(data.rows, {frame = row, name = string.lower(info[i])})
	end
	table.insert(cards, data)

	fold.Activated:Connect(function()
		data.closed = not data.closed
		fold.Text = data.closed and "+" or "−"
		refresh()
	end)
end

local function openTab(selected)
	for _, tab in ipairs(TABS) do
		local active = tab == selected
		tab.page.Visible = active
		tab.button.BackgroundTransparency = active and 0 or 1
		tab.outline.Transparency = active and 0.6 or 1
		tab.iconLabel.TextColor3 = active and C.accent or C.text
		tab.nameLabel.TextColor3 = active and C.accent or C.text
	end
	scroll.CanvasPosition = Vector2.new(0, 0)
end

for _, tab in ipairs(TABS) do
	tab.button = text("TextButton", window, "", 10, tab.y, 130, 28, 12, C.text)
	corner(tab.button, 8)
	tab.outline = stroke(tab.button, C.accent)
	tab.iconLabel = text("TextLabel", tab.button, tab.icon, 8, 0, 18, 28, 15, C.text, true)
	tab.nameLabel = text("TextLabel", tab.button, tab.name, 34, 0, 90, 28, 12, C.text)

	tab.page = frame(scroll, 0, 0, 494, 0)
	tab.page.AutomaticSize = Enum.AutomaticSize.Y
	for side, x in pairs({left = 1, right = 249}) do
		local column = frame(tab.page, x, 1, 240, 0)
		column.AutomaticSize = Enum.AutomaticSize.Y
		new("UIListLayout", {Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder}, column)
		for order, info in ipairs(tab[side]) do
			makeCard(column, order, info)
		end
	end

	tab.button.Activated:Connect(function() openTab(tab) end)
end
openTab(TABS[1])

local openButton = text("TextButton", gui, LOGO, 0, 0, 52, 52, 24, C.accent, true)
openButton.Position = UDim2.new(0, 12, 0.35, 0)
openButton.Font = Enum.Font.GothamBlack
openButton.BackgroundColor3 = C.bg
openButton.BackgroundTransparency = 0
corner(openButton, 26)
stroke(openButton, C.accent)
local openDrag = draggable(openButton, openButton)
addLogo(openButton, 0.55)

local function toggleMenu()
	window.Visible = not window.Visible
end

openButton.Activated:Connect(function()
	if not openDrag.moved then toggleMenu() end
end)
burger.Activated:Connect(toggleMenu)
UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == Enum.KeyCode.RightShift then
		toggleMenu()
	end
end)

player.Idled:Connect(function()
	local env = (getgenv and getgenv()) or _G
	if env.PlumbAntiAfk then
		local vu = game:GetService("VirtualUser")
		vu:CaptureController()
		vu:ClickButton2(Vector2.zero)
	end
end)
