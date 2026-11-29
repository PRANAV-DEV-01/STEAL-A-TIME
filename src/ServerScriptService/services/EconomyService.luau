local Players = game:GetService("Players")

local EconomyService = {}

local ctxData
local minted = 0
local sunk = 0

-- Ring buffer, oldest first. Historical samples are server-memory only: they
-- are rebuilt on every server start and are never accepted from a client.
local samples = {}
local lastInterestAt = {}
local mintSources = {}
local sinkSources = {}
local started = false

local SECONDS_PER_HOUR = 3600

local function positiveFinite(value: any): boolean
	return ctxData ~= nil
		and ctxData.Validation.IsFiniteNumber(value, 0, math.huge)
		and value > 0
end

local function sourceLabel(source: any): string
	if type(source) ~= "string" or source == "" then
		return "unknown"
	end
	return string.sub(source, 1, 32)
end

-- Banked supply is derived from online profiles, never from a cached client value.
local function onlineBanked(): number
	local total = 0
	if not ctxData then
		return total
	end
	for _, player in Players:GetPlayers() do
		local profile = ctxData.Services.ProfileService.GetProfile(player)
		if profile and ctxData.Validation.IsFiniteNumber(profile.bankedTime, 0, math.huge) then
			total += profile.bankedTime
		end
	end
	return total
end

local function takeSample()
	if not ctxData then
		return
	end
	local cfg = ctxData.Config.Economy.Inflation
	table.insert(samples, {
		banked = math.floor(onlineBanked()),
		minted = math.floor(minted),
		sunk = math.floor(sunk),
		at = os.time(),
	})
	local maxSamples = math.max(1, math.floor(cfg.MaxSamples or 1))
	while #samples > maxSamples do
		table.remove(samples, 1)
	end
end

local function broadcastSnapshot()
	if not ctxData then
		return
	end
	local snapshot = EconomyService.GetSnapshot()
	local remote = ctxData.Remotes.Get("TS_EconomyUpdate")
	for _, player in Players:GetPlayers() do
		pcall(function()
			remote:FireClient(player, snapshot)
		end)
	end
end

