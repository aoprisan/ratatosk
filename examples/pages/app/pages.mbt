///|
pub(all) enum Msg {
  Go(String)
  Leave(String)
  Moved(@live.Params)
}

///|
pub struct Model {
  item : Int32
  /// How often the address changed without starting a new session.
  moves : Int32
}

///|
/// Pages that link to each other without reloading. Serve it at `/item/:id`.
pub fn program() -> @live.Program[Model, Msg] {
  {
    init: params => ({ item: item_of(params), moves: 0, }, Nothing),
    update: (msg, model) => {
      match msg {
        Go(url) => (model, Navigate(url))
        Leave(url) => (model, Load(url))
        Moved(params) =>
          ({ item: item_of(params), moves: model.moves + 1, }, Nothing)
      }
    },
    view,
    subscriptions: [Url(params => Moved(params))],
  }
}

///|
fn item_of(params : @live.Params) -> Int32 {
  match params.path.get("id") {
    Some(id) => @string.parse_int(id) catch { _ => 1 }
    None => 1
  }
}

///|
fn view(model : Model) -> @html.Html[Msg] {
  let next = "/item/\{model.item + 1}"
  @html.main_([], [
    @html.h1([], [@html.text("Item \{model.item}")]),
    @html.p([@html.id("moves")], [@html.text("\{model.moves} moves")]),
    // With a real `href`, the link can also be opened in a new tab.
    @html.a([@html.id("next"), @html.href(next), @html.on_click(Go(next))], [
      @html.text("Next"),
    ]),
    @html.button([@html.id("home"), @html.on_click(Go("/"))], [
      @html.text("Home"),
    ]),
    @html.button([@html.id("reload"), @html.on_click(Leave(next))], [
      @html.text("Next, as a new page"),
    ]),
  ])
}
