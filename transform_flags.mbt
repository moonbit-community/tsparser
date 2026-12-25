///|
// The bit values and propagation rules come from TypeScript 6.0.3's
// TransformFlags and nodeFactory.ts.
const TransformTypeScript : Int32 = 1 << 0

///|
const TransformJsx : Int32 = 1 << 1

///|
const TransformESNext : Int32 = 1 << 2

///|
const TransformES2021 : Int32 = 1 << 4

///|
const TransformES2020 : Int32 = 1 << 5

///|
const TransformES2019 : Int32 = 1 << 6

///|
const TransformES2018 : Int32 = 1 << 7

///|
const TransformES2017 : Int32 = 1 << 8

///|
const TransformES2016 : Int32 = 1 << 9

///|
const TransformES2015 : Int32 = 1 << 10

///|
const TransformGenerator : Int32 = 1 << 11

///|
const TransformDestructuringAssignment : Int32 = 1 << 12

///|
const TransformTypeScriptClassSyntax : Int32 = 1 << 13

///|
const TransformLexicalThis : Int32 = 1 << 14

///|
const TransformRestOrSpread : Int32 = 1 << 15

///|
const TransformObjectRestOrSpread : Int32 = 1 << 16

///|
const TransformComputedPropertyName : Int32 = 1 << 17

///|
const TransformBlockScopedBinding : Int32 = 1 << 18

///|
const TransformBindingPattern : Int32 = 1 << 19

///|
const TransformYield : Int32 = 1 << 20

///|
const TransformAwait : Int32 = 1 << 21

///|
const TransformHoistedDeclarationOrCompletion : Int32 = 1 << 22

///|
const TransformDynamicImport : Int32 = 1 << 23

///|
const TransformClassFields : Int32 = 1 << 24

///|
const TransformDecorators : Int32 = 1 << 25

///|
const TransformPossibleTopLevelAwait : Int32 = 1 << 26

///|
const TransformLexicalSuper : Int32 = 1 << 27

///|
const TransformUpdateExpressionForIdentifier : Int32 = 1 << 28

///|
const TransformPrivateIdentifierInExpression : Int32 = 1 << 29

///|
const TransformHasComputedFlags : Int32 = 1 << 31

///|
const TransformLexicalThisOrSuper : Int32 = TransformLexicalThis |
  TransformLexicalSuper

///|
const TransformFunctionScopeFlags : Int32 = TransformBlockScopedBinding |
  TransformYield |
  TransformAwait |
  TransformHoistedDeclarationOrCompletion |
  TransformBindingPattern |
  TransformObjectRestOrSpread

///|
fn is_transform_type_node(kind : SyntaxKind) -> Bool {
  kind.id() >= TypePredicate.id() && kind.id() <= ImportType.id()
}

///|
fn transform_exclusions(kind : SyntaxKind) -> Int32 {
  if is_transform_type_node(kind) {
    return TransformTypeScript.lnot()
  }
  let flags = match kind {
    CallExpression | NewExpression | ArrayLiteralExpression =>
      TransformRestOrSpread
    ModuleDeclaration =>
      TransformTypeScriptClassSyntax |
      TransformLexicalThisOrSuper |
      TransformBlockScopedBinding |
      TransformHoistedDeclarationOrCompletion |
      TransformPossibleTopLevelAwait
    ArrowFunction =>
      TransformTypeScriptClassSyntax |
      TransformFunctionScopeFlags |
      TransformPossibleTopLevelAwait
    FunctionExpression | FunctionDeclaration =>
      TransformTypeScriptClassSyntax |
      TransformLexicalThisOrSuper |
      TransformFunctionScopeFlags |
      TransformPossibleTopLevelAwait
    VariableDeclarationList =>
      TransformBindingPattern | TransformObjectRestOrSpread
    ClassDeclaration | ClassExpression =>
      TransformTypeScriptClassSyntax | TransformComputedPropertyName
    Constructor =>
      TransformLexicalThisOrSuper |
      TransformFunctionScopeFlags |
      TransformPossibleTopLevelAwait
    PropertyDeclaration => TransformLexicalThisOrSuper
    MethodDeclaration | GetAccessor | SetAccessor =>
      TransformLexicalThisOrSuper | TransformFunctionScopeFlags
    AnyKeyword
    | NumberKeyword
    | BigIntKeyword
    | NeverKeyword
    | StringKeyword
    | ObjectKeyword
    | BooleanKeyword
    | SymbolKeyword
    | VoidKeyword
    | TypeParameter
    | PropertySignature
    | MethodSignature
    | CallSignature
    | ConstructSignature
    | IndexSignature
    | InterfaceDeclaration
    | TypeAliasDeclaration => TransformTypeScript.lnot()
    ObjectLiteralExpression =>
      TransformTypeScriptClassSyntax |
      TransformComputedPropertyName |
      TransformObjectRestOrSpread
    CatchClause => TransformObjectRestOrSpread
    ObjectBindingPattern | ArrayBindingPattern => TransformRestOrSpread
    _ => 0
  }
  flags | TransformHasComputedFlags
}

