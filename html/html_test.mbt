///|
test "text and attributes are escaped" {
  let h : @html.Html[Unit] = @html.p([@html.class("\"><x")], [
    @html.text("<b>&"),
  ])
  assert_true(h.render() == "<p class=\"&quot;&gt;&lt;x\">&lt;b&gt;&amp;</p>")
}

///|
test "children match what a browser would parse" {
  let h : @html.Html[Unit] = @html.p([], [
    @html.text("a"),
    @html.text(""),
    @html.text("b"),
    @html.br([]),
  ])
  guard h is Element(e) else { fail("not an element") }
  assert_true(e.children.length() == 2)
  assert_true(h.render() == "<p>ab<br></p>")
}

///|
test "script URLs are blocked" {
  let h : @html.Html[Unit] = @html.a(
    [@html.href(" java\nscript:alert(1)")],
    [],
  )
  assert_true(h.render() == "<a href=\"#blocked\"></a>")
}

///|
test "map changes the message type" {
  let h : @html.Html[Int32] = @html.button([@html.on_click(20)], [])
  guard h.map(n => (n + 1).to_string()) is Element(e) else {
    fail("not an element")
  }
  guard e.handlers.get("click") is Some(Fixed("21")) else {
    fail("handler was not mapped")
  }
}
