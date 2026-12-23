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
