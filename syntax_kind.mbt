// Copyright (c) Microsoft Corporation. All rights reserved.
// Licensed under the Apache License, Version 2.0. See LICENSE.
// Generated from TypeScript v6.0.3 by tools/generate-syntax.mjs.

///|
#derive(Eq)
pub(all) enum SyntaxKind {
  Unknown
  EndOfFileToken
  SingleLineCommentTrivia
  MultiLineCommentTrivia
  NewLineTrivia
  WhitespaceTrivia
  ShebangTrivia
  ConflictMarkerTrivia
  NonTextFileMarkerTrivia
  NumericLiteral
  BigIntLiteral
  StringLiteral
  JsxText
  JsxTextAllWhiteSpaces
  RegularExpressionLiteral
  NoSubstitutionTemplateLiteral
  TemplateHead
  TemplateMiddle
  TemplateTail
  OpenBraceToken
  CloseBraceToken
  OpenParenToken
  CloseParenToken
  OpenBracketToken
  CloseBracketToken
  DotToken
  DotDotDotToken
  SemicolonToken
  CommaToken
  QuestionDotToken
  LessThanToken
  LessThanSlashToken
  GreaterThanToken
  LessThanEqualsToken
  GreaterThanEqualsToken
  EqualsEqualsToken
  ExclamationEqualsToken
  EqualsEqualsEqualsToken
  ExclamationEqualsEqualsToken
  EqualsGreaterThanToken
  PlusToken
  MinusToken
  AsteriskToken
  AsteriskAsteriskToken
  SlashToken
  PercentToken
  PlusPlusToken
  MinusMinusToken
  LessThanLessThanToken
  GreaterThanGreaterThanToken
  GreaterThanGreaterThanGreaterThanToken
  AmpersandToken
  BarToken
  CaretToken
  ExclamationToken
  TildeToken
  AmpersandAmpersandToken
  BarBarToken
  QuestionToken
  ColonToken
  AtToken
  QuestionQuestionToken
  BacktickToken
  HashToken
  EqualsToken
  PlusEqualsToken
  MinusEqualsToken
  AsteriskEqualsToken
  AsteriskAsteriskEqualsToken
  SlashEqualsToken
  PercentEqualsToken
  LessThanLessThanEqualsToken
  GreaterThanGreaterThanEqualsToken
  GreaterThanGreaterThanGreaterThanEqualsToken
  AmpersandEqualsToken
  BarEqualsToken
  BarBarEqualsToken
  AmpersandAmpersandEqualsToken
  QuestionQuestionEqualsToken
  CaretEqualsToken
  Identifier
  PrivateIdentifier
  JSDocCommentTextToken
  BreakKeyword
  CaseKeyword
  CatchKeyword
  ClassKeyword
  ConstKeyword
  ContinueKeyword
  DebuggerKeyword
  DefaultKeyword
  DeleteKeyword
  DoKeyword
  ElseKeyword
  EnumKeyword
  ExportKeyword
  ExtendsKeyword
  FalseKeyword
  FinallyKeyword
  ForKeyword
  FunctionKeyword
  IfKeyword
  ImportKeyword
  InKeyword
  InstanceOfKeyword
  NewKeyword
  NullKeyword
  ReturnKeyword
  SuperKeyword
  SwitchKeyword
  ThisKeyword
  ThrowKeyword
  TrueKeyword
  TryKeyword
  TypeOfKeyword
  VarKeyword
  VoidKeyword
  WhileKeyword
  WithKeyword
  ImplementsKeyword
  InterfaceKeyword
  LetKeyword
  PackageKeyword
  PrivateKeyword
  ProtectedKeyword
  PublicKeyword
  StaticKeyword
  YieldKeyword
  AbstractKeyword
  AccessorKeyword
  AsKeyword
  AssertsKeyword
  AssertKeyword
  AnyKeyword
  AsyncKeyword
  AwaitKeyword
  BooleanKeyword
  ConstructorKeyword
  DeclareKeyword
  GetKeyword
  InferKeyword
  IntrinsicKeyword
  IsKeyword
  KeyOfKeyword
  ModuleKeyword
  NamespaceKeyword
  NeverKeyword
  OutKeyword
  ReadonlyKeyword
  RequireKeyword
  NumberKeyword
  ObjectKeyword
  SatisfiesKeyword
  SetKeyword
  StringKeyword
  SymbolKeyword
  TypeKeyword
  UndefinedKeyword
  UniqueKeyword
  UnknownKeyword
  UsingKeyword
  FromKeyword
  GlobalKeyword
  BigIntKeyword
  OverrideKeyword
  OfKeyword
  DeferKeyword
  QualifiedName
  ComputedPropertyName
  TypeParameter
  Parameter
  Decorator
  PropertySignature
  PropertyDeclaration
  MethodSignature
  MethodDeclaration
  ClassStaticBlockDeclaration
  Constructor
  GetAccessor
  SetAccessor
  CallSignature
  ConstructSignature
  IndexSignature
  TypePredicate
  TypeReference
  FunctionType
  ConstructorType
  TypeQuery
  TypeLiteral
  ArrayType
  TupleType
  OptionalType
  RestType
  UnionType
  IntersectionType
  ConditionalType
  InferType
  ParenthesizedType
  ThisType
  TypeOperator
  IndexedAccessType
  MappedType
  LiteralType
  NamedTupleMember
  TemplateLiteralType
  TemplateLiteralTypeSpan
  ImportType
  ObjectBindingPattern
  ArrayBindingPattern
  BindingElement
  ArrayLiteralExpression
  ObjectLiteralExpression
  PropertyAccessExpression
  ElementAccessExpression
  CallExpression
  NewExpression
  TaggedTemplateExpression
  TypeAssertionExpression
  ParenthesizedExpression
  FunctionExpression
  ArrowFunction
  DeleteExpression
  TypeOfExpression
  VoidExpression
  AwaitExpression
  PrefixUnaryExpression
  PostfixUnaryExpression
  BinaryExpression
  ConditionalExpression
  TemplateExpression
  YieldExpression
  SpreadElement
  ClassExpression
  OmittedExpression
  ExpressionWithTypeArguments
  AsExpression
  NonNullExpression
  MetaProperty
  SyntheticExpression
  SatisfiesExpression
  TemplateSpan
  SemicolonClassElement
  Block
  EmptyStatement
  VariableStatement
  ExpressionStatement
  IfStatement
  DoStatement
  WhileStatement
  ForStatement
  ForInStatement
  ForOfStatement
  ContinueStatement
  BreakStatement
  ReturnStatement
  WithStatement
  SwitchStatement
  LabeledStatement
  ThrowStatement
  TryStatement
  DebuggerStatement
  VariableDeclaration
  VariableDeclarationList
  FunctionDeclaration
  ClassDeclaration
  InterfaceDeclaration
  TypeAliasDeclaration
  EnumDeclaration
  ModuleDeclaration
  ModuleBlock
  CaseBlock
  NamespaceExportDeclaration
  ImportEqualsDeclaration
  ImportDeclaration
  ImportClause
  NamespaceImport
  NamedImports
  ImportSpecifier
  ExportAssignment
  ExportDeclaration
  NamedExports
  NamespaceExport
  ExportSpecifier
  MissingDeclaration
  ExternalModuleReference
  JsxElement
  JsxSelfClosingElement
  JsxOpeningElement
  JsxClosingElement
  JsxFragment
  JsxOpeningFragment
  JsxClosingFragment
  JsxAttribute
  JsxAttributes
  JsxSpreadAttribute
  JsxExpression
  JsxNamespacedName
  CaseClause
  DefaultClause
  HeritageClause
  CatchClause
  ImportAttributes
  ImportAttribute
  ImportTypeAssertionContainer
  PropertyAssignment
  ShorthandPropertyAssignment
  SpreadAssignment
  EnumMember
  SourceFile
  Bundle
  JSDocTypeExpression
  JSDocNameReference
  JSDocMemberName
  JSDocAllType
  JSDocUnknownType
  JSDocNullableType
  JSDocNonNullableType
  JSDocOptionalType
  JSDocFunctionType
  JSDocVariadicType
  JSDocNamepathType
  JSDoc
  JSDocText
  JSDocTypeLiteral
  JSDocSignature
  JSDocLink
  JSDocLinkCode
  JSDocLinkPlain
  JSDocTag
  JSDocAugmentsTag
  JSDocImplementsTag
  JSDocAuthorTag
  JSDocDeprecatedTag
  JSDocClassTag
  JSDocPublicTag
  JSDocPrivateTag
  JSDocProtectedTag
  JSDocReadonlyTag
  JSDocOverrideTag
  JSDocCallbackTag
  JSDocOverloadTag
  JSDocEnumTag
  JSDocParameterTag
  JSDocReturnTag
  JSDocThisTag
  JSDocTypeTag
  JSDocTemplateTag
  JSDocTypedefTag
  JSDocSeeTag
  JSDocPropertyTag
  JSDocThrowsTag
  JSDocSatisfiesTag
  JSDocImportTag
  SyntaxList
  NotEmittedStatement
  NotEmittedTypeElement
  PartiallyEmittedExpression
  CommaListExpression
  SyntheticReferenceExpression
  Count
}

