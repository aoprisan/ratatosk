///|
/// How long a disconnected session waits for its browser to come back.
const RESUME_MS : UInt64 = 60000

///|
/// The most sessions kept waiting; beyond it the oldest is dropped.
const MAX_PARKED = 10000

///|
/// The client sends a heartbeat every 20 s. Silence means it is gone.
const IDLE_MS = 60000

///|
/// Messages waiting for one session. A browser that sends faster than its
/// session can work is slowed down by TCP; a session that cannot keep up with
/// broadcasts is disconnected.
const INBOX = 256

///|
/// The largest frame accepted from a client, in bytes.
const MAX_FRAME = 65536

///|
priv struct Parked[Model, Msg] {
  session : @live.Session[Model, Msg]
  since : UInt64
}

///|
priv struct Live[Model, Msg] {
  /// The route, such as `/users/:id`.
  pattern : String
  program : @live.Program[Model, Msg]
  hub : Hub
  origins : Array[String]
  parked : Map[String, Parked[Model, Msg]]
  active : Map[String, Active[Model, Msg]]
}

///|
/// Serves a program as a page at `path`, which may have parameters such as
/// `/users/:id`, but no catch-all.
///
/// The page and its socket are separate requests. Both give `init` the same
/// path and query parameters and normally the same cookies, but browsers send
/// other headers with a socket: rely only on those that are always there, such
/// as `user-agent` and `accept-language`.
///
/// - `hub` connects sessions of this and other programs through topics.
/// - `head` is trusted markup for the page's `<head>`, such as stylesheets.
/// - `origins` lists extra origins (`"https://example.com"`) that may open the
///   socket. The page's own origin is always allowed. Set it when a proxy
///   changes the `Host` header.
pub fn[Model, Msg] mount(
  ctx : @moonback.ModuleContext,
  path : String,
  program : @live.Program[Model, Msg],
  hub~ : Hub = Hub(),
  title~ : String = "",
  head~ : String = "",
  origins~ : Array[String] = [],
) -> Unit raise @moonback.RouterError {
  let live : Live[Model, Msg] = {
    pattern: path,
    program,
    hub,
    origins,
    parked: Map([]),
    active: Map([]),
  }
  let base = if path == "/" { "/_rt" } else { path + "/_rt" }
  ctx.get(path, (req, res) => {
    guard params_of(req, path, req.path, req.search) is Some(params) else {
      fail("route \{path} does not match \{req.path}")
    }
    // Only for the first paint: the socket starts the real session, so any
    // command from `init` runs there and not here.
    let body = (program.view)((program.init)(params).0).render()
    res.send_html(
      @moonback.Html::raw(
        page(title, head, base_of(req.path), req.search, body),
      ),
      headers={ "Cache-Control": "no-store" },
    )
  })
  ctx.get(base + "/client.js", (_req, res) => {
    res.send_text(client_js, headers={
      "Content-Type": "text/javascript; charset=utf-8",
      "Cache-Control": "no-cache",
    })
  })
  ctx.get(
    base + "/ws",
    @moonback.cancel_on_shutdown().apply((req, res) => {
      if !live.allows(req) {
        res.send_text("origin not allowed", status=403)
        return
      }
      let ws = res.upgrade(req)
      defer ws.close()
      live.serve(ws, req)
    }),
  )
}

///|
fn page(
  title : String,
  head : String,
  base : String,
  search : StringView?,
  body : String,
) -> String {
  let query = match search {
    Some(s) => "?" + @html.escape(s.to_owned())
    None => ""
  }
  let base = @html.escape(base)
  "<!DOCTYPE html>\n<html><head><meta charset=\"utf-8\">" +
  "<meta name=\"viewport\" content=\"width=device-width, initial-scale=1\">" +
  "<title>" +
  @html.escape(title) +
  "</title>" +
  head +
  "</head><body><div id=\"rt-root\" data-rt-ws=\"" +
  base +
  "/ws" +
  query +
  "\">" +
  body +
  "</div><script src=\"" +
  base +
  "/client.js\"></script></body></html>"
}

