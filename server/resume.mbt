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
  self.parked[token] = { session, since: now }
}

///|
/// Takes a parked session out, so that a token works for one connection at a
/// time.
fn[Model, Msg] Live::claim(
  self : Live[Model, Msg],
  token : String?,
) -> (String, @live.Session[Model, Msg])? {
  self.sweep(@env.now())
  guard token is Some(token) &&
    self.parked.get(token) is Some(parked) else {
    return None
  }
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
