# Gold economy (design rules and numbers)

Status (2027-01-01): gold, streak reward, suicide penalty, prices, buying, refunds, the parent rule, the hotkey slots and the purchase UI (prices on buttons, refusal messages) are implemented and host-validated (see "Implemented" below). Not implemented: the Marcantilism skills, match setup and the vote. Rules come from the owner (2026-12-18). Skill facts come from `docs/skill-tree.svg`.

## Rules
- Gold is separate from `score`. `score` counts kills and is the end-of-match trigger (first to X). Gold is a spendable balance.
- Kill reward: 1 gold. From the 4th consecutive kill on, 2 gold per kill. "Consecutive" = without dying or suiciding.
- Hits are insta-kills. No assists, so slows and similar effects never give gold.
- Suicide (falling off the map and similar): -1 gold, never below 0. The streak resets on death and on suicide.
- The debug key `L` counts as a suicide. Reason: free self-kills would let a player deny opponents their kills.
- Start: 1 gold, so everybody can buy one level-1 root skill at spawn (intended).
- Per match only. Nothing is kept between matches (balance, and no accounts needed).
- Skill cost per level: root skills 1/2/3 gold (levels 1/2/3, total 6), child skills 2/3/4 gold (total 9). More children may be added later.
- A child skill unlocks when its parent is at 3/3 (existing rule in `base_skill_button.gd`).
- Respec: right-click removes a level and refunds its gold in full. It is allowed at any time, also mid fight. The cost is the risk: opening the skill tree (Tab) blinds the player while respeccing. No cooldown. A parent cannot lose levels while a child has points (existing rule).
- Active skills are added to the hotkey bar in purchase order. A refunded active leaves its slot empty and the other skills do not shift. The next bought active takes the first empty slot.
- The hotkey bar will shrink from 11 to about 5 or 6 slots, so players must choose which actives to own.
- Match setup: before the match, players vote for X (score to win). After the vote, a countdown runs during which nobody can move, then the match starts.
- Gold, streaks and score are computed by the host (done 2026-12-28). Gold is private: each player only receives their own balance.

## Marcantilism skills (economy)
All chance based. No "quadruple kills" rule. Every point spent here is not spent on combat, so it is a deliberate risk.
- Greed Is Good: 50% chance for 2x/3x/4x gold on a kill.
- Gambler: 30%/25%/20% chance for no gold, otherwise 2x/2x/3x gold (chance 70%/75%/80%).
- Investor: while you hold a minimum of unspent gold, +1 gold per kill. The minimum is 20/15/10 gold at levels 1/2/3 (not "enough for 3 skills"). +1 doubles a normal kill (1 to 2) and adds 50% to a streak kill (2 to 3).
- All three stack with each other. Assumed order: base reward + Investor bonus, then the Greed and Gambler multipliers (not decided, see open questions).
- Reason for the risk: getting all of them is a huge investment (6 gold per skill, 18 in total) while other players spend on damage/defense skills.

## Assumptions behind the numbers (please correct)
- "1/2/3" means the price of each level, not the total price of the skill. If it were the total, the full tree would cost 83 gold instead of 171.
- Root skills = the 21 first-tier skills, child skills = the 5 dashed ones (Arrow Swap, Quickshot, Explosive Shot, Piercing Shot, Ensnaring Shot).
- Active skills = **15**: Blink, Arrow Swap (uses the last arrow shot only), Dodge, Quickshot, Explosive Shot, Ensnaring Shot, Illusion, Hide, Disguise, Sound Decoy (all Deception except Blur), and all 5 Detection skills (On The Wind, Keen Eyes, Eldritch Sight, Look Beyond, Pixie Dust). Everything else is passive.
- One skill level is enough to own and use an active skill.
- "Tree completion" = the bar is full. Nothing past that point is calculated for actives.

## Numbers
Gold available after n kills in one unbroken streak (including the starting gold): `n + 1` for n <= 3, otherwise `2n - 2`.

| Kills (unbroken streak) | Gold available |
|---|---|
| 5 | 8 |
| 10 | 18 |
| 20 | 38 |
| 30 | 58 |
| 40 | 78 |
| 50 | 98 |

### Full tree (reference)
- 21 roots x 6 + 5 children x 9 = **171 gold**.
- Minimum with perfect play: **87 kills** in one streak (86 kills give 170 gold, one short). With the streak broken before every kill: **170 kills**. Marcantilism skills shorten this.

### Filling the bar (5 or 6 slots)
Each root active costs 1 gold at level 1. Each child needs its parent at 3/3 (6 gold) plus 2 gold for the child. A passive parent (Quickdraw, Multishot, Ethereal Shot) takes no bar slot. Blink is active, so Blink + Arrow Swap uses 2 slots for 8 gold.

Cheapest fill (root actives only):

| Slots | Gold | Kills, one streak | Kills, no streak |
|---|---|---|---|
| 5 | 5 | 4 | 4 |
| 6 | 6 | 4 | 5 |