///|
/// Browsers let any site open a WebSocket to us with the user's cookies, so
/// the origin has to be checked here. Clients that are not browsers send none.
fn[Model, Msg] Live::allows(
  self : Live[Model, Msg],
  req : @moonback.Request,
) -> Bool {
  guard req.headers.get("Origin") is Some(origin) else { return true }
  let origin = origin.to_owned()
  if self.origins.contains(origin) {
    return true
  }
  guard req.headers.get("Host") is Some(host) else { return false }
  origin == "http://" + host.to_owned() ||
  origin == "https://" + host.to_owned()
}

///|
priv enum Input[Msg] {
  FromClient(@live.Event)
  Address(Int32, String)
  Internal(Msg)
}

///|
async fn[Model, Msg] Live::serve(
  self : Live[Model, Msg],
  ws : @websocket.Conn,
  req : @moonback.Request,
) -> Unit {
  self.run(ws, req) catch {
    @websocket.ConnectionClosed(_, _) | TakenOver => ()
    @live.ProtocolError(reason) =>
      ws.send_close(code=PolicyViolation, reason~) catch {
        _ => ()
      }
    err => println("ratatosk: session ended: \{err}")
  }
}

///|
async fn[Model, Msg] Live::run(
  self : Live[Model, Msg],
  ws : @websocket.Conn,
  req : @moonback.Request,
) -> Unit {
  guard read_frame(ws) is Hello(hello) else {
    raise @live.ProtocolError("expected hello")
  }
  let params = self.first_params(req, hello.url)
  let (token, session, first_cmd) = match self.claim(hello.token) {
    Some((token, session)) =>
      (
        token,
        session,
        if self.follows_url() {
          session.catch_up(params)
        } else {
          Nothing
        },
      )
    None => {
      let (session, cmd) = @live.Session::start(self.program, params)
      (new_token(), session, cmd)
    }
  }
  let inbox : @aqueue.Queue[Input[Msg]] = Queue(kind=Blocking(INBOX))
  let conn = self.activate(token, session)
  let mut keep = true
  // From here on, losing the connection keeps the session for a while.
  defer self.deactivate(token, conn, keep~)
  @async.with_task_group(group => {
    let topics = self.subscribe(inbox, group)
    defer (for entry in topics {
      self.hub.unsubscribe(entry.0, entry.1)
    })
    // Fails the group, and so cancels everything in it, on a takeover. The
    // loop below may be stuck writing to a dead socket and cannot do it.
    group.spawn_bg(no_wait=true, () => conn.stop.get())
    ws.send_text(session.mount_frame(token))
    self.perform(first_cmd, ws, inbox, group)
    group.spawn_bg(no_wait=true, () => {
      for ;; {
        match read_frame(ws) {
          Event(event) => inbox.put(FromClient(event))
          Moved(seq, url) => inbox.put(Address(seq, url))
          Heartbeat => ()
          Hello(_) => raise @live.ProtocolError("unexpected hello")
        }
      }
    })
    for ;; {
      let input = inbox.get()
      // `get` can still deliver an input after the group was cancelled.
      guard !conn.taken else { raise TakenOver }
      let (frame, cmd) = match input {
        FromClient(event) => session.receive(event)
        Address(seq, url) =>
          match self.params_at(req, url) {
            Some(params) => session.navigate(seq, params)
            None => (session.ignore_frame(seq), @live.Cmd::Nothing)
          }
        Internal(msg) => session.dispatch(msg)
      }
      ws.send_text(frame)
      self.perform(cmd, ws, inbox, group)
    }
  }) catch {
    @live.ProtocolError(_) as err => {
      keep = false
      raise err
    }
    err => raise err
  }
}

///|
fn[Model, Msg] Live::follows_url(self : Live[Model, Msg]) -> Bool {
  self.program.subscriptions.iter().any(sub => sub is Url(_))
}

