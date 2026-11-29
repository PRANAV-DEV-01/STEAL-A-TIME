local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local ActionBar = {}

local api
local targetLabel
local recallLabel
local targetList = {}
local pillarsCache = {}
local pillarsDirtyAt = 0

local function playerRoot(thisPlayer: Player)
	local character = thisPlayer.Character
	if not character then
		return nil
	end
	return character:FindFirstChild("HumanoidRootPart")
end

local function refreshPillarCache()
	if os.clock() < pillarsDirtyAt then
		return
	end
	pillarsDirtyAt = os.clock() + 5
	pillarsCache = {}
	local world = Workspace:FindFirstChild(api.Config.Game.WorldFolderName)
	if not world then
		return
	end
	local zones = world:FindFirstChild("Zones")
	if not zones then
		return
	end
	for _, instance in zones:GetDescendants() do
		if instance:IsA("BasePart") then
			local id = instance:GetAttribute("TSNpcId")
			if type(id) == "string" then
				table.insert(pillarsCache, { id = id, position = instance.Position })
			end
		end
	end
end

local function recomputeTarget()
	local myRoot = playerRoot(api.Player)
	if not myRoot then
		targetList = {}
		return
	end
	local myPos = myRoot.Position
	local myZone = api.Config.Zones.GetZoneAtPosition(myPos)

	local bestKey
	local bestLabel
	local bestDistance = math.huge

	if myZone and not myZone.isHub then
		refreshPillarCache()
		for _, pillar in pillarsCache do
			local pillarZone = api.Config.Zones.GetZoneAtPosition(pillar.position)
			if not pillarZone or pillarZone.isHub or pillarZone.id ~= myZone.id then
				continue
			end
			local distance = (pillar.position - myPos).Magnitude
			if distance <= myZone.maxStealDistance and distance < bestDistance then
				bestDistance = distance
				bestKey = "npc:" .. pillar.id
				bestLabel = pillar.id .. "  (" .. tostring(math.floor(distance)) .. "m)"
			end
		end

		for _, otherPlayer in Players:GetPlayers() do
			if otherPlayer == api.Player then
				continue
			end
			local otherRoot = playerRoot(otherPlayer)
			if not otherRoot then
				continue
			end
			local otherZone = api.Config.Zones.GetZoneAtPosition(otherRoot.Position)
			if not otherZone or otherZone.isHub or otherZone.id ~= myZone.id then
				continue
			end
			local distance = (otherRoot.Position - myPos).Magnitude
			if distance <= myZone.maxStealDistance and distance < bestDistance then
				bestDistance = distance
				bestKey = "player:" .. tostring(otherPlayer.UserId)
				bestLabel = otherPlayer.Name .. "  (" .. tostring(math.floor(distance)) .. "m)"
			end
		end
	end

	targetList = {}
	if bestKey then
		targetList = { key = bestKey, label = bestLabel }
	end
end

local function actionButton(frame, name, text, color, yOffset, onClick)
	local button = Instance.new("TextButton")
	button.Name = name
	button.Size = UDim2.new(1, -24, 0, 44)
	button.Position = UDim2.new(0, 12, 0, yOffset)
	button.BackgroundColor3 = color
	button.BorderSizePixel = 0
	button.Text = text
	button.TextColor3 = Color3.fromRGB(255, 255, 255)
	button.Font = Enum.Font.GothamBold
	button.TextSize = 16
	button.Parent = frame
	button.Activated:Connect(onClick)
	return button
end

function ActionBar.Create(createApi)
	api = createApi

	local frame = Instance.new("Frame")
	frame.Name = "ActionBar"
	frame.Size = UDim2.new(0, 300, 0, 178)
	frame.Position = UDim2.new(1, -312, 1, -190)
	frame.BackgroundColor3 = Color3.fromRGB(15, 18, 24)
	frame.BackgroundTransparency = 0.4
	frame.BorderSizePixel = 0
	frame.Parent = api.Root

	targetLabel = Instance.new("TextLabel")
	targetLabel.Name = "Target"
	targetLabel.Size = UDim2.new(1, -20, 0, 26)
	targetLabel.Position = UDim2.new(0, 10, 0, 4)
	targetLabel.BackgroundTransparency = 1
	targetLabel.Text = "No target"
	targetLabel.TextColor3 = Color3.fromRGB(160, 180, 200)
	targetLabel.Font = Enum.Font.GothamMedium
	targetLabel.TextSize = 14
	targetLabel.Parent = frame

	actionButton(frame, "StealButton", "STEAL  [E]", Color3.fromRGB(255, 90, 70), 32, function()
		ActionBar.Fire()
	end)
	actionButton(frame, "SlashButton", "SWORD SLASH  [F]", Color3.fromRGB(255, 190, 70), 84, function()
		ActionBar.Slash()
	end)
	actionButton(frame, "RecallButton", "RECALL  [R]", Color3.fromRGB(70, 200, 255), 136, function()
		ActionBar.QuickReturn()
	end)

	recallLabel = Instance.new("TextLabel")
	recallLabel.Name = "RecallState"
	recallLabel.Size = UDim2.new(1, -20, 0, 20)
	recallLabel.Position = UDim2.new(0, 10, 1, -22)
	recallLabel.BackgroundTransparency = 1
	recallLabel.Text = ""
	recallLabel.TextColor3 = Color3.fromRGB(120, 220, 255)
	recallLabel.Font = Enum.Font.GothamMedium
	recallLabel.TextSize = 12
	recallLabel.Parent = frame

	task.spawn(function()
		while true do
			recomputeTarget()
			if targetList.key then
				targetLabel.Text = targetList.label
				targetLabel.TextColor3 = Color3.fromRGB(255, 200, 120)
			else
				targetLabel.Text = "No target in range"
				targetLabel.TextColor3 = Color3.fromRGB(160, 180, 200)
			end
			task.wait(1)
		end
	end)

	return ActionBar
end

function ActionBar.Fire()
	if not targetList.key then
		return
	end
	api.Remotes.Get("TS_StealRequest"):FireServer(targetList.key)
end

-- The server ignores all client target/damage values. This is only a request.
function ActionBar.Slash()
	api.Remotes.Get("TS_SwordAttack"):FireServer()
end

function ActionBar.QuickReturn()
	api.Remotes.Get("TS_QuickReturn"):FireServer()
end

function ActionBar.SetQuickReturnState(payload)
	if not recallLabel or type(payload) ~= "table" then
		return
	end
	if payload.active then
		recallLabel.Text = ("RECALLING %.1fs — STAY STILL"):format(payload.remaining or 0)
	elseif payload.reason == "complete" then
		recallLabel.Text = "RECALL COMPLETE"
	elseif payload.reason and payload.reason ~= "cancelled" then
		recallLabel.Text = "RECALL: " .. string.upper(tostring(payload.reason))
	else
		recallLabel.Text = ""
	end
end

return ActionBar
