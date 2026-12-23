///|
/// Shows one button per item; clicking removes that item.
fn program() -> @live.Program[Array[String], String] {
  {
    init: _ => (["a", "b", "c"], Nothing),
    update: (msg, model) => (model.filter(x => x != msg), Nothing),
    view: model => {
      @html.div(
        [],
        model.map(x => @html.button([@html.on_click(x)], [@html.text(x)])),
      )
    },
    subscriptions: [],
  }
}

///|
fn click(rev : Int32, i : Int32) -> @live.Event {
  { rev, seq: 1, path: [i], name: "click", data: NoData, }
}

///|
test "a late click hits the button the user saw" {
  let (session, _) = @live.Session::start(program(), @live.Params())
  session.dispatch("a") |> ignore
  // Sent while the client still showed revision 0, where index 1 was "b".
  session.receive(click(0, 1)) |> ignore
  assert_true(session.model() == ["c"])
}

///|
test "events that do not resolve are acknowledged and ignored" {
  let (session, _) = @live.Session::start(program(), @live.Params())
  let (frame, _) = session.receive(click(0, 99))
  assert_true(frame == "{\"t\":\"p\",\"r\":0,\"a\":1,\"p\":[]}")
  session.receive(click(12, 0)) |> ignore
  assert_true(session.model().length() == 3)
}

///|
test "frames are validated" {
  let bad = [
    "", "nope", "[]", "{\"t\":\"x\"}", "{\"t\":\"e\",\"r\":-1,\"s\":0,\"p\":[],\"e\":\"click\"}",
    "{\"t\":\"e\",\"r\":0,\"s\":0,\"p\":[\"0\"],\"e\":\"click\"}",
  ]
  for text in bad {
    let ok = try {
      @live.ClientFrame::parse(text) |> ignore
      true
    } catch {
      _ => false
    }
    guard !ok else { fail("accepted \{text}") }
  }
  let text = "{\"t\":\"e\",\"r\":3,\"s\":4,\"p\":[0,1],\"e\":\"submit\",\"v\":{\"a\":\"b\"}}"
  guard @live.ClientFrame::parse(text)
    is Event({ rev: 3, seq: 4, path: [0, 1], name: "submit", data: Form(f), }) else {
    fail("event was not decoded")
  }
  assert_true(f.get("a") == Some("b"))
}

///|
/// Shows its URL.
fn located() -> @live.Program[String, String] {
  {
    init: params => (params.url, Nothing),
    update: (msg, _) => (msg, Nothing),
    view: model => @html.p([], [@html.text(model)]),
    subscriptions: [Url(params => params.url)],
  }
}

///|
test "a new address becomes a message and is acknowledged once" {
  let (session, _) = @live.Session::start(located(), @live.Params(url="/a"))
  let (frame, _) = session.navigate(4, @live.Params(url="/b"))
  assert_true(
    frame == "{\"t\":\"p\",\"r\":1,\"a\":4,\"p\":[[\"t\",[0],\"/b\"]]}",
  )
  // A program that does not listen still acknowledges.
  let (session, _) = @live.Session::start(program(), @live.Params())
  let (frame, _) = session.navigate(1, @live.Params(url="/b"))
  assert_true(frame == "{\"t\":\"p\",\"r\":0,\"a\":1,\"p\":[]}")
}

///|
test "a resumed session catches up with the address" {
  let (session, _) = @live.Session::start(located(), @live.Params(url="/a"))
  session.catch_up(@live.Params(url="/a")) |> ignore
  assert_true(session.mount_frame("k").contains("\"r\":0"))
  session.catch_up(@live.Params(url="/b")) |> ignore
  assert_true(session.model() == "/b")
  assert_true(session.mount_frame("k").contains("<p>/b</p>"))
}

///|
test "address frames are decoded" {
  assert_true(
    @live.ClientFrame::parse("{\"t\":\"n\",\"s\":2,\"u\":\"/a?b\"}")
    is Moved(2, "/a?b"),
  )
  assert_true(
    @live.ClientFrame::parse("{\"t\":\"hello\",\"k\":null,\"u\":\"/a\"}")
    is Hello({ token: None, url: Some("/a"), }),
  )
}