///|
fn Node::transform_field(self : Node, name : StringView) -> Child? {
  let mut index = 0
  let mut mask = self.child_field_mask()
  for field in self.kind.child_field_schema().split(",") {
    if (mask & 1) != 0 {
      if field == name {
        return self.children.get(index)
      }
      index += 1
    }
    mask = mask >> 1
    if mask == 0 {
      break
    }
  }
  None
}

///|
fn Node::transform_node_field(self : Node, name : StringView) -> Node? {
  match self.transform_field(name) {
    Some(Single(node)) => Some(node)
    _ => None
  }
}

///|
fn Node::has_transform_field(self : Node, name : StringView) -> Bool {
  self.transform_field(name) is Some(_)
}

///|
fn Node::propagated_transform_flags(self : Node) -> Int32 {
  let exclusions = transform_exclusions(self.kind)
  let flags = self.transform_flags & exclusions.lnot()
  // A computed name executes in the surrounding scope even when its method
  // or property stops lexical this and super flags from propagating.
  if (exclusions & TransformLexicalThisOrSuper) != 0 &&
    self.transform_node_field("name")
    is Some({ kind: ComputedPropertyName, transform_flags, .. }) {
    flags | (transform_flags & TransformLexicalThisOrSuper)
  } else {
    flags
  }
}

///|
fn Child::propagated_transform_flags(self : Child) -> Int32 {
  match self {
    Single(node) => node.propagated_transform_flags()
    List(list) => list.transform_flags
  }
}

///|
fn Node::all_transform_child_flags(self : Node) -> Int32 {
  let mut flags = 0
  for child in self.children {
    flags = flags | child.propagated_transform_flags()
  }
  flags
}

///|
priv enum TransformPropagation {
  Include
  Exclude
  IdentifierName
  WithoutTopLevelAwait
}

///|
fn Node::transform_field_flags(
  self : Node,
  propagation : (StringView) -> TransformPropagation,
) -> Int32 {
  let mut flags = 0
  let mut mask = self.child_field_mask()
  let mut index = 0
  for field in self.kind.child_field_schema().split(",") {
    if (mask & 1) != 0 {
      let child = self.children[index]
      match propagation(field) {
        Include => flags = flags | child.propagated_transform_flags()
        Exclude => ()
        IdentifierName if child is Single({ kind: Identifier, .. }) =>
          flags = flags |
            (
              child.propagated_transform_flags() &
              TransformPossibleTopLevelAwait.lnot()
            )
        IdentifierName => flags = flags | child.propagated_transform_flags()
        WithoutTopLevelAwait =>
          flags = flags |
            (
              child.propagated_transform_flags() &
              TransformPossibleTopLevelAwait.lnot()
            )
      }
      index += 1
    }
    mask = mask >> 1
    if mask == 0 {
      break
    }
  }
  flags
}

///|
fn Node::transform_modifiers(self : Node) -> Array[Node]? {
  match self.transform_field("modifiers") {
    Some(List(list)) => Some(list.nodes)
    _ => None
  }
}

///|
fn Node::has_transform_modifier(self : Node, kind : SyntaxKind) -> Bool {
  self.transform_modifiers() is Some(modifiers) &&
  modifiers.iter().any(modifier => modifier.kind == kind)
}

