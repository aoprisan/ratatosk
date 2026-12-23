///|
fn params_of(req : @moonback.Request) -> @live.Params {
  let path : Map[String, String] = Map([])
  for name, value in req.params {
    path[name.to_owned()] = percent_decode(value)
  }
  let query : Map[String, String] = Map([])
  for entry in req.query().iter() {
    if !query.contains(entry.0) {
      query[entry.0] = entry.1
    }
  }
  let headers : Map[String, String] = Map([])
  for entry in req.headers.iter() {
    headers[entry.0.to_lower()] = entry.1
  }
  @live.Params(path~, query~, cookies=req.cookie().copy(), headers~)
}

///|
/// The URL prefix for the script and socket of the page at this path. They live
/// below the page's real path, so that the socket gets the same parameters.
///
/// The router ignores repeated slashes, but in a page `//host/_rt/client.js`
/// would load a script from another site. So there is exactly one in front.
fn base_of(path : StringView) -> String {
  let mut start = 0
  while start < path.length() && path[start] is ('/' | '\\') {
    start += 1
  }
  let mut end = path.length()
  while end > start && path[end - 1] is '/' {
    end -= 1
  }
  if start == end {
    "/_rt"
  } else {
    "/" + path[start:end].to_owned() + "/_rt"
  }
}

///|
/// Unlike in a query, `+` is an ordinary character in a path. Malformed escapes
/// are kept as they are.
fn percent_decode(s : StringView) -> String {
  let bytes = @utf8.encode(s)
  let out = @buffer.Buffer()
  let mut i = 0
  while i < bytes.length() {
    if bytes[i] == b'%' &&
      i + 2 < bytes.length() &&
      hex_value(bytes[i + 1]) is Some(hi) &&
      hex_value(bytes[i + 2]) is Some(lo) {
      out.write_byte((hi * 16 + lo).to_byte())
      i += 3
    } else {
      out.write_byte(bytes[i])
      i += 1
    }
  }
  @utf8.decode_lossy(out.to_bytes())
}

///|
fn hex_value(b : Byte) -> Int32? {
  match b {
    b'0'..<=b'9' => Some(b.to_int() - 48)
    b'a'..<=b'f' => Some(b.to_int() - 87)
    b'A'..<=b'F' => Some(b.to_int() - 55)
    _ => None
  }
}