///|
pub fn SyntaxKind::id(self : SyntaxKind) -> Int32 {
  match self {
    Unknown => 0
    EndOfFileToken => 1
    SingleLineCommentTrivia => 2
    MultiLineCommentTrivia => 3
    NewLineTrivia => 4
    WhitespaceTrivia => 5
    ShebangTrivia => 6
    ConflictMarkerTrivia => 7
    NonTextFileMarkerTrivia => 8
    NumericLiteral => 9
    BigIntLiteral => 10
    StringLiteral => 11
    JsxText => 12
    JsxTextAllWhiteSpaces => 13
    RegularExpressionLiteral => 14
    NoSubstitutionTemplateLiteral => 15
    TemplateHead => 16
    TemplateMiddle => 17
    TemplateTail => 18
    OpenBraceToken => 19
    CloseBraceToken => 20
    OpenParenToken => 21
    CloseParenToken => 22
    OpenBracketToken => 23
    CloseBracketToken => 24
    DotToken => 25
    DotDotDotToken => 26
    SemicolonToken => 27
    CommaToken => 28
    QuestionDotToken => 29
    LessThanToken => 30
    LessThanSlashToken => 31
    GreaterThanToken => 32
    LessThanEqualsToken => 33
    GreaterThanEqualsToken => 34
    EqualsEqualsToken => 35
    ExclamationEqualsToken => 36
    EqualsEqualsEqualsToken => 37
    ExclamationEqualsEqualsToken => 38
    EqualsGreaterThanToken => 39
    PlusToken => 40
    MinusToken => 41
    AsteriskToken => 42
    AsteriskAsteriskToken => 43
    SlashToken => 44
    PercentToken => 45
    PlusPlusToken => 46
    MinusMinusToken => 47
    LessThanLessThanToken => 48
    GreaterThanGreaterThanToken => 49
    GreaterThanGreaterThanGreaterThanToken => 50
    AmpersandToken => 51
    BarToken => 52
    CaretToken => 53
    ExclamationToken => 54
    TildeToken => 55
    AmpersandAmpersandToken => 56
    BarBarToken => 57
    QuestionToken => 58
    ColonToken => 59
    AtToken => 60
    QuestionQuestionToken => 61
    BacktickToken => 62
    HashToken => 63
    EqualsToken => 64
    PlusEqualsToken => 65
    MinusEqualsToken => 66
    AsteriskEqualsToken => 67
    AsteriskAsteriskEqualsToken => 68
    SlashEqualsToken => 69
    PercentEqualsToken => 70
    LessThanLessThanEqualsToken => 71
    GreaterThanGreaterThanEqualsToken => 72
    GreaterThanGreaterThanGreaterThanEqualsToken => 73
    AmpersandEqualsToken => 74
    BarEqualsToken => 75
    BarBarEqualsToken => 76
    AmpersandAmpersandEqualsToken => 77
    QuestionQuestionEqualsToken => 78
    CaretEqualsToken => 79
    Identifier => 80
    PrivateIdentifier => 81
    JSDocCommentTextToken => 82
    BreakKeyword => 83
    CaseKeyword => 84
    CatchKeyword => 85
    ClassKeyword => 86
    ConstKeyword => 87
    ContinueKeyword => 88
    DebuggerKeyword => 89
    DefaultKeyword => 90
    DeleteKeyword => 91
    DoKeyword => 92
    ElseKeyword => 93
    EnumKeyword => 94
    ExportKeyword => 95
    ExtendsKeyword => 96
    FalseKeyword => 97
    FinallyKeyword => 98
    ForKeyword => 99
    FunctionKeyword => 100
    IfKeyword => 101
    ImportKeyword => 102
    InKeyword => 103
    InstanceOfKeyword => 104
    NewKeyword => 105
    NullKeyword => 106
    ReturnKeyword => 107
    SuperKeyword => 108
    SwitchKeyword => 109
    ThisKeyword => 110
    ThrowKeyword => 111
    TrueKeyword => 112
    TryKeyword => 113
    TypeOfKeyword => 114
    VarKeyword => 115
    VoidKeyword => 116
    WhileKeyword => 117
    WithKeyword => 118
    ImplementsKeyword => 119
    InterfaceKeyword => 120
    LetKeyword => 121
    PackageKeyword => 122
    PrivateKeyword => 123
    ProtectedKeyword => 124
    PublicKeyword => 125
    StaticKeyword => 126
    YieldKeyword => 127
    AbstractKeyword => 128
    AccessorKeyword => 129
    AsKeyword => 130
    AssertsKeyword => 131
    AssertKeyword => 132
    AnyKeyword => 133
    AsyncKeyword => 134
    AwaitKeyword => 135
    BooleanKeyword => 136
    ConstructorKeyword => 137
    DeclareKeyword => 138
    GetKeyword => 139
    InferKeyword => 140
    IntrinsicKeyword => 141
    IsKeyword => 142
    KeyOfKeyword => 143
    ModuleKeyword => 144
    NamespaceKeyword => 145
    NeverKeyword => 146
    OutKeyword => 147
    ReadonlyKeyword => 148
    RequireKeyword => 149
    NumberKeyword => 150
    ObjectKeyword => 151
    SatisfiesKeyword => 152
    SetKeyword => 153
    StringKeyword => 154
    SymbolKeyword => 155
    TypeKeyword => 156
    UndefinedKeyword => 157
    UniqueKeyword => 158
    UnknownKeyword => 159
    UsingKeyword => 160
    FromKeyword => 161
    GlobalKeyword => 162
    BigIntKeyword => 163
    OverrideKeyword => 164
    OfKeyword => 165
    DeferKeyword => 166
    QualifiedName => 167
    ComputedPropertyName => 168
    TypeParameter => 169
    Parameter => 170
    Decorator => 171
    PropertySignature => 172
    PropertyDeclaration => 173
    MethodSignature => 174
    MethodDeclaration => 175
    ClassStaticBlockDeclaration => 176
    Constructor => 177
    GetAccessor => 178
    SetAccessor => 179
    CallSignature => 180
    ConstructSignature => 181
    IndexSignature => 182
    TypePredicate => 183
    TypeReference => 184
    FunctionType => 185
    ConstructorType => 186
    TypeQuery => 187
    TypeLiteral => 188
    ArrayType => 189
    TupleType => 190
    OptionalType => 191
    RestType => 192
    UnionType => 193
    IntersectionType => 194
    ConditionalType => 195
    InferType => 196
    ParenthesizedType => 197
    ThisType => 198
    TypeOperator => 199
    IndexedAccessType => 200
    MappedType => 201
    LiteralType => 202
    NamedTupleMember => 203
    TemplateLiteralType => 204
    TemplateLiteralTypeSpan => 205
    ImportType => 206
    ObjectBindingPattern => 207
    ArrayBindingPattern => 208
    BindingElement => 209
    ArrayLiteralExpression => 210
    ObjectLiteralExpression => 211
    PropertyAccessExpression => 212
    ElementAccessExpression => 213
    CallExpression => 214
    NewExpression => 215
    TaggedTemplateExpression => 216
    TypeAssertionExpression => 217
    ParenthesizedExpression => 218
    FunctionExpression => 219
    ArrowFunction => 220
    DeleteExpression => 221
    TypeOfExpression => 222
    VoidExpression => 223
    AwaitExpression => 224
    PrefixUnaryExpression => 225
    PostfixUnaryExpression => 226
    BinaryExpression => 227
    ConditionalExpression => 228
    TemplateExpression => 229
    YieldExpression => 230
    SpreadElement => 231
    ClassExpression => 232
    OmittedExpression => 233
    ExpressionWithTypeArguments => 234
    AsExpression => 235
    NonNullExpression => 236
    MetaProperty => 237
    SyntheticExpression => 238
    SatisfiesExpression => 239
    TemplateSpan => 240
    SemicolonClassElement => 241
    Block => 242
    EmptyStatement => 243
    VariableStatement => 244
    ExpressionStatement => 245
    IfStatement => 246
    DoStatement => 247
    WhileStatement => 248
    ForStatement => 249
    ForInStatement => 250
    ForOfStatement => 251
    ContinueStatement => 252
    BreakStatement => 253
    ReturnStatement => 254
    WithStatement => 255
    SwitchStatement => 256
    LabeledStatement => 257
    ThrowStatement => 258
    TryStatement => 259
    DebuggerStatement => 260
    VariableDeclaration => 261
    VariableDeclarationList => 262
    FunctionDeclaration => 263
    ClassDeclaration => 264
    InterfaceDeclaration => 265
    TypeAliasDeclaration => 266
    EnumDeclaration => 267
    ModuleDeclaration => 268
    ModuleBlock => 269
    CaseBlock => 270
    NamespaceExportDeclaration => 271
    ImportEqualsDeclaration => 272
    ImportDeclaration => 273
    ImportClause => 274
    NamespaceImport => 275
    NamedImports => 276
    ImportSpecifier => 277
    ExportAssignment => 278
    ExportDeclaration => 279
    NamedExports => 280
    NamespaceExport => 281
    ExportSpecifier => 282
    MissingDeclaration => 283
    ExternalModuleReference => 284
    JsxElement => 285
    JsxSelfClosingElement => 286
    JsxOpeningElement => 287
    JsxClosingElement => 288
    JsxFragment => 289
    JsxOpeningFragment => 290
    JsxClosingFragment => 291
    JsxAttribute => 292
    JsxAttributes => 293
    JsxSpreadAttribute => 294
    JsxExpression => 295
    JsxNamespacedName => 296
    CaseClause => 297
    DefaultClause => 298
    HeritageClause => 299
    CatchClause => 300
    ImportAttributes => 301
    ImportAttribute => 302
    ImportTypeAssertionContainer => 303
    PropertyAssignment => 304
    ShorthandPropertyAssignment => 305
    SpreadAssignment => 306
    EnumMember => 307
    SourceFile => 308
    Bundle => 309
    JSDocTypeExpression => 310
    JSDocNameReference => 311
    JSDocMemberName => 312
    JSDocAllType => 313
    JSDocUnknownType => 314
    JSDocNullableType => 315
    JSDocNonNullableType => 316
    JSDocOptionalType => 317
    JSDocFunctionType => 318
    JSDocVariadicType => 319
    JSDocNamepathType => 320
    JSDoc => 321
    JSDocText => 322
    JSDocTypeLiteral => 323
    JSDocSignature => 324
    JSDocLink => 325
    JSDocLinkCode => 326
    JSDocLinkPlain => 327
    JSDocTag => 328
    JSDocAugmentsTag => 329
    JSDocImplementsTag => 330
    JSDocAuthorTag => 331
    JSDocDeprecatedTag => 332
    JSDocClassTag => 333
    JSDocPublicTag => 334
    JSDocPrivateTag => 335
    JSDocProtectedTag => 336
    JSDocReadonlyTag => 337
    JSDocOverrideTag => 338
    JSDocCallbackTag => 339
    JSDocOverloadTag => 340
    JSDocEnumTag => 341
    JSDocParameterTag => 342
    JSDocReturnTag => 343
    JSDocThisTag => 344
    JSDocTypeTag => 345
    JSDocTemplateTag => 346
    JSDocTypedefTag => 347
    JSDocSeeTag => 348
    JSDocPropertyTag => 349
    JSDocThrowsTag => 350
    JSDocSatisfiesTag => 351
    JSDocImportTag => 352
    SyntaxList => 353
    NotEmittedStatement => 354
    NotEmittedTypeElement => 355
    PartiallyEmittedExpression => 356
    CommaListExpression => 357
    SyntheticReferenceExpression => 358
    Count => 359
  }
}

