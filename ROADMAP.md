# Roadmap

Each milestone is done when `just check test e2e` passes with new tests for it.

1. **First run on native.** See "Status" in CLAUDE.md. Run `moon fmt`, commit
   the generated `.mbti` files, and fix whatever the real toolchain reports.
2. **Session parameters.** Pass path parameters, query, cookies and headers to
   `init`. Without this there is no auth and no per-user page. It changes
   `Program.init`, so do it before publishing.
3. **Navigation.** `Cmd::Navigate`, `pushState`, and back/forward as messages.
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
