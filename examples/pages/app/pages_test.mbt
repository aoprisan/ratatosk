///|
test "following a link asks for the next page" {
  let sim = @live.Sim::start(
    @app.program(),
    params=@live.Params(path=Map([("id", "7")])),
  )
  sim.click("next")
  assert_true(sim.cmds.last() is Some(Navigate("/item/8")))
  // The model follows once the browser reports its new address.
  assert_true(sim.model().item == 7)
  sim.navigate(@live.Params(path=Map([("id", "8")])))
  assert_true(sim.model().item == 8 && sim.model().moves == 1)
}
