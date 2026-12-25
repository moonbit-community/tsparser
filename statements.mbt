///|
fn Parser::statement(self : Parser) -> Node {
  self.parse_statement_stack(ReadStatement)
}

///|
fn Parser::jump_statement(self : Parser) -> Node {
  let pos = self.pos()
  let token_kind = self.kind()
  self.next()
  let children = []
  let kind = match token_kind {
    BreakKeyword | ContinueKeyword => {
      if !self.can_insert_semicolon() && self.kind() != SemicolonToken {
        children.push(Single(self.identifier()))
      }
      if token_kind == BreakKeyword {
        BreakStatement
      } else {
        ContinueStatement
      }
    }
    _ => DebuggerStatement
  }
  self.semicolon()
  self.finish(kind, pos, children~)
}

///|
priv struct ForHeader {
  pos : Int32
  await_token : Node?
}

///|
fn Parser::read_for_initializer(
  self : Parser,
  frames : ParserFrames,
) -> ParserStep {
  let pos = self.pos()
  self.next()
  let await_token = self.optional_token(AwaitKeyword)
  ignore(self.expect(OpenParenToken, "("))
  let header = { pos, await_token, }
  if self.is_variable_start(in_for=true) {
    frames.push_statement(FinishForInitializer(header))
    return ReadVariableList(true)
  }
  if self.kind() != SemicolonToken {
    frames.push_statement(FinishForInitializer(header))
    frames.push_statement(RestoreStatementContext(self.context))
    self.context = (self.context | FlagDisallowIn) & FlagDecorator.lnot()
    return ReadCommaExpression
  }
  self.finish_for_initializer(header, None, frames)
}

///|
fn Parser::finish_for_initializer(
  self : Parser,
  header : ForHeader,
  initializer : Node?,
  frames : ParserFrames,
) -> ParserStep {
  let { pos, await_token, } = header
  let is_of = if await_token is Some(_) {
    self.expect(OfKeyword, "of")
  } else {
    self.eat(OfKeyword)
  }
  if is_of || self.eat(InKeyword) {
    let kind = if is_of { ForOfStatement } else { ForInStatement }
    let children = []
    if is_of {
      child(children, await_token)
    }
    child(children, initializer)
    let child_slot_mask = if is_of {
      child_slots([await_token is Some(_), initializer is Some(_), true, true])
    } else {
      child_slots([initializer is Some(_), true, true])
    }
    frames.push_statement(
      FinishForHeaderExpression(
        statement_header(kind, pos, children, child_slot_mask~),
      ),
    )
    if is_of {
      frames.push_statement(RestoreStatementContext(self.context))
      self.context = self.context & (FlagDisallowIn | FlagDecorator).lnot()
      return ReadAssignment(true)
    }
    return self.read_statement_expression(frames)
  }
  ignore(self.expect(SemicolonToken, ";"))
  if self.kind() != SemicolonToken && self.kind() != CloseParenToken {
    frames.push_statement(FinishForCondition(pos, initializer))
    return self.read_statement_expression(frames)
  }
  self.read_for_incrementor(pos, initializer, None, frames)
}

///|
fn Parser::read_for_incrementor(
  self : Parser,
  pos : Int32,
  initializer : Node?,
  condition : Node?,
  frames : ParserFrames,
) -> ParserStep {
  let children = []
  child(children, initializer)
  child(children, condition)
  ignore(self.expect(SemicolonToken, ";"))
  let incrementor = self.kind() != CloseParenToken
  let child_slot_mask = child_slots([
    initializer is Some(_),
    condition is Some(_),
    incrementor,
    true,
  ])
  let header = statement_header(ForStatement, pos, children, child_slot_mask~)
  if incrementor {
    frames.push_statement(FinishForHeaderExpression(header))
    return self.read_statement_expression(frames)
  }
  self.read_for_body(header, frames)
}

///|
fn Parser::read_for_body(
  self : Parser,
  header : StatementHeader,
  frames : ParserFrames,
) -> ParserStep {
  ignore(self.expect(CloseParenToken, ")"))
  frames.push_statement(FinishStatementBody(header))
  ReadStatement
}
