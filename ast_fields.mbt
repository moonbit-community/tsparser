///|
/// The TypeScript properties visited by `forEachChild`, in traversal order.
/// `*` marks a property whose array elements are visited individually.
pub fn SyntaxKind::child_field_schema(self : SyntaxKind) -> String {
  match self {
    SourceFile => "statements,endOfFileToken"
    QualifiedName | JSDocMemberName => "left,right"
    TypeParameter => "modifiers,name,constraint,default,expression"
    Parameter => "modifiers,dotDotDotToken,name,questionToken,type,initializer"
    ShorthandPropertyAssignment =>
      "modifiers,name,questionToken,exclamationToken,equalsToken,objectAssignmentInitializer"
    PropertyAssignment =>
      "modifiers,name,questionToken,exclamationToken,initializer"
    PropertyDeclaration =>
      "modifiers,name,questionToken,exclamationToken,type,initializer"
    PropertySignature => "modifiers,name,questionToken,type,initializer"
    FunctionDeclaration | FunctionExpression =>
      "modifiers,asteriskToken,name,typeParameters,parameters,type,body"
    Constructor | GetAccessor | SetAccessor =>
      "modifiers,name,typeParameters,parameters,type,body"
    MethodDeclaration =>
      "modifiers,asteriskToken,name,questionToken,exclamationToken,typeParameters,parameters,type,body"
    MethodSignature =>
      "modifiers,name,questionToken,typeParameters,parameters,type"
    IndexSignature => "modifiers,typeParameters,parameters,type"
    FunctionType | ConstructorType => "modifiers,typeParameters,parameters,type"
    CallSignature | ConstructSignature => "typeParameters,parameters,type"
    ArrowFunction =>
      "modifiers,typeParameters,parameters,type,equalsGreaterThanToken,body"
    ClassStaticBlockDeclaration => "modifiers,body"
    SpreadAssignment
    | ParenthesizedExpression
    | DeleteExpression
    | TypeOfExpression
    | VoidExpression
    | AwaitExpression
    | NonNullExpression
    | SpreadElement
    | ExpressionStatement
    | ReturnStatement
    | ThrowStatement
    | Decorator
    | ComputedPropertyName
    | ExternalModuleReference
    | JsxSpreadAttribute
    | PartiallyEmittedExpression => "expression"
    VariableDeclaration => "name,exclamationToken,type,initializer"
    BindingElement => "dotDotDotToken,propertyName,name,initializer"
    TypeReference => "typeName,typeArguments"
    TypePredicate => "assertsModifier,parameterName,type"
    TypeQuery => "exprName,typeArguments"
    TypeLiteral => "members"
    ArrayType => "elementType"
    TupleType
    | ObjectBindingPattern
    | ArrayBindingPattern
    | ArrayLiteralExpression
    | NamedImports
    | NamedExports
    | ImportAttributes
    | CommaListExpression => "elements"
    MappedType =>
      "readonlyToken,typeParameter,nameType,questionToken,type,members"
    NamedTupleMember => "dotDotDotToken,name,questionToken,type"
    UnionType | IntersectionType | HeritageClause => "types"
    ConditionalType => "checkType,extendsType,trueType,falseType"
    InferType => "typeParameter"
    ImportType => "argument,attributes,qualifier,typeArguments"
    ImportTypeAssertionContainer => "assertClause"
    ParenthesizedType
    | TypeOperator
    | OptionalType
    | RestType
    | JSDocTypeExpression
    | JSDocNonNullableType
    | JSDocNullableType
    | JSDocOptionalType
    | JSDocVariadicType => "type"
    IndexedAccessType => "objectType,indexType"
    LiteralType => "literal"
    ObjectLiteralExpression | JsxAttributes => "properties"
    PropertyAccessExpression => "expression,questionDotToken,name"
    ElementAccessExpression => "expression,questionDotToken,argumentExpression"
    CallExpression | NewExpression =>
      "expression,questionDotToken,typeArguments,arguments"
    TaggedTemplateExpression => "tag,questionDotToken,typeArguments,template"
    TypeAssertionExpression => "type,expression"
    PrefixUnaryExpression | PostfixUnaryExpression => "operand"
    YieldExpression => "asteriskToken,expression"
    BinaryExpression => "left,operatorToken,right"
    AsExpression | SatisfiesExpression => "expression,type"
    MetaProperty
    | NamespaceImport
    | NamespaceExport
    | JSDocNameReference
    | JSDocLink
    | JSDocLinkCode
    | JSDocLinkPlain => "name"
    ConditionalExpression =>
      "condition,questionToken,whenTrue,colonToken,whenFalse"
    Block | ModuleBlock | DefaultClause => "statements"
    VariableStatement => "modifiers,declarationList"
    VariableDeclarationList => "declarations"
    IfStatement => "expression,thenStatement,elseStatement"
    DoStatement => "statement,expression"
    WhileStatement | WithStatement => "expression,statement"
    ForStatement => "initializer,condition,incrementor,statement"
    ForInStatement => "initializer,expression,statement"
    ForOfStatement => "awaitModifier,initializer,expression,statement"
    ContinueStatement | BreakStatement => "label"
    SwitchStatement => "expression,caseBlock"
    CaseBlock => "clauses"
    CaseClause => "expression,statements"
    LabeledStatement => "label,statement"
    TryStatement => "tryBlock,catchClause,finallyBlock"
    CatchClause => "variableDeclaration,block"
    ClassDeclaration | ClassExpression | InterfaceDeclaration =>
      "modifiers,name,typeParameters,heritageClauses,members"
    TypeAliasDeclaration => "modifiers,name,typeParameters,type"
    EnumDeclaration => "modifiers,name,members"
    EnumMember | JsxAttribute => "name,initializer"
    ModuleDeclaration => "modifiers,name,body"
    ImportEqualsDeclaration => "modifiers,name,moduleReference"
    ImportDeclaration => "modifiers,importClause,moduleSpecifier,attributes"
    ImportClause => "name,namedBindings"
    NamespaceExportDeclaration => "modifiers,name"
    ExportDeclaration => "modifiers,exportClause,moduleSpecifier,attributes"
    ExportAssignment => "modifiers,expression"
    ImportSpecifier | ExportSpecifier => "propertyName,name"
    ImportAttribute => "name,value"
    MissingDeclaration => "modifiers"
    TemplateExpression | TemplateLiteralType => "head,templateSpans"
    TemplateSpan => "expression,literal"
    TemplateLiteralTypeSpan => "type,literal"
    ExpressionWithTypeArguments => "expression,typeArguments"
    JsxElement => "openingElement,children,closingElement"
    JsxFragment => "openingFragment,children,closingFragment"
    JsxOpeningElement | JsxSelfClosingElement =>
      "tagName,typeArguments,attributes"
    JsxExpression => "dotDotDotToken,expression"
    JsxClosingElement => "tagName"
    JsxNamespacedName => "namespace,name"
    JSDocFunctionType => "parameters,type"
    JSDoc => "comment,tags"
    JSDocSeeTag => "tagName,name,comment"
    JSDocParameterTag | JSDocPropertyTag =>
      "tagName,name,typeExpression,comment"
    JSDocImplementsTag | JSDocAugmentsTag => "tagName,class,comment"
    JSDocTemplateTag => "tagName,constraint,typeParameters,comment"
    JSDocTypedefTag | JSDocCallbackTag =>
      "tagName,fullName,typeExpression,comment"
    JSDocReturnTag
    | JSDocTypeTag
    | JSDocThisTag
    | JSDocEnumTag
    | JSDocSatisfiesTag
    | JSDocThrowsTag
    | JSDocOverloadTag => "tagName,typeExpression,comment"
    JSDocSignature => "*typeParameters,*parameters,type"
    JSDocTypeLiteral => "*jsDocPropertyTags"
    JSDocTag
    | JSDocClassTag
    | JSDocPublicTag
    | JSDocPrivateTag
    | JSDocProtectedTag
    | JSDocReadonlyTag
    | JSDocDeprecatedTag
    | JSDocOverrideTag
    | JSDocAuthorTag => "tagName,comment"
    JSDocImportTag => "tagName,importClause,moduleSpecifier,attributes,comment"
    _ => ""
  }
}

