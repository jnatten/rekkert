# Contract: Picks on the Wire

**Feature**: [../spec.md](../spec.md) · **Decisions**: [../research.md](../research.md) (D-1, D-8)

## The event

`pickRound` is a new `EventKind` case, encoded the way Swift encodes enum cases, as every other
case is:

```json
{ "pickRound": { "round": 0, "at": 787000000.12, "placed": {
    "courts": [ { "a": ["<C>", "<B>"], "b": ["<A>", "<D>"] } ],
    "sitOuts": [] } } }
```

- `round`: the index being picked.
- `at`: when the round starts, if the pick appends it. It may be absent.
- `placed`: one court, plus the bench. It has the same shape as `nextRound`'s `placed`.

An older build cannot decode the case. It keeps the event as `.unrecognised` and passes it on
unchanged, so the log stays whole, but it folds nothing from it. That is why older builds are
kept off (below).

## `lineup` on points

`.point` gains one optional key, `lineup`: the round's `picks` as the device that
scored saw it (research D-12).

```json
{ "point": { "round": 0, "court": 0, "team": "a", "lineup": 1 } }
```

- **When it is written**: only for a friendly round with a pick standing, so every other point
  encodes as today.
- **When absent**: it reads as 0.
- **Older builds**: an older build decodes the point and ignores the key. Its own points carry
  none, which is right, because it never applies a pick.
- **Relaying**: re-encoded by an older build, the key is lost. No point with a `lineup` above 0
  passes through one, because the gate below keeps older builds off once a pick stands.

## Stored fields

| Value | Key | Written | Read by an older build |
|---|---|---|---|
| `FriendlyRound` | `picks` | only when above 0 | ignored |
| `FriendlyRound` | `earlierLineups` | only when not empty | ignored |
| `.point` | `lineup` | only for a round with a pick standing | ignored |
| `ShareAccessTable` | `hostProtocol` | by a host on protocol 5 or later | ignored |

A friendly with no picks encodes byte for byte as today, in `active.json`, in History and in
the log.

## Protocol 5

`Wire.sharingProtocol` goes from 4 to 5. `SessionState.sharingProtocolNeeded` is 5 for a
friendly with any picked round, for as long as one stands. If a point cancels every pick, the
need falls back (research D-8, D-12).

| Device | Speaks | On a friendly with a picked round |
|---|---|---|
| Guest phone, 1.1 | 1 | Turned away by the host, told the match is full (today's refusal for 1). |
| Guest phone, 1.2 to this build's predecessor | 2–4 | Turned away by the host and told to update (`needsUpdate`). |
| The host's or a guest's own watch | < 5 | Its phone holds the friendly back from it and shows "Update Rekkert on your Apple Watch to follow this friendly there." |
| Any of the above, before the first pick | any | Unaffected. The gate acts when the first `pickRound` folds. |

**Who may record a pick**, so that no new device ever records one an older peer would drop:

| Recorder | Condition beyond `canRunRounds` |
|---|---|
| Host's phone | none. Older guests and an older own watch are turned away or held back. |
| Guest phone | the host's hello said 5 or more |
| Watch of a host or solo phone | its phone's hello said 5 or more |
| Watch of a guest phone | its phone's hello said 5 or more, and the forwarded `ShareAccessTable.hostProtocol` is 5 or more |

The host turns older guests away as soon as the picked round folds. Until then the older guest
has kept the drawn teams for the round in play, but it is never left scoring them (FR-013).

## Ordering and races

The fold is the same on every device (research D-1). A pick:
- applies to the round in play only while nothing is scored in it;
- applies to the next round whether or not a draw got there first, as long as that round is
  unplayed;
- is turned away by a placement that no longer fits the players;
- is cancelled by a later-folded point whose `lineup` is lower than the round's
  `picks`, meaning it was scored by a device that had not received the pick. The round goes
  back to the line-up that device was scoring.

Undo of a `pickRound` removes it from the fold, which restores whatever it replaced.
