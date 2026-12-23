# Roadmap

Each milestone is done when `just check test e2e` passes with new tests for it.

1. **First run on native.** Done; see "Status" in CLAUDE.md.
2. **Session parameters.** Done; see `live/params.mbt`.
3. **Navigation.** Done; see "Navigation" in README.md. Possible next steps: an
   HTTP redirect when `init` asks for `Load`, and replacing the address without a
   history entry.
4. **Input control.** Per-element debounce and throttle; key filters, so that
   `on_keydown` does not send every key; re-sync a rejected input value.
5. **Dynamic subscriptions.** `subscriptions : (Model) -> Array[Sub[Msg]]`,
   diffed after each update.
6. **Deterministic simulation.** Drive several sessions, a hub and virtual time
   from one seed, with shrinking of failing message logs.
7. **Smaller patches.** Split static markup from dynamic values, as LiveView
   does. Measure frame sizes on real pages first.
8. **Pluggable hub.** A trait, so topics can cross servers.
9. **Publish** 0.1.0 to mooncakes, with a hosted demo and a benchmark.