///|
fn Node::function_transform_flags(self : Node) -> Int32 {
  if self.kind != ArrowFunction &&
    self.kind != FunctionExpression &&
    (
      !self.has_transform_field("body") ||
      (
        self.kind == FunctionDeclaration &&
        self.has_transform_modifier(DeclareKeyword)
      )
    ) {
    return TransformTypeScript
  }
  let modifiers_async = self.has_transform_modifier(AsyncKeyword)
  let mut flags = self.transform_field_flags(field => {
    match field {
      "body" => WithoutTopLevelAwait
      "name" if self.kind == Constructor => Exclude
      "name" => IdentifierName
      "typeParameters" if self.kind is (Constructor | GetAccessor | SetAccessor) =>
        Exclude
      "type" if self.kind is (Constructor | SetAccessor) => Exclude
      "exclamationToken" => Exclude
      _ => Include
    }
  })
  if self.kind != Constructor &&
    (
      (self.kind != SetAccessor && self.has_transform_field("type")) ||
      (
        self.kind
        is (ArrowFunction
        | FunctionDeclaration
        | FunctionExpression
        | MethodDeclaration) &&
        self.has_transform_field("typeParameters")
      ) ||
      self.has_transform_field("questionToken")
    ) {
    flags = flags | TransformTypeScript
  }
  match self.kind {
    ArrowFunction => {
      flags = flags | TransformES2015
      if modifiers_async {
        flags = flags | TransformES2017 | TransformLexicalThis
      }
    }
    Constructor => flags = flags | TransformES2015
    MethodDeclaration | FunctionExpression | FunctionDeclaration => {
      let generator = self.has_transform_field("asteriskToken")
      flags = flags |
        (if modifiers_async && generator {
          TransformES2018
        } else if modifiers_async {
          TransformES2017
        } else if generator {
          TransformGenerator
        } else {
          0
        })
      flags = flags |
        (if self.kind == MethodDeclaration {
          TransformES2015
        } else {
          TransformHoistedDeclarationOrCompletion
        })
    }
    _ => ()
  }
  flags
}

///|
fn Node::parameter_transform_flags(self : Node) -> Int32 {
  if self.transform_node_field("name")
    is Some({ kind: Identifier, value: Some("this"), .. }) {
    return TransformTypeScript
  }
  let mut flags = self.transform_field_flags(field => {
    match field {
      "name" => IdentifierName
      "type" => Exclude
      _ => Include
    }
  })
  if self.has_transform_field("type") ||
    self.has_transform_field("questionToken") {
    flags = flags | TransformTypeScript
  }
  if self.has_transform_field("dotDotDotToken") ||
    self.has_transform_field("initializer") {
    flags = flags | TransformES2015
  }
  if self.transform_modifiers() is Some(modifiers) &&
    modifiers
    .iter()
    .any(modifier => {
      modifier.kind
      is (PublicKeyword
      | PrivateKeyword
      | ProtectedKeyword
      | ReadonlyKeyword
      | OverrideKeyword)
    }) {
    flags = flags | TransformTypeScriptClassSyntax
  }
  flags
}

///|
fn Node::property_declaration_transform_flags(self : Node) -> Int32 {
  let mut flags = TransformClassFields |
    self.transform_field_flags(field => {
      match field {
        "name" => IdentifierName
        "initializer" | "modifiers" => Include
        _ => Exclude
      }
    })
  if self.has_transform_field("type") ||
    self.has_transform_field("questionToken") ||
    self.has_transform_field("exclamationToken") ||
    self.has_transform_modifier(DeclareKeyword) {
    flags = flags | TransformTypeScript
  }
  if self.transform_node_field("name")
    is Some({ kind: ComputedPropertyName, .. }) ||
    (
      self.has_transform_modifier(StaticKeyword) &&
      self.has_transform_field("initializer")
    ) {
    flags = flags | TransformTypeScriptClassSyntax
  }
  flags
}

///|
fn Node::access_transform_flags(self : Node) -> Int32 {
  let mut flags = if self.kind == PropertyAccessExpression {
    self.transform_field_flags(field => {
      if field == "name" {
        IdentifierName
      } else {
        Include
      }
    })
  } else {
    self.all_transform_child_flags()
  }
  if self.kind == PropertyAccessExpression &&
    self.transform_node_field("name") is Some({ kind: PrivateIdentifier, .. }) {
    flags = flags | TransformPrivateIdentifierInExpression
  }
  if (self.flags & FlagOptionalChain) != 0 {
    flags = flags | TransformES2020
  } else if self.children.get(0) is Some(Single({ kind: SuperKeyword, .. })) {
    flags = flags | TransformES2017 | TransformES2018
  }
  flags
}

