# Known Issues — STEAL A TIME

Tracked issues append-only; newest last. Each entry: status, summary, impact,
workaround if any, opened date.

Status map: ✅ fixed · 🟨 open/implemented-needs-verification · ⬜ planned · ⛔ blocked outside this environment.

## Open

- `KI-001` — 🟨 World is procedural, not baked. Hub/zone geometry is generated
  by `world/WorldBuilder.luau`, so it is visible in Play, not the editor view.
  Impact: level design can't be inspected without Play. Workaround: press F5.
  Opened: 2026-10-01.

- `KI-002` — ⛔ DataStore round-trips cannot be fully verified in plain Studio.
  Persistence is written, but end-to-end proof needs an enabled/published test.
  Affects `ProfileService`, `GangService`, `LeaderboardService`.
  Opened: 2026-10-01.

- `KI-003` — ⛔ Multi-client PvP, steal, trade and gang invites cannot be
  verified from one Studio client. Workaround: second client / private server.
  Opened: 2026-10-01.

- `KI-004` — notice: the original place had two models named `Rig`; the
  duplicate was renamed `Rig_Legacy1` so Rojo could write it. Content unchanged.
  Opened: 2026-10-01.

- `KI-006` — 🟨 DataStore budget/fallback: leaderboards write on submit and read
  every 60s; gang registry writes on a 15s debounce. Under heavy concurrency this
  may approach request budget. Impact: writes can fail silently; boards and
  gangs fall back to memory. Planned: batching and retry/backoff. Opened: 2026-11-10.

- `KI-007` — 🟨 Gameplay interactions remain unexercised by the agent. The
  2026-11-29 Studio runs verified boot only (32 services, then 36 services);
  no player button, remote request, purchase, death, claim, staff action,
  analytics refresh, or second-client path was driven. Impact: logic bugs may
  remain after boot. Workaround: run sections C–K of `testing-checklist.md`.
  Opened: 2026-11-29.

- `KI-008` — ⛔ All Robux product, gamepass, badge and group IDs are `0`.
  `MonetizationService` refuses prompts and receipts while IDs are zero.
  Impact: Robux shop, badges and group rewards are display-only until publish.
  Workaround: configure real IDs, then test on a published/private server.
  Opened: 2026-11-29.

- `KI-009` — 🟨 Website likes/follows are not server-verifiable by Roblox game
  servers. `AllowClientClaimedLikes/Follows` is false and client claims are
  rejected. Impact: no like/follow sword. Workaround: group membership is used
  instead, via `player:IsInGroup`. Opened: 2026-11-29.

- `KI-010` — 🟨 Visual UI was not model-verified. Screenshot PNGs could not be
  read by the agent in this environment. Impact: no claim about layout, contrast
  or mobile touch ergonomics is made from images. Workaround: human review or a
  screenshot-capable test pass. Opened: 2026-11-29.

- `KI-011` — notice: Studio logs contain unrelated environment noise
  (plugin-icon load failures, `apis.roblox.com` 403s, Lemonade widget warnings,
  `SecretsUtils`). These are not game Lua errors and are excluded from boot
  verification. Opened: 2026-11-29.

- `KI-012` — ⛔ `BattlePassPremium` remains locked because its product ID is
  `0`. Impact: premium reward track cannot be unlocked or tested until a real
  Robux product is configured and a receipt is verified. Workaround: free track
  is playable; configure the product before publishing. Opened: 2026-11-29.

- `KI-013` — ⛔ `ModerationConfig.AdminUserIds` is empty, `GroupId` is `0`, and
  `AdminMinRole` is `255`. Impact: staff panels and analytics dashboard are
  inaccessible in a normal session; only boot was verified. Workaround: set
  staff IDs/group rank before a published staff test. Opened: 2026-11-29.

- `KI-014` — 🟨 Unpublished Studio warns `DataStore unavailable` when
  `ModerationService` looks up bans. Impact: ban persistence cannot be tested
  locally; the warning is not a Lua error. Workaround: publish or use a
  DataStore-enabled test server. Opened: 2026-11-29.

- `KI-015` — 🟨 Battle-pass claims, cosmetic purchases/equips, reports, staff
  actions and analytics refresh were not driven by a player. Impact: only boot
  and server-handler existence are verified. Workaround: exercise section K of
  `testing-checklist.md` with a client. Opened: 2026-11-29.

## Recently fixed

- ✅ `2026-11-29` — **Battle-pass `track`/`trackName` collision.** Local
  `track` shadowed the tracking helper and could break premium claims. Renamed
  the helper to `trackEvent` and the payload value to `trackName`.

- ✅ `2026-11-29` — **Merged battle-pass claim flags.** Free and premium rewards
  on one tier shared a single key. Claims now use `tier_free` /
  `tier_premium`, with a 24-entry sanitizer cap.

- ✅ `2026-11-29` — **Stale premium display after season change.** Season reset
  now clears the premium flag in the client-facing pass view.

- ✅ `2026-11-29` — **Invalid `Players.CharacterRemoving` connection.**
  `OverheadTagService` and `ParkourService` failed to start because that event
  is on `Player`, not `Players`. Both now bind per-player in `PlayerAdded` and
  for players present at startup. Clean F5 verified.

- ✅ `2026-11-29` — **`rerender` used before declaration in `Panels.luau`.**
  Crate roll callbacks would call a global `rerender` that did not exist. Added
  a forward local declaration and assigned the implementation later.

- ✅ `2026-11-29` — **`configRagdollDelay` used before declaration in
  `TimeDeathService.luau`.** Sword deaths could error when scheduling respawn.
  Helper moved above `HandleCombatDeath`.

- ✅ `2026-11-10` — **Remote folder name collision.** Folder renamed to
  `RemotesFolder` so `FindFirstChild("Remotes")` cannot resolve the module.

- ✅ `2026-11-10` — **Leaderboard stores shared one key-space.** Each board now
  appends its board name to the store key.

- ✅ `2026-11-10` — **NPC time lost on hourly-cap rejection.** Refund added via
  `NpcTimeSourceService.Refund`.

- ✅ `2026-11-10` — **Timer never initialised on Studio Play.** `TimeService`
  now iterates players already present at startup.

- ✅ `2026-11-10` — **Trade initiator couldn't act.** Initiator now sees
  `"outgoing"`; only invitee can accept.

- ✅ `2026-11-10` — **Gangs could not recruit.** Invite/accept/decline actions
  and panel UI added.

- ✅ `2026-11-10` — **Missing `trade` rate limit.** Added to `RateLimiter`.

- ✅ `2026-11-10` — **Clock tower overlapped spawn.** Centre tower moved to
  `(0, 20, -150)`.

- ✅ `2026-11-10` — **Leaderboard panel showed stale data.** Panel now applies
  `TS_LeaderboardRequest` result.

## Never claim these

- "Everything works." Only rows that actually ran.
- DataStore persistence verified without a DataStore-enabled run.
- PvP/trade/gang verified with a single client.
- Robux receipts verified while all IDs are `0`.
- Visual UI verified from screenshots the agent could not read.

## New issue format

```
- `KI-NNN` — 🟨/✅ ⛔/⬜ <one-line summary>. Impact: <who/what>.
  Workaround: <if any>. Opened: <date>.
```
