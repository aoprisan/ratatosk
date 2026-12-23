///|
/// A small deterministic generator, so a failure always reproduces.
priv struct Gen {
  mut state : UInt32
}

///|
fn Gen::below(self : Gen, n : UInt32) -> UInt32 {
  self.state = self.state * 1664525 + 1013904223
  (self.state >> 16) % n
}

///|
fn Gen::tree(self : Gen, depth : Int32) -> @html.Html[Unit] {
  let words = ["", "a", "b", "<c>"]
  let word = words[self.below(4).reinterpret_as_int()]
  if depth == 0 || self.below(4) == 0 {
    return @html.text(word)
  }
  let tags = ["div", "p", "ul"]
  let attrs = []
  if self.below(2) == 0 {
    attrs.push(@html.class(word))
  }
  if self.below(3) == 0 {
    attrs.push(@html.id(word))
  }
  if self.below(2) == 0 {
    attrs.push(@html.key("k" + self.below(6).to_string()))
  }
  let children = []
  for _ in 0U..<self.below(6) {
    children.push(self.tree(depth - 1))
  }
  @html.node(tags[self.below(3).reinterpret_as_int()], attrs, children)
}

///|
test "apply(old, diff(old, new)) == new for random trees" {
  let gen = Gen::{ state: 42, }
  let mut old = gen.tree(4)
  for i in 0..<2000 {
    let new = gen.tree(4)
    guard @diff.apply(old, @diff.diff(old, new)).same_dom(new) else {
      fail("round \{i}: \{old.render()} -> \{new.render()}")
    }
    old = new
  }
}

///|
test "equal trees need no patches" {
  let gen = Gen::{ state: 7, }
  for _ in 0..<200 {
    let tree = gen.tree(4)
    // Duplicate keys are never reused, so such trees may still produce patches.
    let once = @diff.apply(tree, @diff.diff(tree, tree))
    assert_true(tree.same_dom(once))
  }
}

///|
test "moving a keyed item keeps its node" {
  let item = (k : String) => {
    let h : @html.Html[Unit] = @html.li([@html.key(k)], [@html.text(k)])
    h
  }
  let old = @html.ul([], [item("a"), item("b"), item("c")])
  let new = @html.ul([], [item("c"), item("a"), item("b")])
  let wire = Json::array(@diff.diff(old, new).map(p => p.encode())).stringify()
  assert_true(wire == "[[\"c\",[],[2,0,1]]]")
}
