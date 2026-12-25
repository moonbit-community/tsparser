///|
/// A syntax node uses the numeric kinds of TypeScript 6.0.3. Its range
/// includes leading trivia and is measured in UTF-16 code units.
pub(all) struct Node {
  kind : SyntaxKind
  mut pos : Int32
  mut end : Int32
  mut flags : Int32
  /// TypeScript's TransformFlags, excluding state maintained by later passes.
  mut transform_flags : Int32
  priv mut parent_slot : Int32
  value : String?
  operator : SyntaxKind?
  is_type_only : Bool?
  literal : LiteralDetails?
  multi_line : Bool?
  children : Array[Child]
  child_slot_mask : Int32
  js_doc : Array[Node]?
  js_doc_details : JSDocDetails?
}

///|
fn child_slots(present : Array[Bool]) -> Int32 {
  let mut mask = 0
  for slot, exists in present {
    if exists {
      mask = mask | (1 << slot)
    }
  }
  mask
}

///|
pub(all) enum JSDocDetails {
  PropertyLike(is_name_first~ : Bool, is_bracketed~ : Bool)
  ObjectType(is_array_type~ : Bool)
  TypeModifier(postfix~ : Bool)
}

///|
/// Extra properties present on parsed literals. Numeric and template flags
/// use TypeScript's TokenFlags bit values.
pub(all) struct LiteralDetails {
  raw_text : String?
  flags : Int32
  unterminated : Bool
  extended_unicode_escape : Bool
  jsx_whitespace_only : Bool
}

///|
pub(all) enum Child {
  Single(Node)
  List(NodeList)
}

///|
pub(all) struct NodeList {
  mut pos : Int32
  mut end : Int32
  trailing_comma : Bool
  missing : Bool
  mut transform_flags : Int32
  nodes : Array[Node]
}

///|
/// Allocations and identifier interning performed while parsing a source file.
pub struct ParseStatistics {
  /// Syntax factory allocations, including discarded speculative nodes.
  mut node_count : Int32
  /// Identifier parse attempts. Private identifiers and interned literals are excluded.
  mut identifier_count : Int32
  /// Interned spellings in insertion order.
  identifiers : Map[String, String]
}

///|
fn ParseStatistics::new() -> ParseStatistics {
  { node_count: 0, identifier_count: 0, identifiers: {}, }
}

///|
fn ParseStatistics::intern(self : ParseStatistics, text : String) -> String {
  match self.identifiers.get(text) {
    Some(interned) => interned
    None => {
      self.identifiers[text] = text
      text
    }
  }
}

///|
pub(all) struct ParseResult {
  root : Node
  metadata : SourceMetadata
  statistics : ParseStatistics
  diagnostics : Array[Diagnostic]
  js_doc_diagnostics : Array[Diagnostic]
  file_name : String
  text : String
  parent_index : ParentIndex?
  priv validate_json : Bool
  priv set_external_module_indicator : ((ModuleDetectionInput) -> ExternalModuleIndicator)?
  priv mut incrementally_updated : Bool
}

///|
fn node_list(
  pos : Int32,
  end : Int32,
  nodes : Array[Node],
  trailing_comma~ : Bool = false,
  missing~ : Bool = false,
) -> NodeList {
  { pos, end, trailing_comma, missing, transform_flags: 0, nodes, }
}

///|
fn child(nodes : Array[Child], node : Node?) -> Unit {
  if node is Some(node) {
    nodes.push(Single(node))
  }
}

///|
fn list_child(nodes : Array[Child], list : NodeList?) -> Unit {
  if list is Some(list) {
    nodes.push(List(list))
  }
}
