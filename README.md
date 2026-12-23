# ratatosk

Live web UIs for MoonBit, in the style of Phoenix LiveView. You write an
Elm-style program; it runs on the server, and the browser gets HTML diffs over a
WebSocket. No JavaScript to write and no API between front end and back end.

Named after the squirrel that carries messages up and down Yggdrasil.

```moonbit
enum Msg { Inc }

fn program() -> @live.Program[Int32, Msg] {
  {
    init: () => (0, Nothing),
    update: (msg, n) => match msg { Inc => (n + 1, Nothing) },
    view: n => @html.button([@html.on_click(Inc)], [@html.text(n.to_string())]),
    subscriptions: [],
  }
}

async fn main {
  let app = @moonback.App(ctx => @server.mount(ctx, "/", program()))
  defer app.close()
  app.serve(@moonback.listen(port=3000))
}
```

## Run it

Needs MoonBit 1.0.0-rc1 or later (MoonBack 0.10 and `moonbitlang/core/async`).

```sh
moon update
just check test
just counter   # http://127.0.0.1:3000
just chat      # open it in two tabs
just e2e       # browser tests; needs Node and Chrome
```

## What it does

- **Clients cannot forge messages.** Handlers stay on the server. The browser
  reports "click at position 2.0.1 of revision 7", and the server looks that up
  in the tree it rendered for revision 7.
- **Late clicks hit the right button**, because events resolve against the view
  the user was looking at, not the latest one.
- **Typing is never overwritten** by a reply to an older keystroke.
- **Dropped connections resume** the same session for up to 60 seconds.
- **Keyed lists move DOM nodes**, so focus and scroll survive reordering.
- **Testing without a browser.** `Sim` clicks through a program in a unit test
  and checks on every step that the patches reproduce the view. The message log
  can be replayed.

```moonbit
test {
  let sim = @live.Sim::start(@app.program())
  sim.click("inc")
  assert_true(sim.model().count == 1)
  assert_true(@app.program().replay(sim.log).count == 1)
}
```

## Packages

| Package  | Contents                                      | Targets |
| -------- | --------------------------------------------- | ------- |
| `html`   | HTML tree, attributes, events, rendering      | all     |
| `diff`   | tree diff, wire encoding, reference `apply`   | all     |
| `live`   | `Program`, `Cmd`, `Sub`, `Session`, `Sim`     | all     |
| `server` | MoonBack routes, sockets, topics, resume      | native  |

## Known limits

- Reloading the page starts a new session. So does a server restart.
- Commands and broadcasts are lost while a browser is disconnected.
- `Hub` is in-process: one server only.
- Write `<tbody>` explicitly, and do not nest block elements in `<p>`: browsers
  repair such markup, and diff positions would no longer match.
- If `update` rejects input so that the view does not change, the browser keeps
  showing what the user typed.
- `script` and `style` elements are not allowed inside a view.
