# Design

- A destructible obstacle remains blocking until an explicit destroy action removes it and moves the attacker onto the cell. Pawns attack diagonally as with pieces; permanent obstacles and encroachment are unchanged. The floating attack menu offers only Destroy. Both factions use identical legal actions.
- Neutral units are grey, deployed independently, cannot be selected, deployed, recruited, attack or destroy obstacles. Each active neutral takes one king-like step after the enemy action (or skipped enemy turn), without spending either faction's actions. Reach uses breadth-first search of free cells; flee increases Chebyshev distance to the closest active member of the configured side, staying put if no improvement. The neutral may not enter occupied, prisoner or blocked cells.
- Both factions may capture or destroy neutrals. Protection fails on capture or destruction, and succeeds on reaching the destination, or surviving the configured rounds for a flee objective. Capture succeeds only if the player captures the target; enemy capture, destruction or arrival at a configured destination is defeat. Eliminating the enemy is not an automatic win in neutral missions. Existing draw rule remains if neither faction can move.
- Search clones and save snapshots carry the same units and obstacles, with deterministic neutral movement in the turn engine. Grey models reuse the existing generic piece geometry. Neutral pieces are never carried to the following level.
- The additive Godot catalogue `balance/level-mechanics.json` maps campaign level IDs to opt-in mechanics. Leave it empty to retain current campaign. Define neutral-objective levels with a base CSV victory of elimination, and use the JSON override. Neutrals begin in rows 2–5 (zero-based), outside deployment areas.
- Example entry (replace the level and obstacle IDs with actual IDs from the CSVs):

```json
{
  "level-id": {
    "destructibleObstacles": ["existing-obstacle-id"],
    "neutrals": [
      {"id":"neutral-guide","pieceType":"pawn","x":3,"y":4,"goal":{"kind":"reach","x":7,"y":0}}
    ],
    "victory":"protect-neutral",
    "neutralId":"neutral-guide"
  }
}
```

For fleeing use `"goal":{"kind":"flee","team":"enemy"}` and specify `"surviveRounds":5` when protecting. `capture-neutral` also supports reach or flee. The objective target must refer to an authored neutral. QA: open the web build with `?qa=synthetic` (manual opponent) or `?qa=ai` (AI opponent) and select Proteger neutral / Capturar neutral; the test board includes a destructible rubble obstacle and an indestructible one.
