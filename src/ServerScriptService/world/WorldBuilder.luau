local WorldBuilder = {}

local ctxData

local function ensureFolder(parent: Instance, name: string)
	local existing = parent:FindFirstChild(name)
	if existing then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

local function part(properties: any)
	local p = Instance.new("Part")
	for key, value in properties do
		p[key] = value
	end
	return p
end

local function cylinder(properties: any)
	local c = Instance.new("Part")
	c.Shape = Enum.PartType.Cylinder
	for key, value in properties do
		c[key] = value
	end
	return c
end

local function sphere(properties: any)
	local s = Instance.new("Part")
	s.Shape = Enum.PartType.Ball
	for key, value in properties do
		s[key] = value
	end
	return s
end

local function buildHub()
	local zones = ctxData.Config.Zones
	local hub = ensureFolder(ctxData.world, "Hub")

	part({
		Name = "Hub_Floor",
		Size = Vector3.new(500, 2, 500),
		Position = Vector3.new(0, 0, 0),
		Anchored = true,
		Material = Enum.Material.Neon,
		Color = Color3.fromRGB(40, 45, 60),
		Parent = hub,
	})

	-- Glowing rim around the hub. (A solid cylinder here would render as a
	-- giant cyan disc covering the whole floor, so use four thin strips.)
	local rimColor = Color3.fromRGB(64, 200, 255)
	local rimY = 1.2
	local rimEdges = {
		{ name = "Hub_Rim_N", size = Vector3.new(500, 0.4, 2), pos = Vector3.new(0, rimY, -249) },
		{ name = "Hub_Rim_S", size = Vector3.new(500, 0.4, 2), pos = Vector3.new(0, rimY, 249) },
		{ name = "Hub_Rim_W", size = Vector3.new(2, 0.4, 500), pos = Vector3.new(-249, rimY, 0) },
		{ name = "Hub_Rim_E", size = Vector3.new(2, 0.4, 500), pos = Vector3.new(249, rimY, 0) },
	}
	for _, edge in rimEdges do
		part({
			Name = edge.name,
			Size = edge.size,
			Position = edge.pos,
			Anchored = true,
			Material = Enum.Material.Neon,
			Color = rimColor,
			CanCollide = false,
			Parent = hub,
		})
	end

	local function clockTower(name: string, position: Vector3, height: number)
		cylinder({
			Name = name .. "_Pillar",
			Size = Vector3.new(6, height, 6),
			Position = position,
			Anchored = true,
			Material = Enum.Material.Metal,
			Color = Color3.fromRGB(220, 190, 90),
			Parent = hub,
		})
		sphere({
			Name = name .. "_Face",
			Size = Vector3.new(10, 10, 10),
			Position = position + Vector3.new(0, height / 2 + 3, 0),
			Anchored = true,
			Material = Enum.Material.Neon,
			Color = Color3.fromRGB(255, 220, 120),
			Parent = hub,
		})
	end

	clockTower("Clock_Tower_Center", Vector3.new(0, 20, -150), 40)
	clockTower("Clock_Tower_NW", Vector3.new(-200, 12, -200), 24)
	clockTower("Clock_Tower_NE", Vector3.new(200, 12, -200), 24)
	clockTower("Clock_Tower_SW", Vector3.new(-200, 12, 200), 24)
	clockTower("Clock_Tower_SE", Vector3.new(200, 12, 200), 24)

	for index, spawnPoint in zones.HubSpawnPoints do
		cylinder({
			Name = "Spawn_Marker_" .. tostring(index),
			Size = Vector3.new(0.4, 3, 3),
			Position = spawnPoint + Vector3.new(0, 0.3, 0),
			Orientation = Vector3.new(0, 0, 90),
			Anchored = true,
			Material = Enum.Material.Neon,
			Color = Color3.fromRGB(80, 220, 160),
			Parent = hub,
		})
	end

	for _, pad in zones.Pads do
		local padDir = Vector3.new(8, 1, 8)
		local padPart = part({
			Name = "Pad_" .. pad.zone,
			Size = padDir,
			Position = pad.position + Vector3.new(0, 0.5, 0),
			Anchored = true,
			Material = Enum.Material.Neon,
			Color = pad.color,
			Parent = hub,
		})
		padPart:SetAttribute("TSZonePad", pad.zone)

		local billboard = Instance.new("BillboardGui")
		billboard.Name = "Popup"
		billboard.Size = UDim2.new(10, 0, 2, 0)
		billboard.StudsOffset = Vector3.new(0, 2, 0)
		billboard.AlwaysOnTop = false
		billboard.Parent = padPart

		local label = Instance.new("TextLabel")
		label.Size = UDim2.new(1, 0, 1, 0)
		label.BackgroundTransparency = 1
		label.Text = pad.label
		label.TextColor3 = pad.color
		label.TextStrokeTransparency = 0.5
		label.Font = Enum.Font.GothamBold
		label.TextScaled = true
		label.Parent = billboard
	end

	for _, facility in zones.Interactables do
		local facilityPart = part({
			Name = "Pad_" .. facility.action,
			Size = Vector3.new(7, 1, 7),
			Position = facility.position + Vector3.new(0, 0.5, 0),
			Anchored = true,
			Material = Enum.Material.Neon,
			Color = facility.color,
			Parent = hub,
		})
		facilityPart:SetAttribute("TSInteract", facility.action)

		local billboard = Instance.new("BillboardGui")
		billboard.Name = "Popup"
		billboard.Size = UDim2.new(12, 0, 2, 0)
		billboard.StudsOffset = Vector3.new(0, 2.5, 0)
		billboard.AlwaysOnTop = false
		billboard.Parent = facilityPart

		local label = Instance.new("TextLabel")
		label.Size = UDim2.new(1, 0, 1, 0)
		label.BackgroundTransparency = 1
		label.Text = facility.label
		label.TextColor3 = facility.color
		label.TextStrokeTransparency = 0.4
		label.Font = Enum.Font.GothamBold
		label.TextScaled = true
		label.Parent = billboard
	end
