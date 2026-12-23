///|
pub(all) enum Msg {
  Draft(String)
  Send(Map[String, String])
  Received(String)
  Newest(Bool)
  Tick
}

///|
pub struct Model {
  nick : String
  draft : String
  lines : Array[(Int32, String)]
  newest_first : Bool
  uptime : Int32
}

///|
let topic : String = "chat"

///|
/// Everyone connected to the same hub shares one room.
pub fn program() -> @live.Program[Model, Msg] {
  {
    init: start,
    update,
    view,
    subscriptions: [Topic(topic, s => Received(s)), Every(1000, Tick)],
  }
}

///|
fn start(_params : @live.Params) -> (Model, @live.Cmd[Msg]) {
  ({ nick: "", draft: "", lines: [], newest_first: false, uptime: 0, }, Nothing)
}

///|
fn update(msg : Msg, model : Model) -> (Model, @live.Cmd[Msg]) {
  match msg {
    Draft(draft) => ({ ..model, draft, }, Nothing)
    Send(form) => {
      let nick = form.get("nick").unwrap_or("")
      let body = form.get("body").unwrap_or("")
      if body.is_empty() {
        return ({ ..model, nick, }, Nothing)
      }
      let who = if nick.is_empty() { "anon" } else { nick }
      // The line comes back through the topic, for the sender as well.
      ({ ..model, nick, draft: "", }, Broadcast(topic, who + ": " + body))
    }
    Received(line) => {
      let next = match model.lines.last() {
        Some((n, _)) => n + 1
        None => 0
      }
      let lines = [..model.lines, (next, line)]
      if lines.length() > 100 {
        lines.remove(0) |> ignore
      }
      ({ ..model, lines, }, Nothing)
    }
    Newest(newest_first) => ({ ..model, newest_first, }, Nothing)
    Tick => ({ ..model, uptime: model.uptime + 1, }, Nothing)
  }
}

///|
fn view(model : Model) -> @html.Html[Msg] {
  let lines = model.lines.map(line => {
    @html.li([@html.key(line.0.to_string())], [@html.text(line.1)])
  })
  if model.newest_first {
    lines.rev_in_place()
  }
  @html.main_([], [
    @html.h1([], [@html.text("Yggdrasil chat")]),
    @html.p([@html.id("uptime")], [
      @html.text("Connected for " + model.uptime.to_string() + " s"),
    ]),
    @html.label([], [
      @html.input([
        @html.id("newest"),
        @html.type_("checkbox"),
        @html.checked(model.newest_first),
        @html.on_change(v => Newest(v == "true")),
      ]),
      @html.text(" Newest first"),
    ]),
    @html.ul([@html.id("lines")], lines),
    @html.form([@html.id("say"), @html.on_submit(f => Send(f))], [
      @html.input([
        @html.name("nick"),
        @html.placeholder("Nick"),
        @html.value(model.nick),
      ]),
      @html.input([
        @html.id("body"),
        @html.name("body"),
        @html.placeholder("Message"),
        @html.value(model.draft),
        @html.on_input(s => Draft(s)),
      ]),
      @html.button([], [@html.text("Send")]),
    ]),
  ])
}
