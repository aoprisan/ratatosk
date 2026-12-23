///|
/// Keeps a session for its browser to resume. The oldest go first, because a
/// map iterates in insertion order.
fn[Model, Msg] Live::park(
  self : Live[Model, Msg],
  token : String,
  session : @live.Session[Model, Msg],
) -> Unit {
  let now = @env.now()
  self.sweep(now)
  if self.parked.length() >= MAX_PARKED &&
    self.parked.keys().next() is Some(oldest) {
    self.parked.remove(oldest)
  }
  self.parked[token] = { session, since: now, }
}

///|
/// A session in use by a connection.
priv struct Active[Model, Msg] {
  session : @live.Session[Model, Msg]
  /// Never holds anything. Closing it ends the connection.
  stop : @aqueue.Queue[Unit]
  /// Set once another connection owns the session. This one must not touch it
  /// any more.
  mut taken : Bool
}

///|
/// Ends a connection whose session has moved to a newer one.
priv suberror TakenOver

///|
fn[Model, Msg] Live::activate(
  self : Live[Model, Msg],
  token : String,
  session : @live.Session[Model, Msg],
) -> Active[Model, Msg] {
  let conn = { session, stop: Queue(kind=Unbounded), taken: false, }
  self.active[token] = conn
  conn
}

///|
/// Called when a connection ends. Parks the session if `keep` is set, unless a
/// newer connection already has it.
fn[Model, Msg] Live::deactivate(
  self : Live[Model, Msg],
  token : String,
  conn : Active[Model, Msg],
  keep~ : Bool,
) -> Unit {
  guard !conn.taken else { return }
  self.active.remove(token)
  if keep {
    self.park(token, conn.session)
  }
}

///|
/// Finds the session for a token, so that the caller becomes its only owner.
///
/// The session may still belong to a connection: when a network drops, the
/// browser is often back before the server notices. The newest connection wins
/// and the old one is closed.
fn[Model, Msg] Live::claim(
  self : Live[Model, Msg],
  token : String?,
) -> (String, @live.Session[Model, Msg])? {
  self.sweep(@env.now())
  guard token is Some(token) else { return None }
  if self.active.get(token) is Some(conn) {
    conn.taken = true
    conn.stop.close(error=TakenOver)
    self.active.remove(token)
    return Some((token, conn.session))
  }
  guard self.parked.get(token) is Some(parked) else { return None }
  self.parked.remove(token)
  Some((token, parked.session))
}

///|
fn[Model, Msg] Live::sweep(self : Live[Model, Msg], now : UInt64) -> Unit {
  let expired = []
  for token, parked in self.parked {
    if now.compare(parked.since + RESUME_MS) < 0 {
      break
    }
    expired.push(token)
  }
  for token in expired {
    self.parked.remove(token)
  }
}

///|
/// Whoever holds the token can take over the session, so it must not be
/// guessable: 128 bits from the platform's secure source.
fn new_token() -> String raise {
  guard @env.rand(16) is Some(bytes) else {
    fail("no secure random source on this platform")
  }
  let hex = "0123456789abcdef"
  let b = StringBuilder()
  for byte in bytes {
    let n = byte.to_int()
    b.write_char(hex.get_char(n / 16).unwrap())
    b.write_char(hex.get_char(n % 16).unwrap())
  }
  b.to_string()
}