end

local function zoneColor(zone)
	if zone.dangerLevel == 1 then
		return Color3.fromRGB(64, 120, 200)
	elseif zone.dangerLevel == 2 then
		return Color3.fromRGB(220, 120, 60)
	elseif zone.dangerLevel == 3 then
		return Color3.fromRGB(150, 70, 220)
	end
	return Color3.fromRGB(60, 200, 90)
end

local function buildParkour(zone, zoneRoot)
	local config = ctxData.Config.Combat.Parkour
	local folder = ensureFolder(ctxData.world, "Parkour")
	local checkpoints = {}
	local count = math.max(1, config.CheckpointCount)

	for index = 1, count do
		local angle = ((index - 1) / count) * math.pi * 2
		local radius = 70 + (index - 1) * 8
		local position = zone.center + Vector3.new(
			math.cos(angle) * radius,
			4 + (index - 1) * 9,
			math.sin(angle) * radius
		)
		table.insert(checkpoints, position)

		local platform = part({
			Name = "Parkour_Checkpoint_" .. tostring(index),
			Size = Vector3.new(12, 1, 12),
			Position = position,
			Anchored = true,
			Material = Enum.Material.Neon,
			Color = Color3.fromRGB(90, 220, 255),
			Parent = folder,
		})
		platform:SetAttribute("TSParkourCheckpoint", index)

		local labelPart = part({
			Name = "Parkour_Label_" .. tostring(index),
			Size = Vector3.new(1, 1, 1),
			Position = position + Vector3.new(0, 3, 0),
			Anchored = true,
			Transparency = 1,
			CanCollide = false,
			Parent = folder,
		})
		local billboard = Instance.new("BillboardGui")
		billboard.Size = UDim2.new(6, 0, 1.5, 0)
		billboard.Parent = labelPart
		local label = Instance.new("TextLabel")
		label.Size = UDim2.new(1, 0, 1, 0)
		label.BackgroundTransparency = 1
		label.Text = "CP " .. tostring(index)
		label.TextColor3 = Color3.fromRGB(120, 240, 255)
		label.Font = Enum.Font.GothamBold
		label.TextScaled = true
		label.Parent = billboard
	end

	for index = 1, #checkpoints - 1 do
		local midpoint = (checkpoints[index] + checkpoints[index + 1]) / 2 + Vector3.new(0, 2, 0)
		part({
			Name = "Parkour_Step_" .. tostring(index),
			Size = Vector3.new(7, 1, 7),
			Position = midpoint,
			Anchored = true,
			Material = Enum.Material.Metal,
			Color = Color3.fromRGB(150, 170, 200),
			Parent = folder,
		})
	end

	local last = checkpoints[#checkpoints]
	local finishPosition = last + Vector3.new(-60, 9, 60)
	local finish = part({
		Name = "Parkour_Finish",
		Size = Vector3.new(16, 1, 16),
		Position = finishPosition,
		Anchored = true,
		Material = Enum.Material.Neon,
		Color = Color3.fromRGB(255, 215, 90),
		Parent = folder,
	})
	finish:SetAttribute("TSParkourFinish", true)

	local finishSign = part({
		Name = "Parkour_Finish_Sign",
		Size = Vector3.new(1, 1, 1),
		Position = finishPosition + Vector3.new(0, 8, 0),
		Anchored = true,
		Transparency = 1,
		CanCollide = false,
		Parent = folder,
	})
	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.new(14, 0, 3, 0)
	billboard.Parent = finishSign
	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, 0, 1, 0)
	label.BackgroundTransparency = 1
	label.Text = "SUMMIT SWORD"
	label.TextColor3 = Color3.fromRGB(255, 230, 140)
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.Parent = billboard

	-- Visual start arrow at the arrival pad.
	local start = part({
		Name = "Parkour_Start",
		Size = Vector3.new(14, 0.4, 14),
		Position = Vector3.new(zone.padSpawn.X, zone.center.Y + 2.6, zone.padSpawn.Z),
		Anchored = true,
		Material = Enum.Material.Neon,
		Color = Color3.fromRGB(80, 255, 180),
		CanCollide = false,
		Parent = folder,
	})
	start:SetAttribute("TSParkourStart", true)

	-- zoneRoot is passed for future linking; parts live in the shared folder so
	-- ParkourService can find them without depending on generated folder names.
	_ = zoneRoot
