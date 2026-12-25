///|
priv enum TypeListCompletion {
  CompleteReferenceType(SyntaxKind, Int32, Node)
  CompleteTupleType(Int32)
  CompleteImportType(StatementHeader, Bool)
  CompleteSignatureTypeParameters(StatementHeader)
  CompleteMethodTypeParameters(MethodParametersFrame)
  CompleteDocFunctionType(Int32)
  CompleteExpressionTypeArguments(Checkpoint, ExpressionTypeArgumentTarget)
  CompleteJsxTypeArguments(JsxTagHeader)
}

///|
priv struct TypeList {
  pos : Int32
  context : ListContext
  nodes : Array[Node]
  completion : TypeListCompletion
  mut trailing_comma : Bool
}

///|
fn Parser::enter_type_list(
  self : Parser,
  context : ListContext,
  completion : TypeListCompletion,
) -> ParserStep {
  self.lists.push(context)
  ReadType(
    ReadTypeList({
      pos: self.pos(),
      context,
      nodes: [],
      completion,
      trailing_comma: false,
    }),
  )
}

///|
fn Parser::read_type_list(
  self : Parser,
  list : TypeList,
  frames : ParserFrames,
) -> ParserStep {
  match self.next_list_element(list.context) {
    Some(FreshElement) => {
      frames.push_type(FinishTypeElement(list, self.token.start))
      match list.context {
        TupleElements => ReadType(ReadTupleElement)
        TypeParameters => ReadType(ReadTypeParameter)
        JSDocParameters => ReadType(ReadDocFunctionParameter)
        _ => ReadType(StartType)
      }
    }
    Some(ReusedElement(node)) => {
      let start = self.token.start
      let node = self.consume_reused_node(node)
      self.append_type_element(list, start, node, frames)
    }
    None => self.finish_type_list(list, frames)
  }
}

///|
fn Parser::append_type_element(
  self : Parser,
  list : TypeList,
  start : Int32,
  node : Node,
  frames : ParserFrames,
) -> ParserStep {
  list.nodes.push(node)
  let separator = self.delimited_separator(list.context, start)
  list.trailing_comma = separator is CommaSeparator
  if separator is EndOfList {
    self.finish_type_list(list, frames)
  } else {
    ReadType(ReadTypeList(list))
  }
}

///|
fn Parser::finish_type_list(
  self : Parser,
  list : TypeList,
  frames : ParserFrames,
) -> ParserStep {
  ignore(self.lists.pop())
  let nodes = node_list(
    list.pos,
    self.pos(),
    list.nodes,
    trailing_comma=list.trailing_comma,
  )
  match list.completion {
    CompleteReferenceType(kind, pos, name) => {
      ignore(self.expect(GreaterThanToken, ">"))
      ParsedNode(self.finish(kind, pos, children=[Single(name), List(nodes)]))
    }
    CompleteTupleType(pos) => {
      ignore(self.expect(CloseBracketToken, "]"))
      ParsedNode(self.finish(TupleType, pos, children=[List(nodes)]))
    }
    CompleteImportType(header, is_typeof) => {
      ignore(self.expect(GreaterThanToken, ">"))
      header.children.push(List(nodes))
      ParsedNode(self.finish_import_type(header, is_typeof))
    }
    CompleteSignatureTypeParameters(header) => {
      ignore(self.expect(GreaterThanToken, ">"))
      header.children.push(List(nodes))
      ReadType(ReadSignatureTypeParameters(header))
    }
    CompleteMethodTypeParameters(signature) => {
      ignore(self.expect(GreaterThanToken, ">"))
      signature.declaration.children.push(List(nodes))
      ReadType(ReadMethodParameters(signature))
    }
    CompleteDocFunctionType(pos) => {
      ignore(self.expect(CloseParenToken, ")"))
      ReadType(ReadDocFunctionReturn(pos, nodes))
    }
    CompleteExpressionTypeArguments(checkpoint, target) =>
      self.finish_expression_type_arguments(checkpoint, target, nodes, frames)
    CompleteJsxTypeArguments(header) => {
      ignore(self.expect(GreaterThanToken, ">"))
      header.children.push(List(nodes))
      self.start_jsx_attributes(header)
    }
  }
}

