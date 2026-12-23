# ratatosk

Live web UIs for MoonBit, in the style of Phoenix LiveView. You write an
Elm-style program; it runs on the server, and the browser gets HTML diffs over a
WebSocket. No JavaScript to write and no API between front end and back end.

Named after the squirrel that carries messages up and down Yggdrasil.

```moonbit
enum Msg { Inc }

fn program() -> @live.Program[Int32, Msg] {
  {
    init: _ => (0, Nothing),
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
just pages     # links, back and forward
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

## Path, query, cookies and headers

`init` receives the parameters of the request, so a page can depend on its URL
and on who is asking:

```moonbit
@server.mount(ctx, "/users/:id", {
  init: params => start(params.path.get("id"), params.cookies.get("session")),
  update, view, subscriptions: [],
})
```

The first paint and the live session are two requests, and `init` runs for each.
Everything in `params` comes from the client: verify it. A session reads them
only once, so logging out elsewhere does not end a session that is open.

## Navigation

Subscribe to `Url` and one program can serve many addresses without reloading.
`Navigate` changes the address; the new one arrives as a message, and so do back
and forward:

```moonbit
update: (msg, model) => match msg {
  Go(url) => (model, Navigate(url))
  Moved(params) => (show(params), Nothing)
},
subscriptions: [Url(params => Moved(params))],
```

A URL that does not fit the program's route is loaded as a new page, as is every
URL if the program has no `Url` subscription. `Load` always loads a new page.
See `examples/pages`.

- Check access in the `Url` handler as well as in `init`: the browser reports
  the address over the socket, where HTTP middleware does not see it.
- `javascript:` and `//host` URLs are refused, but `https://` ones are followed.
  Do not pass on a URL from the query without checking where it leads.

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