end

local function buildZones()
	local zones = ctxData.Config.Zones
	local zoneFolder = ensureFolder(ctxData.world, "Zones")

	for _, zone in zones.Zones do
		if zone.isHub then
			continue
		end

		local zoneRoot = ensureFolder(zoneFolder, "Zone_" .. zone.name)
		part({
			Name = "Zone_Floor",
			Size = Vector3.new(zone.halfExtents.X * 2, 2, zone.halfExtents.Z * 2),
			Position = zone.center + Vector3.new(0, 1, 0),
			Anchored = true,
			Material = Enum.Material.Neon,
			Color = zoneColor(zone),
			CanCollide = true,
			Parent = zoneRoot,
		})

		local labelPart = part({
			Name = "Zone_Label",
			Size = Vector3.new(1, 1, 1),
			Position = zone.center + Vector3.new(0, 30, 0),
			Anchored = true,
			Transparency = 1,
			CanCollide = false,
			Parent = zoneRoot,
		})

		local billboard = Instance.new("BillboardGui")
		billboard.Name = "Sign"
		billboard.Size = UDim2.new(24, 0, 6, 0)
		billboard.StudsOffset = Vector3.new(0, 0, 0)
		billboard.Parent = labelPart

		local title = Instance.new("TextLabel")
		title.Size = UDim2.new(1, 0, 0.5, 0)
		title.BackgroundTransparency = 1
		title.Text = zone.name
		title.TextColor3 = zoneColor(zone)
		title.Font = Enum.Font.GothamBold
		title.TextScaled = true
		title.Parent = billboard

		local sub = Instance.new("TextLabel")
		sub.Size = UDim2.new(1, 0, 0.5, 0)
		sub.Position = UDim2.new(0, 0, 0.5, 0)
		sub.BackgroundTransparency = 1
		sub.Text = ("DANGER %d  |  TIME x%.2f  |  XP x%.2f"):format(
			zone.dangerLevel or 0,
			zone.timeMultiplier or 1,
			zone.xpMultiplier or 1
		)
		sub.TextColor3 = Color3.fromRGB(255, 255, 255)
		sub.Font = Enum.Font.GothamBold
		sub.TextScaled = true
		sub.Parent = billboard

		-- Return pad at the arrival point so players can leave without dying.
		local returnPad = part({
			Name = "Pad_Return",
			Size = Vector3.new(18, 0.4, 18),
			Position = Vector3.new(zone.padSpawn.X, zone.center.Y + 2.2, zone.padSpawn.Z),
			Anchored = true,
			Material = Enum.Material.Neon,
			Color = Color3.fromRGB(64, 200, 255),
			CanCollide = false,
			Parent = zoneRoot,
		})
		returnPad:SetAttribute("TSZonePad", "hub")

		local returnSign = part({
			Name = "Pad_Return_Sign",
			Size = Vector3.new(1, 1, 1),
			Position = Vector3.new(zone.padSpawn.X, zone.center.Y + 10, zone.padSpawn.Z),
			Anchored = true,
			Transparency = 1,
			CanCollide = false,
			Parent = zoneRoot,
		})
		local returnBillboard = Instance.new("BillboardGui")
		returnBillboard.Size = UDim2.new(16, 0, 3, 0)
		returnBillboard.AlwaysOnTop = true
		returnBillboard.Parent = returnSign
		local returnText = Instance.new("TextLabel")
		returnText.Size = UDim2.new(1, 0, 1, 0)
		returnText.BackgroundTransparency = 1
		returnText.Text = "RETURN TO SANCTUARY"
		returnText.TextColor3 = Color3.fromRGB(120, 220, 255)
		returnText.Font = Enum.Font.GothamBold
		returnText.TextScaled = true
		returnText.Parent = returnBillboard

		-- Deterministic cover/obstacles give sword fights a physical arena.
		for index = 1, 6 do
			local angle = (index / 6) * math.pi * 2
			local radius = math.min(zone.halfExtents.X, zone.halfExtents.Z) * 0.45
			part({
				Name = "Cover_" .. tostring(index),
				Size = Vector3.new(12, 8 + (index % 3) * 3, 12),
				Position = zone.center + Vector3.new(
					math.cos(angle) * radius,
					5 + (index % 3) * 1.5,
					math.sin(angle) * radius
				),
				Anchored = true,
				Material = Enum.Material.Metal,
				Color = Color3.fromRGB(70, 78, 96),
				Parent = zoneRoot,
			})
		end

		if zone.parkour then
			buildParkour(zone, zoneRoot)
		end
	end

	for _, pillarDef in zones.NpcPillars do
		local zone = zones.ForId(pillarDef.zone)
		if not zone then
			continue
		end
		local zoneRoot = zoneFolder:FindFirstChild("Zone_" .. zone.name)
		if not zoneRoot then
			continue
		end

		local baseY = zone.center.Y + 8
		local pillar = cylinder({
			Name = "Pillar_" .. pillarDef.id,
			Size = Vector3.new(12, 5, 5),
			Position = Vector3.new(pillarDef.position.X, baseY, pillarDef.position.Z),
			Orientation = Vector3.new(0, 0, 90),
			Anchored = true,
			Material = Enum.Material.Neon,
			Color = Color3.fromRGB(255, 210, 90),
			Parent = zoneRoot,
		})
		pillar:SetAttribute("TSNpcId", pillarDef.id)

		sphere({
			Name = "Pillar_Orb",
			Size = Vector3.new(4, 4, 4),
			Position = Vector3.new(pillarDef.position.X, baseY + 8, pillarDef.position.Z),
			Anchored = true,
			Material = Enum.Material.Neon,
			Color = Color3.fromRGB(255, 240, 150),
			Parent = zoneRoot,
		})
	end