///|
fn Parser::read_reference_type(
  self : Parser,
  kind : SyntaxKind,
  pos : Int32,
  name : Node,
) -> ParserStep {
  if self.eat_type_argument_open() {
    self.enter_type_list(TypeArguments, CompleteReferenceType(kind, pos, name))
  } else {
    ParsedNode(self.finish(kind, pos, children=[Single(name)]))
  }
}

///|
fn Parser::read_primary_type(
  self : Parser,
  frames : ParserFrames,
) -> ParserStep {
  let pos = self.pos()
  self.token = self.scanner.rescan_jsdoc_type_prefix(self.token)
  let kind = self.kind()
  match kind {
    _ if is_simple_type(kind) => {
      let checkpoint = self.checkpoint()
      let keyword = self.consume_token()
      if self.kind() == DotToken {
        self.restore(checkpoint)
        let name = self.entity_name(allow_reserved=true)
        self.read_reference_type(TypeReference, pos, name)
      } else {
        ParsedNode(keyword)
      }
    }
    VoidKeyword => ParsedNode(self.consume_token())
    FunctionKeyword if self.peek().kind == OpenParenToken =>
      self.read_doc_function_type()
    StringLiteral | NumericLiteral | BigIntLiteral => {
      let literal = self.literal()
      ParsedNode(self.finish(LiteralType, pos, children=[Single(literal)]))
    }
    TrueKeyword | FalseKeyword | NullKeyword => {
      let literal = self.consume_token()
      ParsedNode(self.finish(LiteralType, pos, children=[Single(literal)]))
    }
    MinusToken => {
      self.next()
      let literal = self.literal()
      let minus = self.finish(
        PrefixUnaryExpression,
        pos,
        children=[Single(literal)],
        operator=MinusToken,
      )
      ParsedNode(self.finish(LiteralType, pos, children=[Single(minus)]))
    }
    OpenParenToken => {
      self.next()
      frames.push_type(FinishParenthesizedType(pos))
      ReadType(StartType)
    }
    OpenBracketToken => {
      self.next()
      self.enter_type_list(TupleElements, CompleteTupleType(pos))
    }
    OpenBraceToken => self.read_object_type(frames)
    ThisKeyword => {
      self.next()
      let this_type = self.finish(ThisType, pos)
      if !self.token.preceding_line_break && self.eat(IsKeyword) {
        let child_slot_mask = child_slots([false, true, true])
        frames.push_type(
          FinishTypeNode(
            statement_header(
              TypePredicate,
              pos,
              [Single(this_type)],
              child_slot_mask~,
            ),
          ),
        )
        ReadType(StartType)
      } else {
        ParsedNode(this_type)
      }
    }
    AssertsKeyword if is_identifier_name(self.peek().kind) => {
      let children = [Single(self.consume_token())]
      if self.kind() == ThisKeyword {
        let start = self.pos()
        self.next()
        children.push(Single(self.finish(ThisType, start)))
      } else {
        children.push(Single(self.identifier()))
      }
      if self.eat(IsKeyword) {
        frames.push_type(
          FinishTypeNode(statement_header(TypePredicate, pos, children)),
        )
        ReadType(StartType)
      } else {
        ParsedNode(self.finish(TypePredicate, pos, children~))
      }
    }
    TypeOfKeyword => {
      self.next()
      if self.kind() == ImportKeyword {
        self.read_import_type(pos, true, frames)
      } else {
        let name = self.entity_name()
        self.read_reference_type(TypeQuery, pos, name)
      }
    }
    ImportKeyword => self.read_import_type(pos, false, frames)
    NoSubstitutionTemplateLiteral => {
      let literal = self.template_head(false)
      ParsedNode(self.finish(LiteralType, pos, children=[Single(literal)]))
    }
    TemplateHead => self.read_type_template(frames)
    AsteriskToken => {
      self.next()
      ParsedNode(self.finish(JSDocAllType, pos))
    }
    QuestionToken | ExclamationToken | DotDotDotToken => {
      self.next()
      if kind == QuestionToken {
        match self.kind() {
          CommaToken
          | CloseBraceToken
          | CloseParenToken
          | GreaterThanToken
          | EqualsToken
          | BarToken => return ParsedNode(self.finish(JSDocUnknownType, pos))
          _ => ()
        }
      }
      let wrapper = match kind {
        QuestionToken => JSDocNullableType
        ExclamationToken => JSDocNonNullableType
        _ => JSDocVariadicType
      }
      frames.push_type(FinishTypeModifier(pos, wrapper))
      if kind == ExclamationToken {
        ReadType(ReadPrimaryType)
      } else {
        ReadType(StartType)
      }
    }
    _ => {
      let name = self.entity_name(diagnostic=1110)
      self.read_reference_type(TypeReference, pos, name)
    }
  }
}

