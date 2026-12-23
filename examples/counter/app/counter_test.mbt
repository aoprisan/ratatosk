///|
test "clicking changes the count" {
  let sim = @live.Sim::start(@app.program())
  sim.click("inc")
  sim.click("inc")
  sim.click("dec")
  assert_true(sim.model().count == 1)
  assert_true(sim.html().contains("> 1 </strong>"))
}

///|
test "typed text is escaped" {
  let sim = @live.Sim::start(@app.program())
  sim.input("name", "<b>Odin</b>")
  assert_true(sim.html().contains("Hello, &lt;b&gt;Odin&lt;/b&gt;"))
}

///|
test "replaying the log rebuilds the model" {
  let sim = @live.Sim::start(@app.program())
  sim.click("inc")
  sim.input("name", "Freya")
  let model = @app.program().replay(sim.log)
  assert_true(model.count == 1 && model.name == "Freya")
}

///|
test "parameters set the first model" {
  let params = @live.Params(
    path=Map([("name", "Odin")]),
    query=Map([("count", "5")]),
    cookies=Map([("name", "Loki")]),
  )
  let sim = @live.Sim::start(@app.program(), params~)
  sim.click("inc")
  assert_true(sim.model().count == 6 && sim.model().name == "Odin")
  assert_true(@app.program().replay(sim.log, params~).count == 6)
  let sim = @live.Sim::start(
    @app.program(),
    params=@live.Params(
      query=Map([("count", "many")]),
      cookies=Map([("name", "Loki")]),
    ),
  )
  assert_true(sim.model().count == 0 && sim.model().name == "Loki")
}