Most expensive fill (the longest chain of purchases that still ends with a full bar): Quickshot, Explosive Shot and Ensnaring Shot with their passive parents (3 x 8 = 24 gold, 3 slots) + Blink maxed + Arrow Swap (8 gold, 2 slots). With 6 slots, add one root active (1 gold).

| Slots | Gold | Kills, one streak | Kills, no streak |
|---|---|---|---|
| 5 | 32 | 17 | 31 |
| 6 | 33 | 18 | 32 |

The gap between 5 gold and 32 gold is the range of builds. A full bar of children is about 6 times more expensive than a bar of root actives, which pays for stronger but slower-to-reach skills. Economy skills move both numbers down.

### Marcantilism value (expected gold multiplier per kill)
| Skill | Level 1 | Level 2 | Level 3 | Cumulative cost |
|---|---|---|---|---|
| Greed Is Good | 1.5x | 2.0x | 2.5x | 1 / 3 / 6 |
| Gambler | 1.4x | 1.5x | 2.4x | 1 / 3 / 6 |
| Investor | +1 flat (if 20+ gold held) | +1 flat (if 15+ gold held) | +1 flat (if 10+ gold held) | 1 / 3 / 6 |

Payback in kills (cost / expected gain) for Greed Is Good: level 1 about 2 normal kills, level 3 about 4 normal kills or 2 streak kills. All three stack. With Greed and Gambler at level 3 the multiplier is about 6x. With Investor at level 3 on top (base + 1 before the multipliers), a normal kill averages about 12 gold and a streak kill about 18 gold. Investor needs 10 gold held, which competes with buying skills. That is the snowball risk to watch in playtests. Gambler has the same average as Greed but a much wider spread.

## Decided
- When the bar is full, buying another active skill is blocked until a slot is freed by a refund (there is no way to place it in the bar).
- Hotkeys: more `Trigger_Skill_*` actions will be added later (only 1..4 exist today).

## Open questions
1. Investor order of operations: is the +1 added before the Greed/Gambler multipliers (assumed) or after?
2. How X is chosen by vote. Options: (a) list of values, majority pick, ties broken randomly between the tied values or by averaging them; (b) average of all players' choices. Also what happens with 1 player. Needs the lobby/main menu from refactor decision D5.

## Backlog (after the basic interactions work: shooting, movement, dying, aiming)
- Gold and streak display (HUD), not designed yet.
- ~~Host-computed gold, streak, score (D1/D2).~~ Done 2026-12-28.
- ~~Kill plane or y-limit check to detect suicide by falling.~~ Done (`kill_height` -30 m).
- Streak announcements (double kill, triple kill, ...), later.
- ~~Skill purchase UI: costs on buttons, "not enough gold" feedback, bar slots, blocked purchase when the bar is full.~~ Done 2027-01-01 (see below). A plain gold counter exists on the HUD; making the gold and scoreboard look nicer is postponed.

## Implemented (2026-12-28)
- Host-only state in `World.gd`: `gold`, `streak`, `skills` (player -> skill -> level). Missing entries count as `start_gold` (export on the World root; set to 50 in `World.tscn` for testing, the design value is 1).
- Kill: `World.arrow_hit` adds 1 gold (2 from the 4th kill in a row) and resets the victim's streak. Suicide: `World.report_suicide` takes 1 gold (not below 0) and resets the streak.
- The host sends each player only their own balance (`set_my_gold`, by `rpc_id`); the HUD label `Gold` shows it.
- Left click on a skill asks the host (`request_buy`), right click asks for a refund (`request_refund`). The host checks the price, the gold, the max level, the parent rule (child needs its parent at 3/3; a parent cannot be refunded while a child has points), changes the gold and answers with `set_skill_level`. A refused click does nothing visible yet.
- Tests: `dev/buy_test.gd` (prices, refunds, rules) and the gold checks in `dev/watch_death.gd` (`aimkill`, `hostkill`, `suicide`, `streak`).

## Implemented (2026-12-29 to 2027-01-01)
- Hotkey slots (host-owned, `World.slots`, pushed with `set_slot`): a bought active skill takes the first free slot, a refund to 0 empties it without shifting, buying is refused when all 4 slots are full (checked before gold is taken). Actives are the tree buttons with `is_active` ticked.
- Refused clicks now answer the owner with `World.show_message` (shown for 2 s in `GameplayUI/Message`): already at max level, parent skill not maxed, not enough gold (shows the price), no free skill slot, nothing to sell (level 0), child skill still has points. Locked child buttons still send their click so the host can explain.
- Each skill button shows its next price (`Price` label, gold, for example `2●`), computed by the button with the same rule as the host (`level + 1` for roots, `level + 2` for children) and hidden at max level. Display only; the host computes the real price.
- Skills with code: actives Disguise, Blink, Hide, Dodge, Arrow Swap; passives Athlete, Uncanny Reflexes, Blur, Draw Strength. Marcantilism skills have no code yet.
- `start_gold` is still 50 in `World.tscn` for testing; set it back to 1 before a real match.
