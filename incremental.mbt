///|
/// A single replacement in UTF-16 code units.
pub(all) struct TextChangeRange {
  start : Int32
  length : Int32
  new_length : Int32
}

///|
pub suberror ParseUpdateError {
  InvalidChangeRange
  SourceFileAlreadyUpdated
}

///|
priv struct SyntaxCursor {
  root : Node
  change_start : Int32
  new_end : Int32
  reparsing_await : Bool
  mut siblings : Array[Node]
  mut index : Int32
  mut last_pos : Int32
}

///|
priv enum SyntaxWalk {
  Nodes(Array[Node], Int32)
  Children(Array[Child], Int32)
}

///|
fn walk_syntax(root : Node, docs : Bool, visit : (Child) -> Bool) -> Unit {
  let pending = [Nodes([root], 0)]
  while pending.pop() is Some(frame) {
    let entry = match frame {
      Nodes(nodes, index) if index < nodes.length() => {
        if index + 1 < nodes.length() {
          pending.push(Nodes(nodes, index + 1))
        }
        Single(nodes[index])
      }
      Children(children, index) if index < children.length() => {
        if index + 1 < children.length() {
          pending.push(Children(children, index + 1))
        }
        children[index]
      }
      _ => continue
    }
    if !visit(entry) {
      continue
    }
    match entry {
      Single(node) => {
        if docs && node.js_doc is Some(documents) {
          pending.push(Nodes(documents, 0))
        }
        if !node.children.is_empty() {
          pending.push(Children(node.children, 0))
        }
      }
      List(list) =>
        if !list.nodes.is_empty() {
          pending.push(Nodes(list.nodes, 0))
        }
    }
  }
}

///|
fn affected_start(root : Node, change_start : Int32) -> Int32 {
  let mut start = change_start
  // Align to the containing syntax node, then look back one more token.
  for step = 0; step < 2 && start > 0; step = step + 1 {
    let mut best = 0
    walk_syntax(root, false, entry => {
      match entry {
        Single(node) => {
          if node.pos <= start && node.pos < node.end {
            best = best.max(node.pos)
          }
          node.pos <= start
        }
        List(list) => list.pos <= start
      }
    })
    start = (best - 1).max(0)
  }
  start
}

///|
fn adjusted_range(
  pos : Int32,
  end : Int32,
  old_end : Int32,
  new_end : Int32,
) -> (Int32, Int32) {
  let delta = new_end - old_end
  if pos > old_end {
    (pos + delta, end + delta)
  } else {
    (
      pos.min(new_end),
      if end >= old_end {
        end + delta
      } else {
        end.min(new_end)
      },
    )
  }
}

///|
fn adjust_syntax_ranges(
  root : Node,
  start : Int32,
  old_end : Int32,
  new_end : Int32,
) -> Unit {
  walk_syntax(root, true, entry => {
    let end = match entry {
      Single(node) => node.end
      List(list) => list.end
    }
    if end < start {
      return false
    }
    match entry {
      Single(node) => {
        let (pos, end) = adjusted_range(node.pos, node.end, old_end, new_end)
        node.pos = pos
        node.end = end
      }
      List(list) => {
        let (pos, end) = adjusted_range(list.pos, list.end, old_end, new_end)
        list.pos = pos
        list.end = end
      }
    }
    true
  })
}

