///|
/// Serialises the tree to HTML.
pub fn[Msg] Html::render(self : Html[Msg]) -> String {
  let b = StringBuilder()
  self.write(b)
  b.to_string()
}

///|
fn[Msg] Html::write(self : Html[Msg], b : StringBuilder) -> Unit {
  match self {
    Text(s) => escape_to(b, s)
    Element(e) => {
      let is_textarea = e.tag == "textarea"
      b.write_string("<")
      b.write_string(e.tag)
      for k, v in e.attrs {
        // A textarea takes its initial value from its content.
        if is_textarea && k == "value" {
          continue
        }
        b.write_string(" ")
        b.write_string(k)
        b.write_string("=\"")
        escape_to(b, v)
        b.write_string("\"")
      }
      b.write_string(">")
      if is_void(e.tag) {
        return
      }
      // The parser drops one newline right after these tags.
      if e.tag is ("pre" | "textarea") {
        b.write_string("\n")
      }
      if is_textarea {
        escape_to(b, e.attrs.get("value").unwrap_or(""))
      } else {
        for child in e.children {
          child.write(b)
        }
      }
      b.write_string("</")
      b.write_string(e.tag)
      b.write_string(">")
    }
  }
}

///|
/// Escapes text for use in HTML content or a double-quoted attribute.
pub fn escape(s : String) -> String {
  let b = StringBuilder()
  escape_to(b, s)
  b.to_string()
}

///|
fn escape_to(b : StringBuilder, s : String) -> Unit {
  for c in s {
    match c {
      '&' => b.write_string("&amp;")
      '<' => b.write_string("&lt;")
      '>' => b.write_string("&gt;")
      '"' => b.write_string("&quot;")
      '\'' => b.write_string("&#39;")
      // The HTML parser would turn a bare CR into LF.
      '\r' => b.write_string("&#13;")
      _ => b.write_char(c)
    }
  }
}

///|
fn is_void(tag : String) -> Bool {
  tag
  is ("area"
  | "base"
  | "br"
  | "col"
  | "embed"
  | "hr"
  | "img"
  | "input"
  | "link"
  | "meta"
  | "source"
  | "track"
  | "wbr")
}