///|
pub fn SyntaxKind::name(self : SyntaxKind) -> String {
  match self {
    Unknown => "Unknown"
    EndOfFileToken => "EndOfFileToken"
    SingleLineCommentTrivia => "SingleLineCommentTrivia"
    MultiLineCommentTrivia => "MultiLineCommentTrivia"
    NewLineTrivia => "NewLineTrivia"
    WhitespaceTrivia => "WhitespaceTrivia"
    ShebangTrivia => "ShebangTrivia"
    ConflictMarkerTrivia => "ConflictMarkerTrivia"
    NonTextFileMarkerTrivia => "NonTextFileMarkerTrivia"
    NumericLiteral => "NumericLiteral"
    BigIntLiteral => "BigIntLiteral"
    StringLiteral => "StringLiteral"
    JsxText => "JsxText"
    JsxTextAllWhiteSpaces => "JsxTextAllWhiteSpaces"
    RegularExpressionLiteral => "RegularExpressionLiteral"
    NoSubstitutionTemplateLiteral => "NoSubstitutionTemplateLiteral"
    TemplateHead => "TemplateHead"
    TemplateMiddle => "TemplateMiddle"
    TemplateTail => "TemplateTail"
    OpenBraceToken => "OpenBraceToken"
    CloseBraceToken => "CloseBraceToken"
    OpenParenToken => "OpenParenToken"
    CloseParenToken => "CloseParenToken"
    OpenBracketToken => "OpenBracketToken"
    CloseBracketToken => "CloseBracketToken"
    DotToken => "DotToken"
    DotDotDotToken => "DotDotDotToken"
    SemicolonToken => "SemicolonToken"
    CommaToken => "CommaToken"
    QuestionDotToken => "QuestionDotToken"
    LessThanToken => "LessThanToken"
    LessThanSlashToken => "LessThanSlashToken"
    GreaterThanToken => "GreaterThanToken"
    LessThanEqualsToken => "LessThanEqualsToken"
    GreaterThanEqualsToken => "GreaterThanEqualsToken"
    EqualsEqualsToken => "EqualsEqualsToken"
    ExclamationEqualsToken => "ExclamationEqualsToken"
    EqualsEqualsEqualsToken => "EqualsEqualsEqualsToken"
    ExclamationEqualsEqualsToken => "ExclamationEqualsEqualsToken"
    EqualsGreaterThanToken => "EqualsGreaterThanToken"
    PlusToken => "PlusToken"
    MinusToken => "MinusToken"
    AsteriskToken => "AsteriskToken"
    AsteriskAsteriskToken => "AsteriskAsteriskToken"
    SlashToken => "SlashToken"
    PercentToken => "PercentToken"
    PlusPlusToken => "PlusPlusToken"
    MinusMinusToken => "MinusMinusToken"
    LessThanLessThanToken => "LessThanLessThanToken"
    GreaterThanGreaterThanToken => "GreaterThanGreaterThanToken"
    GreaterThanGreaterThanGreaterThanToken =>
      "GreaterThanGreaterThanGreaterThanToken"
    AmpersandToken => "AmpersandToken"
    BarToken => "BarToken"
    CaretToken => "CaretToken"
    ExclamationToken => "ExclamationToken"
    TildeToken => "TildeToken"
    AmpersandAmpersandToken => "AmpersandAmpersandToken"
    BarBarToken => "BarBarToken"
    QuestionToken => "QuestionToken"
    ColonToken => "ColonToken"
    AtToken => "AtToken"
    QuestionQuestionToken => "QuestionQuestionToken"
    BacktickToken => "BacktickToken"
    HashToken => "HashToken"
    EqualsToken => "EqualsToken"
    PlusEqualsToken => "PlusEqualsToken"
    MinusEqualsToken => "MinusEqualsToken"
    AsteriskEqualsToken => "AsteriskEqualsToken"
    AsteriskAsteriskEqualsToken => "AsteriskAsteriskEqualsToken"
    SlashEqualsToken => "SlashEqualsToken"
    PercentEqualsToken => "PercentEqualsToken"
    LessThanLessThanEqualsToken => "LessThanLessThanEqualsToken"
    GreaterThanGreaterThanEqualsToken => "GreaterThanGreaterThanEqualsToken"
    GreaterThanGreaterThanGreaterThanEqualsToken =>
      "GreaterThanGreaterThanGreaterThanEqualsToken"
    AmpersandEqualsToken => "AmpersandEqualsToken"
    BarEqualsToken => "BarEqualsToken"
    BarBarEqualsToken => "BarBarEqualsToken"
    AmpersandAmpersandEqualsToken => "AmpersandAmpersandEqualsToken"
    QuestionQuestionEqualsToken => "QuestionQuestionEqualsToken"
    CaretEqualsToken => "CaretEqualsToken"
    Identifier => "Identifier"
    PrivateIdentifier => "PrivateIdentifier"
    JSDocCommentTextToken => "JSDocCommentTextToken"
    BreakKeyword => "BreakKeyword"
    CaseKeyword => "CaseKeyword"
    CatchKeyword => "CatchKeyword"
    ClassKeyword => "ClassKeyword"
    ConstKeyword => "ConstKeyword"
    ContinueKeyword => "ContinueKeyword"
    DebuggerKeyword => "DebuggerKeyword"
    DefaultKeyword => "DefaultKeyword"
    DeleteKeyword => "DeleteKeyword"
    DoKeyword => "DoKeyword"
    ElseKeyword => "ElseKeyword"
    EnumKeyword => "EnumKeyword"
    ExportKeyword => "ExportKeyword"
    ExtendsKeyword => "ExtendsKeyword"
    FalseKeyword => "FalseKeyword"
    FinallyKeyword => "FinallyKeyword"
    ForKeyword => "ForKeyword"
    FunctionKeyword => "FunctionKeyword"
    IfKeyword => "IfKeyword"
    ImportKeyword => "ImportKeyword"
    InKeyword => "InKeyword"
    InstanceOfKeyword => "InstanceOfKeyword"
    NewKeyword => "NewKeyword"
    NullKeyword => "NullKeyword"
    ReturnKeyword => "ReturnKeyword"
    SuperKeyword => "SuperKeyword"
    SwitchKeyword => "SwitchKeyword"
    ThisKeyword => "ThisKeyword"
    ThrowKeyword => "ThrowKeyword"
    TrueKeyword => "TrueKeyword"
    TryKeyword => "TryKeyword"
    TypeOfKeyword => "TypeOfKeyword"
    VarKeyword => "VarKeyword"
    VoidKeyword => "VoidKeyword"
    WhileKeyword => "WhileKeyword"
    WithKeyword => "WithKeyword"
    ImplementsKeyword => "ImplementsKeyword"
    InterfaceKeyword => "InterfaceKeyword"
    LetKeyword => "LetKeyword"
    PackageKeyword => "PackageKeyword"
    PrivateKeyword => "PrivateKeyword"
    ProtectedKeyword => "ProtectedKeyword"
    PublicKeyword => "PublicKeyword"
    StaticKeyword => "StaticKeyword"
    YieldKeyword => "YieldKeyword"
    AbstractKeyword => "AbstractKeyword"
    AccessorKeyword => "AccessorKeyword"
    AsKeyword => "AsKeyword"
    AssertsKeyword => "AssertsKeyword"
    AssertKeyword => "AssertKeyword"
    AnyKeyword => "AnyKeyword"
    AsyncKeyword => "AsyncKeyword"
    AwaitKeyword => "AwaitKeyword"
    BooleanKeyword => "BooleanKeyword"
    ConstructorKeyword => "ConstructorKeyword"
    DeclareKeyword => "DeclareKeyword"
    GetKeyword => "GetKeyword"
    InferKeyword => "InferKeyword"
    IntrinsicKeyword => "IntrinsicKeyword"
    IsKeyword => "IsKeyword"
    KeyOfKeyword => "KeyOfKeyword"
    ModuleKeyword => "ModuleKeyword"
    NamespaceKeyword => "NamespaceKeyword"
    NeverKeyword => "NeverKeyword"
    OutKeyword => "OutKeyword"
    ReadonlyKeyword => "ReadonlyKeyword"
    RequireKeyword => "RequireKeyword"
    NumberKeyword => "NumberKeyword"
    ObjectKeyword => "ObjectKeyword"
    SatisfiesKeyword => "SatisfiesKeyword"
    SetKeyword => "SetKeyword"
    StringKeyword => "StringKeyword"
    SymbolKeyword => "SymbolKeyword"
    TypeKeyword => "TypeKeyword"
    UndefinedKeyword => "UndefinedKeyword"
    UniqueKeyword => "UniqueKeyword"
    UnknownKeyword => "UnknownKeyword"
    UsingKeyword => "UsingKeyword"
    FromKeyword => "FromKeyword"
    GlobalKeyword => "GlobalKeyword"
    BigIntKeyword => "BigIntKeyword"
    OverrideKeyword => "OverrideKeyword"
    OfKeyword => "OfKeyword"
    DeferKeyword => "DeferKeyword"
    QualifiedName => "QualifiedName"
    ComputedPropertyName => "ComputedPropertyName"
    TypeParameter => "TypeParameter"
    Parameter => "Parameter"
    Decorator => "Decorator"
    PropertySignature => "PropertySignature"
    PropertyDeclaration => "PropertyDeclaration"
    MethodSignature => "MethodSignature"
    MethodDeclaration => "MethodDeclaration"
    ClassStaticBlockDeclaration => "ClassStaticBlockDeclaration"
    Constructor => "Constructor"
    GetAccessor => "GetAccessor"
    SetAccessor => "SetAccessor"
    CallSignature => "CallSignature"
    ConstructSignature => "ConstructSignature"
    IndexSignature => "IndexSignature"
    TypePredicate => "TypePredicate"
    TypeReference => "TypeReference"
    FunctionType => "FunctionType"
    ConstructorType => "ConstructorType"
    TypeQuery => "TypeQuery"
    TypeLiteral => "TypeLiteral"
    ArrayType => "ArrayType"
    TupleType => "TupleType"
    OptionalType => "OptionalType"
    RestType => "RestType"
    UnionType => "UnionType"
    IntersectionType => "IntersectionType"
    ConditionalType => "ConditionalType"
    InferType => "InferType"
    ParenthesizedType => "ParenthesizedType"
    ThisType => "ThisType"
    TypeOperator => "TypeOperator"
    IndexedAccessType => "IndexedAccessType"
    MappedType => "MappedType"
    LiteralType => "LiteralType"
    NamedTupleMember => "NamedTupleMember"
    TemplateLiteralType => "TemplateLiteralType"
    TemplateLiteralTypeSpan => "TemplateLiteralTypeSpan"
    ImportType => "ImportType"
    ObjectBindingPattern => "ObjectBindingPattern"
    ArrayBindingPattern => "ArrayBindingPattern"
    BindingElement => "BindingElement"
    ArrayLiteralExpression => "ArrayLiteralExpression"
    ObjectLiteralExpression => "ObjectLiteralExpression"
    PropertyAccessExpression => "PropertyAccessExpression"
    ElementAccessExpression => "ElementAccessExpression"
    CallExpression => "CallExpression"
    NewExpression => "NewExpression"
    TaggedTemplateExpression => "TaggedTemplateExpression"
    TypeAssertionExpression => "TypeAssertionExpression"
    ParenthesizedExpression => "ParenthesizedExpression"
    FunctionExpression => "FunctionExpression"
    ArrowFunction => "ArrowFunction"
    DeleteExpression => "DeleteExpression"
    TypeOfExpression => "TypeOfExpression"
    VoidExpression => "VoidExpression"
    AwaitExpression => "AwaitExpression"
    PrefixUnaryExpression => "PrefixUnaryExpression"
    PostfixUnaryExpression => "PostfixUnaryExpression"
    BinaryExpression => "BinaryExpression"
    ConditionalExpression => "ConditionalExpression"
    TemplateExpression => "TemplateExpression"
    YieldExpression => "YieldExpression"
    SpreadElement => "SpreadElement"
    ClassExpression => "ClassExpression"
    OmittedExpression => "OmittedExpression"
    ExpressionWithTypeArguments => "ExpressionWithTypeArguments"
    AsExpression => "AsExpression"
    NonNullExpression => "NonNullExpression"
    MetaProperty => "MetaProperty"
    SyntheticExpression => "SyntheticExpression"
    SatisfiesExpression => "SatisfiesExpression"
    TemplateSpan => "TemplateSpan"
    SemicolonClassElement => "SemicolonClassElement"
    Block => "Block"
    EmptyStatement => "EmptyStatement"
    VariableStatement => "VariableStatement"
    ExpressionStatement => "ExpressionStatement"
    IfStatement => "IfStatement"
    DoStatement => "DoStatement"
    WhileStatement => "WhileStatement"
    ForStatement => "ForStatement"
    ForInStatement => "ForInStatement"
    ForOfStatement => "ForOfStatement"
    ContinueStatement => "ContinueStatement"
    BreakStatement => "BreakStatement"
    ReturnStatement => "ReturnStatement"
    WithStatement => "WithStatement"
    SwitchStatement => "SwitchStatement"
    LabeledStatement => "LabeledStatement"
    ThrowStatement => "ThrowStatement"
    TryStatement => "TryStatement"
    DebuggerStatement => "DebuggerStatement"
    VariableDeclaration => "VariableDeclaration"
    VariableDeclarationList => "VariableDeclarationList"
    FunctionDeclaration => "FunctionDeclaration"
    ClassDeclaration => "ClassDeclaration"
    InterfaceDeclaration => "InterfaceDeclaration"
    TypeAliasDeclaration => "TypeAliasDeclaration"
    EnumDeclaration => "EnumDeclaration"
    ModuleDeclaration => "ModuleDeclaration"
    ModuleBlock => "ModuleBlock"
    CaseBlock => "CaseBlock"
    NamespaceExportDeclaration => "NamespaceExportDeclaration"
    ImportEqualsDeclaration => "ImportEqualsDeclaration"
    ImportDeclaration => "ImportDeclaration"
    ImportClause => "ImportClause"
    NamespaceImport => "NamespaceImport"
    NamedImports => "NamedImports"
    ImportSpecifier => "ImportSpecifier"
    ExportAssignment => "ExportAssignment"
    ExportDeclaration => "ExportDeclaration"
    NamedExports => "NamedExports"
    NamespaceExport => "NamespaceExport"
    ExportSpecifier => "ExportSpecifier"
    MissingDeclaration => "MissingDeclaration"
    ExternalModuleReference => "ExternalModuleReference"
    JsxElement => "JsxElement"
    JsxSelfClosingElement => "JsxSelfClosingElement"
    JsxOpeningElement => "JsxOpeningElement"
    JsxClosingElement => "JsxClosingElement"
    JsxFragment => "JsxFragment"
    JsxOpeningFragment => "JsxOpeningFragment"
    JsxClosingFragment => "JsxClosingFragment"
    JsxAttribute => "JsxAttribute"
    JsxAttributes => "JsxAttributes"
    JsxSpreadAttribute => "JsxSpreadAttribute"
    JsxExpression => "JsxExpression"
    JsxNamespacedName => "JsxNamespacedName"
    CaseClause => "CaseClause"
    DefaultClause => "DefaultClause"
    HeritageClause => "HeritageClause"
    CatchClause => "CatchClause"
    ImportAttributes => "ImportAttributes"
    ImportAttribute => "ImportAttribute"
    ImportTypeAssertionContainer => "ImportTypeAssertionContainer"
    PropertyAssignment => "PropertyAssignment"
    ShorthandPropertyAssignment => "ShorthandPropertyAssignment"
    SpreadAssignment => "SpreadAssignment"
    EnumMember => "EnumMember"
    SourceFile => "SourceFile"
    Bundle => "Bundle"
    JSDocTypeExpression => "JSDocTypeExpression"
    JSDocNameReference => "JSDocNameReference"
    JSDocMemberName => "JSDocMemberName"
    JSDocAllType => "JSDocAllType"
    JSDocUnknownType => "JSDocUnknownType"
    JSDocNullableType => "JSDocNullableType"
    JSDocNonNullableType => "JSDocNonNullableType"
    JSDocOptionalType => "JSDocOptionalType"
    JSDocFunctionType => "JSDocFunctionType"
    JSDocVariadicType => "JSDocVariadicType"
    JSDocNamepathType => "JSDocNamepathType"
    JSDoc => "JSDoc"
    JSDocText => "JSDocText"
    JSDocTypeLiteral => "JSDocTypeLiteral"
    JSDocSignature => "JSDocSignature"
    JSDocLink => "JSDocLink"
    JSDocLinkCode => "JSDocLinkCode"
    JSDocLinkPlain => "JSDocLinkPlain"
    JSDocTag => "JSDocTag"
    JSDocAugmentsTag => "JSDocAugmentsTag"
    JSDocImplementsTag => "JSDocImplementsTag"
    JSDocAuthorTag => "JSDocAuthorTag"
    JSDocDeprecatedTag => "JSDocDeprecatedTag"
    JSDocClassTag => "JSDocClassTag"
    JSDocPublicTag => "JSDocPublicTag"
    JSDocPrivateTag => "JSDocPrivateTag"
    JSDocProtectedTag => "JSDocProtectedTag"
    JSDocReadonlyTag => "JSDocReadonlyTag"
    JSDocOverrideTag => "JSDocOverrideTag"
    JSDocCallbackTag => "JSDocCallbackTag"
    JSDocOverloadTag => "JSDocOverloadTag"
    JSDocEnumTag => "JSDocEnumTag"
    JSDocParameterTag => "JSDocParameterTag"
    JSDocReturnTag => "JSDocReturnTag"
    JSDocThisTag => "JSDocThisTag"
    JSDocTypeTag => "JSDocTypeTag"
    JSDocTemplateTag => "JSDocTemplateTag"
    JSDocTypedefTag => "JSDocTypedefTag"
    JSDocSeeTag => "JSDocSeeTag"
    JSDocPropertyTag => "JSDocPropertyTag"
    JSDocThrowsTag => "JSDocThrowsTag"
    JSDocSatisfiesTag => "JSDocSatisfiesTag"
    JSDocImportTag => "JSDocImportTag"
    SyntaxList => "SyntaxList"
    NotEmittedStatement => "NotEmittedStatement"
    NotEmittedTypeElement => "NotEmittedTypeElement"
    PartiallyEmittedExpression => "PartiallyEmittedExpression"
    CommaListExpression => "CommaListExpression"
    SyntheticReferenceExpression => "SyntheticReferenceExpression"
    Count => "Count"
  }
}