///|
/// Parameters for an address reported by the browser, if it fits the route.
fn[Model, Msg] Live::params_at(
  self : Live[Model, Msg],
  req : @moonback.Request,
  url : String,
) -> @live.Params? {
  let (path, search) = split_url(url)
  params_of(req, self.pattern, path, search)
}

///|
/// Parameters for a new connection.
///
/// The address in the socket's own URL is that of the page when it was loaded.
/// If the program changes the address, the one in `hello` is newer. Otherwise
/// the reported one is not used, because HTTP middleware has not seen it.
fn[Model, Msg] Live::first_params(
  self : Live[Model, Msg],
  req : @moonback.Request,
  reported : String?,
) -> @live.Params raise {
  if self.follows_url() &&
    reported is Some(url) &&
    self.params_at(req, url) is Some(params) {
    return params
  }
  let path = req.path[:req.path.length() - "/_rt/ws".length()]
  guard params_of(req, self.pattern, path, req.search) is Some(params) else {
    fail("route \{self.pattern} does not match \{path}")
  }
  params
}

///|
/// Starts topics and timers. Returns the topic subscriptions to undo.
fn[Model, Msg] Live::subscribe(
  self : Live[Model, Msg],
  inbox : @aqueue.Queue[Input[Msg]],
  group : @async.TaskGroup,
) -> Array[(String, Int32)] {
  let topics = []
  for sub in self.program.subscriptions {
    match sub {
      Topic(topic, to_msg) => {
        let id = self.hub.subscribe(topic, payload => {
          let queued = inbox.try_put(Internal(to_msg(payload))) catch {
            _ => true // already closing
          }
          if !queued {
            inbox.close(error=Overloaded)
          }
        })
        topics.push((topic, id))
      }
      Every(ms, msg) =>
        group.spawn_bg(no_wait=true, () => {
          for ;; {
            @async.sleep(ms)
            inbox.put(Internal(msg))
          }
        })
      Url(_) => () // comes from the client
    }
  }
  topics
}

///|
priv suberror Overloaded {
  Overloaded
}

///|
async fn[Model, Msg] Live::perform(
  self : Live[Model, Msg],
  cmd : @live.Cmd[Msg],
  ws : @websocket.Conn,
  inbox : @aqueue.Queue[Input[Msg]],
  group : @async.TaskGroup,
) -> Unit {
  match cmd {
    Nothing => ()
    Batch(cmds) =>
      for c in cmds {
        self.perform(c, ws, inbox, group)
      }
    Perform(task) =>
      group.spawn_bg(no_wait=true, () => {
        let msg = task() catch {
          err => {
            println("ratatosk: command failed: \{err}")
            return
          }
        }
        inbox.put(Internal(msg))
      })
    Broadcast(topic, payload) => self.hub.publish(topic, payload)
    Navigate(url) =>
      if navigation_frame(self.pattern, url, stay=self.follows_url())
        is Some(frame) {
        ws.send_text(frame)
      }
    Load(url) =>
      if navigation_frame(self.pattern, url, stay=false) is Some(frame) {
        ws.send_text(frame)
      }
  }
}

///|
async fn read_frame(ws : @websocket.Conn) -> @live.ClientFrame {
  @async.with_timeout(IDLE_MS, () => {
    let msg = ws.recv()
    guard msg.kind is Text else {
      raise @live.ProtocolError("expected a text frame")
    }
    let buf = @buffer.Buffer()
    while msg.read() is Some(chunk) {
      guard buf.length() + chunk.length() <= MAX_FRAME else {
        raise @live.ProtocolError("frame too large")
      }
      buf.write_bytesview(chunk)
    }
    let text = @utf8.decode(buf.to_bytes()) catch {
      _ => raise @live.ProtocolError("frame is not UTF-8")
    }
    @live.ClientFrame::parse(text)
  })
}
