///|
priv enum TypeStep {
  StartType
  ReadCompositeType(SyntaxKind)
  ReadTypeOperator
  ReadPrimaryType
  ReadTupleElement
  ReadTypeList(TypeList)
  ReadTypeParameter
  ReadSignatureTypeParameters(StatementHeader)
  ReadMethodParameters(MethodParametersFrame)
  ReadReturnAnnotation
  ReadTypeOrPredicate
  ReadDocType
  ReadDocFunctionParameter
  ReadDocFunctionReturn(Int32, NodeList)
}

///|
priv struct CompositeTypeList {
  kind : SyntaxKind
  operator : SyntaxKind
  pos : Int32
  types : Array[Node]
}

///|
priv enum TypeFrame {
  RestoreTypeContext(Int32)
  CheckConditionalType(Int32)
  FinishConditionalConstraint(Int32, Node, Int32)
  FinishConditionalTrue(Int32, Array[Child])
  FinishFirstComposite(SyntaxKind, Int32, Bool)
  FinishCompositeElement(CompositeTypeList)
  ReportUnparenthesizedSignature(SyntaxKind)
  WrapTypeOperators(Array[(Int32, SyntaxKind)])
  FinishPrimaryType(Int32)
  FinishTypeIndex(Int32, Node)
  FinishParenthesizedType(Int32)
  FinishTypeNode(StatementHeader)
  FinishTypeModifier(Int32, SyntaxKind)
  FinishInferConstraint(Int32, Int32, Array[Child], Int32, Checkpoint)
  FinishTypeElement(TypeList, Int32)
  FinishTupleOptional
  FinishImportArgument(Int32, Bool)
  FinishTypeTemplateSpan(TypeTemplateFrame, Int32)
  FinishMappedConstraint(MappedTypeHeader, Int32, Node)
  FinishMappedName(MappedTypeHeader)
  FinishMappedValue(MappedTypeHeader)
  FinishTypeParameterConstraint(TypeParameterHeader)
  FinishTypeParameterExpression(TypeParameterHeader)
  FinishTypeParameterDefault(TypeParameterHeader, Node?)
  FinishDocType(Int32, Bool, Bool)
}

///|
fn Parser::parse_type(self : Parser) -> Node {
  self.parse_syntax(ReadType(StartType), expression=false)
}

///|
fn Parser::read_type_step(
  self : Parser,
  step : TypeStep,
  frames : ParserFrames,
) -> ParserStep {
  match step {
    StartType => {
      frames.push_type(RestoreTypeContext(self.context))
      self.context = self.context & (FlagYield | FlagAwait).lnot()
      let pos = self.pos()
      if self.signature_type_head() is Some((kind, modifiers)) {
        self.start_signature_type(pos, kind, modifiers)
      } else {
        frames.push_type(CheckConditionalType(pos))
        ReadType(ReadCompositeType(UnionType))
      }
    }
    ReadCompositeType(kind) => self.read_composite_type(kind, frames)
    ReadTypeOperator => self.read_type_operator(frames)
    ReadPrimaryType => self.read_primary_type(frames)
    ReadTupleElement => self.read_tuple_element(frames)
    ReadTypeList(list) => self.read_type_list(list, frames)
    ReadTypeParameter => self.read_type_parameter(frames)
    ReadSignatureTypeParameters(header) =>
      self.start_parameters(
        (self.context & FlagAwait) != 0,
        TypeSignatureParameters(header),
        frames,
      )
    ReadMethodParameters(signature) =>
      self.read_method_parameters(signature, frames)
    ReadReturnAnnotation => {
      frames.push_type(RestoreTypeContext(self.context))
      self.context = self.context & FlagDisallowConditional.lnot()
      ReadType(ReadTypeOrPredicate)
    }
    ReadTypeOrPredicate => self.read_type_or_predicate(frames)
    ReadDocType => self.read_doc_type(frames)
    ReadDocFunctionParameter => self.read_doc_function_parameter(frames)
    ReadDocFunctionReturn(pos, params) =>
      self.read_doc_function_return(pos, params, frames)
  }
}

///|
fn Parser::read_composite_type(
  self : Parser,
  kind : SyntaxKind,
  frames : ParserFrames,
) -> ParserStep {
  let pos = self.pos()
  let leading = self.eat(
    if kind == UnionType {
      BarToken
    } else {
      AmpersandToken
    },
  )
  frames.push_type(FinishFirstComposite(kind, pos, leading))
  if leading {
    self.read_composite_element(kind, frames)
  } else {
    composite_operand(kind)
  }
}

