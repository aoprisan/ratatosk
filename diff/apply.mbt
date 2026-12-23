///|
/// Applies patches to a tree: the reference model of what the browser client
/// does. Tests use it to check `apply(old, diff(old, new)) == new`.
///
/// Aborts if a path does not exist, which would mean the diff is wrong.
pub fn[Msg] apply(
  tree : @html.Html[Msg],
  patches : Array[Patch[Msg]],
) -> @html.Html[Msg] {
  let mut tree = tree
  for p in patches {
    let path = match p {
      Replace(path, _)
      | SetText(path, _)
      | SetAttr(path, _, _)
      | RemoveAttr(path, _)
      | Children(path, _) => path
    }
    tree = at(tree, path, 0, p)
  }
  tree
}

///|
fn[Msg] at(
  node : @html.Html[Msg],
  path : Array[Int32],
  depth : Int32,
  patch : Patch[Msg],
) -> @html.Html[Msg] {
  if depth == path.length() {
    return change(node, patch)
  }
  guard node is Element(e) else { abort("ratatosk: path goes through text") }
  let children = e.children.copy()
  let i = path[depth]
  children[i] = at(children[i], path, depth + 1, patch)
  e.with_children(children)
}

///|
fn[Msg] change(
  node : @html.Html[Msg],
  patch : Patch[Msg],
) -> @html.Html[Msg] {
  match (node, patch) {
    (_, Replace(_, new)) => new
    (Text(_), SetText(_, s)) => @html.text(s)
    (Element(e), SetAttr(_, k, v)) => {
      let attrs = e.attrs.copy()
      attrs[k] = v
      e.with_attrs(attrs)
    }
    (Element(e), RemoveAttr(_, k)) => {
      let attrs = e.attrs.copy()
      attrs.remove(k)
      e.with_attrs(attrs)
    }
    (Element(e), Children(_, plan)) =>
      e.with_children(
        plan.map(step => {
          match step {
            Keep(i) => e.children[i]
            Insert(new) => new
          }
        }),
      )
    _ => abort("ratatosk: patch does not fit the node")
  }
}
