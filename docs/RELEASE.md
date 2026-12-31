# Release

How the game goes from development to a public server. Publishing, permissions and every flag below are Daniel's;
this page only says what to do once he says go. What still blocks launch: docs/RELEASE_BLOCKERS.md.

## The release profile

`tests/release.spec.luau` lists, by name, everything that could reach a public server and shouldn't.

| Run | What it does |
|---|---|
| `lune run tests/run release` | Development, and part of the normal suite. Development flags may be on, but each must be known to the spec and behind its gate (`IsStudio()` or `PhysicsTestAccess.canTest`) |
| `lune run tests/run release RELEASE` | Release. Fails while anything development-only could reach a public server, naming each one, and prints the choices still open. `RELEASE=1` in the environment does the same for the whole suite |

Today (2026-12-30) RELEASE fails on four names, all opened by one flag: `Debug.PhysicsTestLive`, `Debug.Coach`,
`Debug.TestCoins` and `Abilities.Dev`. That is expected until launch.

### The flip

1. In `src/Shared/Config.luau`, section `Debug`: `PhysicsTestLive = true` → `false`. This is the only change needed.
   `Coach`, `PhysicsTest` and `TestCoins` can stay as they are: outside Studio they all go through
   `PhysicsTestAccess.canTest`, which then refuses everyone, the owner included. Studio testing keeps working.
2. Leave `Debug.TestStore` **on**. Off, a Studio playtest would read and write real players' records; the check fails
   if it's off. It does nothing in a published server, which always uses the real DataStore.
3. Leave `Abilities.DevOnly` **on** unless Daniel approves the storyboard abilities. Off, every player can use them.
4. Run `lune run tests/run release RELEASE`: it must pass. Then the whole suite, lint and the type check.

### Choices the check prints but doesn't fail on

These don't leak anything; they decide what players get, and they're Daniel's.

| Flag | As it is today | What it means at launch |
|---|---|---|
| `Tutorial.TestersOnly` | on | With `PhysicsTestLive` off, **nobody** in a public server gets the tutorial. GAME_SPEC wants every new player to, so it has to be turned off for launch once Daniel OKs the flow |
| `Progress.Coins.PersistRepeats` | off | Changing servers resets the repeat rule (PROGRESSION.md "Across servers") |
| `Progress.Coins.PersistForfeits` | off | Changing servers resets the 3-a-day forfeit cap |

### Adding a development flag

A new key in `Config.Debug` fails the normal suite until it's added to the spec's `DEBUG` list with its gate.
