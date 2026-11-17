# Contract: The Look, Between a Phone and Its Watch

**Requirements**: FR-020, FR-022, FR-023, FR-025 | **Decision**: [research.md](../research.md) D-2

## Message

```text
Wire.appearance(AppearancePreference)

AppearancePreference (JSON, keys as below)
  look:      "classic" | "refreshed"     unknown → classic
  revision:  UInt64                      0 = never chosen
  updatedAt: Date (JSONCoding's format)
```

## Who sends it, to whom

| From | To | When |
|---|---|---|
| Phone | Its own watch (`.pairedDevice` scope) | On every change in Settings: `queue` (durable, `transferUserInfo`) and `sendLive` (`sendMessage` when reachable). |
| Phone | Its own watch | Again on `synchronise()` and on a hello from the paired device, if `hasBeenSet`. |
| Watch | — | Never. The watch has no control for it and never authors a value. It may echo nothing. |
| Anyone | Another person's phone or watch (`.sharedSession` scope) | **Never.** `carries(.appearance) == false`; `admits` drops one arriving on a shared link. |

## On receipt

1. Arriving on a non-paired link: dropped by `admits` before `MatchStore` sees it.
2. From the paired device: `appearance = appearance.adopting(incoming)`. If it changed, persist
   it; do not publish. Reply with a hello.
3. The watch's root re-renders in the adopted look on the next frame.

## Compatibility

| Pair | Result |
|---|---|
| New phone, new watch | The watch follows the phone. |
| New phone, older watch | The watch fails to decode `.appearance`, answers a hello and drops it (`MatchStore.handle`). It stays classic, the only look it has. |
| Older phone, new watch | Nothing is sent. The watch keeps its persisted value, or the default if it never had one. |
| Any two phones on a shared match | Each draws its own look; nothing about the look crosses (spec US2-AS3). |

## Never

- In `Wire.snapshot`, `Wire.events`, the match log, History, a preset, the share code or a QR
  link.
- Reset by `resetDisplayForNewMatch()`, `configure`, `resume`, join or leave.

## Tests (RekkertSync, on `CourtHarness` or the existing two-device harness)

- A phone's choice reaches its watch, live and by the durable queue (watch out of reach, then
  back).
- The watch keeps the last adopted look while its phone is away, and across relaunch.
- A shared-session peer neither receives `.appearance` nor accepts one sent to it.
- A higher revision wins; a duplicate delivery changes nothing.
- A new match, resume, join and leave leave `appearance` untouched.
- `Wire` round-trips `.appearance`; an unknown `look` decodes as `classic`.
