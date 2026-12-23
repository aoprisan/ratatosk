///|
/// A message from the client that does not follow the protocol. The server
/// closes the connection.
pub(all) suberror ProtocolError {
  ProtocolError(String)
}

///|
/// How many rendered trees are kept to resolve events from a client that has
/// not seen the latest render yet.
const HISTORY = 32

///|
/// The state of one connected browser. It does no I/O: text frames go in, text
/// frames and commands come out.
struct Session[Model, Msg] {
  program : Program[Model, Msg]
  mut model : Model
  mut view : @html.Html[Msg]
  mut rev : Int32
  mut ack : Int32
  /// The address the model was last told about.
  mut url : String
  history : Array[(Int32, @html.Html[Msg])]
}

///|
pub fn[Model, Msg] Session::start(
  program : Program[Model, Msg],
  params : Params,
) -> (Session[Model, Msg], Cmd[Msg]) {
  let (model, cmd) = (program.init)(params)
  let view = (program.view)(model)
  (
    {
      program,
      model,
      view,
      rev: 0,
      ack: 0,
      url: params.url,
      history: [(0, view)],
    },
    cmd,
  )
}

///|
pub fn[Model, Msg] Session::model(self : Session[Model, Msg]) -> Model {
  self.model
}

///|
pub fn[Model, Msg] Session::view(self : Session[Model, Msg]) -> @html.Html[Msg] {
  self.view
}

///|
/// The frame that (re)creates the whole page, sent first on every connection.
///
/// Event sequence numbers restart at zero with each connection.
pub fn[Model, Msg] Session::mount_frame(
  self : Session[Model, Msg],
  token : String,
) -> String {
  self.ack = 0
  self.history.clear()
  self.history.push((self.rev, self.view))
  let frame : Json = {
    "t": "m",
    "r": Json::number(self.rev.to_double()),
    "k": Json::string(token),
    "h": Json::string(self.view.render()),
  }
  frame.stringify()
}

///|
/// Runs `update` and returns the patches for the new view, with the command.
pub fn[Model, Msg] Session::step(
  self : Session[Model, Msg],
  msg : Msg,
) -> (Array[@diff.Patch[Msg]], Cmd[Msg]) {
  let (model, cmd) = (self.program.update)(msg, self.model)
  let view = (self.program.view)(model)
  let patches = @diff.diff(self.view, view)
  self.model = model
  self.view = view
  self.rev += 1
  self.history.push((self.rev, view))
  if self.history.length() > HISTORY {
    self.history.remove(0) |> ignore
  }
  (patches, cmd)
}

///|
/// Like `step`, with the patches encoded as a frame for the client.
pub fn[Model, Msg] Session::dispatch(
  self : Session[Model, Msg],
  msg : Msg,
) -> (String, Cmd[Msg]) {
  let (patches, cmd) = self.step(msg)
  (self.patch_frame(patches), cmd)
}

///|
fn[Model, Msg] Session::patch_frame(
  self : Session[Model, Msg],
  patches : Array[@diff.Patch[Msg]],
) -> String {
  let frame : Json = {
    "t": "p",
    "r": Json::number(self.rev.to_double()),
    "a": Json::number(self.ack.to_double()),
    "p": Json::array(patches.map(p => p.encode())),
  }
  frame.stringify()
}

///|
/// Handles an event frame from the client.
///
/// An event that no longer resolves (its tree has left the history, or has no
/// such handler) is acknowledged and otherwise ignored.
pub fn[Model, Msg] Session::receive(
  self : Session[Model, Msg],
  event : Event,
) -> (String, Cmd[Msg]) {
  self.ack = event.seq
  match self.resolve(event) {
    Some(msg) => self.dispatch(msg)
    None => (self.patch_frame([]), Nothing)
  }
}

///|
/// Handles a new address reported by the client.
pub fn[Model, Msg] Session::navigate(
  self : Session[Model, Msg],
  seq : Int32,
  params : Params,
) -> (String, Cmd[Msg]) {
  self.ack = seq
  self.url = params.url
  match self.program.url_msg(params) {
    Some(msg) => self.dispatch(msg)
    None => (self.patch_frame([]), Nothing)
  }
}

///|
/// Acknowledges a client frame that has no effect.
pub fn[Model, Msg] Session::ignore_frame(
  self : Session[Model, Msg],
  seq : Int32,
) -> String {
  self.ack = seq
  self.patch_frame([])
}

///|
/// Call before `mount_frame` when a session resumes: the user may have gone
/// back or forward while disconnected.
pub fn[Model, Msg] Session::catch_up(
  self : Session[Model, Msg],
  params : Params,
) -> Cmd[Msg] {
  guard params.url != self.url else { return Nothing }
  self.navigate(0, params).1
}

///|
/// Finds the message for an event, in the tree the client was looking at when
/// the event happened. Resolving against the latest tree instead could hit a
/// different button.
pub fn[Model, Msg] Session::resolve(
  self : Session[Model, Msg],
  event : Event,
) -> Msg? {
  for entry in self.history {
    if entry.0 == event.rev {
      return resolve_in(entry.1, event)
    }
  }
  None
}

///|
fn[Msg] resolve_in(tree : @html.Html[Msg], event : Event) -> Msg? {
  let mut node = tree
  for i in event.path {
    guard node is Element(e) && i >= 0 && i < e.children.length() else {
      return None
    }
    node = e.children[i]
  }
  guard node is Element(e) else { return None }
  match (e.handlers.get(event.name), event.data) {
    (Some(Fixed(msg)), _) => Some(msg)
    (Some(WithValue(f)), Value(v)) => Some(f(v))
    (Some(WithForm(f)), Form(m)) => Some(f(m))
    _ => None
  }
}