///|
/// Whether this JSDoc kind may reorder fields or visit array elements directly.
pub fn SyntaxKind::dynamic_child_fields(self : SyntaxKind) -> Bool {
  self == JSDoc ||
  self == JSDocSignature ||
  self == JSDocTypeLiteral ||
  (self.id() >= JSDocTag.id() && self.id() <= JSDocImportTag.id())
}

///|
/// For a fixed order schema, bit `n` marks the presence of field `n`.
pub fn Node::child_field_mask(self : Node) -> Int32 {
  if self.child_slot_mask >= 0 {
    return self.child_slot_mask
  }
  match self.kind {
    PropertyAccessExpression | ElementAccessExpression if self.children.length() ==
      2 => 5
    YieldExpression if self.children.length() == 1 => 2
    TypeParameter if self.children.length() == 1 => 2
    ModuleDeclaration if self.children.length() == 1 => 2
    ModuleDeclaration if self.children.length() == 2 => 6
    ImportSpecifier | ExportSpecifier | JsxExpression if self.children.length() ==
      1 => 2
    JsxOpeningElement | JsxSelfClosingElement if self.children.length() == 2 =>
      5
    _ => (1 << self.children.length()) - 1
  }
}

///|
/// Returns the official property name for an entry in `children`.
pub fn Node::child_field(self : Node, index : Int32) -> String? {
  if index < 0 || index >= self.children.length() {
    return None
  }
  if self.kind.dynamic_child_fields() {
    return Some(self.doc_child_field(index))
  }
  let schema = self.kind.child_field_schema()
  if schema.is_empty() {
    return None
  }
  let mut next = 0
  let mut mask = self.child_field_mask()
  for field in schema.split(",") {
    if (mask & 1) != 0 {
      if next == index {
        return Some(field.to_owned())
      }
      next += 1
    }
    mask = mask >> 1
  }
  None
}