///|
fn composite_operand(kind : SyntaxKind) -> ParserStep {
  if kind == UnionType {
    ReadType(ReadCompositeType(IntersectionType))
  } else {
    ReadType(ReadTypeOperator)
  }
}

///|
fn Parser::read_composite_element(
  self : Parser,
  kind : SyntaxKind,
  frames : ParserFrames,
) -> ParserStep {
  let pos = self.pos()
  if self.signature_type_head() is Some((signature, modifiers)) {
    frames.push_type(ReportUnparenthesizedSignature(kind))
    self.start_signature_type(pos, signature, modifiers)
  } else {
    composite_operand(kind)
  }
}

///|
fn Parser::finish_composite_first(
  self : Parser,
  kind : SyntaxKind,
  pos : Int32,
  leading : Bool,
  first : Node,
  frames : ParserFrames,
) -> ParserStep {
  let operator = if kind == UnionType { BarToken } else { AmpersandToken }
  if !leading && self.kind() != operator {
    return ParsedNode(first)
  }
  self.continue_composite_type({ kind, operator, pos, types: [first], }, frames)
}

///|
fn Parser::continue_composite_type(
  self : Parser,
  list : CompositeTypeList,
  frames : ParserFrames,
) -> ParserStep {
  if self.eat(list.operator) {
    frames.push_type(FinishCompositeElement(list))
    self.read_composite_element(list.kind, frames)
  } else {
    ParsedNode(
      self.finish(list.kind, list.pos, children=[
        List(node_list(list.pos, self.pos(), list.types)),
      ]),
    )
  }
}

///|
fn Parser::read_type_operator(
  self : Parser,
  frames : ParserFrames,
) -> ParserStep {
  let operators = []
  while self.kind() is (KeyOfKeyword | UniqueKeyword | ReadonlyKeyword) {
    operators.push((self.pos(), self.kind()))
    self.next()
  }
  if !operators.is_empty() {
    frames.push_type(WrapTypeOperators(operators))
  }
  if self.kind() == InferKeyword {
    return self.read_infer_type(frames)
  }
  frames.push_type(RestoreTypeContext(self.context))
  self.context = self.context & FlagDisallowConditional.lnot()
  frames.push_type(FinishPrimaryType(self.pos()))
  ReadType(ReadPrimaryType)
}

///|
fn Parser::finish_type_postfix(
  self : Parser,
  pos : Int32,
  first : Node,
  frames : ParserFrames,
) -> ParserStep {
  let mut base = first
  while !self.token.preceding_line_break {
    match self.kind() {
      OpenBracketToken => {
        self.next()
        if starts_type(self.kind()) {
          frames.push_type(FinishTypeIndex(pos, base))
          return ReadType(StartType)
        }
        ignore(self.expect(CloseBracketToken, "]"))
        base = self.finish(ArrayType, pos, children=[Single(base)])
      }
      ExclamationToken => {
        self.next()
        base = self.finish(
          JSDocNonNullableType,
          pos,
          children=[Single(base)],
          js_doc_details=TypeModifier(postfix=true),
        )
      }
      QuestionToken if !starts_type(self.peek().kind) => {
        self.next()
        base = self.finish(
          JSDocNullableType,
          pos,
          children=[Single(base)],
          js_doc_details=TypeModifier(postfix=true),
        )
      }
      _ => break
    }
  }
  ParsedNode(base)
}

///|
fn Parser::start_conditional_type(
  self : Parser,
  pos : Int32,
  base : Node,
  frames : ParserFrames,
) -> ParserStep {
  if (self.context & FlagDisallowConditional) != 0 ||
    self.token.preceding_line_break ||
    !self.eat(ExtendsKeyword) {
    return ParsedNode(base)
  }
  frames.push_type(FinishConditionalConstraint(pos, base, self.context))
  self.context = self.context | FlagDisallowConditional
  ReadType(StartType)
}

///|
fn Parser::read_infer_type(self : Parser, frames : ParserFrames) -> ParserStep {
  let pos = self.pos()
  self.next()
  let start = self.pos()
  let children = [Single(self.identifier())]
  if self.kind() == ExtendsKeyword {
    let checkpoint = self.checkpoint()
    self.next()
    frames.push_type(
      FinishInferConstraint(pos, start, children, self.context, checkpoint),
    )
    self.context = self.context | FlagDisallowConditional
    ReadType(StartType)
  } else {
    ParsedNode(self.finish_infer_type(pos, start, children))
  }
}

///|
fn Parser::finish_infer_type(
  self : Parser,
  pos : Int32,
  start : Int32,
  children : Array[Child],
) -> Node {
  let child_slot_mask = child_slots([false, true, children.length() > 1])
  let parameter = self.finish(TypeParameter, start, children~, child_slot_mask~)
  self.finish(InferType, pos, children=[Single(parameter)])
}

