local GameConfig = {
	GameName = "STEAL A TIME",
	HubName = "TIME SANCTUARY",
	FolderName = "TimeSanctuary",
	WorldFolderName = "TimeSanctuary_World",
	RemotesFolderName = "RemotesFolder",

	BaseWalkSpeed = 16,
	MaxWalkSpeed = 24,
	MaxServerSpeedClamp = 25,
	JumpPower = 50,

	PadReach = 20,
	QuickReturnChannelSeconds = 3,
	QuickReturnMaxDrift = 3,
	QuickReturnBankFraction = 0.75,
	QuickReturnMaxBanked = 500,

	RespawnProtectionDuration = 30,
	ComebackBonus = 15,
	ComebackWindow = 300,

	SaveDebounce = 30,
	SaveMaxRetries = 5,
	SaveBackoffBase = 1,

	BroadcastThrottle = 0.5,
	DecayTick = 0.25,
	-- High enough for earned +100/+1000 sword entry bonuses, but still capped
	-- so a long session must bank, spend, or decay before it can grow forever.
	MaxActiveTime = 2000,
	MinActiveTime = 0,

	MaxStealSessionPerHour = 1800,
	HardStealCapPerHour = 3000,
	MaxComboMultiplier = 2.5,

	LogPrefix = "[TimeSanctuary]",
}

return GameConfig