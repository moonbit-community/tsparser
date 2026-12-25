///|
priv struct StatementHeader {
  kind : SyntaxKind
  pos : Int32
  children : Array[Child]
  child_slot_mask : Int32
  flags : Int32
}

///|
fn statement_header(
  kind : SyntaxKind,
  pos : Int32,
  children : Array[Child],
  child_slot_mask~ : Int32 = -1,
  flags~ : Int32 = 0,
) -> StatementHeader {
  { kind, pos, children, child_slot_mask, flags, }
}

///|
fn Parser::finish_statement_body(
  self : Parser,
  header : StatementHeader,
  body : Node,
) -> Node {
  header.children.push(Single(body))
  self.finish(
    header.kind,
    header.pos,
    children=header.children,
    child_slot_mask=header.child_slot_mask,
    flags=header.flags,
  )
}

///|
priv struct SwitchHeader {
  pos : Int32
  expression : Node
  block_pos : Int32
  clauses_pos : Int32
  clauses : Array[Node]
}

///|
priv enum ParenthesizedStatement {
  IfCondition(Int32)
  WhileCondition(Int32)
  WithExpression(Int32)
  SwitchExpression(Int32)
  DoCondition(Int32, Node)
}

///|
priv enum UndelimitedListCompletion {
  CompleteBlock(SyntaxKind, Int32, Token?, Bool?)
  CompleteCase(SwitchHeader, Int32, StatementHeader)
  CompleteHeritageClauses(StatementHeader, Int32)
  CompleteDeclarationMembers(StatementHeader, Int32)
  CompleteTypeMembers(StatementHeader)
}

///|
priv struct UndelimitedList {
  context : ListContext
  pos : Int32
  nodes : Array[Node]
  completion : UndelimitedListCompletion
}

///|
priv enum StatementFrame {
  FinishStatementBody(StatementHeader)
  RestoreStatementContext(Int32)
  FinishFunctionBody(StatementHeader, Int32, Bool)
  FinishMethodReturn(MethodParametersFrame, Bool)
  FinishIfThen(Int32, Node)
  FinishDoBody(Int32)
  FinishParenthesizedStatement(ParenthesizedStatement, Token?)
  FinishSwitchCase(SwitchHeader, Int32, Int32)
  FinishForInitializer(ForHeader)
  FinishForCondition(Int32, Node?)
  FinishForHeaderExpression(StatementHeader)
  FinishExpressionStatement(Int32, Bool)
  FinishJumpExpression(Int32, SyntaxKind)
  FinishTryBlock(Int32)
  FinishCatchVariable(Int32, Node, Int32)
  FinishCatchBlock(Int32, Node, StatementHeader)
  FinishUndelimitedElement(UndelimitedList, Int32)
  FinishVariableStatement(StatementHeader)
  FinishVariableDeclaration(VariableListFrame, Int32)
  ContinueVariableDeclaration(Int32, Bool)
  FinishVariableAnnotation(Int32, Array[Child], Bool)
  FinishTypeAlias(StatementHeader)
  FinishBindingName(Int32, Array[Child], Bool, Bool)
  FinishBindingElement(BindingPattern, Int32)
  FinishComputedMember(MemberHeader, MemberNameCompletion, Int32, Int32)
  FinishPropertyInitializer(PropertyHeader, Int32)
  FinishPropertyAnnotation(MemberHeader, Node, Bool, Bool)
  FinishIndexAnnotation(StatementHeader, Bool)
  FinishHeritageElement(HeritageClauseFrame, Int32, Int32)
  ContinueParameterName(ParameterHeader)
  FinishParameterAnnotation(ParameterHeader, Bool)
  FinishThisParameter(Int32, Array[Child], NodeList?)
  FinishParameterInitializer(StatementHeader, Bool)
  FinishParameterListElement(ParameterList, Int32)
}

///|
fn Parser::parse_statement_stack(self : Parser, initial : ParserStep) -> Node {
  self.parse_syntax(initial, expression=false)
}

