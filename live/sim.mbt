///|
/// Drives a program in tests, without a server or a browser.
///
/// Every step also checks that the patches sent to the browser would really
/// produce the new view, so ordinary app tests exercise the diff as well.
pub struct Sim[Model, Msg] {
  priv session : Session[Model, Msg]
  priv mut dom : @html.Html[Msg]
  /// Messages so far, ready for `Program::replay`.
  log : Array[Msg]
  /// Commands requested so far. They are not run: send their results yourself.
  cmds : Array[Cmd[Msg]]
}

///|
pub fn[Model, Msg] Sim::start(
  program : Program[Model, Msg],
  params~ : Params = Params(),
) -> Sim[Model, Msg] {
  let (session, cmd) = Session::start(program, params)
  { session, dom: session.view(), log: [], cmds: [cmd], }
}

///|
pub fn[Model, Msg] Sim::send(self : Sim[Model, Msg], msg : Msg) -> Unit {
  self.log.push(msg)
  let (patches, cmd) = self.session.step(msg)
  self.cmds.push(cmd)
  self.dom = @diff.apply(self.dom, patches)
  guard self.dom.same_dom(self.session.view()) else {
    abort("ratatosk: patches do not reproduce the view")
  }
}

///|
pub fn[Model, Msg] Sim::model(self : Sim[Model, Msg]) -> Model {
  self.session.model()
}

///|
/// The page as the browser would show it.
pub fn[Model, Msg] Sim::html(self : Sim[Model, Msg]) -> String {
  self.dom.render()
}

///|
/// Clicks the element with this `id`.
pub fn[Model, Msg] Sim::click(
  self : Sim[Model, Msg],
  id : String,
) -> Unit raise {
  self.fire(id, "click", NoData)
}

///|
/// Types into the element with this `id`.
pub fn[Model, Msg] Sim::input(
  self : Sim[Model, Msg],
  id : String,
  value : String,
) -> Unit raise {
  self.fire(id, "input", Value(value))
}

///|
/// Submits the form with this `id`.
pub fn[Model, Msg] Sim::submit(
  self : Sim[Model, Msg],
  id : String,
  form : Map[String, String],
) -> Unit raise {
  self.fire(id, "submit", Form(form))
}

///|
/// Fires any event on the element with this `id`. Fails if there is no such
/// element or it has no matching handler.
pub fn[Model, Msg] Sim::fire(
  self : Sim[Model, Msg],
  id : String,
  name : String,
  data : Data,
) -> Unit raise {
  guard find(self.session.view(), id, []) is Some(path) else {
    fail("no element with id \{id}")
  }
  let event = { rev: self.session.rev, seq: 0, path, name, data, }
  guard self.session.resolve(event) is Some(msg) else {
    fail("element \{id} does not handle this \{name}")
  }
  self.send(msg)
}

///|
/// Reports a new address, as the browser does after `Navigate` or when the user
/// goes back. Fails if the program does not subscribe to `Url`.
pub fn[Model, Msg] Sim::navigate(
  self : Sim[Model, Msg],
  params : Params,
) -> Unit raise {
  guard self.session.program.url_msg(params) is Some(msg) else {
    fail("the program does not subscribe to Url")
  }
  self.send(msg)
}

///|
fn[Msg] find(
  node : @html.Html[Msg],
  id : String,
  path : Array[Int32],
) -> Array[Int32]? {
  guard node is Element(e) else { return None }
  if e.attrs.get("id") == Some(id) {
    return Some(path)
  }
  for i, child in e.children {
    if find(child, id, [..path, i]) is Some(found) {
      return Some(found)
    }
  }
  None
}