///|
fn Node::call_transform_flags(self : Node) -> Int32 {
  let mut flags = self.all_transform_child_flags()
  if self.has_transform_field("typeArguments") {
    flags = flags | TransformTypeScript
  }
  if self.kind == NewExpression {
    return flags | TransformES2020
  }
  if self.children.get(0) is Some(Single(expression)) {
    if expression.kind is (PropertyAccessExpression | ElementAccessExpression) &&
      expression.children.get(0) is Some(Single({ kind: SuperKeyword, .. })) {
      flags = flags | TransformLexicalThis
    }
    if (self.flags & FlagOptionalChain) != 0 {
      flags = flags | TransformES2020
    } else if expression.kind == ImportKeyword {
      flags = flags | TransformDynamicImport
    }
  }
  flags
}

///|
fn Node::assignment_target_has_rest(self : Node) -> Bool {
  match self.kind {
    PropertyAssignment =>
      self.transform_node_field("initializer") is Some(node) &&
      node.assignment_target_has_rest()
    BinaryExpression if self.children.get(1)
      is Some(Single({ kind: EqualsToken, .. })) =>
      self.children.get(0) is Some(Single(node)) &&
      node.assignment_target_has_rest()
    SpreadElement | SpreadAssignment =>
      self.children.get(0) is Some(Single(node)) &&
      node.assignment_target_has_rest()
    ObjectLiteralExpression | ArrayLiteralExpression =>
      self.assignment_pattern_has_rest()
    _ => false
  }
}

///|
fn Node::assignment_pattern_has_rest(self : Node) -> Bool {
  (self.transform_flags & TransformObjectRestOrSpread) != 0 ||
  (
    (self.transform_flags & TransformES2018) != 0 &&
    self.children.get(0) is Some(List(list)) &&
    list.nodes.iter().any(node => node.assignment_target_has_rest())
  )
}

///|
fn Node::binary_transform_flags(self : Node) -> Int32 {
  let flags = self.all_transform_child_flags()
  guard self.children is [Single(left), Single(op), Single(_)] else {
    return flags
  }
  let extra = match op.kind {
    QuestionQuestionToken => TransformES2020
    EqualsToken if left.kind
      is (ObjectLiteralExpression | ArrayLiteralExpression) =>
      TransformES2015 |
      TransformDestructuringAssignment |
      (if left.kind == ObjectLiteralExpression { TransformES2018 } else { 0 }) |
      (if left.assignment_pattern_has_rest() {
        TransformObjectRestOrSpread
      } else {
        0
      })
    AsteriskAsteriskToken | AsteriskAsteriskEqualsToken => TransformES2016
    AmpersandAmpersandEqualsToken
    | BarBarEqualsToken
    | QuestionQuestionEqualsToken => TransformES2021
    InKeyword if left.kind == PrivateIdentifier =>
      TransformPrivateIdentifierInExpression
    _ => 0
  }
  flags | extra
}

///|
fn Node::literal_flag(self : Node, flag : Int32) -> Bool {
  self.literal is Some(literal) && (literal.flags & flag) != 0
}

///|
fn Node::template_has_invalid_escape(self : Node) -> Bool {
  if self.kind == NoSubstitutionTemplateLiteral {
    self.literal_flag(1 << 11)
  } else if self.children is [Single(head), List(spans)] {
    head.literal_flag(1 << 11) ||
    spans.nodes
    .iter()
    .any(span => {
      span.children.last() is Some(Single(literal)) &&
      literal.literal_flag(1 << 11)
    })
  } else {
    false
  }
}