///|
let syntax_kind_ids : FixedArray[SyntaxKind] = [
  Unknown,
  EndOfFileToken,
  SingleLineCommentTrivia,
  MultiLineCommentTrivia,
  NewLineTrivia,
  WhitespaceTrivia,
  ShebangTrivia,
  ConflictMarkerTrivia,
  NonTextFileMarkerTrivia,
  NumericLiteral,
  BigIntLiteral,
  StringLiteral,
  JsxText,
  JsxTextAllWhiteSpaces,
  RegularExpressionLiteral,
  NoSubstitutionTemplateLiteral,
  TemplateHead,
  TemplateMiddle,
  TemplateTail,
  OpenBraceToken,
  CloseBraceToken,
  OpenParenToken,
  CloseParenToken,
  OpenBracketToken,
  CloseBracketToken,
  DotToken,
  DotDotDotToken,
  SemicolonToken,
  CommaToken,
  QuestionDotToken,
  LessThanToken,
  LessThanSlashToken,
  GreaterThanToken,
  LessThanEqualsToken,
  GreaterThanEqualsToken,
  EqualsEqualsToken,
  ExclamationEqualsToken,
  EqualsEqualsEqualsToken,
  ExclamationEqualsEqualsToken,
  EqualsGreaterThanToken,
  PlusToken,
  MinusToken,
  AsteriskToken,
  AsteriskAsteriskToken,
  SlashToken,
  PercentToken,
  PlusPlusToken,
  MinusMinusToken,
  LessThanLessThanToken,
  GreaterThanGreaterThanToken,
  GreaterThanGreaterThanGreaterThanToken,
  AmpersandToken,
  BarToken,
  CaretToken,
  ExclamationToken,
  TildeToken,
  AmpersandAmpersandToken,
  BarBarToken,
  QuestionToken,
  ColonToken,
  AtToken,
  QuestionQuestionToken,
  BacktickToken,
  HashToken,
  EqualsToken,
  PlusEqualsToken,
  MinusEqualsToken,
  AsteriskEqualsToken,
  AsteriskAsteriskEqualsToken,
  SlashEqualsToken,
  PercentEqualsToken,
  LessThanLessThanEqualsToken,
  GreaterThanGreaterThanEqualsToken,
  GreaterThanGreaterThanGreaterThanEqualsToken,
  AmpersandEqualsToken,
  BarEqualsToken,
  BarBarEqualsToken,
  AmpersandAmpersandEqualsToken,
  QuestionQuestionEqualsToken,
  CaretEqualsToken,
  Identifier,
  PrivateIdentifier,
  JSDocCommentTextToken,
  BreakKeyword,
  CaseKeyword,
  CatchKeyword,
  ClassKeyword,
  ConstKeyword,
  ContinueKeyword,
  DebuggerKeyword,
  DefaultKeyword,
  DeleteKeyword,
  DoKeyword,
  ElseKeyword,
  EnumKeyword,
  ExportKeyword,
  ExtendsKeyword,
  FalseKeyword,
  FinallyKeyword,
  ForKeyword,
  FunctionKeyword,
  IfKeyword,
  ImportKeyword,
  InKeyword,
  InstanceOfKeyword,
  NewKeyword,
  NullKeyword,
  ReturnKeyword,
  SuperKeyword,
  SwitchKeyword,
  ThisKeyword,
  ThrowKeyword,
  TrueKeyword,
  TryKeyword,
  TypeOfKeyword,
  VarKeyword,
  VoidKeyword,
  WhileKeyword,
  WithKeyword,
  ImplementsKeyword,
  InterfaceKeyword,
  LetKeyword,
  PackageKeyword,
  PrivateKeyword,
  ProtectedKeyword,
  PublicKeyword,
  StaticKeyword,
  YieldKeyword,
  AbstractKeyword,
  AccessorKeyword,
  AsKeyword,
  AssertsKeyword,
  AssertKeyword,
  AnyKeyword,
  AsyncKeyword,
  AwaitKeyword,
  BooleanKeyword,
  ConstructorKeyword,
  DeclareKeyword,
  GetKeyword,
  InferKeyword,
  IntrinsicKeyword,
  IsKeyword,
  KeyOfKeyword,
  ModuleKeyword,
  NamespaceKeyword,
  NeverKeyword,
  OutKeyword,
  ReadonlyKeyword,
  RequireKeyword,
  NumberKeyword,
  ObjectKeyword,
  SatisfiesKeyword,
  SetKeyword,
  StringKeyword,
  SymbolKeyword,
  TypeKeyword,
  UndefinedKeyword,
  UniqueKeyword,
  UnknownKeyword,
  UsingKeyword,
  FromKeyword,
  GlobalKeyword,
  BigIntKeyword,
  OverrideKeyword,
  OfKeyword,
  DeferKeyword,
  QualifiedName,
  ComputedPropertyName,
  TypeParameter,
  Parameter,
  Decorator,
  PropertySignature,
  PropertyDeclaration,
  MethodSignature,
  MethodDeclaration,
  ClassStaticBlockDeclaration,
  Constructor,
  GetAccessor,
  SetAccessor,
  CallSignature,
  ConstructSignature,
  IndexSignature,
  TypePredicate,
  TypeReference,
  FunctionType,
  ConstructorType,
  TypeQuery,
  TypeLiteral,
  ArrayType,
  TupleType,
  OptionalType,
  RestType,
  UnionType,
  IntersectionType,
  ConditionalType,
  InferType,
  ParenthesizedType,
  ThisType,
  TypeOperator,
  IndexedAccessType,
  MappedType,
  LiteralType,
  NamedTupleMember,
  TemplateLiteralType,
  TemplateLiteralTypeSpan,
  ImportType,
  ObjectBindingPattern,
  ArrayBindingPattern,
  BindingElement,
  ArrayLiteralExpression,
  ObjectLiteralExpression,
  PropertyAccessExpression,
  ElementAccessExpression,
  CallExpression,
  NewExpression,
  TaggedTemplateExpression,
  TypeAssertionExpression,
  ParenthesizedExpression,
  FunctionExpression,
  ArrowFunction,
  DeleteExpression,
  TypeOfExpression,
  VoidExpression,
  AwaitExpression,
  PrefixUnaryExpression,
  PostfixUnaryExpression,
  BinaryExpression,
  ConditionalExpression,
  TemplateExpression,
  YieldExpression,
  SpreadElement,
  ClassExpression,
  OmittedExpression,
  ExpressionWithTypeArguments,
  AsExpression,
  NonNullExpression,
  MetaProperty,
  SyntheticExpression,
  SatisfiesExpression,
  TemplateSpan,
  SemicolonClassElement,
  Block,
  EmptyStatement,
  VariableStatement,
  ExpressionStatement,
  IfStatement,
  DoStatement,
  WhileStatement,
  ForStatement,
  ForInStatement,
  ForOfStatement,
  ContinueStatement,
  BreakStatement,
  ReturnStatement,
  WithStatement,
  SwitchStatement,
  LabeledStatement,
  ThrowStatement,
  TryStatement,
  DebuggerStatement,
  VariableDeclaration,
  VariableDeclarationList,
  FunctionDeclaration,
  ClassDeclaration,
  InterfaceDeclaration,
  TypeAliasDeclaration,
  EnumDeclaration,
  ModuleDeclaration,
  ModuleBlock,
  CaseBlock,
  NamespaceExportDeclaration,
  ImportEqualsDeclaration,
  ImportDeclaration,
  ImportClause,
  NamespaceImport,
  NamedImports,
  ImportSpecifier,
  ExportAssignment,
  ExportDeclaration,
  NamedExports,
  NamespaceExport,
  ExportSpecifier,
  MissingDeclaration,
  ExternalModuleReference,
  JsxElement,
  JsxSelfClosingElement,
  JsxOpeningElement,
  JsxClosingElement,
  JsxFragment,
  JsxOpeningFragment,
  JsxClosingFragment,
  JsxAttribute,
  JsxAttributes,
  JsxSpreadAttribute,
  JsxExpression,
  JsxNamespacedName,
  CaseClause,
  DefaultClause,
  HeritageClause,
  CatchClause,
  ImportAttributes,
  ImportAttribute,
  ImportTypeAssertionContainer,
  PropertyAssignment,
  ShorthandPropertyAssignment,
  SpreadAssignment,
  EnumMember,
  SourceFile,
  Bundle,
  JSDocTypeExpression,
  JSDocNameReference,
  JSDocMemberName,
  JSDocAllType,
  JSDocUnknownType,
  JSDocNullableType,
  JSDocNonNullableType,
  JSDocOptionalType,
  JSDocFunctionType,
  JSDocVariadicType,
  JSDocNamepathType,
  JSDoc,
  JSDocText,
  JSDocTypeLiteral,
  JSDocSignature,
  JSDocLink,
  JSDocLinkCode,
  JSDocLinkPlain,
  JSDocTag,
  JSDocAugmentsTag,
  JSDocImplementsTag,
  JSDocAuthorTag,
  JSDocDeprecatedTag,
  JSDocClassTag,
  JSDocPublicTag,
  JSDocPrivateTag,
  JSDocProtectedTag,
  JSDocReadonlyTag,
  JSDocOverrideTag,
  JSDocCallbackTag,
  JSDocOverloadTag,
  JSDocEnumTag,
  JSDocParameterTag,
  JSDocReturnTag,
  JSDocThisTag,
  JSDocTypeTag,
  JSDocTemplateTag,
  JSDocTypedefTag,
  JSDocSeeTag,
  JSDocPropertyTag,
  JSDocThrowsTag,
  JSDocSatisfiesTag,
  JSDocImportTag,
  SyntaxList,
  NotEmittedStatement,
  NotEmittedTypeElement,
  PartiallyEmittedExpression,
  CommaListExpression,
  SyntheticReferenceExpression,
  Count,
]

