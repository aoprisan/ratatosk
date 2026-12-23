///|
/// How a DOM event becomes a message.
///
/// Handlers never leave the server. The browser only reports "a click happened
/// at this position", so a client cannot invent messages the view did not offer.
pub(all) enum Handler[Msg] {
  /// Always the same message, whatever the event carried.
  Fixed(Msg)
  /// Built from the element's current value (`input`, `change`, `keydown`).
  WithValue((String) -> Msg)
  /// Built from the submitted form fields, by `name`.
  WithForm((Map[String, String]) -> Msg)
}

///|
/// An attribute, a list key or an event handler, as passed to `node`.
pub enum Attr[Msg] {
  Attribute(String, String)
  Key(String)
  On(String, Handler[Msg])
  Nothing
}

///|
/// An element with its attributes normalised into maps.
pub struct Element[Msg] {
  tag : String
  key : String?
  attrs : Map[String, String]
  handlers : Map[String, Handler[Msg]]
  children : Array[Html[Msg]]
}

///|
/// A virtual HTML tree. Treat it as immutable: the session keeps old trees
/// around to resolve events that were sent before the latest render arrived.
pub enum Html[Msg] {
  Text(String)
  Element(Element[Msg])
}

///|
/// A text node. Always escaped when rendered.
pub fn[Msg] text(s : String) -> Html[Msg] {
  Text(s)
}

///|
/// Builds an element.
///
/// Children are normalised so that the virtual tree has exactly the same child
/// positions as the DOM the browser will parse: adjacent text nodes are merged
/// and empty ones dropped. Diff paths depend on this.
///
/// Aborts on `script` and `style`: their content is not entity-decoded by
/// browsers, so escaping cannot make dynamic text safe there.
pub fn[Msg] node(
  tag : String,
  attrs : Array[Attr[Msg]],
  children : Array[Html[Msg]],
) -> Html[Msg] {
  guard is_name(tag) else { abort("ratatosk: invalid tag name: " + tag) }
  guard !(tag is ("script" | "style")) else {
    abort("ratatosk: <" + tag + "> is not allowed inside a live view")
  }
  let plain : Map[String, String] = Map([])
  let handlers : Map[String, Handler[Msg]] = Map([])
  let mut key = None
  for a in attrs {
    match a {
      Attribute(k, v) => plain[k] = v
      Key(k) => key = Some(k)
      On(name, h) => handlers[name] = h
      Nothing => ()
    }
  }
  if !handlers.is_empty() {
    // Tells the client which events to report for this element.
    plain["data-rt"] = [ for name in handlers.keys() => name ].join(" ")
  }
  Element({ tag, key, attrs: plain, handlers, children: normalise(children), })
}

///|
fn[Msg] normalise(children : Array[Html[Msg]]) -> Array[Html[Msg]] {
  let out : Array[Html[Msg]] = []
  for child in children {
    match child {
      Text("") => ()
      Text(s) =>
        match out.last() {
          Some(Text(prev)) => out[out.length() - 1] = Text(prev + s)
          _ => out.push(child)
        }
      Element(_) => out.push(child)
    }
  }
  out
}

///|
/// Changes the message type, to embed a component's view in its parent.
pub fn[A, B] Html::map(self : Html[A], f : (A) -> B) -> Html[B] {
  match self {
    Text(s) => Text(s)
    Element(e) => {
      let handlers : Map[String, Handler[B]] = Map([])
      for name, h in e.handlers {
        handlers[name] = match h {
          Fixed(m) => Fixed(f(m))
          WithValue(g) => WithValue(s => f(g(s)))
          WithForm(g) => WithForm(m => f(g(m)))
        }
      }
      Element({
        tag: e.tag,
        key: e.key,
        attrs: e.attrs,
        handlers,
        children: e.children.map(c => c.map(f)),
      })
    }
  }
}

///|
/// The same element with other attributes. Used by `diff.apply`.
pub fn[Msg] Element::with_attrs(
  self : Element[Msg],
  attrs : Map[String, String],
) -> Html[Msg] {
  Element({ ..self, attrs, })
}

///|
/// The same element with other children, taken as they are.
pub fn[Msg] Element::with_children(
  self : Element[Msg],
  children : Array[Html[Msg]],
) -> Html[Msg] {
  Element({ ..self, children, })
}

///|
/// Whether two trees describe the same DOM. Attribute order and event handlers
/// are ignored: the first has no effect and the second cannot be compared.
pub fn[Msg] Html::same_dom(self : Html[Msg], other : Html[Msg]) -> Bool {
  match (self, other) {
    (Text(a), Text(b)) => a == b
    (Element(a), Element(b)) => {
      guard a.tag == b.tag &&
        a.attrs == b.attrs &&
        a.children.length() == b.children.length() else {
        return false
      }
      for i, child in a.children {
        guard child.same_dom(b.children[i]) else { return false }
      }
      true
    }
    _ => false
  }
}
