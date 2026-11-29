-- SERVER ONLY. In-memory aggregate telemetry for the live-ops dashboard.
-- No external endpoint and no client-provided metrics are accepted.
local AnalyticsConfig = {
	Enabled = true,
	BucketSeconds = 60,
	MaxBuckets = 60,
	DashboardRefreshSeconds = 10,
	MaxEventKeyLength = 64,
	MaxTrackedEvents = 80,
}

return AnalyticsConfig