///|
fn Node::calculate_transform_flags(self : Node) -> Int32 {
  if is_transform_type_node(self.kind) {
    return TransformTypeScript
  }
  match self.kind {
    Identifier =>
      (if self.value == Some("await") {
        TransformPossibleTopLevelAwait
      } else {
        0
      }) |
      (if (self.flags & 256) != 0 { TransformES2015 } else { 0 })
    PrivateIdentifier | AccessorKeyword => TransformClassFields
    NumericLiteral =>
      if self.literal_flag(128 | 256) {
        TransformES2015
      } else {
        0
      }
    BigIntLiteral => TransformES2020
    StringLiteral =>
      if self.literal is Some({ extended_unicode_escape: true, .. }) {
        TransformES2015
      } else {
        0
      }
    NoSubstitutionTemplateLiteral
    | TemplateHead
    | TemplateMiddle
    | TemplateTail =>
      TransformES2015 |
      (if self.literal is Some(literal) && literal.flags != 0 {
        TransformES2018
      } else {
        0
      })
    AsyncKeyword => TransformES2017 | TransformES2018
    UsingKeyword => TransformESNext
    PublicKeyword
    | PrivateKeyword
    | ProtectedKeyword
    | ReadonlyKeyword
    | AbstractKeyword
    | DeclareKeyword
    | ConstKeyword
    | AnyKeyword
    | NumberKeyword
    | BigIntKeyword
    | NeverKeyword
    | ObjectKeyword
    | InKeyword
    | OutKeyword
    | OverrideKeyword
    | StringKeyword
    | BooleanKeyword
    | SymbolKeyword
    | VoidKeyword
    | UnknownKeyword
    | UndefinedKeyword
    | TypeParameter
    | PropertySignature
    | MethodSignature
    | CallSignature
    | ConstructSignature
    | IndexSignature
    | InterfaceDeclaration
    | TypeAliasDeclaration
    | TemplateLiteralTypeSpan => TransformTypeScript
    ThisKeyword => TransformLexicalThis
    SuperKeyword => TransformES2015 | TransformLexicalSuper
    StaticKeyword | SemicolonClassElement => TransformES2015
    QualifiedName
    | BindingElement
    | PropertyAssignment
    | ShorthandPropertyAssignment
    | VariableDeclaration
    | NamespaceExportDeclaration => {
      let flags = self.transform_field_flags(field => {
        match (self.kind, field) {
          (QualifiedName, "right")
          | (_, "name")
          | (BindingElement, "propertyName") => IdentifierName
          (VariableDeclaration, "initializer")
          | (PropertyAssignment, "initializer")
          | (ShorthandPropertyAssignment, "objectAssignmentInitializer") =>
            Include
          (
            VariableDeclaration
            | PropertyAssignment
            | ShorthandPropertyAssignment,
            _,
          ) => Exclude
          (NamespaceExportDeclaration, _) => Exclude
          _ => Include
        }
      })
      flags |
      (match self.kind {
        BindingElement =>
          TransformES2015 |
          (if self.has_transform_field("dotDotDotToken") {
            TransformRestOrSpread
          } else {
            0
          })
        VariableDeclaration =>
          if self.has_transform_field("type") ||
            self.has_transform_field("exclamationToken") {
            TransformTypeScript
          } else {
            0
          }
        ShorthandPropertyAssignment => TransformES2015
        NamespaceExportDeclaration => TransformTypeScript
        _ => 0
      })
    }
    ComputedPropertyName =>
      self.all_transform_child_flags() |
      TransformES2015 |
      TransformComputedPropertyName
    Parameter => self.parameter_transform_flags()
    Decorator =>
      self.all_transform_child_flags() |
      TransformTypeScript |
      TransformTypeScriptClassSyntax |
      TransformDecorators
    PropertyDeclaration => self.property_declaration_transform_flags()
    MethodDeclaration
    | GetAccessor
    | SetAccessor
    | Constructor
    | FunctionExpression
    | FunctionDeclaration
    | ArrowFunction => self.function_transform_flags()
    ClassStaticBlockDeclaration =>
      TransformClassFields |
      self.transform_field_flags(field => {
        if field == "body" {
          Include
        } else {
          Exclude
        }
      })
    ObjectBindingPattern | ArrayBindingPattern => {
      let flags = self.all_transform_child_flags() |
        TransformES2015 |
        TransformBindingPattern
      if self.kind == ObjectBindingPattern &&
        (flags & TransformRestOrSpread) != 0 {
        flags | TransformES2018 | TransformObjectRestOrSpread
      } else {
        flags
      }
    }
    PropertyAccessExpression | ElementAccessExpression =>
      self.access_transform_flags()
    CallExpression | NewExpression => self.call_transform_flags()
    TaggedTemplateExpression =>
      self.all_transform_child_flags() |
      TransformES2015 |
      (if self.has_transform_field("typeArguments") {
        TransformTypeScript
      } else {
        0
      }) |
      (if self.transform_node_field("template") is Some(template) &&
        template.template_has_invalid_escape() {
        TransformES2018
      } else {
        0
      })
    AsExpression
    | SatisfiesExpression
    | TypeAssertionExpression
    | NonNullExpression
    | PartiallyEmittedExpression =>
      self.all_transform_child_flags() | TransformTypeScript
    AwaitExpression =>
      self.all_transform_child_flags() |
      TransformES2017 |
      TransformES2018 |
      TransformAwait
    PrefixUnaryExpression | PostfixUnaryExpression =>
      self.all_transform_child_flags() |
      (if self.operator is Some(PlusPlusToken | MinusMinusToken) &&
        self.children.get(0) is Some(Single({ kind: Identifier, .. })) {
        TransformUpdateExpressionForIdentifier
      } else {
        0
      })
    BinaryExpression => self.binary_transform_flags()
    ExpressionWithTypeArguments | TemplateExpression | TemplateSpan =>
      self.all_transform_child_flags() | TransformES2015
    YieldExpression =>
      self.all_transform_child_flags() |
      TransformES2015 |
      TransformES2018 |
      TransformYield
    SpreadElement =>
      self.all_transform_child_flags() | TransformES2015 | TransformRestOrSpread
    ClassDeclaration | ClassExpression => {
      if self.kind == ClassDeclaration &&
        self.has_transform_modifier(DeclareKeyword) {
        return TransformTypeScript
      }
      let flags = self.transform_field_flags(field => {
          if field == "name" {
            IdentifierName
          } else {
            Include
          }
        }) |
        TransformES2015
      if self.has_transform_field("typeParameters") ||
        (
          self.kind == ClassDeclaration &&
          (flags & TransformTypeScriptClassSyntax) != 0
        ) {
        flags | TransformTypeScript
      } else {
        flags
      }
    }
    MetaProperty =>
      self.all_transform_child_flags() |
      (match self.operator {
        Some(NewKeyword) => TransformES2015
        Some(ImportKeyword) => TransformES2020
        _ => 0
      })
    VariableStatement if self.has_transform_modifier(DeclareKeyword) =>
      TransformTypeScript
    ForOfStatement =>
      self.all_transform_child_flags() |
      TransformES2015 |
      (if self.has_transform_field("awaitModifier") {
        TransformES2018
      } else {
        0
      })
    ContinueStatement | BreakStatement =>
      self.all_transform_child_flags() | TransformHoistedDeclarationOrCompletion
    ReturnStatement =>
      self.all_transform_child_flags() |
      TransformES2018 |
      TransformHoistedDeclarationOrCompletion
    VariableDeclarationList =>
      self.all_transform_child_flags() |
      TransformHoistedDeclarationOrCompletion |
      (if (self.flags & (FlagLet | FlagConst | FlagUsing)) != 0 {
        TransformES2015 | TransformBlockScopedBinding
      } else {
        0
      }) |
      (if (self.flags & FlagUsing) != 0 { TransformESNext } else { 0 })
    ModuleDeclaration if self.has_transform_modifier(DeclareKeyword) =>
      TransformTypeScript
    EnumDeclaration | ModuleDeclaration =>
      (self.all_transform_child_flags() & TransformPossibleTopLevelAwait.lnot()) |
      TransformTypeScript
    ImportEqualsDeclaration =>
      (self.all_transform_child_flags() & TransformPossibleTopLevelAwait.lnot()) |
      (if self.transform_node_field("moduleReference")
        is Some({ kind: ExternalModuleReference, .. }) {
        0
      } else {
        TransformTypeScript
      })
    ImportDeclaration | ExportDeclaration =>
      self.transform_field_flags(field => {
        if field == "attributes" ||
          (self.kind == ImportDeclaration && field == "modifiers") {
          Exclude
        } else {
          WithoutTopLevelAwait
        }
      })
    ImportClause
    | NamespaceImport
    | NamespaceExport
    | NamedImports
    | NamedExports
    | ImportSpecifier
    | ExportSpecifier
    | ExportAssignment
    | ExternalModuleReference =>
      (self.all_transform_child_flags() & TransformPossibleTopLevelAwait.lnot()) |
      (if self.kind == ImportClause && self.operator == Some(TypeKeyword) {
        TransformTypeScript
      } else if self.kind == NamespaceExport {
        TransformES2020
      } else {
        0
      })
    ImportAttributes | ImportAttribute => TransformESNext
    JSDocFunctionType =>
      self.transform_field_flags(field => {
        if field == "parameters" {
          Include
        } else {
          Exclude
        }
      }) |
      (if self.has_transform_field("type") { TransformTypeScript } else { 0 })
    JsxOpeningElement | JsxSelfClosingElement =>
      self.all_transform_child_flags() |
      TransformJsx |
      (if self.has_transform_field("typeArguments") {
        TransformTypeScript
      } else {
        0
      })
    JsxElement
    | JsxFragment
    | JsxClosingElement
    | JsxOpeningFragment
    | JsxClosingFragment
    | JsxAttribute
    | JsxAttributes
    | JsxSpreadAttribute
    | JsxExpression
    | JsxNamespacedName
    | JsxText
    | JsxTextAllWhiteSpaces => self.all_transform_child_flags() | TransformJsx
    HeritageClause =>
      self.all_transform_child_flags() |
      (match self.operator {
        Some(ExtendsKeyword) => TransformES2015
        Some(ImplementsKeyword) => TransformTypeScript
        _ => 0
      })
    CatchClause =>
      self.all_transform_child_flags() |
      (if !self.has_transform_field("variableDeclaration") {
        TransformES2019
      } else {
        0
      })
    SpreadAssignment =>
      self.all_transform_child_flags() |
      TransformES2018 |
      TransformObjectRestOrSpread
    EnumMember => self.all_transform_child_flags() | TransformTypeScript
    ArrayLiteralExpression
    | ObjectLiteralExpression
    | ParenthesizedExpression
    | DeleteExpression
    | TypeOfExpression
    | VoidExpression
    | ConditionalExpression
    | Block
    | VariableStatement
    | ExpressionStatement
    | IfStatement
    | DoStatement
    | WhileStatement
    | ForStatement
    | ForInStatement
    | WithStatement
    | SwitchStatement
    | LabeledStatement
    | ThrowStatement
    | TryStatement
    | ModuleBlock
    | CaseBlock
    | CaseClause
    | DefaultClause
    | JSDocMemberName
    | SourceFile
    | CommaListExpression
    | SyntheticReferenceExpression => self.all_transform_child_flags()
    _ => 0
  }
}

