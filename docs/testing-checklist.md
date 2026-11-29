# Testing Checklist — STEAL A TIME

Status legend: ⬜ not started · 🟨 implemented, not yet run · ✅ passed · ⛔ blocked / can't verify here.

> Never flip a system to ✅ unless you actually ran it in Studio and saw the
> expected result (output log line, visible behavior, or remote round-trip).

Evidence for this pass: log
`C:\Users\Asus\AppData\Local\Roblox\logs\0.748.0.7481526_20261129T161120Z_Studio_6BB20_last.log`
— fresh Studio Play started at `2026-11-29T16:11:51Z` via
`StudioTestService:ExecutePlayModeAsync` and left after ~25s.

## A. Build verification (must always pass)

- ✅ `rojo build default.project.json --output game.rbxl` exits 0.
- ✅ `luau-compile --null src` exits 0 (13 KLOC → 370 KB bytecode).
- ✅ `luau-analyze src` has no diagnostics beyond unknown Roblox globals/types.
- ⬜ `rojo serve` connects from Studio plugin (live sync smoke test).

## B. Boot

- ✅ Server output prints `[[TimeSanctuary]] bootstrap complete` and one
  `started` line for each of 36 services (including `WorldBuilder`).
- ✅ No duplicate service start and no circular require error in the run above.
- ✅ No `failed to start`, `Stack Begin`, or `attempt to` game Lua errors in the
  run above.
- 🟨 Unpublished Studio warns that DataStore is unavailable; this is expected
  and is not a game Lua error. It comes from `ModerationService` ban lookup.
- 🟨 No error spam over a full 5-minute idle session (only ~25s observed).

## C. Core loop (hub → steal → return → upgrade)

- 🟨 Player spawns in hub at (0, 4, 0); timer displays 60s; does not tick in hub.
- 🟨 Player can stand next to the centre clock tower without spawning inside it.
- 🟨 Travel pad prompts `TRAVEL: NPC VILLAGE`; timer decays 0.05/s.
- 🟨 Steal button targets nearest NPC pillar in range → `+X s`, cooldown, feedback.
- 🟨 Timer colours: green >30, yellow ≤30, orange ≤15, red ≤5.
- 🟨 Back in hub decay pauses; timer sync accurate (±0.3s).
- 🟨 Purchase Speed I deducts banked time and raises WalkSpeed.
- 🟨 Bank deposit moves active → banked; withdraw moves banked → active.
- 🟨 Bank cap blocks deposits past the cap; upgrade raises it.

## D. Time death pipeline

- 🟨 Outside-hub time reaching 0 plays TIME'S UP overlay once.
- 🟨 Respawn restores time in hub with comeback bonus when eligible.
- 🟨 Banked-time setback applies with insurance/Second Chance rules.
- 🟨 Respawn protection prevents decay and PvP steals.

## E. Economy systems

- 🟨 Offline earnings appear as `offlinePending` and claim to banked time.
- 🟨 Daily reward claims once per UTC day; streak increments/resets.
- 🟨 Daily day-2 ability / day-4 pet / day-6+ title grant correctly.
- 🟨 Pet purchase, equip and steal multiplier apply.
- 🟨 Bank capacity tier purchase charges the configured cost.
- 🟨 Prestige gates on lived hours and resets/pays out correctly.
- 🟨 Leaderboards populate and refresh every 60s.
- 🟨 Daily quest progress is server-tracked and `TS_QuestClaim` pays once.
- 🟨 Economy graph renders server samples; no client sample is trusted.

## F. Social systems

- 🟨 Gang create/invite/accept/decline/deposit/kick/leave/disband round-trips.
- 🟨 Trade request, dual confirm, atomic swap, cancel and timeout.
- 🟨 Weekday events apply the correct NPC/PvP multiplier.
- 🟨 Group perk uses `player:IsInGroup`; likes/follows claims are rejected.
- ⛔ Real multi-client tests require publishing/Test servers or a second client.

## G. Progression / combat / safety

- 🟨 Tutorial advances through all six steps and grants its reward once.
- 🟨 Dash, stealth and auto-steal respect server cooldowns and caps.
- 🟨 Sword slash selects targets server-side; client target/damage ignored.
- 🟨 Crate rolls use server RNG, config weights and pity.
- 🟨 Overhead tags, kill effects and ragdolls display correctly.
- 🟨 Minigames and parkour award only server-calculated rewards.
- 🔲 Modify client args: fake target/fake price → refused and logged.
- 🔲 Spam each `TS_` remote past its configured bucket → suspect rises.
- 🔲 Double-claim daily/offline/quest → only one payout.
- 🔲 Speed hack / out-of-bounds → corrected and eventually kicked.
- ⛔ Anti-cheat remote validation needs a published/Test-server check.

## H. Persistence

- 🟨 Fresh profile loads with schema v3 defaults.
- 🟨 Purchase/claim → save → rejoin preserves state.
- 🟨 `BindToClose` flushes final writes.
- ⛔ DataStore round-trips require an enabled DataStore/published test.

## I. Performance

- 🔲 Memory stable over 10 minutes on a mid-range mobile client.
- 🔲 No per-frame remote spam; UI updates stay throttled.
- 🔲 12 zones + NPC pools + player decay stay under CPU budget.

## J. Presentation

- ✅ `python tools/build_presentation.py` exits 0 and writes the PowerPoint
  and HTML decks.
- ✅ Both decks contain exactly 10 slides.
- ✅ Browser DOM check found no element outside the 1000×700 viewport.
- 🟨 Human visual review still recommended before presenting.

## K. Battle pass, cosmetics, moderation, analytics (new pass)

- 🟨 New services boot in the evidence log: `AnalyticsService`,
  `CosmeticsService`, `BattlePassService`, `ModerationService`.
- 🟨 Free and premium battle-pass claims use separate `tier_free` /
  `tier_premium` keys; the profile sanitizer caps 24 claim entries.
- 🟨 `TS_BattlePassAction`, `TS_CosmeticsAction`, `TS_ModerationAction` and
  `TS_AnalyticsRequest` have server-only handlers and configured rate buckets.
- 🟨 Client panels consume `TS_BattlePassUpdate`, `TS_CosmeticsUpdate`,
  `TS_ModerationUpdate` and `TS_AnalyticsUpdate`.
- ⛔ Premium claims need a real product ID; staff tools and the live dashboard
  need configured admin IDs/group rank and a player-driven/published test.
- 🟨 Cosmetic purchase/equip, pass claims, reports and analytics refresh were
  not driven by a player in this Studio run.

## Reproduction steps (new builds)

1. `luau-compile --null src`.
2. `rojo build default.project.json --output game.rbxl`.
3. Open `game.rbxl` in Studio.
4. Force Studio foreground, press F5, then read the newest Roblox log.
5. Append evidence to each row you actually run: `✅ @ who/what/when`.