///|
fn Parser::read_tuple_element(
  self : Parser,
  frames : ParserFrames,
) -> ParserStep {
  let pos = self.pos()
  let checkpoint = self.checkpoint()
  ignore(self.eat(DotDotDotToken))
  let named = if is_identifier_name(self.kind()) {
    self.next()
    ignore(self.eat(QuestionToken))
    self.kind() == ColonToken
  } else {
    false
  }
  self.restore(checkpoint)
  if named {
    let spread = self.optional_token(DotDotDotToken)
    let name = self.identifier(name=true)
    let question = self.optional_token(QuestionToken)
    ignore(self.eat(ColonToken))
    let children = []
    child(children, spread)
    children.push(Single(name))
    child(children, question)
    let child_slot_mask = child_slots([
      spread is Some(_),
      true,
      question is Some(_),
      true,
    ])
    frames.push_type(
      FinishTypeNode(
        statement_header(NamedTupleMember, pos, children, child_slot_mask~),
      ),
    )
  }
  self.read_tuple_element_type(frames)
}

///|
fn Parser::read_tuple_element_type(
  self : Parser,
  frames : ParserFrames,
) -> ParserStep {
  let pos = self.pos()
  if self.eat(DotDotDotToken) {
    frames.push_type(FinishTypeNode(statement_header(RestType, pos, [])))
  } else {
    frames.push_type(FinishTupleOptional)
  }
  ReadType(StartType)
}

///|
priv struct TypeTemplateFrame {
  pos : Int32
  head : Node
  span_pos : Int32
  spans : Array[Node]
}

///|
fn Parser::read_type_template(
  self : Parser,
  frames : ParserFrames,
) -> ParserStep {
  let pos = self.pos()
  let head = self.template_head(false)
  let span_pos = self.pos()
  let template = { pos, head, span_pos, spans: [], }
  frames.push_type(FinishTypeTemplateSpan(template, span_pos))
  ReadType(StartType)
}

///|
fn Parser::finish_type_template_span(
  self : Parser,
  template : TypeTemplateFrame,
  pos : Int32,
  value : Node,
  frames : ParserFrames,
) -> ParserStep {
  let literal = self.template_span_end(false)
  template.spans.push(
    self.finish(TemplateLiteralTypeSpan, pos, children=[
      Single(value),
      Single(literal),
    ]),
  )
  if literal.kind == TemplateMiddle {
    frames.push_type(FinishTypeTemplateSpan(template, self.pos()))
    ReadType(StartType)
  } else {
    ParsedNode(
      self.finish(TemplateLiteralType, template.pos, children=[
        Single(template.head),
        List(node_list(template.span_pos, self.pos(), template.spans)),
      ]),
    )
  }
}
