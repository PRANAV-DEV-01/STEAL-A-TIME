-- SERVER ONLY. Never require this from a LocalScript.
-- AdminUserIds are server-side staff IDs; they are not replicated to clients.
local ModerationConfig = {
	Enabled = true,

	-- Direct staff IDs. Empty by default: group permissions can be used instead.
	AdminUserIds = {},

	-- Set to the creator group ID and a role index to grant staff by group rank.
	GroupId = 0,
	AdminMinRole = 255,

	ReportCooldownSeconds = 30,
	MaxReports = 50,
	MaxRecentReports = 12,
	MinReasonLength = 4,
	MaxReasonLength = 240,
	BroadcastCooldownSeconds = 30,
	MinBanHours = 1,
	MaxBanHours = 720,

	BanDataStoreName = "StealATime_BANS_V1",
}

return ModerationConfig