///|
fn Parser::read_statement(self : Parser, frames : ParserFrames) -> ParserStep {
  let pos = self.pos()
  match self.kind() {
    SemicolonToken => {
      self.next()
      return ParsedNode(self.finish(EmptyStatement, pos))
    }
    OpenBraceToken => return ReadBlock(Block, false, None)
    IfKeyword => {
      self.next()
      return self.read_parenthesized_statement(IfCondition(pos), frames)
    }
    DoKeyword => {
      self.next()
      frames.push_statement(FinishDoBody(pos))
      return ReadStatement
    }
    WhileKeyword => {
      self.next()
      return self.read_parenthesized_statement(WhileCondition(pos), frames)
    }
    ForKeyword => return self.read_for_initializer(frames)
    SwitchKeyword => {
      self.next()
      return self.read_parenthesized_statement(SwitchExpression(pos), frames)
    }
    TryKeyword | CatchKeyword | FinallyKeyword => {
      ignore(self.expect(TryKeyword, "try"))
      frames.push_statement(FinishTryBlock(pos))
      return ReadBlock(Block, false, None)
    }
    WithKeyword => {
      self.next()
      return self.read_parenthesized_statement(WithExpression(pos), frames)
    }
    ReturnKeyword | ThrowKeyword => return self.read_jump_expression(frames)
    BreakKeyword | ContinueKeyword | DebuggerKeyword =>
      return ParsedNode(self.jump_statement())
    _ => ()
  }
  if self.is_declaration_start() {
    return self.read_declaration(frames)
  }
  frames.push_statement(
    FinishExpressionStatement(pos, self.kind() == OpenParenToken),
  )
  self.read_statement_expression(frames)
}

///|
fn Parser::read_parenthesized_statement(
  self : Parser,
  header : ParenthesizedStatement,
  frames : ParserFrames,
) -> ParserStep {
  let open = self.token
  let open = if self.expect(OpenParenToken, "(") { Some(open) } else { None }
  frames.push_statement(FinishParenthesizedStatement(header, open))
  self.read_statement_expression(frames)
}

///|
fn Parser::finish_parenthesized_statement(
  self : Parser,
  header : ParenthesizedStatement,
  expression : Node,
  frames : ParserFrames,
) -> ParserStep {
  match header {
    IfCondition(pos) => {
      frames.push_statement(FinishIfThen(pos, expression))
      ReadStatement
    }
    WhileCondition(pos) => {
      frames.push_statement(
        FinishStatementBody(
          statement_header(WhileStatement, pos, [Single(expression)]),
        ),
      )
      ReadStatement
    }
    WithExpression(pos) => {
      frames.push_statement(
        FinishStatementBody(
          statement_header(WithStatement, pos, [Single(expression)]),
        ),
      )
      frames.push_statement(RestoreStatementContext(self.context))
      self.context = self.context | FlagInWith
      ReadStatement
    }
    SwitchExpression(pos) => self.start_switch(pos, expression)
    DoCondition(pos, body) => {
      ignore(self.eat(SemicolonToken))
      ParsedNode(
        self.finish(DoStatement, pos, children=[
          Single(body),
          Single(expression),
        ]),
      )
    }
  }
}

///|
fn Parser::read_statement_expression(
  self : Parser,
  frames : ParserFrames,
) -> ParserStep {
  frames.push_statement(RestoreStatementContext(self.context))
  self.context = self.context & (FlagDisallowIn | FlagDecorator).lnot()
  ReadCommaExpression
}

///|
fn Parser::finish_expression_statement(
  self : Parser,
  pos : Int32,
  has_paren : Bool,
  expression : Node,
  frames : ParserFrames,
) -> ParserStep {
  if expression.kind == Identifier && self.eat(ColonToken) {
    frames.push_statement(
      FinishStatementBody(
        statement_header(LabeledStatement, pos, [Single(expression)]),
      ),
    )
    return ReadStatement
  }
  if !self.eat(SemicolonToken) && !self.can_insert_semicolon() {
    self.missing_semicolon_after(expression)
  }
  ParsedNode(
    self.finish(
      ExpressionStatement,
      pos,
      children=[Single(expression)],
      attach_doc=!has_paren,
    ),
  )
}

///|
fn Parser::read_jump_expression(
  self : Parser,
  frames : ParserFrames,
) -> ParserStep {
  let pos = self.pos()
  let is_return = self.kind() == ReturnKeyword
  self.next()
  if is_return && (self.can_insert_semicolon() || self.kind() == SemicolonToken) {
    self.semicolon()
    return ParsedNode(self.finish(ReturnStatement, pos))
  }
  if !is_return && self.token.preceding_line_break {
    self.statistics.identifier_count += 1
    let missing = self.finish(Identifier, self.pos(), value="")
    return ParsedNode(self.finish_jump_expression(pos, ThrowStatement, missing))
  }
  frames.push_statement(
    FinishJumpExpression(
      pos,
      if is_return {
        ReturnStatement
      } else {
        ThrowStatement
      },
    ),
  )
  self.read_statement_expression(frames)
}

