--!strict
-- London 1/4: Core, Roles, ESP, Gun, Lighting
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local LocalPlayer = Players.LocalPlayer

local London = _G.LondonEngine or {
	Config = {
		CoinRadius = 250, CoinDelay = 0.22, AimSmoothness = 0.14, AimLead = 0.08,
		SilentPredict = 0.135, ShootCooldown = 0.32, ShootRange = 200, SnapWindow = 0.05,
		SnapReturn = false, ESPFillTrans = 0.65, ESPOutlineTrans = 0.0, TracerTarget = "Murderer",
		WalkSpeed = 24, FlySpeed = 42, KillAuraRange = 14, ChinaHatOffset = 0.65,
		AuraColor = Color3.fromRGB(0, 255, 140), FogColor = Color3.fromRGB(180, 180, 190),
		FogStart = 0, FogEnd = 80, AtmosphereDensity = 0.25,
	},
	State = {
		RoleESP = false, NameESP = false, Tracers = false, GunESP = false, PredictMarker = false,
		ChamsPulse = false, Fullbright = false, Fog = false, AutoGrab = false, CoinFarm = false,
		AimAssist = false, AutoShoot = false, SnapOnShot = false, SnapReturn = false, KnifeAura = false,
		NoClip = false, Fly = false, AntiAFK = false, Korblox = false, ChinaHat = false,
		SelfAura = false, MuteReload = true, MuteKill = false, MuteShot = false, LastShot = 0, LastSwing = 0,
	},
	Conns = {} :: { [string]: RBXScriptConnection? },
	Highlights = {} :: { [Player]: Highlight },
}
_G.LondonEngine = London

local ROLE_COLORS: { [string]: Color3 } = {
	Murderer = Color3.fromRGB(235, 55, 55), Sheriff = Color3.fromRGB(55, 145, 255), Innocent = Color3.fromRGB(65, 215, 120),
}
local gunBox: SelectionBox? = nil
local nameTags: { [Player]: BillboardGui } = {}
local tracerLines: { [Player]: any } = {}
local savedFog: { Start: number, End: number, Color: Color3, AtmoDensity: number?, AtmoColor: Color3? }? = nil
local savedLight: { Brightness: number, ClockTime: number, GlobalShadows: boolean, Ambient: Color3 }? = nil

function London.Disc(key: string)
	if London.Conns[key] then London.Conns[key]:Disconnect(); London.Conns[key] = nil end
end
function London.GetHRP(plr: Player?): BasePart?
	local char = (plr or LocalPlayer).Character
	return char and (char:FindFirstChild("HumanoidRootPart") :: BasePart?)
end
function London.IsAlive(plr: Player): boolean
	if plr == LocalPlayer then return false end
	local hum = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
	return hum ~= nil and hum.Health > 0 and London.GetHRP(plr) ~= nil
end
function London.GetPredictedPos(part: BasePart, dt: number?): Vector3
	local step = math.clamp(dt or London.Config.SilentPredict or London.Config.AimLead or 0.08, 0, 0.25)
	local v = part.AssemblyLinearVelocity
	return part.Position + Vector3.new(math.clamp(v.X,-35,35), math.clamp(v.Y,-15,15), math.clamp(v.Z,-35,35)) * step
end
local function hasTool(plr: Player, kw: string): boolean
	local l = string.lower(kw)
	for _, c in ipairs({ plr:FindFirstChildOfClass("Backpack"), plr.Character }) do
		if c then for _, it in ipairs(c:GetChildren()) do
			if it:IsA("Tool") and string.find(string.lower(it.Name), l, 1, true) then return true end
		end end
	end
	return false
end
function London.DetectRoles(): { [string]: string }
	local r = {}
	for _, p in ipairs(Players:GetPlayers()) do
		r[p.Name] = hasTool(p, "knife") and "Murderer" or ((hasTool(p, "gun") or hasTool(p, "revolver")) and "Sheriff" or "Innocent")
	end
	return r
end
function London.GetMurderer(): Player?
	for _, p in ipairs(Players:GetPlayers()) do if hasTool(p, "knife") and London.IsAlive(p) then return p end end
	return nil
end
local function clearHL(p: Player) if London.Highlights[p] then London.Highlights[p]:Destroy(); London.Highlights[p] = nil end end
function London.RefreshESPStyle()
	for _, hl in pairs(London.Highlights) do if hl and hl.Parent then hl.FillTransparency = London.Config.ESPFillTrans; hl.OutlineTransparency = London.Config.ESPOutlineTrans end end
