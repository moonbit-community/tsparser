///|
priv enum ParserStep {
  ReadCommaExpression
  ReadAssignment(Bool)
  ReadBinary(Int32)
  ReadUnary(Bool)
  ReadLeftHandSide(Bool)
  ReadPrimary
  ReadMemberAccess(Int32, Node, MemberAccessMode)
  ReadExpressionList(ExpressionList)
  ReadStatement
  ReadBlock(SyntaxKind, Bool, Int32?)
  ReadFunction(SyntaxKind, NodeList?)
  ReadMethod(MethodHeader)
  ReadParameterList(ParameterList)
  ReadClass(SyntaxKind, NodeList?)
  ReadMember(Bool)
  ReadHeritageElements(HeritageClauseFrame)
  ReadUndelimitedList(UndelimitedList)
  ReadSwitchClauses(SwitchHeader)
  ReadVariableList(Bool)
  ReadVariableDeclarations(VariableListFrame)
  ReadVariableDeclaration(Bool)
  ReadBindingName(Int32)
  ReadBindingElements(BindingPattern)
  ReadJsxOpening(Bool, Node?)
  ReadJsxChildren(JsxFrame)
  ReadJsxAttributes(JsxAttributeList)
  ReadType(TypeStep)
  ParsedNode(Node)
}

///|
priv enum ParserFrame {
  ResumeExpression(ExpressionFrame)
  ResumeStatement(StatementFrame)
  ResumeType(TypeFrame)
  ResumeJsx(JsxContinuation)
}

///|
priv struct ParserFrames {
  items : Array[ParserFrame]
}

///|
fn ParserFrames::push_expression(
  self : ParserFrames,
  frame : ExpressionFrame,
) -> Unit {
  self.items.push(ResumeExpression(frame))
}

///|
fn ParserFrames::push_statement(
  self : ParserFrames,
  frame : StatementFrame,
) -> Unit {
  self.items.push(ResumeStatement(frame))
}

///|
fn ParserFrames::push_type(self : ParserFrames, frame : TypeFrame) -> Unit {
  self.items.push(ResumeType(frame))
}

///|
fn ParserFrames::push_jsx(self : ParserFrames, frame : JsxContinuation) -> Unit {
  self.items.push(ResumeJsx(frame))
}

///|
// Types, expressions, and statements can contain one another. Keep their
// continuations on the same stack so nesting does not grow the native stack.
fn Parser::parse_syntax(
  self : Parser,
  initial : ParserStep,
  expression~ : Bool,
) -> Node {
  if self.depth >= 384 {
    if initial is ReadType(_) {
      self.error(1110)
      return self.finish(TypeReference, self.pos(), children=[
        Single(self.finish(Identifier, self.pos(), value="")),
      ])
    }
    if expression {
      self.error(1109)
      return self.finish(Identifier, self.pos(), value="")
    }
    self.error(1128)
    return self.finish(EmptyStatement, self.pos())
  }
  self.depth += 1
  let frames = { items: [], }
  let mut step = initial
  while true {
    step = match step {
      ReadCommaExpression => {
        frames.push_expression(ContinueComma)
        ReadAssignment(true)
      }
      ReadAssignment(allow_arrow_return_type) =>
        self.read_assignment(allow_arrow_return_type, frames)
      ReadBinary(minimum) => {
        frames.push_expression(ContinueBinary(minimum))
        frames.push_expression(CheckExponentiation(self.token))
        ReadUnary(false)
      }
      ReadUnary(operand) => self.read_unary(operand, frames)
      ReadLeftHandSide(calls) => self.read_left_hand_side(calls, frames)
      ReadPrimary => self.read_primary(frames)
      ReadMemberAccess(pos, base, mode) =>
        self.read_member_access(pos, base, mode, frames)
      ReadExpressionList(list) => self.read_expression_list(list, frames)
      ReadStatement => self.read_statement(frames)
      ReadBlock(kind, ignore_missing_open, missing_brace_diagnostic) =>
        self.read_statement_block(
          kind, ignore_missing_open, missing_brace_diagnostic,
        )
      ReadFunction(kind, modifiers) => self.read_function(kind, modifiers)
      ReadMethod(header) => self.read_method(header, frames)
      ReadParameterList(list) => self.read_parameter_list(list, frames)
      ReadClass(kind, modifiers) => self.read_class(kind, modifiers)
      ReadMember(in_class) => self.read_member(in_class, frames)
      ReadHeritageElements(clause) =>
        self.read_heritage_elements(clause, frames)
      ReadUndelimitedList(list) => self.read_undelimited_list(list, frames)
      ReadSwitchClauses(header) => self.read_switch_clauses(header, frames)
      ReadVariableList(in_for) => self.read_variable_list(in_for)
      ReadVariableDeclarations(list) =>
        self.read_variable_declarations(list, frames)
      ReadVariableDeclaration(allow_exclamation) =>
        self.read_variable_declaration(allow_exclamation, frames)
      ReadBindingName(private_diagnostic) =>
        self.read_binding_name(private_diagnostic)
      ReadBindingElements(pattern) =>
        self.read_binding_elements(pattern, frames)
      ReadJsxOpening(in_expression, parent_name) =>
        self.read_jsx_opening(in_expression, parent_name)
      ReadJsxChildren(frame) => self.read_jsx_children(frame, frames)
      ReadJsxAttributes(list) => self.read_jsx_attributes(list, frames)
      ReadType(type_step) => self.read_type_step(type_step, frames)
      ParsedNode(node) =>
        match frames.items.pop() {
          Some(ResumeExpression(frame)) =>
            self.resume_expression(frame, node, frames)
          Some(ResumeStatement(frame)) =>
            self.resume_statement(frame, node, frames)
          Some(ResumeType(frame)) => self.resume_type(frame, node, frames)
          Some(ResumeJsx(frame)) => self.resume_jsx(frame, node, frames)
          None => {
            self.depth -= 1
            return node
          }
        }
    }
  } nobreak {
    abort("unfinished syntax frame")
  }
}
