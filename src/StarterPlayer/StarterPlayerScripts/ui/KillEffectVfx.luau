local Debris = game:GetService("Debris")
local Workspace = game:GetService("Workspace")

local KillEffectVfx = {}

local api

local function buildBurst(payload)
	if type(payload) ~= "table" then
		return
	end
	if typeof(payload.position) ~= "Vector3" then
		return
	end

	local effects = api.Config.Combat.KillEffects
	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = typeof(payload.color) == "Color3" and payload.color or effects.Color
	emitter.Brightness = 2
	emitter.LightEmission = 0.8
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.4),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Speed = NumberRange.new(effects.BurstSpeed * 0.6, effects.BurstSpeed)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Lifetime = NumberRange.new(effects.Duration * 0.6, effects.Duration)
	emitter.Rate = effects.ParticleCount / math.max(effects.Duration, 0.1)
	emitter.Enabled = true

	local part = Instance.new("Part")
	part.Name = "TSClientKillBurst"
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.new(1, 1, 1)
	part.Position = payload.position
	part.Anchored = true
	part.CanCollide = false
	part.Transparency = 1
	part.Parent = Workspace.CurrentCamera or Workspace
	emitter.Parent = part

	Debris:AddItem(part, effects.Duration + 0.5)
end

function KillEffectVfx.Create(createApi)
	api = createApi
	return KillEffectVfx
end

function KillEffectVfx.Show(payload)
	local ok, _err = pcall(buildBurst, payload)
	if not ok and api.Feedback then
		api.Feedback.Push("Kill effect unavailable", "warn")
	end
end

return KillEffectVfx