end
function London.CycleESPFill(): number
	local t = { 0.85, 0.65, 0.4, 0.15, 1.0 }
	for i, v in ipairs(t) do if math.abs(v - London.Config.ESPFillTrans) < 0.05 then London.Config.ESPFillTrans = t[(i % #t) + 1]; break end end
	London.RefreshESPStyle(); return London.Config.ESPFillTrans
end
function London.CycleTracerTarget(): string
	London.Config.TracerTarget = (London.Config.TracerTarget == "Murderer") and "All" or "Murderer"
	return London.Config.TracerTarget
end
function London.SetRoleESP(on: boolean)
	London.State.RoleESP = on; London.Disc("RoleESP")
	if not on then for p in pairs(London.Highlights) do clearHL(p) end return end
	local acc = 0
	London.Conns.RoleESP = RunService.Heartbeat:Connect(function(dt)
		acc += dt; if acc < 0.3 then return end; acc = 0
		local roles = London.DetectRoles()
		for _, p in ipairs(Players:GetPlayers()) do
			if p == LocalPlayer or not p.Character then clearHL(p); continue end
			local hl = London.Highlights[p]
			if not hl or hl.Adornee ~= p.Character then
				clearHL(p)
				hl = Instance.new("Highlight"); hl.Name = "LondonRoleESP"; hl.Adornee = p.Character
				hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop; hl.Parent = p.Character; London.Highlights[p] = hl
			end
			hl.FillTransparency = London.Config.ESPFillTrans; hl.OutlineTransparency = London.Config.ESPOutlineTrans
			local col = ROLE_COLORS[roles[p.Name] or "Innocent"]; hl.FillColor = col; hl.OutlineColor = col
		end
	end)
end
local function clearTag(p: Player) if nameTags[p] then nameTags[p]:Destroy(); nameTags[p] = nil end end
function London.SetNameESP(on: boolean)
	London.State.NameESP = on; London.Disc("NameESP")
	if not on then for p in pairs(nameTags) do clearTag(p) end return end
	local acc = 0
	London.Conns.NameESP = RunService.Heartbeat:Connect(function(dt)
		acc += dt; if acc < 0.15 then return end; acc = 0
		local myHrp, roles = London.GetHRP(), London.DetectRoles()
		for _, p in ipairs(Players:GetPlayers()) do
			local head = p ~= LocalPlayer and p.Character and (p.Character:FindFirstChild("Head") :: BasePart?)
			if not head then clearTag(p); continue end
			local bb = nameTags[p]
			if not bb or bb.Adornee ~= head then
				clearTag(p); bb = Instance.new("BillboardGui"); bb.Name = "LondonNameESP"; bb.Adornee = head
				bb.AlwaysOnTop = true; bb.Size = UDim2.fromOffset(140, 26); bb.StudsOffset = Vector3.new(0, 2.2, 0); bb.Parent = head
				local lbl = Instance.new("TextLabel"); lbl.Name = "Text"; lbl.Size = UDim2.fromScale(1, 1); lbl.BackgroundTransparency = 1
				lbl.Font = Enum.Font.GothamBold; lbl.TextSize = 12; lbl.TextStrokeTransparency = 0.35; lbl.Parent = bb; nameTags[p] = bb
			end
			local lbl = bb:FindFirstChild("Text") :: TextLabel?
			if lbl then
				local d = myHrp and math.floor((myHrp.Position - head.Position).Magnitude) or 0
				lbl.Text = string.format("%s [%dm]", p.Name, d); lbl.TextColor3 = ROLE_COLORS[roles[p.Name] or "Innocent"]
			end
		end
	end)
end
local function clearTracers() for p, l in pairs(tracerLines) do pcall(function() l:Remove() end); tracerLines[p] = nil end end
function London.SetTracers(on: boolean)
	London.State.Tracers = on; London.Disc("Tracers"); clearTracers()
	if not on or typeof(Drawing) ~= "table" then return end
	London.Conns.Tracers = RunService.RenderStepped:Connect(function()
		local cam = Workspace.CurrentCamera; if not cam then return end
		local roles = London.DetectRoles(); local orig = Vector2.new(cam.ViewportSize.X * 0.5, cam.ViewportSize.Y - 40)
		for _, p in ipairs(Players:GetPlayers()) do
			if p == LocalPlayer then continue end
			local role = roles[p.Name] or "Innocent"
			local hrp = ((London.Config.TracerTarget == "All") or role == "Murderer") and London.GetHRP(p) or nil
			local pos, vis = hrp and cam:WorldToViewportPoint(hrp.Position) or Vector3.zero, false
			if hrp then pos, vis = cam:WorldToViewportPoint(hrp.Position) end
			if not hrp or not vis then if tracerLines[p] then tracerLines[p].Visible = false end; continue end
			local l = tracerLines[p] or Drawing.new("Line"); l.Thickness = 1.6; l.Transparency = 0.85; l.From = orig
			l.To = Vector2.new(pos.X, pos.Y); l.Color = ROLE_COLORS[role]; l.Visible = true; tracerLines[p] = l
		end
	end)
end
local function getGunDropParts(): { BasePart }
	local out = {}
	for _, o in ipairs(Workspace:GetDescendants()) do
		if string.find(string.lower(o.Name), "gundrop", 1, true) then
			if o:IsA("BasePart") then table.insert(out, o)
			elseif o:IsA("Model") then for _, p in ipairs(o:GetDescendants()) do if p:IsA("BasePart") then table.insert(out, p) end end end
		end
	end
	return out
end
function London.FindGunDrop(): BasePart? return getGunDropParts()[1] end
function London.SetGunESP(on: boolean)
	London.State.GunESP = on; London.Disc("GunESP"); if gunBox then gunBox:Destroy(); gunBox = nil end; if not on then return end
	London.Conns.GunESP = RunService.RenderStepped:Connect(function()
		local g = London.FindGunDrop(); if not g then if gunBox then gunBox:Destroy(); gunBox = nil end; return end
		if not gunBox or gunBox.Adornee ~= g then
			if gunBox then gunBox:Destroy() end
			gunBox = Instance.new("SelectionBox"); gunBox.Name = "LondonGunESP"; gunBox.Adornee = g
			gunBox.Color3 = Color3.fromRGB(255, 215, 0); gunBox.LineThickness = 0.08; gunBox.Parent = g
		end
	end)
end
local function hasGun(): boolean return hasTool(LocalPlayer, "gun") or hasTool(LocalPlayer, "revolver") end
function London.GrabGunDrop(): boolean
	local parts, hrp = getGunDropParts(), London.GetHRP()
	if #parts == 0 or not hrp or hasGun() then return false end
	if firetouchinterest then
		for _, p in ipairs(parts) do pcall(function() firetouchinterest(hrp, p, 0); task.wait(0.02); firetouchinterest(hrp, p, 1) end) end
		if hasGun() then return true end
	end
	local prev, dl = hrp.CFrame, os.clock() + 0.55
	while os.clock() < dl and parts[1].Parent do hrp.CFrame = parts[1].CFrame + Vector3.new(0, 1.2, 0); if hasGun() then return true end; task.wait(0.05) end
	if hrp.Parent and not hasGun() then hrp.CFrame = prev end; return hasGun()
end
function London.SetAutoGrab(on: boolean)
	London.State.AutoGrab = on; London.Disc("AutoGrab"); if not on then return end
	local busy, cd = false, 0
	London.Conns.AutoGrab = RunService.Heartbeat:Connect(function()
		if busy or not London.State.AutoGrab or os.clock() < cd or hasGun() or #getGunDropParts() == 0 then return end
		busy = true; task.spawn(function() local ok = pcall(London.GrabGunDrop); cd = os.clock() + (ok and 0.5 or 2.0); busy = false end)
	end)
end
function London.SetFullbright(on: boolean)
	London.State.Fullbright = on
	if on then
		savedLight = savedLight or { Brightness = Lighting.Brightness, ClockTime = Lighting.ClockTime, GlobalShadows = Lighting.GlobalShadows, Ambient = Lighting.Ambient }
		Lighting.Brightness = 2; Lighting.ClockTime = 14; Lighting.GlobalShadows = false; Lighting.Ambient = Color3.fromRGB(190, 190, 190)
	elseif savedLight then
		Lighting.Brightness, Lighting.ClockTime, Lighting.GlobalShadows, Lighting.Ambient = savedLight.Brightness, savedLight.ClockTime, savedLight.GlobalShadows, savedLight.Ambient
	end
end
function London.SetFog(on: boolean)
	London.State.Fog = on; local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	if on then
		savedFog = savedFog or { Start = Lighting.FogStart, End = Lighting.FogEnd, Color = Lighting.FogColor, AtmoDensity = atmo and atmo.Density or nil, AtmoColor = atmo and atmo.Color or nil }
		Lighting.FogStart, Lighting.FogEnd, Lighting.FogColor = London.Config.FogStart, London.Config.FogEnd, London.Config.FogColor
		if atmo then atmo.Density = London.Config.AtmosphereDensity; atmo.Color = London.Config.FogColor end
	elseif savedFog then
		Lighting.FogStart, Lighting.FogEnd, Lighting.FogColor = savedFog.Start, savedFog.End, savedFog.Color
		if atmo then if savedFog.AtmoDensity then atmo.Density = savedFog.AtmoDensity end; if savedFog.AtmoColor then atmo.Color = savedFog.AtmoColor end end
	end
end
function London.SetChamsPulse(on: boolean)
	London.State.ChamsPulse = on; London.Disc("ChamsPulse"); if not on then London.RefreshESPStyle() return end
	London.Conns.ChamsPulse = RunService.RenderStepped:Connect(function()
		local fill = 0.35 + ((math.sin(os.clock() * 4) + 1) * 0.5) * 0.45
		for _, hl in pairs(London.Highlights) do if hl and hl.Parent then hl.FillTransparency = fill end end
	end)
end
function London.SetCoinFarm(on: boolean)
	London.State.CoinFarm = on; if not on then return end
	task.spawn(function()
		while London.State.CoinFarm do
			local hrp = London.GetHRP()
			if hrp then
				local best, bd = nil, London.Config.CoinRadius
				for _, d in ipairs(Workspace:GetDescendants()) do
					if d:IsA("BasePart") and (d.Name == "Coin_Server" or d.Name == "Coin") then
						local dist = (hrp.Position - d.Position).Magnitude; if dist < bd then bd, best = dist, d end
					end
				end
				if best then
					if firetouchinterest then pcall(function() firetouchinterest(hrp, best, 0); task.wait(0.05); firetouchinterest(hrp, best, 1) end)
					else hrp.CFrame = best.CFrame + Vector3.new(0, 1.5, 0) end
				end
			end
			task.wait(London.Config.CoinDelay)
		end
	end)
end
Players.PlayerRemoving:Connect(function(p) clearHL(p); clearTag(p); if tracerLines[p] then pcall(function() tracerLines[p]:Remove() end); tracerLines[p] = nil end)
--!strict
-- London 2/4: Combat, KITI Visuals, Audio, Fly, ServerHop
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")
local VirtualUser = game:GetService("VirtualUser")
local Workspace = game:GetService("Workspace")
local LocalPlayer, London = Players.LocalPlayer, _G.LondonEngine

local flyVel: LinearVelocity?; local flyAlign: AlignOrientation?; local flyAtt: Attachment?; local flyConn: RBXScriptConnection?
local predictPart: Part?; local hatPart: Part?; local selfAura: Highlight?; local savedLegSize: Vector3?

local function equippedGun(): Tool?
	local c = LocalPlayer.Character; if not c then return nil end
	for _, it in ipairs(c:GetChildren()) do
		if it:IsA("Tool") and (string.find(string.lower(it.Name), "gun", 1, true) or string.find(string.lower(it.Name), "revolver", 1, true)) then return it end
	end
end
local function predMurderer(): Vector3?
	local t = London.GetMurderer(); local hrp = t and London.GetHRP(t)
	return hrp and London.GetPredictedPos(hrp, math.clamp(London.Config.AimLead or 0.08, 0, 0.16)) or nil
end
local function clearPred() if predictPart then predictPart:Destroy(); predictPart = nil end end
function London.SetPredictMarker(on: boolean)
	London.State.PredictMarker = on; London.Disc("PredictMarker"); if not on then clearPred() return end
	London.Conns.PredictMarker = RunService.RenderStepped:Connect(function()
		local pos = predMurderer(); if not pos then clearPred() return end
		if not predictPart or predictPart.Parent ~= Workspace then
			predictPart = Instance.new("Part"); predictPart.Name = "LondonPredictMarker"; predictPart.Shape = Enum.PartType.Ball
			predictPart.Size = Vector3.new(0.65, 0.65, 0.65); predictPart.Material = Enum.Material.Neon; predictPart.Color = Color3.fromRGB(255, 65, 65)
			predictPart.Transparency = 0.25; predictPart.Anchored = true; predictPart.CanCollide = false; predictPart.Parent = Workspace
		end
		predictPart.Position = pos
	end)
end
function London.SetSnapReturn(on: boolean) London.Config.SnapReturn = on; London.State.SnapReturn = on end
function London.SetAimAssist(on: boolean)
	London.State.AimAssist = on; London.Disc("AimAssist"); if not on then return end
	London.Conns.AimAssist = RunService.RenderStepped:Connect(function()
		local cam, pos = Workspace.CurrentCamera, predMurderer()
		if cam and pos then cam.CFrame = cam.CFrame:Lerp(CFrame.lookAt(cam.CFrame.Position, pos), math.clamp(London.Config.AimSmoothness or 0.14, 0.04, 0.35)) end
	end)
end
function London.SetSnapOnShot(on: boolean)
	London.State.SnapOnShot = on; London.Disc("SnapOnShot"); if not on then return end
	local last, busy = 0, false
	London.Conns.SnapOnShot = RunService.Heartbeat:Connect(function()
		if busy then return end; local now = os.clock(); if now - last < math.max(London.Config.ShootCooldown or 0.45, 0.45) then return end
		local gun, cam, myHrp, t = equippedGun(), Workspace.CurrentCamera, London.GetHRP(), London.GetMurderer()
		local tHrp = t and London.GetHRP(t); if not (gun and cam and myHrp and tHrp) then return end
		if (myHrp.Position - tHrp.Position).Magnitude > (London.Config.ShootRange or 200) then return end
		local sp, vis = cam:WorldToViewportPoint(tHrp.Position)
		if not vis or (Vector2.new(sp.X, sp.Y) - Vector2.new(cam.ViewportSize.X * 0.5, cam.ViewportSize.Y * 0.5)).Magnitude < 35 then return end
		busy, last = true, now; local old = cam.CFrame; cam.CFrame = CFrame.lookAt(cam.CFrame.Position, predMurderer() or tHrp.Position)
		pcall(function() gun:Activate() end)
		task.delay(London.Config.SnapWindow or 0.05, function()
			if London.Config.SnapReturn and London.State.SnapOnShot and Workspace.CurrentCamera then Workspace.CurrentCamera.CFrame = old end; busy = false
		end)
	end)
end
local function canSee(orig: Vector3, pos: Vector3, char: Model?): boolean
	local p = RaycastParams.new(); p.FilterType = Enum.RaycastFilterType.Exclude
	local ign = {}; if LocalPlayer.Character then table.insert(ign, LocalPlayer.Character) end; if char then table.insert(ign, char) end
	p.FilterDescendantsInstances = ign; return Workspace:Raycast(orig, pos - orig, p) == nil
end
function London.SetAutoShoot(on: boolean)
	London.State.AutoShoot = on; London.Disc("AutoShoot"); if not on then return end
	local last, busy = 0, false
	London.Conns.AutoShoot = RunService.Heartbeat:Connect(function()
		if busy or not London.State.AutoShoot then return end; local now = os.clock(); if now - last < math.max(London.Config.ShootCooldown or 0.35, 0.35) then return end
		local gun, cam, myHrp, t = equippedGun(), Workspace.CurrentCamera, London.GetHRP(), London.GetMurderer()
		local tHrp = t and London.GetHRP(t); if not (gun and cam and myHrp and tHrp) then return end
		if (myHrp.Position - tHrp.Position).Magnitude > (London.Config.ShootRange or 200) then return end
		if not canSee(cam.CFrame.Position, tHrp.Position, t and t.Character or nil) then return end
		busy, last = true, now
		task.spawn(function()
			local ok = pcall(function() gun:Activate() end)
			if not ok then local rem = gun:FindFirstChildWhichIsA("RemoteEvent", true); if rem then pcall(function() rem:FireServer(predMurderer() or tHrp.Position) end) end end
			task.wait(0.12); busy = false
		end)
	end)
end
function London.SetKnifeAura(on: boolean)
	London.State.KnifeAura = on; London.Disc("KnifeAura"); if not on then return end
	London.Conns.KnifeAura = RunService.Heartbeat:Connect(function()
		if os.clock() - (London.State.LastSwing or 0) < 0.15 then return end
		local char, hrp = LocalPlayer.Character, London.GetHRP(); local knife = char and (char:FindFirstChild("Knife") :: Tool?)
		if not (char and hrp and knife) then return end
		for _, p in ipairs(Players:GetPlayers()) do
			if London.IsAlive(p) then local tHrp = London.GetHRP(p)
				if tHrp and (hrp.Position - tHrp.Position).Magnitude <= (London.Config.KillAuraRange or 12) then
					London.State.LastSwing = os.clock(); pcall(function() knife:Activate() end); break
				end
			end
		end
	end)
end
function London.SetKorblox(on: boolean)
	London.State.Korblox = on; local leg = LocalPlayer.Character and (LocalPlayer.Character:FindFirstChild("Right Leg") :: BasePart?); if not leg then return end
	local mesh = leg:FindFirstChildOfClass("SpecialMesh")
	if on then savedLegSize = savedLegSize or leg.Size; leg.Transparency = 1; if mesh then mesh.Scale = Vector3.new(0.001, 0.001, 0.001) end
	else leg.Transparency = 0; if mesh then mesh.Scale = Vector3.one elseif savedLegSize then leg.Size = savedLegSize end end
end
function London.SetChinaHat(on: boolean)
	London.State.ChinaHat = on; London.Disc("ChinaHat"); if not on then if hatPart then hatPart:Destroy(); hatPart = nil end; return end
	London.Conns.ChinaHat = RunService.RenderStepped:Connect(function()
		local head = LocalPlayer.Character and (LocalPlayer.Character:FindFirstChild("Head") :: BasePart?)
		if not head then if hatPart then hatPart:Destroy(); hatPart = nil end; return end
		if not hatPart then
			hatPart = Instance.new("Part"); hatPart.Name = "London_ChinaHat"; hatPart.Anchored = true; hatPart.CanCollide = false; hatPart.Massless = true
			hatPart.Material = Enum.Material.Neon; hatPart.Transparency = 0.25; hatPart.Size = Vector3.new(0.1, 0.1, 0.1)
			local m = Instance.new("SpecialMesh"); m.MeshType = Enum.MeshType.FileMesh; m.MeshId = "rbxassetid://1033714"; m.Scale = Vector3.new(1.35, 0.45, 1.35); m.Parent = hatPart
			hatPart.Parent = Workspace
		end
		hatPart.Color = London.Config.AuraColor; hatPart.CFrame = head.CFrame * CFrame.new(0, London.Config.ChinaHatOffset or 0.65, 0)
	end)
end
function London.SetSelfAura(on: boolean)
	London.State.SelfAura = on; London.Disc("SelfAura"); if not on then if selfAura then selfAura:Destroy(); selfAura = nil end; return end
	London.Conns.SelfAura = RunService.RenderStepped:Connect(function()
		local char = LocalPlayer.Character; if not char then if selfAura then selfAura:Destroy(); selfAura = nil end; return end
		if not selfAura or selfAura.Adornee ~= char then
			if selfAura then selfAura:Destroy() end
			selfAura = Instance.new("Highlight"); selfAura.Name = "LondonSelfAura"; selfAura.Adornee = char; selfAura.FillTransparency = 0.75; selfAura.OutlineTransparency = 0.1; selfAura.Parent = char
		end
		selfAura.FillColor, selfAura.OutlineColor = London.Config.AuraColor, London.Config.AuraColor
	end)
end
function London.ApplyAudioMute()
	local char = LocalPlayer.Character; if not char then return end
	for _, s in ipairs(char:GetDescendants()) do
		if s:IsA("Sound") then local n = string.lower(s.Name)
			if (London.State.MuteReload and string.find(n, "reload", 1, true))
				or (London.State.MuteKill and (string.find(n, "kill", 1, true) or string.find(n, "stab", 1, true)))
				or (London.State.MuteShot and (string.find(n, "shot", 1, true) or string.find(n, "fire", 1, true))) then s.Volume = 0 end
		end
	end
end
function London.SetMuteReload(on: boolean) London.State.MuteReload = on; London.ApplyAudioMute() end
function London.SetMuteKill(on: boolean) London.State.MuteKill = on; London.ApplyAudioMute() end
function London.SetMuteShot(on: boolean) London.State.MuteShot = on; London.ApplyAudioMute() end
function London.SetNoClip(on: boolean)
	London.State.NoClip = on; London.Disc("NoClip"); if not on then return end
	London.Conns.NoClip = RunService.Stepped:Connect(function()
		local c = LocalPlayer.Character; if c then for _, p in ipairs(c:GetDescendants()) do if p:IsA("BasePart") then p.CanCollide = false end end end
	end)
end
local function clearFly()
	London.Disc("Fly"); if flyConn then flyConn:Disconnect(); flyConn = nil end
	if flyVel then flyVel:Destroy(); flyVel = nil end; if flyAlign then flyAlign:Destroy(); flyAlign = nil end; if flyAtt then flyAtt:Destroy(); flyAtt = nil end
end
function London.SetFly(on: boolean)
	London.State.Fly = on; clearFly()
	local char, hrp = LocalPlayer.Character, London.GetHRP(); local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not on then if hum then hum.PlatformStand = false end; return end
	if not (hrp and hum) then return end; hum.PlatformStand = true
	flyAtt = Instance.new("Attachment"); flyAtt.Name = "LondonFlyAtt"; flyAtt.Parent = hrp
	flyVel = Instance.new("LinearVelocity"); flyVel.Attachment0 = flyAtt; flyVel.MaxForce = math.huge; flyVel.VectorVelocity = Vector3.zero; flyVel.Parent = hrp
	flyAlign = Instance.new("AlignOrientation"); flyAlign.Attachment0 = flyAtt; flyAlign.Mode = Enum.OrientationAlignmentMode.OneAttachment; flyAlign.MaxTorque = math.huge; flyAlign.Responsiveness = 25; flyAlign.Parent = hrp
	flyConn = RunService.RenderStepped:Connect(function()
		local cam = Workspace.CurrentCamera; if not (cam and flyVel and flyAlign and hrp.Parent) then return end
		local m = hum.MoveDirection; local fl = Vector3.new(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z); if fl.Magnitude > 0.001 then fl = fl.Unit end
		local dir = m.Magnitude >= 0.05 and (cam.CFrame.LookVector * m.Z + cam.CFrame.RightVector * m.X) or Vector3.zero
		if dir.Magnitude > 0.001 then dir = dir.Unit end
		flyVel.VectorVelocity = dir * (London.Config.FlySpeed or 42); flyAlign.CFrame = CFrame.lookAt(hrp.Position, hrp.Position + fl)
	end)
end
function London.SetAntiAFK(on: boolean)
	London.State.AntiAFK = on; London.Disc("AntiAFK"); if not on then return end
	London.Conns.AntiAFK = LocalPlayer.Idled:Connect(function() VirtualUser:CaptureController(); VirtualUser:ClickButton2(Vector2.zero) end)
end
function London.ServerHop()
	local cur = ""
	for _ = 1, 5 do
		local ok, raw = pcall(function() return game:HttpGet(string.format("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100%s", game.PlaceId, cur ~= "" and ("&cursor=" .. cur) or "")) end)
		if not ok then break end; local d = HttpService:JSONDecode(raw)
		for _, s in ipairs(d.data or {}) do if s.playing < s.maxPlayers and s.id ~= game.JobId then TeleportService:TeleportToPlaceInstance(game.PlaceId, s.id, LocalPlayer); return end end
		cur = d.nextPageCursor or ""; if cur == "" then break end
	end
end
London.Disc("CharAdded")
London.Conns.CharAdded = LocalPlayer.CharacterAdded:Connect(function()
	task.wait(0.25); if London.State.Korblox then London.SetKorblox(true) end; London.ApplyAudioMute(); if London.State.Fly then London.SetFly(true) end
end)
-- London 3/4: Logo ART_BIG
local ART_BIG = {w = 84, h = 54,
	{2,38,16,0,5,15,6},{2,61,1,0,6},{3,30,25,0,6,20,16,24,7},{3,61,1,0,11},
	{4,28,28,0,6,12,27,21,30,24,29,27,8},{4,60,3,0,8,1,19,2,7},{5,26,39,0,18,2,44,5,54,15,71,23,71,25,77,26,63,28,16,29,8,33,8,35,27,36,13,38,5},{6,26,41,0,14,2,57,3,70,7,99,23,99,24,87,26,31,28,10,32,9,34,24,35,43,37,14,40,5},
	{7,28,52,0,13,2,42,4,47,6,90,7,99,19,98,20,96,22,36,23,22,26,9,29,10,31,19,32,37,33,67,34,35,36,15,51,5},{8,27,28,0,6,3,17,4,35,5,40,6,25,7,40,8,81,9,99,20,93,22,28,27,7},{8,55,27,0,7,3,27,4,42,6,93,8,57,11,36,16,24,22,42,26,6},{9,29,42,0,7,2,13,4,44,5,30,6,54,7,96,15,86,17,91,19,26,21,14,23,13,27,30,29,50,32,97,33,82,34,55,36,29,41,5},
	{9,74,9,0,5,2,17,4,57,5,57,7,17,8,7},{10,29,27,0,5,3,18,4,44,6,64,7,96,8,98,13,81,16,80,17,67,18,28,19,19,21,12,26,14},{10,56,27,0,15,3,28,4,46,5,74,6,43,7,23,8,15,21,14,22,51,23,78,24,73,26,7},{11,30,21,0,7,2,17,4,71,6,99,13,68,14,56,15,57,16,42,17,15,20,6},
	{11,57,9,0,7,3,25,4,48,5,25,6,14,8,5},{11,69,14,0,7,4,32,7,24,8,29,10,91,11,74,12,26,13,8},{12,30,19,0,7,2,20,4,85,6,99,11,63,13,34,14,32,15,51,17,10,18,7},{12,58,7,0,6,2,16,3,31,4,16,6,5},
	{12,71,12,0,6,1,17,2,42,5,39,6,57,7,86,8,85,10,13,11,6},{13,30,18,0,8,2,27,3,72,4,93,5,97,6,97,9,69,11,34,12,25,13,27,15,48,16,14,17,8},{13,60,3,0,9,1,21,2,9},{13,70,12,0,6,2,16,3,45,6,66,7,89,8,89,10,19,11,10},
	{14,29,19,0,6,2,17,3,40,4,87,6,98,8,84,11,31,12,24,14,31,15,54,16,37,17,9,18,6},{14,60,3,0,5,1,13,2,6},{14,69,13,0,7,2,15,3,33,4,62,6,78,7,96,8,90,10,21,12,6},{15,29,18,0,7,2,22,4,96,5,98,7,90,11,25,13,26,15,57,16,21,17,8},
	{15,61,1,0,8},{15,67,14,0,6,3,18,4,34,5,64,8,99,9,82,10,42,11,20,13,7},{16,28,19,0,5,2,16,3,31,4,77,5,99,7,96,8,85,11,30,13,24,14,32,15,55,16,47,17,12,18,7},{16,61,1,0,5},
	{16,66,14,0,7,3,24,5,69,7,98,8,95,10,35,11,21,13,8},{17,28,19,0,6,2,20,3,45,4,92,5,99,7,93,11,26,13,28,15,65,17,9,18,5},{17,64,15,0,6,3,19,4,31,6,83,7,96,8,96,11,28,14,8},{18,28,18,0,7,2,25,4,98,6,98,7,90,10,32,11,26,13,35,14,56,15,61,16,19,17,8},
	{18,62,16,0,5,4,26,7,93,8,96,9,81,11,33,15,7},{19,27,19,0,5,2,17,3,33,4,80,5,99,7,96,11,29,13,30,14,44,15,69,16,47,17,11,18,7},{19,61,16,0,8,3,22,6,91,7,93,10,33,15,6},{20,26,20,0,5,3,19,4,47,5,93,6,98,8,94,11,35,12,28,14,37,16,71,17,32,18,10,19,5},
	{20,59,17,0,6,3,21,6,86,7,86,10,31,16,5},{21,25,20,0,7,3,13,4,24,6,98,8,99,9,85,11,40,12,31,14,32,15,46,16,71,17,62,18,19,19,10},{21,58,16,0,7,2,22,4,68,5,81,6,73,8,33,9,24,15,5},{22,23,22,0,9,3,5,5,15,6,34,7,80,8,99,9,98,11,56,13,33,14,29,16,40,18,80,20,13,21,8},
	{22,56,16,0,5,2,27,4,68,5,70,8,20,15,5},{23,21,3,0,11,2,8},{23,26,19,0,5,2,17,3,47,4,92,5,94,7,42,10,30,12,35,14,75,15,77,16,31,17,12,18,7},{23,54,15,0,6,3,54,4,61,8,10,14,7},
	{24,19,3,0,10,1,19,2,14},{24,26,19,0,6,2,20,3,63,4,89,5,53,6,30,9,28,12,42,14,86,15,63,16,21,18,6},{24,52,14,0,11,3,48,4,44,7,7,13,6},{25,17,4,0,6,1,24,2,24,3,9},
	{25,26,19,0,7,1,11,2,28,3,73,5,23,7,22,11,38,12,53,13,79,14,89,15,46,16,17,18,7},{25,49,7,0,10,3,36,4,33,6,11},{25,59,2,0,6,1,5},{26,16,3,0,21,1,36,2,21},
	{26,26,27,0,7,1,11,2,43,3,62,4,26,5,18,7,19,10,35,11,47,13,92,14,82,15,33,17,10,19,7,23,29,26,7},{27,14,4,0,9,1,37,2,42,3,14},{27,26,23,0,8,1,16,2,57,3,45,4,18,6,15,9,32,10,40,12,86,13,99,15,29,16,18,17,14,20,22,22,13},{28,13,4,0,20,1,54,2,42,3,7},
	{28,25,21,0,6,1,9,2,27,3,62,4,31,5,18,8,21,11,51,13,97,14,94,15,51,16,26,20,9},{29,10,5,0,6,1,7,3,65,4,39},{29,25,19,0,7,1,11,2,44,3,58,4,24,6,17,8,27,10,47,13,99,14,83,15,40,16,19,18,7},{29,66,3,0,6,2,6},
	{30,8,8,0,6,2,14,4,73,6,6,7,6},{30,24,20,0,5,2,19,3,63,5,28,8,29,10,37,11,51,13,96,14,99,16,26,19,6},{30,63,6,0,5,3,11,4,21,5,12},{31,7,8,0,7,2,22,4,80,6,10,7,8},
	{31,23,20,0,7,2,13,4,59,5,38,6,33,10,35,13,89,14,99,15,95,16,49,17,21,19,7},{31,61,8,0,5,4,17,5,46,6,44,7,6},{32,6,10,0,9,2,29,3,64,4,88,6,18,9,5},{32,18,25,0,5,5,9,9,47,12,30,14,31,16,55,18,95,19,99,20,83,21,36,22,17,24,6},
	{32,59,10,0,5,4,18,5,29,6,63,7,76,8,25,9,8},{33,5,19,0,9,2,32,3,69,4,94,6,35,8,13,14,9,16,20,18,43},{33,24,19,0,47,2,61,5,28,7,30,9,47,12,98,13,99,15,26,18,5},{33,57,12,0,5,5,24,6,43,7,78,8,88,10,16,11,7},
	{34,4,20,0,8,2,30,3,69,4,96,5,87,6,56,7,36,9,21,12,21,16,55,17,58,19,38},{34,24,19,0,24,1,37,2,72,3,47,4,35,6,33,9,55,11,92,12,99,13,93,14,49,15,22,18,6},{34,55,14,0,5,5,22,6,35,8,91,9,94,11,32,12,11,13,5},{35,3,21,0,6,2,24,4,95,5,96,8,46,11,44,14,70,15,69,18,22,19,11,20,11},
	{35,24,20,0,18,1,57,2,72,3,43,6,39,9,64,11,97,12,99,13,81,14,37,15,21,19,6},{35,52,16,0,5,6,21,7,31,9,83,10,98,11,98,12,61,15,8},{36,3,33,0,9,1,18,2,48,3,91,4,97,6,92,8,72,12,83,13,72,15,27,17,6,20,14,21,29,22,74,24,44,26,41,29,61,32,98},{36,36,32,0,98,2,32,3,20,8,8,19,17,21,29,22,47,24,96,26,95,27,74,28,38,29,37,30,11,31,7},
	{37,2,33,0,5,2,26,3,72,4,97,10,96,11,84,14,19,16,8,21,15,23,81,24,56,26,46,29,59,32,94},{37,35,32,0,99,1,94,2,57,3,32,5,20,8,16,19,24,20,30,21,45,23,92,24,99,27,86,28,39,29,39,31,7},{38,2,33,0,5,2,27,3,70,4,97,8,94,11,33,12,19,17,5,19,8,21,22,22,68,23,79,24,53,26,51,29,67,32,96},{38,35,32,0,99,1,86,2,56,3,42,6,30,18,47,19,54,21,91,22,99,25,85,26,88,28,26,29,42,30,14,31,7},
	{39,2,15,0,7,3,50,7,88,9,40,10,27,14,6},{39,20,47,0,6,2,15,3,39,4,86,6,54,7,54,15,99,18,80,20,77,35,97,40,83,41,77,42,29,43,37,44,35,45,9,46,6},{40,1,15,0,6,5,24,7,42,8,61,9,37,10,24,14,6},{40,20,47,0,8,2,24,3,65,4,90,5,66,6,59,15,97,30,99,38,82,40,84,42,26,43,46,45,8,46,5},
	{41,4,10,0,6,4,24,5,41,7,15,9,7},{41,19,47,0,7,2,19,3,43,4,91,6,66,7,64,11,85,16,99,27,99,34,87,40,85,41,81,42,39,44,47,45,14,46,9},{42,5,8,0,5,3,15,4,30,5,15,7,6},{42,18,24,0,6,2,17,3,32,4,78,5,95,6,76,7,70,10,77,12,63,23,62},
	{42,42,24,0,63,6,87,11,83,17,93,19,44,20,57,21,40,22,12,23,8},{43,7,4,0,5,2,21,3,10},{43,17,49,0,6,3,27,5,98,6,85,9,76,12,21,14,18,29,27,31,44,34,81,42,97,44,60,45,66,46,29,47,13,48,7},{44,8,2,0,5,1,13},
	{44,16,50,0,5,3,24,5,96,7,92,8,81,10,29,11,13,12,12,18,21,32,23,34,38,37,87,41,98,43,98,45,77,46,63,47,23,49,7},{45,9,1,0,7},{45,15,51,0,5,3,24,5,97,6,99,7,89,9,31,10,13,11,11,20,20,31,18,35,41,39,94,44,98,46,87,48,21,50,6},{46,15,51,0,8,2,26,4,98,5,91,7,37,8,18,9,17,18,42,30,35,34,53,39,97,41,99,45,96,46,87,47,46,48,20,50,6},
	{47,14,52,0,8,1,11,2,31,3,73,4,92,6,53,7,44,29,15,33,18,37,32,43,97,45,99,47,84,48,42,49,19,51,6},{48,14,14,0,12,2,81,3,80,5,47,13,7},{48,49,17,0,7,4,17,6,30,7,40,10,91,11,99,12,84,13,38,14,18,16,6},{49,13,10,0,17,1,49,2,62,5,20,9,5},
	{49,50,15,0,6,4,15,8,34,9,46,10,70,11,74,12,31,14,9},{50,12,9,0,10,2,24,4,8,8,5},{50,53,12,0,6,8,32,11,7},{51,15,2,0,5,1,6},
	{51,55,10,0,6,6,16,9,5},{52,57,7,0,5,6,6},
}
local LOW, HIGH = Color3.fromRGB(100, 150, 255), Color3.fromRGB(184, 214, 255)
shared.HubDrawLogo = function(button, k)
	local holder = Instance.new("Frame"); holder.AnchorPoint = Vector2.new(0.5, 0.5); holder.Position = UDim2.fromScale(0.5, 0.5)
	holder.Size = UDim2.fromOffset(ART_BIG.w, ART_BIG.h); holder.BackgroundTransparency = 1; holder.Parent = button
	local sc = Instance.new("UIScale"); sc.Scale = k; sc.Parent = holder
	for _, s in ipairs(ART_BIG) do
		local n, colors, alphas = s[3], {}, {}
		local function add(t, v) table.insert(colors, ColorSequenceKeypoint.new(t, LOW:Lerp(HIGH, v / 99))); table.insert(alphas, NumberSequenceKeypoint.new(t, 1 - v / 99)) end
		add(0, s[5]); for i = 4, #s, 2 do add((s[i] + 0.5) / n, s[i + 1]) end; add(1, s[#s])
		local line = Instance.new("Frame"); line.Position = UDim2.fromOffset(s[2], s[1]); line.Size = UDim2.fromOffset(n, 1)
		line.BackgroundColor3 = Color3.new(1, 1, 1); line.BorderSizePixel = 0; line.Parent = holder
		local grad = Instance.new("UIGradient"); grad.Color = ColorSequence.new(colors); grad.Transparency = NumberSequence.new(alphas); grad.Parent = line
	end
end
-- London 4/4: GUI
local Players, TeleportService, TweenService, UserInputService = game:GetService("Players"), game:GetService("TeleportService"), game:GetService("TweenService"), game:GetService("UserInputService")
local LocalPlayer = Players.LocalPlayer; local playerGui = LocalPlayer:WaitForChild("PlayerGui"); local London = _G.LondonEngine
local C = { bg = Color3.fromRGB(16,17,21), card = Color3.fromRGB(22,23,29), line = Color3.fromRGB(34,36,45), text = Color3.fromRGB(170,174,186), dim = Color3.fromRGB(92,96,110), white = Color3.fromRGB(236,239,250), accent = Color3.fromRGB(122,162,247) }
local AURA_COLORS = { Color3.fromRGB(0,255,140), Color3.fromRGB(220,40,60), Color3.fromRGB(122,162,247), Color3.fromRGB(255,215,0) }
local function callE(n, ...) local f = London and London[n]; if type(f) == "function" then return f(...) end end
local ACTIONS = {
	["Aim Assist"] = { kind = "toggle", callback = function(on) callE("SetAimAssist", on) end },
	["Trigger Bot"] = { kind = "toggle", callback = function(on) callE("SetAutoShoot", on) end },
	["Attack Aura"] = { kind = "toggle", callback = function(on) callE("SetKnifeAura", on) end },
	["Knife Aura"] = { kind = "toggle", callback = function(on) callE("SetKnifeAura", on) end },
	["Auto Swap"] = { kind = "toggle", callback = function(on) callE("SetSnapOnShot", on) end },
	["Item Release"] = { kind = "toggle", callback = function(on) callE("SetSnapReturn", on) end },
	["Speed"] = { kind = "toggle", callback = function(on) callE("SetNoClip", on) end },
	["High Jump"] = { kind = "toggle", callback = function(on) callE("SetFly", on) end },
	["ESP"] = { kind = "toggle", callback = function(on) callE("SetRoleESP", on) end },
	["Tracers"] = { kind = "toggle", callback = function(on) callE("SetTracers", on) end },
	["Name Tags"] = { kind = "toggle", callback = function(on) callE("SetNameESP", on) end },
	["Full Bright"] = { kind = "toggle", callback = function(on) callE("SetFullbright", on) end },
	["Custom Sky"] = { kind = "toggle", callback = function(on) callE("SetFog", on) end },
	["Self Aura"] = { kind = "toggle", callback = function(on) callE("SetSelfAura", on) end },
	["China Hat"] = { kind = "toggle", callback = function(on) callE("SetChinaHat", on) end },
	["Korblox"] = { kind = "toggle", callback = function(on) callE("SetKorblox", on) end },
	["Auto Tool"] = { kind = "toggle", callback = function(on) callE("SetAutoGrab", on) end },
	["Anti AFK"] = { kind = "toggle", callback = function(on) callE("SetAntiAFK", on) end },
	["Mute Reload"] = { kind = "toggle", callback = function(on) callE("SetMuteReload", on) end },
	["Mute Kill"] = { kind = "toggle", callback = function(on) callE("SetMuteKill", on) end },
	["Mute Shot"] = { kind = "toggle", callback = function(on) callE("SetMuteShot", on) end },
	["Grab Gun"] = { kind = "action", label = "Run", callback = function() callE("GrabGunDrop") end },
	["Rejoin"] = { kind = "action", label = "Run", callback = function() TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LocalPlayer) end },
	["Server Hop"] = { kind = "action", label = "Run", callback = function() callE("ServerHop") end },
}
local TABS = {
	{ name = "Combat", icon = "×", y = 76, left = { { "Fighting", "Aim Assist", "Trigger Bot", "Attack Aura", "Knife Aura" }, { "Base", "Auto Swap", "Item Release", "Grab Gun" } }, right = { { "Markers", "Predict Marker" } } },
	{ name = "Movement", icon = "+", y = 108, left = { { "Movement", "Speed", "High Jump" } }, right = {} },
	{ name = "Visuals", icon = "◉", y = 140, left = { { "Render", "ESP", "Tracers", "Name Tags" } }, right = { { "World", "Full Bright", "Custom Sky", "Self Aura", "China Hat", "Korblox" } } },
	{ name = "Player", icon = "●", y = 172, left = { { "Player", "Auto Tool", "Anti AFK" } }, right = { { "Audio", "Mute Reload", "Mute Kill", "Mute Shot" } } },
	{ name = "Misc", icon = "≡", y = 204, left = { { "Session", "Rejoin", "Server Hop" } }, right = {} },
}
local function new(cls, props, p) local o = Instance.new(cls); for k, v in pairs(props) do o[k] = v end; o.Parent = p; return o end
local function corner(o, r) new("UICorner", { CornerRadius = UDim.new(0, r) }, o) end
local function stroke(o, col) return new("UIStroke", { Color = col, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, o) end
local function frame(p, x, y, w, h, col) return new("Frame", { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundColor3 = col or C.bg, BackgroundTransparency = col and 0 or 1, BorderSizePixel = 0 }, p) end
local function text(cls, p, s, x, y, w, h, sz, col, ctr)
	local o = new(cls, { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundColor3 = C.card, BackgroundTransparency = 1, BorderSizePixel = 0, Font = Enum.Font.GothamMedium, Text = s, TextSize = sz, TextColor3 = col, TextXAlignment = ctr and Enum.TextXAlignment.Center or Enum.TextXAlignment.Left }, p)
	if cls == "TextButton" then o.AutoButtonColor = false end; return o
end
local function draggable(handle, target)
	local st, act, start, orig = { moved = false }, nil, nil, nil
	handle.InputBegan:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then act, st.moved, start, orig = i, false, i.Position, target.Position end end)
	UserInputService.InputChanged:Connect(function(i)
		if not act then return end
		local ok = i == act or (act.UserInputType == Enum.UserInputType.MouseButton1 and i.UserInputType == Enum.UserInputType.MouseMovement) or (act.UserInputType == Enum.UserInputType.Touch and i.UserInputType == Enum.UserInputType.Touch)
		if ok then local d = i.Position - start; if d.Magnitude > 6 then st.moved = true end; if st.moved then target.Position = UDim2.new(orig.X.Scale, orig.X.Offset + d.X, orig.Y.Scale, orig.Y.Offset + d.Y) end end
	end)
	UserInputService.InputEnded:Connect(function(i) if act and (i == act or i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) then act = nil end end)
	return st
end
if playerGui:FindFirstChild("LondonGui") then playerGui.LondonGui:Destroy() end
local gui = new("ScreenGui", { Name = "LondonGui", ResetOnSpawn = false, AutoLocalize = false, DisplayOrder = 10, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, playerGui)
local window = frame(gui, 0, 0, 660, 420, C.bg); window.AnchorPoint = Vector2.new(0.5, 0.5); window.Position = UDim2.fromScale(0.5, 0.5); window.Active = true; corner(window, 10); stroke(window, C.line)
local scale, cam = new("UIScale", {}, window), workspace.CurrentCamera
local function fit() local v = cam.ViewportSize; scale.Scale = math.min(1, (v.X - 20) / 660, (v.Y - 70) / 420) end; fit(); cam:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
local logo = text("TextButton", window, "L", 0, 0, 150, 56, 32, C.accent, true); logo.Font = Enum.Font.GothamBlack; draggable(logo, window); if shared.HubDrawLogo then logo.Text = ""; shared.HubDrawLogo(logo, 1) end
frame(window, 150, 0, 1, 420, C.line); text("TextLabel", window, "FEATURES", 16, 56, 120, 16, 10, C.dim); text("TextLabel", window, "MANAGER", 16, 244, 120, 16, 10, C.dim); text("TextLabel", window, "London", 16, 394, 120, 16, 11, C.dim)
local sBg = frame(window, 160, 10, 452, 30, C.card); corner(sBg, 6); local search = text("TextBox", sBg, "", 28, 0, 416, 30, 12, C.white); search.PlaceholderText = "Search something"; search.PlaceholderColor3 = C.dim; search.ClearTextOnFocus = false
local burger = text("TextButton", window, "≡", 620, 10, 30, 30, 20, C.text, true)
local scroll = new("ScrollingFrame", { Position = UDim2.fromOffset(159, 49), Size = UDim2.fromOffset(494, 362), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 2, ScrollBarImageColor3 = C.accent, ScrollingDirection = Enum.ScrollingDirection.Y, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new() }, window)
local cards = {}
local function refresh()
	local q = string.lower(search.Text)
	for _, c in ipairs(cards) do local f = false; for _, r in ipairs(c.rows) do local m = string.find(r.name, q, 1, true) ~= nil; r.frame.Visible = m and not c.closed; f = f or m end; c.frame.Visible = f end
end
search:GetPropertyChangedSignal("Text"):Connect(refresh)
local function bindRow(row, lbl, name)
	local e = name == "Predict Marker" and { kind = "toggle", callback = function(on) callE("SetPredictMarker", on) end } or ACTIONS[name]
	if e and e.kind == "action" then
		local b = text("TextButton", row, e.label or "Run", 196, 7, 36, 18, 10, C.accent, true); b.BackgroundTransparency = 0; b.BackgroundColor3 = C.line; corner(b, 5); b.Activated:Connect(function() pcall(e.callback) end); return
	end
	local tr = text("TextButton", row, "", 200, 8, 30, 16, 1, C.text); tr.BackgroundTransparency = 0; tr.BackgroundColor3 = C.line; corner(tr, 8)
	local kb = frame(tr, 2, 2, 12, 12, C.dim); corner(kb, 6); local on = (London and London.State and name == "Mute Reload" and London.State.MuteReload) or false
	if on then tr.BackgroundColor3 = C.accent; kb.Position = UDim2.fromOffset(16, 2); kb.BackgroundColor3 = C.white; lbl.TextColor3 = C.white end
	tr.Activated:Connect(function()
		on = not on; TweenService:Create(tr, TweenInfo.new(0.15), { BackgroundColor3 = on and C.accent or C.line }):Play()
		TweenService:Create(kb, TweenInfo.new(0.15), { Position = UDim2.fromOffset(on and 16 or 2, 2), BackgroundColor3 = on and C.white or C.dim }):Play()
		lbl.TextColor3 = on and C.white or C.text; if e and e.callback then pcall(e.callback, on) end
	end)
end
local function makeCard(col, ord, info)
	local card = frame(col, 0, 0, 240, 0, C.card); card.LayoutOrder = ord; card.AutomaticSize = Enum.AutomaticSize.Y; corner(card, 6); stroke(card, C.line); new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }, card)
	local hdr = frame(card, 0, 0, 240, 30); text("TextLabel", hdr, info[1], 10, 0, 180, 30, 13, C.accent).Font = Enum.Font.GothamBold; local fold = text("TextButton", hdr, "−", 204, 0, 30, 30, 16, C.accent, true)
	local data = { frame = card, rows = {}, closed = false }
	for i = 2, #info do
		local row = frame(card, 0, 0, 240, 32); row.LayoutOrder = i; frame(row, 0, 0, 240, 1, C.line); local lbl = text("TextLabel", row, info[i], 10, 0, 150, 32, 12, C.text)
		local opts = text("TextButton", row, "•••", 164, 0, 28, 32, 12, C.text, true)
		opts.Activated:Connect(function()
			if info[i] == "ESP" then callE("CycleESPFill") elseif info[i] == "Tracers" then callE("CycleTracerTarget")
			elseif (info[i] == "Self Aura" or info[i] == "China Hat") and London and London.Config then
				local idx = 1; for k, col in ipairs(AURA_COLORS) do if London.Config.AuraColor == col then idx = (k % #AURA_COLORS) + 1; break end end; London.Config.AuraColor = AURA_COLORS[idx]
			end
		end)
		bindRow(row, lbl, info[i]); table.insert(data.rows, { frame = row, name = string.lower(info[i]) })
	end
	table.insert(cards, data); fold.Activated:Connect(function() data.closed = not data.closed; fold.Text = data.closed and "+" or "−"; refresh() end)
end
local function openTab(sel)
	for _, t in ipairs(TABS) do local a = t == sel; t.page.Visible = a; t.button.BackgroundTransparency = a and 0 or 1; t.outline.Transparency = a and 0.6 or 1; t.iconLabel.TextColor3 = a and C.accent or C.text; t.nameLabel.TextColor3 = a and C.accent or C.text end
	scroll.CanvasPosition = Vector2.new()
end
for _, t in ipairs(TABS) do
	t.button = text("TextButton", window, "", 10, t.y, 130, 28, 12, C.text); corner(t.button, 8); t.outline = stroke(t.button, C.accent)
	t.iconLabel = text("TextLabel", t.button, t.icon, 8, 0, 18, 28, 15, C.text, true); t.nameLabel = text("TextLabel", t.button, t.name, 34, 0, 90, 28, 12, C.text)
	t.page = frame(scroll, 0, 0, 494, 0); t.page.AutomaticSize = Enum.AutomaticSize.Y
	for side, x in pairs({ left = 1, right = 249 }) do local col = frame(t.page, x, 1, 240, 0); col.AutomaticSize = Enum.AutomaticSize.Y; new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, col); for ord, info in ipairs(t[side]) do makeCard(col, ord, info) end end
	t.button.Activated:Connect(function() openTab(t) end)
end
openTab(TABS[1])
local openBtn = text("TextButton", gui, "L", 0, 0, 52, 52, 24, C.accent, true); openBtn.Position = UDim2.new(0, 12, 0.35, 0); openBtn.Font = Enum.Font.GothamBlack; openBtn.BackgroundColor3 = C.bg; openBtn.BackgroundTransparency = 0; corner(openBtn, 26); stroke(openBtn, C.accent)
local openDrag = draggable(openBtn, openBtn); if shared.HubDrawLogo then openBtn.Text = ""; shared.HubDrawLogo(openBtn, 0.55) end
local function toggle() window.Visible = not window.Visible end
openBtn.Activated:Connect(function() if not openDrag.moved then toggle() end end); burger.Activated:Connect(toggle)
UserInputService.InputBegan:Connect(function(i, p) if not p and i.KeyCode == Enum.KeyCode.RightShift then toggle() end end)
