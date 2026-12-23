///|
pub(all) enum Msg {
  Inc
  Dec
  Named(String)
}

///|
pub struct Model {
  count : Int32
  name : String
}

///|
pub fn program() -> @live.Program[Model, Msg] {
  { init: start, update, view, subscriptions: [], }
}

///|
/// The name comes from the path or a cookie, and the count from the query.
fn start(params : @live.Params) -> (Model, @live.Cmd[Msg]) {
  let name = match params.path.get("name") {
    Some(name) => name
    None => params.cookies.get("name").unwrap_or("")
  }
  let count = match params.query.get("count") {
    Some(s) => @string.parse_int(s) catch { _ => 0 }
    None => 0
  }
  ({ count, name, }, Nothing)
}

///|
fn update(msg : Msg, model : Model) -> (Model, @live.Cmd[Msg]) {
  let model = match msg {
    Inc => { ..model, count: model.count + 1, }
    Dec => { ..model, count: model.count - 1, }
    Named(name) => { ..model, name, }
  }
  (model, Nothing)
}

///|
fn view(model : Model) -> @html.Html[Msg] {
  let who = if model.name.is_empty() { "stranger" } else { model.name }
  @html.main_([], [
    @html.h1([], [@html.text("Hello, " + who)]),
    @html.input([
      @html.id("name"),
      @html.placeholder("Your name"),
      @html.value(model.name),
      @html.on_input(s => Named(s)),
    ]),
    @html.p([], [
      @html.button(
        [@html.id("dec"), @html.disabled(model.count == 0), @html.on_click(Dec)],
        [@html.text("-")],
      ),
      @html.strong([@html.id("count")], [
        @html.text(" " + model.count.to_string() + " "),
      ]),
      @html.button([@html.id("inc"), @html.on_click(Inc)], [@html.text("+")]),
    ]),
  ])
}
