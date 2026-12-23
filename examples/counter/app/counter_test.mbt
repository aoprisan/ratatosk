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
