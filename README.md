# Fling Merge

Portrait mobile game: launch orbs with a slingshot into a glass jar. Two orbs of the same
level merge into the next level (7 levels).

**Godot:** 4.7 (GDScript only, no external assets; sounds are synthesized placeholders).

## Run
```bash
godot --path .
```
Or open `project.godot` in Godot 4.7 and press F5. The game starts on the mode-select menu.

## Controls
- Touch (or mouse in the editor): grab the orb in the slingshot, drag back, release. A dotted line previews the flight.
- **II** (top-left) pauses: Resume / Restart / Menu.
- Power-up buttons (bottom-left): Undo, Bomb (then tap/drag in the jar to aim, release to blast; press again to cancel), Slow-Mo, Shuffle.

## Modes
| Mode | Rules |
|---|---|
| Classic | Original game: danger line (2 s) ends the run. Standard orbs only. |
| Time Attack | 120 s countdown (red under 15 s), no danger line, special orbs. Own best score. |
| Relax | No danger line, no timer, special orbs. Restart any time from pause. |
| Campaign | 100 levels on a map, 3 stars each (see below). |
| Challenge | 5 fixed challenges (`scripts/modes/challenges.gd`): objectives, limits, obstacles, rewards (power-ups, granted once). Seeded orb sequence. |

Difficulty (Easy / Normal / Hard, `scripts/systems/difficulty.gd`) changes orb size distribution,
special-orb chance, score multiplier and challenge targets. Normal = original Classic balance.

## Special orbs (`OrbData.SPECIALS`)
- **Bomb**: explodes on first contact, removes nearby orbs, no points, no chain reactions.
- **Rainbow**: merges with any standard orb, using that orb's level.
- **Heavy**: 4x mass, low bounce, merges normally.
- **Bonus** ($): +25 points when merged.

## Obstacles (`scripts/obstacles/obstacle.gd`, challenges and campaign only)
Static wall, bumper, rotating bar, breakable crate (health).

## Campaign (`scripts/campaign/`)
100 levels in 5 worlds of 20: Candy Valley, Crystal Forest, Lava Kingdom, Frozen Galaxy,
Rainbow Universe. Levels are generated from rules in `levels.gd` (the first five are
handcrafted tutorials). Later worlds add special orbs and obstacles. Objectives:
score, merges, make orb level N, break crates, each optionally limited by launches
or time; several can be combined. `objectives.gd` evaluates goals and stars for both
challenges and levels.
- Stars: 1 = clear the level, 2 or 3 = clear it in at most N launches (set per level).
  Replays keep the best result.
- Clearing a level unlocks the next one. Cleared levels can be replayed.

## Progress & rewards (`scripts/systems/progress.gd`, autoload "Progress")
- Merge Coins wallet. Every payout goes through `grant(event_id, reward)`, which pays each
  event id once. The balance can never go negative, and transactions are logged.
- Coins come from: first clear of a level, each newly earned star, every 10 stars,
  daily missions, achievements and challenges.
- Daily missions: 3 a day, picked by date. If the device clock moves backwards, the
  current set is kept.
- Achievements: 10 (`progress_data.gd`).
- Cosmetics (`cosmetics.gd`): orb skins, jar themes, backgrounds and trails. Buy them with
  coins or earn them through stars or achievements. Visual only.
- Saved to `user://progress.cfg` (versioned). The older `save.cfg` keeps its own format and
  now has `[meta] version=3`.

## Save data
`user://save.cfg`: bests per mode, games played, total merges and score, completed challenges,
claimed rewards, power-up stock, volume and mute. Phase 1 saves load unchanged.

## Layout
```
scripts/
  main.gd, orb.gd, slingshot.gd, jar.gd, ui.gd, menu.gd, game_state.gd (autoload), orb_data.gd
  modes/      game_mode.gd (= Classic rules), time_attack_mode.gd, relax_mode.gd,
              challenge_mode.gd, challenges.gd (data)
  systems/    spawn_manager.gd, difficulty.gd, powerup_manager.gd, audio_manager.gd (autoload "Audio")
  obstacles/  obstacle.gd
  campaign/   levels.gd, objectives.gd, campaign_mode.gd
  systems/    progress.gd (autoload), progress_data.gd, cosmetics.gd
  ui_kit.gd   shared UI building blocks
tests/        run_tests.gd (runner), test_case.gd (helpers), test_phase1/2/3.gd
```

## Tests
```bash
godot --headless --path . --script tests/run_tests.gd
```
Prints PASS/FAIL per test and exits with code 1 on any failure. Uses `user://test_save.cfg` and
`user://test_progress.cfg`, so your real saves are untouched. Test files are loaded by the runner at runtime because autoload
names (`GameState`, `Audio`) are not available to a `--script` file at compile time.