///|
fn Parser::resume_type(
  self : Parser,
  frame : TypeFrame,
  node : Node,
  frames : ParserFrames,
) -> ParserStep {
  match frame {
    RestoreTypeContext(context) => {
      self.context = context
      ParsedNode(node)
    }
    CheckConditionalType(pos) => self.start_conditional_type(pos, node, frames)
    FinishConditionalConstraint(pos, base, context) => {
      self.context = context
      ignore(self.expect(QuestionToken, "?"))
      frames.push_type(FinishConditionalTrue(pos, [Single(base), Single(node)]))
      ReadType(StartType)
    }
    FinishConditionalTrue(pos, children) => {
      children.push(Single(node))
      ignore(self.expect(ColonToken, ":"))
      frames.push_type(
        FinishTypeNode(statement_header(ConditionalType, pos, children)),
      )
      ReadType(StartType)
    }
    FinishFirstComposite(kind, pos, leading) =>
      self.finish_composite_first(kind, pos, leading, node, frames)
    FinishCompositeElement(list) => {
      list.types.push(node)
      self.continue_composite_type(list, frames)
    }
    ReportUnparenthesizedSignature(kind) => {
      let code = if kind == UnionType { 1385 } else { 1387 }
      let code = if node.kind == ConstructorType { code + 1 } else { code }
      self.scanner.report(code, node.pos, node.end - node.pos)
      ParsedNode(node)
    }
    WrapTypeOperators(operators) => {
      let mut result = node
      while operators.pop() is Some((pos, operator)) {
        result = self.finish(
          TypeOperator,
          pos,
          children=[Single(result)],
          operator~,
        )
      }
      ParsedNode(result)
    }
    FinishPrimaryType(pos) => self.finish_type_postfix(pos, node, frames)
    FinishTypeIndex(pos, base) => {
      ignore(self.expect(CloseBracketToken, "]"))
      let access = self.finish(IndexedAccessType, pos, children=[
        Single(base),
        Single(node),
      ])
      self.finish_type_postfix(pos, access, frames)
    }
    FinishParenthesizedType(pos) => {
      ignore(self.expect(CloseParenToken, ")"))
      ParsedNode(self.finish(ParenthesizedType, pos, children=[Single(node)]))
    }
    FinishTypeNode(header) =>
      ParsedNode(self.finish_statement_body(header, node))
    FinishTypeModifier(pos, kind) => {
      let js_doc_details = if kind == JSDocVariadicType {
        None
      } else {
        Some(TypeModifier(postfix=false))
      }
      ParsedNode(
        self.finish(kind, pos, children=[Single(node)], js_doc_details?),
      )
    }
    FinishInferConstraint(pos, start, children, context, checkpoint) => {
      self.context = context
      if (context & FlagDisallowConditional) != 0 ||
        self.kind() != QuestionToken {
        children.push(Single(node))
      } else {
        self.restore(checkpoint)
      }
      ParsedNode(self.finish_infer_type(pos, start, children))
    }
    FinishTypeElement(list, start) =>
      self.append_type_element(list, start, node, frames)
    FinishTupleOptional =>
      if node.kind == JSDocNullableType &&
        node.children is [Single(inner)] &&
        inner.pos == node.pos {
        self.statistics.node_count += 1
        ParsedNode({ ..node, kind: OptionalType, js_doc_details: None, })
      } else {
        ParsedNode(node)
      }
    FinishImportArgument(pos, is_typeof) =>
      self.finish_import_type_argument(pos, is_typeof, node)
    FinishTypeTemplateSpan(template, pos) =>
      self.finish_type_template_span(template, pos, node, frames)
    FinishMappedConstraint(header, start, name) =>
      self.finish_mapped_constraint(header, start, name, node, frames)
    FinishMappedName(header) => {
      header.children.push(Single(node))
      self.read_mapped_value(header, frames)
    }
    FinishMappedValue(header) => self.enter_mapped_members(header, Some(node))
    FinishTypeParameterConstraint(header) => {
      header.children.push(Single(node))
      self.read_type_parameter_default(header, None, frames)
    }
    FinishTypeParameterExpression(header) =>
      self.read_type_parameter_default(header, Some(node), frames)
    FinishTypeParameterDefault(header, expression) =>
      self.finish_type_parameter(header, Some(node), expression)
    FinishDocType(pos, skip_asterisks, spread) =>
      ParsedNode(self.finish_doc_type(pos, skip_asterisks, spread, node))
  }
}