///|
/// Apply a source edit and reuse unaffected nodes. Reused node ranges are
/// updated in place, so a changed source file is retired after this call.
pub fn update_source_file(
  previous : ParseResult,
  text : String,
  change : TextChangeRange,
) -> ParseResult raise ParseUpdateError {
  let old_text = previous.text
  if change.start < 0 ||
    change.start > old_text.length() ||
    change.start > text.length() ||
    change.length < 0 ||
    change.length > old_text.length() - change.start ||
    change.new_length < 0 ||
    change.new_length > text.length() - change.start {
    raise InvalidChangeRange
  }
  let old_end = change.start + change.length
  let new_end = change.start + change.new_length
  let suffix = old_text.length() - old_end
  if suffix != text.length() - new_end ||
    !old_text.unsafe_range_equal(start=0, text, other_start=0, len=change.start) ||
    !old_text.unsafe_range_equal(
      start=old_end,
      text,
      other_start=new_end,
      len=suffix,
    ) {
    raise InvalidChangeRange
  }
  if change.length == 0 && change.new_length == 0 {
    return previous
  }
  let metadata = previous.metadata
  let mode = metadata.js_doc_mode.unwrap_or(ParseAll)
  let mut cursor = None
  if previous.root.children is [List(statements), Single(_)] &&
    !statements.nodes.is_empty() &&
    metadata.script_kind != JSON {
    if previous.incrementally_updated {
      raise SourceFileAlreadyUpdated
    }
    previous.incrementally_updated = true
    let start = affected_start(previous.root, change.start)
    adjust_syntax_ranges(previous.root, start, old_end, new_end)
    cursor = Some({
      root: previous.root,
      change_start: start,
      new_end,
      reparsing_await: false,
      siblings: statements.nodes,
      index: 0,
      last_pos: -1,
    })
  }
  let parsed = parse_file(
    previous.file_name,
    text,
    metadata.script_kind,
    metadata.language_version,
    mode,
    validate_json=previous.validate_json,
    set_parent_nodes=true,
    implied_node_format?=metadata.implied_node_format,
    set_external_module_indicator?=previous.set_external_module_indicator,
    cursor?,
  )
  parsed.root.flags = parsed.root.flags |
    (
      previous.root.flags &
      (FlagPossiblyContainsDynamicImport | FlagPossiblyContainsImportMeta)
    )
  if cursor is Some(cursor) {
    let directives : Map[Int32, CommentDirective] = Map([])
    let delta = new_end - old_end
    for directive in metadata.comment_directives {
      if directive.end < cursor.change_start {
        directives[directive.pos] = directive
      } else if directive.pos > old_end {
        directives[directive.pos + delta] = {
          ..directive,
          pos: directive.pos + delta,
          end: directive.end + delta,
        }
      }
    }
    for directive in parsed.metadata.comment_directives {
      directives[directive.pos] = directive
    }
    let merged = directives.values().collect()
    merged.sort_by((a, b) => a.pos.compare(b.pos))
    { ..parsed, metadata: { ..parsed.metadata, comment_directives: merged, }, }
  } else {
    parsed
  }
}

///|
fn SyntaxCursor::find(self : SyntaxCursor, position : Int32) -> Unit {
  let mut node = self.root
  while true {
    let mut next = None
    for entry in node.children {
      match entry {
        Single(child) if child.pos <= position && position < child.end => {
          next = Some(child)
          break
        }
        List(list) if list.pos <= position && position < list.end => {
          for index, child in list.nodes {
            if child.pos == position {
              self.siblings = list.nodes
              self.index = index
              return
            }
            if child.pos < position && position < child.end {
              next = Some(child)
              break
            }
          }
          if next is Some(_) {
            break
          }
        }
        _ => ()
      }
    }
    guard next is Some(child) else { break }
    node = child
  }
  self.index = -1
}

///|
fn SyntaxCursor::current_node(self : SyntaxCursor, position : Int32) -> Node? {
  if position != self.last_pos {
    if self.siblings.get(self.index) is Some(node) &&
      node.end == position &&
      self.index + 1 < self.siblings.length() {
      self.index += 1
    }
    if !(self.siblings.get(self.index) is Some(node) && node.pos == position) {
      self.find(position)
    }
    self.last_pos = position
  }
  self.siblings.get(self.index)
}

///|
fn reusable_statement(kind : SyntaxKind) -> Bool {
  match kind {
    FunctionDeclaration
    | VariableStatement
    | Block
    | IfStatement
    | ExpressionStatement
    | ThrowStatement
    | ReturnStatement
    | SwitchStatement
    | BreakStatement
    | ContinueStatement
    | ForInStatement
    | ForOfStatement
    | ForStatement
    | WhileStatement
    | WithStatement
    | EmptyStatement
    | TryStatement
    | LabeledStatement
    | DoStatement
    | DebuggerStatement
    | ImportDeclaration
    | ImportEqualsDeclaration
    | ExportDeclaration
    | ExportAssignment
    | ModuleDeclaration
    | ClassDeclaration
    | InterfaceDeclaration
    | EnumDeclaration
    | TypeAliasDeclaration => true
    _ => false
  }
}