end

local function freezeLegacy()
	local legacyBaseplate = ctxData.world:FindFirstChild("Baseplate")
	if legacyBaseplate then
		local floor = legacyBaseplate:FindFirstChild("Baseplate") or legacyBaseplate:FindFirstChildOfClass("Part")
		if floor then
			floor.Anchored = true
			floor.CanCollide = true
			floor.Color = Color3.fromRGB(38, 40, 48)
		end
	end

	for _, instance in ctxData.world:GetDescendants() do
		if instance:IsA("BasePart") then
			instance.Anchored = true
		end
	end

	-- Legacy character models were preserved for reference; park them out of
	-- sight so they do not stand on the spawn pad or block movement.
	for _, instance in ctxData.world:GetDescendants() do
		if instance:IsA("Model") and (instance.Name == "Rig" or instance.Name == "Rig_Legacy1") then
			local humanoid = instance:FindFirstChildOfClass("Humanoid")
			if humanoid then
				humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			end
			pcall(function()
				instance:PivotTo(CFrame.new(0, -400, 0))
			end)
		end
	end

	for _, spawnLocation in ctxData.world:GetDescendants() do
		if spawnLocation:IsA("SpawnLocation") then
			spawnLocation.CFrame = CFrame.new(0, 4, 0)
			spawnLocation.Enabled = true
			spawnLocation.Neutral = true
		end
	end
end

function WorldBuilder.Start(ctx)
	ctxData = ctx

	local workspace = game:GetService("Workspace")
	ctxData.world = workspace:FindFirstChild(ctxData.Config.Game.WorldFolderName)
	if not ctxData.world then
		warn(("[%s] WorldBuilder: %s not found in Workspace"):format(ctxData.Config.Game.LogPrefix, ctxData.Config.Game.WorldFolderName))
		return false
	end

	freezeLegacy()
	buildHub()
	buildZones()
	return true
end

return WorldBuilder