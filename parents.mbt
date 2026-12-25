///|
/// Parent references for one parse result. The index owns the references so
/// that individual nodes can be released without reference cycles.
pub struct ParentIndex {
  priv nodes : Array[Node]
  priv parent_slots : Array[Int32]
}

///|
/// Return the parent of a node belonging to this syntax tree.
pub fn ParentIndex::parent_of(self : ParentIndex, node : Node) -> Node? {
  let slot = node.parent_slot
  guard self.nodes.get(slot) is Some(entry) && physical_equal(entry, node) else {
    return None
  }
  self.nodes.get(self.parent_slots[slot])
}

///|
pub fn ParseResult::parent_of(self : ParseResult, node : Node) -> Node? {
  match self.parent_index {
    Some(index) => index.parent_of(node)
    None => None
  }
}

///|
pub fn JSDocParseResult::parent_of(
  self : JSDocParseResult,
  node : Node,
) -> Node? {
  match self.parent_index {
    Some(index) => index.parent_of(node)
    None => None
  }
}

///|
priv enum ParentFrame {
  ParentNode(Node, Int32, Bool)
  ParentChildren(Node, Int32, Bool, Int32)
  ParentList(Array[Node], Int32, Bool, Int32)
}

///|
fn Node::binds_doc_descendants(self : Node) -> Bool {
  match self.kind {
    JSDocNameReference => true
    // Grouping nested @param tags creates a replacement wrapper via the
    // factory after parsing, so that wrapper has not had its parents set.
    JSDocTypeExpression =>
      !(self.children is [Single({ kind: JSDocTypeLiteral, .. })])
    _ => false
  }
}

///|
fn bind_parse_parents(root : Node, set_all : Bool) -> ParentIndex? {
  let nodes = []
  let parent_slots = []
  let stack = [ParentNode(root, -1, set_all)]
  while stack.pop() is Some(frame) {
    match frame {
      ParentNode(node, parent_slot, inherited_binding) => {
        let bind_children = inherited_binding || node.binds_doc_descendants()
        let node_slot = if parent_slot >= 0 ||
          bind_children ||
          node.js_doc is Some(_) {
          let slot = nodes.length()
          node.parent_slot = slot
          nodes.push(node)
          parent_slots.push(parent_slot)
          slot
        } else {
          -1
        }
        if node.js_doc is Some(docs) && !docs.is_empty() {
          stack.push(ParentList(docs, node_slot, inherited_binding, 0))
        }
        if !node.children.is_empty() {
          stack.push(
            ParentChildren(
              node,
              if bind_children {
                node_slot
              } else {
                -1
              },
              bind_children,
              0,
            ),
          )
        }
      }
      ParentChildren(node, parent_slot, bind_children, index) => {
        if index + 1 < node.children.length() {
          stack.push(
            ParentChildren(node, parent_slot, bind_children, index + 1),
          )
        }
        match node.children[index] {
          Single(child) =>
            stack.push(ParentNode(child, parent_slot, bind_children))
          List(list) if !list.nodes.is_empty() =>
            stack.push(ParentList(list.nodes, parent_slot, bind_children, 0))
          List(_) => ()
        }
      }
      ParentList(elements, parent_slot, bind_children, index) => {
        if index + 1 < elements.length() {
          stack.push(
            ParentList(elements, parent_slot, bind_children, index + 1),
          )
        }
        stack.push(ParentNode(elements[index], parent_slot, bind_children))
      }
    }
  }
  if nodes.is_empty() {
    None
  } else {
    Some({ nodes, parent_slots, })
  }
}
