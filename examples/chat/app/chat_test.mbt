///|
test "sending clears the draft and broadcasts" {
  let sim = @live.Sim::start(@app.program())
  sim.input("body", "hi")
  sim.submit("say", { "nick": "Loki", "body": "hi" })
  assert_true(sim.model().draft == "")
  guard sim.cmds.last() is Some(Broadcast("chat", "Loki: hi")) else {
    fail("expected a broadcast")
  }
}

///|
test "reordering keeps patches correct" {
  let sim = @live.Sim::start(@app.program())
  for i in 0..<5 {
    sim.send(Received("line \{i}"))
  }
  sim.fire("newest", "change", Value("true"))
  sim.send(Received("line 5"))
  assert_true(sim.html().contains("<ul id=\"lines\"><li>line 5</li><li>line 4"))
}