///|
pub fn SyntaxKind::from_id(id : Int32) -> SyntaxKind? {
  if id >= 0 && id < syntax_kind_ids.length() {
    Some(syntax_kind_ids[id])
  } else {
    None
  }
}

///|
let keyword_spellings : FixedArray[String] = [
  "abstract", "accessor", "any", "asserts", "assert", "bigint", "boolean", "break",
  "case", "catch", "class", "continue", "const", "constructor", "debugger", "declare",
  "default", "defer", "delete", "else", "enum", "export", "extends", "false", "finally",
  "for", "from", "function", "get", "implements", "import", "infer", "instanceof",
  "interface", "intrinsic", "keyof", "let", "module", "namespace", "never", "new",
  "null", "number", "object", "package", "private", "protected", "public", "override",
  "out", "readonly", "require", "global", "return", "satisfies", "set", "static",
  "string", "super", "switch", "symbol", "this", "throw", "true", "try", "type",
  "typeof", "undefined", "unique", "unknown", "using", "var", "void", "while", "with",
  "yield", "async", "await",
]

///|
fn keyword_kind(text : String) -> SyntaxKind {
  match text {
    "abstract" => AbstractKeyword
    "accessor" => AccessorKeyword
    "any" => AnyKeyword
    "as" => AsKeyword
    "asserts" => AssertsKeyword
    "assert" => AssertKeyword
    "bigint" => BigIntKeyword
    "boolean" => BooleanKeyword
    "break" => BreakKeyword
    "case" => CaseKeyword
    "catch" => CatchKeyword
    "class" => ClassKeyword
    "continue" => ContinueKeyword
    "const" => ConstKeyword
    "constructor" => ConstructorKeyword
    "debugger" => DebuggerKeyword
    "declare" => DeclareKeyword
    "default" => DefaultKeyword
    "defer" => DeferKeyword
    "delete" => DeleteKeyword
    "do" => DoKeyword
    "else" => ElseKeyword
    "enum" => EnumKeyword
    "export" => ExportKeyword
    "extends" => ExtendsKeyword
    "false" => FalseKeyword
    "finally" => FinallyKeyword
    "for" => ForKeyword
    "from" => FromKeyword
    "function" => FunctionKeyword
    "get" => GetKeyword
    "if" => IfKeyword
    "implements" => ImplementsKeyword
    "import" => ImportKeyword
    "in" => InKeyword
    "infer" => InferKeyword
    "instanceof" => InstanceOfKeyword
    "interface" => InterfaceKeyword
    "intrinsic" => IntrinsicKeyword
    "is" => IsKeyword
    "keyof" => KeyOfKeyword
    "let" => LetKeyword
    "module" => ModuleKeyword
    "namespace" => NamespaceKeyword
    "never" => NeverKeyword
    "new" => NewKeyword
    "null" => NullKeyword
    "number" => NumberKeyword
    "object" => ObjectKeyword
    "package" => PackageKeyword
    "private" => PrivateKeyword
    "protected" => ProtectedKeyword
    "public" => PublicKeyword
    "override" => OverrideKeyword
    "out" => OutKeyword
    "readonly" => ReadonlyKeyword
    "require" => RequireKeyword
    "global" => GlobalKeyword
    "return" => ReturnKeyword
    "satisfies" => SatisfiesKeyword
    "set" => SetKeyword
    "static" => StaticKeyword
    "string" => StringKeyword
    "super" => SuperKeyword
    "switch" => SwitchKeyword
    "symbol" => SymbolKeyword
    "this" => ThisKeyword
    "throw" => ThrowKeyword
    "true" => TrueKeyword
    "try" => TryKeyword
    "type" => TypeKeyword
    "typeof" => TypeOfKeyword
    "undefined" => UndefinedKeyword
    "unique" => UniqueKeyword
    "unknown" => UnknownKeyword
    "using" => UsingKeyword
    "var" => VarKeyword
    "void" => VoidKeyword
    "while" => WhileKeyword
    "with" => WithKeyword
    "yield" => YieldKeyword
    "async" => AsyncKeyword
    "await" => AwaitKeyword
    "of" => OfKeyword
    _ => Identifier
  }
}