///|
fn Parser::finish_jump_expression(
  self : Parser,
  pos : Int32,
  kind : SyntaxKind,
  expression : Node,
) -> Node {
  if kind == ReturnStatement {
    self.semicolon()
  } else if !self.eat(SemicolonToken) && !self.can_insert_semicolon() {
    self.missing_semicolon_after(expression)
  }
  self.finish(kind, pos, children=[Single(expression)])
}

///|
fn Parser::read_statement_block(
  self : Parser,
  kind : SyntaxKind,
  ignore_missing_open : Bool,
  missing_brace_diagnostic : Int32?,
) -> ParserStep {
  let pos = self.pos()
  let token = self.token
  let open = if self.eat(OpenBraceToken) {
    Some(token)
  } else {
    match missing_brace_diagnostic {
      Some(code) => self.error(code)
      None => self.error(1005, arguments=["{"])
    }
    None
  }
  if open is None && !ignore_missing_open {
    let statements = node_list(self.pos(), self.pos(), [], missing=true)
    return ParsedNode(self.finish(kind, pos, children=[List(statements)]))
  }
  let multiline = if kind == Block {
    Some(self.token.preceding_line_break)
  } else {
    None
  }
  self.enter_undelimited_list(
    BlockStatements,
    CompleteBlock(kind, pos, open, multiline),
  )
}

///|
fn Parser::enter_undelimited_list(
  self : Parser,
  context : ListContext,
  completion : UndelimitedListCompletion,
) -> ParserStep {
  self.lists.push(context)
  ReadUndelimitedList({ context, pos: self.pos(), nodes: [], completion, })
}

///|
fn Parser::read_undelimited_list(
  self : Parser,
  list : UndelimitedList,
  frames : ParserFrames,
) -> ParserStep {
  match self.next_list_element(list.context) {
    Some(FreshElement) => {
      frames.push_statement(FinishUndelimitedElement(list, self.token.start))
      match list.context {
        ClassMembers => ReadMember(true)
        TypeMembers => ReadMember(false)
        HeritageClauses => self.read_heritage_clause()
        _ => ReadStatement
      }
    }
    Some(ReusedElement(node)) => {
      let start = self.token.start
      let node = self.consume_reused_node(node)
      self.append_undelimited_element(list.context, start, node, list.nodes)
      ReadUndelimitedList(list)
    }
    None => self.finish_undelimited_list(list)
  }
}

///|
fn Parser::finish_undelimited_list(
  self : Parser,
  list : UndelimitedList,
) -> ParserStep {
  ignore(self.lists.pop())
  let elements = node_list(list.pos, self.pos(), list.nodes)
  match list.completion {
    CompleteBlock(kind, pos, open, multi_line) => {
      if kind == ModuleBlock {
        ignore(self.expect(CloseBraceToken, "}"))
      } else {
        self.expect_close(CloseBraceToken, open)
      }
      let block = self.finish(kind, pos, children=[List(elements)], multi_line?)
      if kind == Block && self.kind() == EqualsToken {
        self.error(2809)
        self.next()
      }
      ParsedNode(block)
    }
    CompleteCase(switch, start, header) => {
      header.children.push(List(elements))
      let clause = self.finish(
        header.kind,
        header.pos,
        children=header.children,
      )
      self.append_undelimited_element(
        SwitchClauses,
        start,
        clause,
        switch.clauses,
      )
      ReadSwitchClauses(switch)
    }
    CompleteHeritageClauses(header, context) => {
      header.children.push(List(elements))
      self.read_declaration_members(header, context)
    }
    CompleteDeclarationMembers(header, context) => {
      ignore(self.expect(CloseBraceToken, "}"))
      self.finish_declaration_members(header, context, elements)
    }
    CompleteTypeMembers(header) => {
      ignore(self.expect(CloseBraceToken, "}"))
      header.children.push(List(elements))
      ParsedNode(
        self.finish(
          header.kind,
          header.pos,
          children=header.children,
          child_slot_mask=header.child_slot_mask,
        ),
      )
    }
  }
}

///|
fn Parser::start_switch(
  self : Parser,
  pos : Int32,
  expression : Node,
) -> ParserStep {
  let block_pos = self.pos()
  ignore(self.expect(OpenBraceToken, "{"))
  self.lists.push(SwitchClauses)
  ReadSwitchClauses({
    pos,
    expression,
    block_pos,
    clauses_pos: self.pos(),
    clauses: [],
  })
}

