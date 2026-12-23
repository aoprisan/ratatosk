///|
/// What an event carried.
pub(all) enum Data {
  NoData
  Value(String)
  Form(Map[String, String])
}

///|
/// A DOM event as reported by the client: a position in a rendered revision,
/// never a message.
pub(all) struct Event {
  rev : Int32
  seq : Int32
  path : Array[Int32]
  name : String
  data : Data
}

///|
pub(all) enum ClientFrame {
  /// First frame on a connection, with the token of a session to resume.
  Hello(String?)
  Heartbeat
  Event(Event)
}

///|
/// Decodes a text frame from the client.
pub fn ClientFrame::parse(
  text : StringView,
) -> ClientFrame raise ProtocolError {
  let json = @json.parse(text) catch {
    _ => raise ProtocolError("frame is not JSON")
  }
  match json {
    { "t": "hello", "k": String(token), .. } => Hello(Some(token))
    { "t": "hello", .. } => Hello(None)
    { "t": "hb", .. } => Heartbeat
    {
      "t": "e",
      "r": rev,
      "s": seq,
      "p": Array(path),
      "e": String(name),
      "v"? : data,
      ..
    } =>
      Event({
        rev: index(rev),
        seq: index(seq),
        path: path.map(i => index(i)),
        name,
        data: match data {
          Some(String(s)) => Value(s)
          Some(Object(fields)) => {
            let form : Map[String, String] = Map([])
            for k, v in fields {
              guard v is String(s) else {
                raise ProtocolError("form field is not a string")
              }
              form[k] = s
            }
            Form(form)
          }
          _ => NoData
        },
      })
    _ => raise ProtocolError("unknown frame")
  }
}

///|
fn index(json : Json) -> Int32 raise ProtocolError {
  guard json is Number(n, ..) && n >= 0.0 && n <= 2147483647.0 else {
    raise ProtocolError("expected a non-negative integer")
  }
  n.to_int()
}
