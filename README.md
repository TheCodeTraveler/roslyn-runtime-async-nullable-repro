# roslyn-runtime-async-nullable-repro

With `runtime-async=on`, awaiting a `Task?` reports CS8604 (against `AsyncHelpers.Await`) instead of CS8602, and the task is not marked not-null afterwards, so later uses warn again.

## Repro

One command (prints 4 warnings: 3x CS8604, 1x CS8602):

```bash
dotnet build -c Release -p:RuntimeAsync=on --no-incremental
```

`-p:RuntimeAsync=off` (the default build) prints the classic 2x CS8602 instead.

Scripted legs that compare against the expected files:

```bash
dotnet restore
./run-leg.sh off expected/off.txt results/control   # classic async: exit 0
./run-leg.sh on  expected/on-bug.txt results/bug    # runtime async: exit 0 = bug shown
```

Versions: SDK 11.0.100 (latest, 2026-11-10, pinned in `global.json`), Roslyn 5.12.0-1.26529.118 (297acf93), net11.0. Runtime async is opt-in in .NET 11 (`Features=runtime-async=on`), so the off leg is the default build. Same source in both legs; only `-p:RuntimeAsync` differs.

## Observed vs expected

| | runtime-async=off (expected) | runtime-async=on (observed) |
|---|---|---|
| `await t;` (t is `Task?`) | CS8602 | CS8604 "parameter 'task' in 'void AsyncHelpers.Await(Task task)'" |
| second `await t;` | none | CS8604 again |
| `t.IsCompleted` after `await t` | none | CS8602 |

Also: `#pragma`/`NoWarn`/`WarningsAsErrors` entries for CS8602 stop applying, so flipping the switch can break a warnings-as-errors build.

## Legs

- Control: runtime async off, must produce exactly the 2 expected CS8602 warnings.
- Bug: runtime async on, must produce exactly the 4 warnings in `expected/on-bug.txt`.
- Each leg fails if the build did not succeed. CI is green only when both match; the job summary lists each leg.
- Fix leg: none. The fix is in the compiler, not applicable from user code.

CI: https://github.com/TheCodeTraveler/roslyn-runtime-async-nullable-repro/actions/runs/45944906410 (green = both legs print exactly their expected warnings)
Upstream issue: https://github.com/dotnet/roslyn/issues/86715

## Root cause and fix

`NullableWalker.VisitAwaitableInfo` (`GetAwaiter is null` branch) visits the lowered `AsyncHelpers.Await(operand)` call, so the operand gets an argument check (CS8604) and no state is learned. The classic branch visits `GetAwaiter()` as a receiver (CS8602, marks not-null). Fix: in that branch, check the operand as a receiver first, then visit the call.