///|
priv enum TransformFrame {
  NodeFrame(Node, Int32)
  ListFrame(NodeList, Int32)
}

///|
// Walk the tree in postorder with one frame per ancestor, including for deeply
// nested left-associative expressions and for files with wide statement lists.
fn set_transform_flags(root : Node) -> Unit {
  let stack = [NodeFrame(root, 0)]
  while stack.pop() is Some(frame) {
    match frame {
      NodeFrame(node, index) if index < node.children.length() => {
        stack.push(NodeFrame(node, index + 1))
        match node.children[index] {
          Single(child) => stack.push(NodeFrame(child, 0))
          List(list) => stack.push(ListFrame(list, 0))
        }
      }
      NodeFrame(node, index) => {
        let doc_index = index - node.children.length()
        if node.js_doc is Some(docs) && docs.get(doc_index) is Some(doc) {
          stack.push(NodeFrame(node, index + 1))
          stack.push(NodeFrame(doc, 0))
        } else {
          node.transform_flags = node.calculate_transform_flags()
        }
      }
      ListFrame(list, index) =>
        if list.nodes.get(index) is Some(node) {
          stack.push(ListFrame(list, index + 1))
          stack.push(NodeFrame(node, 0))
        } else {
          let mut flags = 0
          for node in list.nodes {
            flags = flags | node.propagated_transform_flags()
          }
          list.transform_flags = flags
        }
    }
  }
}
