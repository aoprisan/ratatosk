///|
/// A side effect requested by `update`. The runtime performs it, so `update`
/// itself stays pure and can be replayed.
pub(all) enum Cmd[Msg] {
  Nothing
  Batch(Array[Cmd[Msg]])
  /// Runs in the background; its result comes back as a message. An error is
  /// logged and dropped, so turn expected failures into messages yourself.
  Perform(async () -> Msg)
  /// Sends a payload to every session subscribed to the topic, including this
  /// one.
  Broadcast(String, String)
}

///|
/// A source of messages that lasts as long as the connection.
pub(all) enum Sub[Msg] {
  /// Payloads broadcast on a topic.
  Topic(String, (String) -> Msg)
  /// A message every `n` milliseconds.
  Every(Int32, Msg)
}

///|
/// An Elm-style program that runs on the server, once per connected browser.
///
/// `update` and `view` must be pure: replay and event resolution rely on it.
///
/// `init` must be pure too. It runs twice per visit, for the first paint and
/// for the live session, and only the second run's command is performed. It is
/// not run again when a dropped connection resumes.
pub(all) struct Program[Model, Msg] {
  init : (Params) -> (Model, Cmd[Msg])
  update : (Msg, Model) -> (Model, Cmd[Msg])
  view : (Model) -> @html.Html[Msg]
  subscriptions : Array[Sub[Msg]]
}

///|
/// Folds a message log into the model it produces. Commands are ignored: their
/// results are already in the log, as messages. Pass the `params` the session
/// was started with.
pub fn[Model, Msg] Program::replay(
  self : Program[Model, Msg],
  log : Array[Msg],
  params~ : Params = Params(),
) -> Model {
  let mut model = (self.init)(params).0
  for msg in log {
    model = (self.update)(msg, model).0
  }
  model
}
