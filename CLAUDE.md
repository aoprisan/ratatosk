# ratatosk

Server-driven live UI for MoonBit. Read README.md for what it does,
docs/protocol.md before touching client or wire code, ROADMAP.md for what's next.

## Commands

`just` runs check and test. `just e2e` runs the browser tests. `just embed` after
any edit to `client/ratatosk.js`: the server serves the copy embedded in
`server/client_js.mbt`, and `just check` fails when it is stale.

## Architecture

`html` <- `diff` <- `live` <- `server`. Only `server` does I/O; the others are
pure and must keep building on every target, so tests need no sockets.

`Session` takes decoded events and returns text frames plus a `Cmd`. `server`
moves frames and runs commands, and holds no UI logic.

## Invariants

- `apply(old, diff(old, new)) == new`. The random-tree test in `diff` checks it.
  `diff/apply.mbt` is the reference for what `client/ratatosk.js` must do.
- The browser never sends a message value, only a position in a revision.
- Trees are immutable after construction: old revisions are still in use.
- All dynamic text goes through `escape_to`. There is no raw HTML node; adding
  one needs a design for diff positions and for XSS.
- Every client event and address report gets exactly one `p` frame, or `value` handling breaks.
- The Origin check in `Live::allows` stops other sites from opening sockets with
  the user's cookies. Resume tokens come from `@env.rand`, a secure source.
- `Params` is untrusted input. Script and socket URLs built from the request path
  go through `base_of`, or `//host` paths would load scripts from other sites.
- URLs for the browser to follow go through `target_of`, which refuses scripts.
- The browser owns the address. The model changes only after the client reports
  it, so the two cannot drift apart when a connection drops.
- Session inboxes and client frames are bounded. Keep it that way.

## MoonBit notes

The language is changing fast. Trust the installed toolchain and
`~/.moon/lib/core` over memory. As of 1.0.0-rc3:

- Manifests are `moon.mod` and `moon.pkg`, not the older `.json` files.
- `init` is reserved for the package initialiser; examples use `start`.
- `resume` is a reserved word.
- Integer APIs use `Int32`. `String::to_lower` returns `String`.
- `moonbitlang/core/async` is experimental and must be listed under
  `allow-experimental-packages`. `moonbitlang/async` is its predecessor: do not
  mix them.

## Status

Tested on Linux x86_64 with moonc 1.0.0-rc3 (2026-12-22) and MoonBack 0.10.0:

- `just check test` passes, and `moon fmt --check` is clean;
- all unit tests pass on native, js, wasm and wasm-gc;
- `just e2e` passes in Chromium against the native servers.

Not tried yet: macOS and release builds.

Run `moon info && moon fmt` after changing a public API, and commit the
generated `pkg.generated.mbti` files.
