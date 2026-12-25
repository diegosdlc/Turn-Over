# Design

In both neutral escort and flag missions, capturing or destroying the last active piece of either faction wins the encounter immediately for its opponent. This takes priority over flag scores, including a final delivery on the same action. Resolution precedes neutral movement, arena closure and turn changes. A blocked piece still counts as active. Prisoners, reserves and neutrals do not count.

- Destructible terrain remains blocking until an explicit destroy action removes it and moves the attacker onto the cell. Pawns attack diagonally as with pieces; permanent obstacles and encroachment are unchanged. Both factions use identical legal actions.
- Only two neutral types exist: kings and flags. Both use grey geometry, are independently deployed, cannot be controlled by a faction, never attack and never carry into the next level.
- Neutral kings take one step in any direction after the enemy action (or skipped turn), without spending either faction's actions. Reach uses breadth-first search of free cells; flee increases distance from the configured side where possible. Escort missions always use a reach goal: arrival wins, capture or destruction loses.
- Flags are stationary, can be captured but not destroyed. Capturing a free flag moves the attacker to the cell, attaches the flag to it and does not award a point. Every movement (including swaps/shield displacement) updates its position. If the carrier is captured or destroyed, all carried flags automatically transfer to the attacker. A carrier may carry multiple flags.
- Entering the carrier's configured delivery zone automatically deposits the flag. Delivered flags are fixed, non-blocking, faction-marked and cannot be captured again. Multiple flags can be deposited in one zone; one point per deposited flag. Once all flags are deposited, or the game can no longer continue, most delivered flags wins; equal counts draw. Encroachment cannot erase flags/carriers or delivery zones.
- The board displays the carried flag attached to its piece, placed flags, and colored goal cells; the book shows the score. The AI values both delivered flags and carrying/intercepting them. Snapshots/clones preserve all ownership information.
- The additive Godot catalogue `balance/level-mechanics.json` maps campaign level IDs to opt-in mechanics. Leave it empty to retain the current campaign. Define neutral-objective levels with a base CSV victory of elimination, and use the JSON override. Neutrals begin in rows 2–5 (zero-based), outside deployment areas.
- Example flag mission (replace level/obstacle IDs with actual IDs from the CSVs):

```json
{
  "level-id": {
    "destructibleObstacles": ["existing-obstacle-id"],
    "neutrals": [
      {"id":"neutral-flag-a","pieceType":"flag","x":3,"y":4},
      {"id":"neutral-flag-b","pieceType":"flag","x":5,"y":3}
    ],
    "victory":"capture-flags",
    "flagGoals":{"player":[{"x":0,"y":7}],"enemy":[{"x":7,"y":0}]}
  }
}
```

For escort use `"victory":"protect-neutral","neutralId":"neutral-guide"` and a neutral `{"id":"neutral-guide","pieceType":"king","x":3,"y":4,"goal":{"kind":"reach","x":7,"y":0}}`. Goal zones may contain any number of configured cells. Open the dedicated `/lab/` view and select Escoltar rey neutral or Capturar banderas; the latter includes three flags. The QA query parameters remain available for automated regression tests.

The neutral-king lab starts with its objective protected from immediate attack; a regression test examines every legal opening and enemy response to preserve multiple viable ways to begin the escort.