///|
fn Parser::read_switch_clauses(
  self : Parser,
  switch : SwitchHeader,
  frames : ParserFrames,
) -> ParserStep {
  match self.next_list_element(SwitchClauses) {
    Some(FreshElement) => {
      let start = self.token.start
      let pos = self.pos()
      if self.eat(CaseKeyword) {
        frames.push_statement(FinishSwitchCase(switch, start, pos))
        return self.read_statement_expression(frames)
      }
      self.next()
      self.read_switch_case_body(
        switch,
        start,
        statement_header(DefaultClause, pos, []),
      )
    }
    Some(ReusedElement(node)) => {
      let start = self.token.start
      let node = self.consume_reused_node(node)
      self.append_undelimited_element(
        SwitchClauses,
        start,
        node,
        switch.clauses,
      )
      ReadSwitchClauses(switch)
    }
    None => {
      ignore(self.lists.pop())
      let clauses = node_list(switch.clauses_pos, self.pos(), switch.clauses)
      ignore(self.expect(CloseBraceToken, "}"))
      let block = self.finish(CaseBlock, switch.block_pos, children=[
        List(clauses),
      ])
      ParsedNode(
        self.finish(SwitchStatement, switch.pos, children=[
          Single(switch.expression),
          Single(block),
        ]),
      )
    }
  }
}

///|
fn Parser::read_switch_case_body(
  self : Parser,
  switch : SwitchHeader,
  start : Int32,
  header : StatementHeader,
) -> ParserStep {
  ignore(self.expect(ColonToken, ":"))
  self.enter_undelimited_list(
    SwitchStatements,
    CompleteCase(switch, start, header),
  )
}

///|
fn Parser::read_catch_clause(
  self : Parser,
  try_pos : Int32,
  try_block : Node,
  frames : ParserFrames,
) -> ParserStep {
  let pos = self.pos()
  if !self.eat(CatchKeyword) {
    return self.read_finally_clause(try_pos, try_block, None, frames)
  }
  if self.eat(OpenParenToken) {
    frames.push_statement(FinishCatchVariable(try_pos, try_block, pos))
    return ReadVariableDeclaration(false)
  }
  read_catch_body(try_pos, try_block, pos, None, frames)
}

///|
fn read_catch_body(
  try_pos : Int32,
  try_block : Node,
  pos : Int32,
  variable : Node?,
  frames : ParserFrames,
) -> ParserStep {
  let children = []
  child(children, variable)
  let header = statement_header(
    CatchClause,
    pos,
    children,
    child_slot_mask=child_slots([variable is Some(_), true]),
  )
  frames.push_statement(FinishCatchBlock(try_pos, try_block, header))
  ReadBlock(Block, false, None)
}

///|
fn Parser::read_finally_clause(
  self : Parser,
  pos : Int32,
  try_block : Node,
  catch_clause : Node?,
  frames : ParserFrames,
) -> ParserStep {
  let children = [Single(try_block)]
  child(children, catch_clause)
  let has_finally = catch_clause is None || self.kind() == FinallyKeyword
  let child_slot_mask = child_slots([true, catch_clause is Some(_), has_finally])
  if !has_finally {
    return ParsedNode(
      self.finish(TryStatement, pos, children~, child_slot_mask~),
    )
  }
  if !self.eat(FinallyKeyword) {
    self.error(1472)
  }
  frames.push_statement(
    FinishStatementBody(
      statement_header(TryStatement, pos, children, child_slot_mask~),
    ),
  )
  ReadBlock(Block, false, None)
}