function EconomyService.GetRewardMultiplier(): number
	if not ctxData then
		return 1
	end
	local cfg = ctxData.Config.Economy.Inflation
	local multiplier = 1

	if ctxData.Validation.IsFiniteNumber(cfg.TargetMoneySupply, 0, math.huge) and cfg.TargetMoneySupply > 0 then
		-- Prefer the latest persisted-in-memory sample; fall back to live banked sum.
		local latest = samples[#samples]
		local supply = latest and latest.banked or onlineBanked()
		local ratio = supply / cfg.TargetMoneySupply
		if ratio >= cfg.HighSupplyThreshold then
			multiplier = cfg.HighSupplyRewardMultiplier
		elseif ratio <= cfg.LowSupplyThreshold then
			multiplier = cfg.LowSupplyRewardMultiplier
		end
	end

	local minMultiplier = cfg.MinRewardMultiplier
	local maxMultiplier = cfg.MaxRewardMultiplier
	return math.clamp(multiplier, math.min(minMultiplier, maxMultiplier), math.max(minMultiplier, maxMultiplier))
end

function EconomyService.RecordMint(amount: number, source: string?): number
	if not positiveFinite(amount) then
		return 0
	end
	minted += amount
	local label = sourceLabel(source)
	mintSources[label] = (mintSources[label] or 0) + amount
	return amount
end

function EconomyService.RecordSink(amount: number, source: string?): number
	if not positiveFinite(amount) then
		return 0
	end
	sunk += amount
	local label = sourceLabel(source)
	sinkSources[label] = (sinkSources[label] or 0) + amount
	return amount
end

function EconomyService.ApplyBankInterest(player: Player): number
	if not ctxData then
		return 0
	end
	local bank = ctxData.Config.Economy.Bank
	local profile = ctxData.Services.ProfileService.GetProfile(player)
	if not profile or not ctxData.Validation.IsFiniteNumber(profile.bankedTime, 0, math.huge) then
		return 0
	end

	local now = os.time()
	local previous = lastInterestAt[player.UserId]
	if not previous then
		-- First observation establishes the baseline instead of paying for old sessions.
		lastInterestAt[player.UserId] = now
		return 0
	end
	local elapsed = now - previous
	if elapsed < bank.InterestMinSeconds then
		return 0
	end
	lastInterestAt[player.UserId] = now

	local cap = ctxData.ProfileSchema.BankCap(profile)
	local room = math.max(0, cap - profile.bankedTime)
	if room <= 0 then
		return 0
	end

	local interest = profile.bankedTime * bank.InterestPerHour * (elapsed / SECONDS_PER_HOUR)
	interest = math.floor(math.min(interest, bank.InterestMaxPerClaim, room))
	if interest <= 0 then
		return 0
	end

	-- Banked only: active time is owned by TimeService and is not touched here.
	profile.bankedTime += interest
	ctxData.Services.ProfileService.SetDirty(player)
	EconomyService.RecordMint(interest, "bank_interest")

	pcall(function()
		ctxData.Services.BankService.SendUpdate(player)
	end)
	pcall(function()
		ctxData.Remotes.Get("TS_Feedback"):FireClient(player, {
			text = ("Bank interest: +%ds"):format(interest),
			kind = "announcement",
		})
	end)
	return interest
end

function EconomyService.GetSnapshot()
	local cfg = ctxData and ctxData.Config.Economy.Inflation or nil
	local sampleCopy = {}
	for index, sample in ipairs(samples) do
		sampleCopy[index] = {
			banked = sample.banked,
			minted = sample.minted,
			sunk = sample.sunk,
			at = sample.at,
		}
	end
	return {
		minted = math.floor(minted),
		sunk = math.floor(sunk),
		totalBanked = math.floor(onlineBanked()),
		multiplier = EconomyService.GetRewardMultiplier(),
		samples = sampleCopy,
		target = cfg and cfg.TargetMoneySupply or 0,
	}
end

function EconomyService.Sync(player: Player)
	if not ctxData then
		return
	end
	pcall(function()
		ctxData.Remotes.Get("TS_EconomyUpdate"):FireClient(player, EconomyService.GetSnapshot())
	end)
end

function EconomyService.OnProfileReady(player: Player)
	pcall(EconomyService.ApplyBankInterest, player)
	pcall(EconomyService.Sync, player)
end

function EconomyService.Start(ctx)
	ctxData = ctx
	if started then
		return true
	end
	started = true

	local request = ctxData.Remotes.Get("TS_EconomyRequest")
	request.OnServerInvoke = function(player)
		if not ctxData.Services.RateLimiter.Allow(player, "economy") then
			ctxData.Services.RateLimiter.Suspect(player, "economy")
			return nil
		end
		-- No arguments are read: graph data is always rebuilt on the server.
		return EconomyService.GetSnapshot()
	end

	Players.PlayerRemoving:Connect(function(player)
		lastInterestAt[player.UserId] = nil
	end)

	-- Studio can start with players already present, and their profiles may
	-- have been announced before this module received ctx.
	for _, player in Players:GetPlayers() do
		if ctxData.Services.ProfileService.GetProfile(player) then
			pcall(EconomyService.ApplyBankInterest, player)
			pcall(EconomyService.Sync, player)
		end
	end

	task.spawn(function()
		while true do
			task.wait(math.max(1, ctxData.Config.Economy.Inflation.SampleIntervalSeconds))
			pcall(takeSample)
			pcall(broadcastSnapshot)
		end
	end)

	task.spawn(function()
		while true do
			task.wait(math.max(1, ctxData.Config.Economy.Bank.InterestMinSeconds))
			for _, player in Players:GetPlayers() do
				pcall(EconomyService.ApplyBankInterest, player)
			end
		end
	end)

	return true
end

return EconomyService