///|
fn Node::doc_child_field(self : Node, index : Int32) -> String {
  let child = self.children[index]
  match self.kind {
    JSDoc =>
      if child is List(list) &&
        list.nodes.get(0) is Some(first) &&
        first.kind.id() >= JSDocTag.id() &&
        first.kind.id() <= JSDocImportTag.id() {
        "tags"
      } else {
        "comment"
      }
    JSDocTypeLiteral => "jsDocPropertyTags"
    JSDocSignature =>
      match child {
        Single({ kind: JSDocReturnTag, .. }) => "type"
        Single({ kind: JSDocTemplateTag, .. }) => "typeParameters"
        _ => "parameters"
      }
    _ if index == 0 => "tagName"
    JSDocTemplateTag =>
      match child {
        Single(_) => "constraint"
        List(_) => {
          let parameters = if self.children[1] is Single(_) { 2 } else { 1 }
          if index == parameters {
            "typeParameters"
          } else {
            "comment"
          }
        }
      }
    _ if child is List(_) => "comment"
    JSDocParameterTag | JSDocPropertyTag =>
      if child is Single({ kind: JSDocTypeExpression, .. }) {
        "typeExpression"
      } else {
        "name"
      }
    JSDocTypedefTag | JSDocCallbackTag =>
      match child {
        Single(
          { kind: JSDocTypeExpression | JSDocTypeLiteral | JSDocSignature, .. },
        ) => "typeExpression"
        _ => "fullName"
      }
    JSDocSeeTag => "name"
    JSDocImplementsTag | JSDocAugmentsTag => "class"
    JSDocImportTag =>
      match child {
        Single({ kind: ImportClause, .. }) => "importClause"
        Single({ kind: ImportAttributes, .. }) => "attributes"
        _ => "moduleSpecifier"
      }
    _ => "typeExpression"
  }
}
