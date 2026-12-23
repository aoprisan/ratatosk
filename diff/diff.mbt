///|
/// What to do for one position in a new child list.
pub(all) enum Child[Msg] {
  /// Reuse the child that was at this position in the old list.
  Keep(Int32)
  /// Create a new child.
  Insert(@html.Html[Msg])
}

///|
/// One change to the DOM. Paths are child indices from the root, and each patch
/// is applied to the result of the previous ones.
pub(all) enum Patch[Msg] {
  Replace(Array[Int32], @html.Html[Msg])
  SetText(Array[Int32], String)
  SetAttr(Array[Int32], String, String)
  RemoveAttr(Array[Int32], String)
  /// The complete new child list. Old children not kept are removed.
  Children(Array[Int32], Array[Child[Msg]])
}

///|
/// The patches that turn `old` into `new`. Event handlers are not compared:
/// they live on the server, which always resolves against its own trees.
pub fn[Msg] diff(
  old : @html.Html[Msg],
  new : @html.Html[Msg],
) -> Array[Patch[Msg]] {
  let out = []
  walk(old, new, [], out)
  out
}

///|
fn[Msg] walk(
  old : @html.Html[Msg],
  new : @html.Html[Msg],
  path : Array[Int32],
  out : Array[Patch[Msg]],
) -> Unit {
  match (old, new) {
    (Text(a), Text(b)) => if a != b { out.push(SetText(path.copy(), b)) }
    (Element(a), Element(b)) if a.tag == b.tag => {
      for k, v in b.attrs {
        if a.attrs.get(k) != Some(v) {
          out.push(SetAttr(path.copy(), k, v))
        }
      }
      for k in a.attrs.keys() {
        if !b.attrs.contains(k) {
          out.push(RemoveAttr(path.copy(), k))
        }
      }
      walk_children(a.children, b.children, path, out)
    }
    _ => out.push(Replace(path.copy(), new))
  }
}

///|
/// Keyed children are matched by key. The rest are matched in order.
fn[Msg] walk_children(
  old : Array[@html.Html[Msg]],
  new : Array[@html.Html[Msg]],
  path : Array[Int32],
  out : Array[Patch[Msg]],
) -> Unit {
  let by_key : Map[String, Int32] = Map([])
  let unkeyed : Array[Int32] = []
  for i, child in old {
    match key_of(child) {
      Some(k) if !by_key.contains(k) => by_key[k] = i
      Some(_) => () // duplicate key: never reused, so it gets removed
      None => unkeyed.push(i)
    }
  }
  let mut next = 0
  let mut same = old.length() == new.length()
  let plan : Array[Child[Msg]] = []
  for i, child in new {
    let source = match key_of(child) {
      Some(k) => {
        let found = by_key.get(k)
        by_key.remove(k)
        found
      }
      None =>
        if next < unkeyed.length() {
          next += 1
          Some(unkeyed[next - 1])
        } else {
          None
        }
    }
    match source {
      Some(j) => {
        same = same && i == j
        plan.push(Keep(j))
      }
      None => {
        same = false
        plan.push(Insert(child))
      }
    }
  }
  if !same {
    out.push(Children(path.copy(), plan))
  }
  for i, step in plan {
    if step is Keep(j) {
      path.push(i)
      walk(old[j], new[i], path, out)
      path.pop() |> ignore
    }
  }
}

///|
fn[Msg] key_of(node : @html.Html[Msg]) -> String? {
  match node {
    Element(e) => e.key
    Text(_) => None
  }
}