///|
fn can_reuse_in_list(node : Node, context : ListContext) -> Bool {
  match context {
    SourceStatements | BlockStatements | SwitchStatements =>
      reusable_statement(node.kind)
    SwitchClauses => node.kind == CaseClause || node.kind == DefaultClause
    EnumMembers => node.kind == EnumMember
    VariableDeclarations =>
      node.kind == VariableDeclaration && (node.child_field_mask() & 8) == 0
    Parameters | JSDocParameters =>
      node.kind == Parameter && (node.child_field_mask() & 32) == 0
    TypeMembers =>
      match node.kind {
        CallSignature
        | ConstructSignature
        | MethodSignature
        | IndexSignature
        | PropertySignature => true
        _ => false
      }
    ClassMembers =>
      match node.kind {
        Constructor
        | IndexSignature
        | GetAccessor
        | SetAccessor
        | PropertyDeclaration
        | SemicolonClassElement => true
        MethodDeclaration => {
          for index, child in node.children {
            if node.child_field(index) == Some("name") && child is Single(name) {
              return !(name.kind == Identifier &&
                name.value == Some("constructor"))
            }
          }
          false
        }
        _ => false
      }
    _ => false
  }
}

///|
fn Parser::reusable_node(
  self : Parser,
  context : ListContext,
  pos : Int32,
) -> Node? {
  guard self.cursor is Some(cursor) &&
    reusable_list(context) &&
    self.scanner.error_epoch == self.finished_error_epoch else {
    return None
  }
  guard cursor.current_node(pos) is Some(node) else { return None }
  let context_mask = FlagDisallowIn |
    FlagDisallowConditional |
    FlagYield |
    FlagDecorator |
    FlagAwait |
    FlagJavaScript |
    FlagInWith |
    FlagAmbient
  if node.end <= node.pos ||
    (node.end >= cursor.change_start && node.pos <= cursor.new_end) ||
    (
      cursor.reparsing_await &&
      self.top_level &&
      statement_may_contain_await(node)
    ) ||
    contains_parse_error(node) ||
    (node.flags & context_mask) != (self.context & context_mask) ||
    !can_reuse_in_list(node, context) {
    return None
  }
  Some(node)
}

///|
fn reusable_list(context : ListContext) -> Bool {
  match context {
    ClassMembers
    | SwitchClauses
    | SourceStatements
    | BlockStatements
    | SwitchStatements
    | EnumMembers
    | TypeMembers
    | VariableDeclarations
    | JSDocParameters
    | Parameters => true
    _ => false
  }
}

///|
priv enum ParseErrorWalk {
  Enter(Node)
  CheckChildren(Node, Int32)
  CheckList(Array[Node], Int32)
}

///|
fn contains_parse_error(node : Node) -> Bool {
  let pending = [Enter(node)]
  let mut has_error = false
  while pending.pop() is Some(frame) {
    match frame {
      Enter(node) =>
        if (node.flags & FlagHasAggregatedChildData) != 0 {
          has_error = (node.flags & FlagThisNodeOrAnySubNodesHasError) != 0
        } else if (node.flags & FlagThisNodeHasError) != 0 {
          node.flags = node.flags |
            FlagHasAggregatedChildData |
            FlagThisNodeOrAnySubNodesHasError
          has_error = true
        } else {
          pending.push(CheckChildren(node, 0))
        }
      CheckChildren(node, index) =>
        if has_error || index == node.children.length() {
          node.flags = node.flags |
            FlagHasAggregatedChildData |
            (if has_error { FlagThisNodeOrAnySubNodesHasError } else { 0 })
        } else {
          pending.push(CheckChildren(node, index + 1))
          match node.children[index] {
            Single(child) => pending.push(Enter(child))
            List(list) => pending.push(CheckList(list.nodes, 0))
          }
        }
      CheckList(nodes, index) =>
        if !has_error && index < nodes.length() {
          pending.push(CheckList(nodes, index + 1))
          pending.push(Enter(nodes[index]))
        }
    }
  }
  has_error
}

///|
fn Parser::consume_reused_node(self : Parser, node : Node) -> Node {
  self.scanner.offset = node.end
  self.next_unchecked()
  node
}

///|
fn Parser::list_element(
  self : Parser,
  context : ListContext,
  parse : (Parser) -> Node,
) -> Node {
  if self.reusable_node(context, self.pos()) is Some(node) {
    self.consume_reused_node(node)
  } else {
    parse(self)
  }
}