///|
fn Parser::resume_statement(
  self : Parser,
  frame : StatementFrame,
  node : Node,
  frames : ParserFrames,
) -> ParserStep {
  match frame {
    FinishUndelimitedElement(list, start) => {
      self.append_undelimited_element(list.context, start, node, list.nodes)
      ReadUndelimitedList(list)
    }
    FinishVariableStatement(header) => {
      self.semicolon()
      ParsedNode(self.finish_statement_body(header, node))
    }
    FinishVariableDeclaration(list, start) =>
      self.append_variable_declaration(list, start, node)
    ContinueVariableDeclaration(pos, allow_exclamation) =>
      self.finish_variable_declaration(pos, allow_exclamation, node, frames)
    FinishVariableAnnotation(pos, children, has_bang) =>
      self.finish_variable_annotation(
        pos,
        children,
        has_bang,
        Some(node),
        frames,
      )
    FinishTypeAlias(header) => self.finish_type_alias(header, node)
    FinishBindingName(pos, children, spread, property) => {
      children.push(Single(node))
      self.finish_binding_element(pos, children, spread, property, frames)
    }
    FinishBindingElement(pattern, start) =>
      self.append_binding_element(pattern, start, node)
    FinishComputedMember(header, completion, pos, context) => {
      self.context = context
      ignore(self.expect(CloseBracketToken, "]"))
      let name = self.finish(ComputedPropertyName, pos, children=[Single(node)])
      self.finish_member_name(header, completion, name, frames)
    }
    FinishPropertyInitializer(header, context) => {
      self.context = context
      ParsedNode(self.finish_property_member(header, Some(node)))
    }
    FinishPropertyAnnotation(header, name, question, bang) =>
      self.finish_property_annotation(
        header,
        name,
        question,
        bang,
        Some(node),
        frames,
      )
    FinishIndexAnnotation(header, in_class) =>
      self.finish_index_annotation(header, in_class, Some(node))
    FinishHeritageElement(clause, pos, start) => {
      let element = if node.kind == ExpressionWithTypeArguments {
        node
      } else {
        let children = [Single(node)]
        list_child(children, self.bracketed_type_arguments())
        self.finish(ExpressionWithTypeArguments, pos, children~)
      }
      self.append_heritage_element(clause, start, element)
    }
    ContinueParameterName(header) =>
      self.finish_parameter_name(header, node, frames)
    FinishParameterAnnotation(header, optional) =>
      self.finish_parameter_annotation(header, optional, Some(node), frames)
    FinishThisParameter(pos, children, modifiers) =>
      self.finish_this_parameter(pos, children, modifiers, Some(node))
    FinishParameterInitializer(header, top_level) => {
      let parameter = self.finish_statement_body(header, node)
      self.top_level = top_level
      ParsedNode(parameter)
    }
    FinishParameterListElement(list, start) =>
      self.append_parameter(list, start, node, frames)
    FinishStatementBody(header) =>
      ParsedNode(self.finish_statement_body(header, node))
    RestoreStatementContext(context) => {
      self.context = context
      ParsedNode(node)
    }
    FinishFunctionBody(header, context, top_level) => {
      self.context = context
      self.top_level = top_level
      ParsedNode(self.finish_statement_body(header, node))
    }
    FinishMethodReturn(signature, type_signature) =>
      self.finish_method_return(signature, type_signature, Some(node), frames)
    FinishIfThen(pos, condition) => {
      let children = [Single(condition), Single(node)]
      if self.eat(ElseKeyword) {
        frames.push_statement(
          FinishStatementBody(statement_header(IfStatement, pos, children)),
        )
        ReadStatement
      } else {
        ParsedNode(self.finish(IfStatement, pos, children~))
      }
    }
    FinishDoBody(pos) => {
      ignore(self.expect(WhileKeyword, "while"))
      self.read_parenthesized_statement(DoCondition(pos, node), frames)
    }
    FinishParenthesizedStatement(header, open) => {
      self.expect_close(CloseParenToken, open)
      self.finish_parenthesized_statement(header, node, frames)
    }
    FinishSwitchCase(switch, start, pos) =>
      self.read_switch_case_body(
        switch,
        start,
        statement_header(CaseClause, pos, [Single(node)]),
      )
    FinishForInitializer(header) =>
      self.finish_for_initializer(header, Some(node), frames)
    FinishForCondition(pos, initializer) =>
      self.read_for_incrementor(pos, initializer, Some(node), frames)
    FinishForHeaderExpression(header) => {
      header.children.push(Single(node))
      self.read_for_body(header, frames)
    }
    FinishExpressionStatement(pos, has_paren) =>
      self.finish_expression_statement(pos, has_paren, node, frames)
    FinishJumpExpression(pos, kind) =>
      ParsedNode(self.finish_jump_expression(pos, kind, node))
    FinishTryBlock(pos) => self.read_catch_clause(pos, node, frames)
    FinishCatchVariable(try_pos, try_block, pos) => {
      ignore(self.expect(CloseParenToken, ")"))
      read_catch_body(try_pos, try_block, pos, Some(node), frames)
    }
    FinishCatchBlock(pos, try_block, header) => {
      let clause = self.finish_statement_body(header, node)
      self.read_finally_clause(pos, try_block, Some(clause), frames)
    }
  }
}
