# TypeScript 6.0.3 MoonBit 解析器

解析器以 TypeScript v6.0.3 为对照，通过 MoonBit 实现扫描、语法树构造和解析诊断。库只依赖 MoonBit core，可在 MoonBit 程序中直接调用。

## API

- `parse_source_file(file_name, text)` 返回 AST、按顺序排列的解析诊断、文件元数据和解析统计。可显式指定 `script_kind`、数字 `script_target` 和 `js_doc_mode`。默认按文件名推断语言，使用 `Latest`，解析所有 JSDoc。普通源文件会规范化文件名，JSON 保留传入的文件名。
- 普通源文件可传入 `implied_node_format`，数值沿用 TypeScript 的 `ModuleKind`，`1` 对应 CommonJS，`99` 对应 ESNext。`set_external_module_indicator` 接收 `ModuleDetectionInput`，可选择语法节点、强制标记为外部模块或按脚本处理。结果可通过元数据的 `is_external_module` 和 `external_module_indicator` 查询。顶层 `await` 触发重解析时会用新树再次调用回调。增量更新会沿用这两个选项。
- `parse_json_text(file_name, text)` 对应 TypeScript 的 JSON 语法解析入口。通过 `parse_source_file` 解析 JSON 文件时，还会执行 JSON 值的语法检查。
- `parse_isolated_entity_name(text)` 解析独立的标识符或限定名称。输入含词法或语法错误时返回 `None`。
- `parse_isolated_js_doc(text)` 和 `parse_js_doc_type_expression(text)` 分别解析独立的 JSDoc 注释和带花括号的类型表达式，返回 AST 和诊断。可用 `start` 和 `length` 指定 UTF-16 范围，返回的偏移相对于原始输入。
- `update_source_file(previous, text, change)` 接收按 UTF-16 偏移描述的单次编辑，返回新解析结果。发生实际编辑时，复用节点的位置会原地更新，后续编辑应使用新结果。
- `scan(text)` 收集默认词法模式下的 token 和诊断。也可通过 `Scanner::new` 和 `next_token` 逐个读取 token。

节点范围和诊断位置均使用 UTF-16 code unit 偏移。`SyntaxKind::id()` 使用 TypeScript v6.0.3 的编号。`Node.children` 按 TypeScript `forEachChild` 的访问顺序存放，保留节点列表的边界和尾随逗号。对有字段定义的节点，`Node::child_field(index)` 返回对应的 TypeScript 属性名，能区分 `ForStatement` 中各个可选表达式。`Diagnostic::message()` 返回该版本的英文诊断文本。

`ParseResult::parent_of(node)` 和 `JSDocParseResult::parent_of(node)` 通过解析结果查询父节点。为源文件或 JSON 传入 `set_parent_nodes=true` 可建立完整的父节点索引。默认源文件解析保留 TypeScript 在解析 JSDoc 时建立的父节点关系。增量更新后的归属关系以新结果为准。

`ParseResult.statistics` 提供 `node_count`、`identifier_count` 和按首次出现顺序存放的 `identifiers` 驻留表。统计包含试解析产生的节点与词条。发生实际编辑时，增量解析按本次解析中发生的分配和驻留计算。

## 测试

```sh
moon test
node --test tools/corpus.test.mjs
moon run --target native tools/test-differential.mbtx -- --matrix
moon run --target native tools/test-differential.mbtx
moon run --target native tools/test-differential.mbtx -- --mode scan --target fixture
moon run --target native tools/test-differential.mbtx -- --target fixture --parents
moon run --target native tools/test-differential.mbtx -- --suites conformance --filter '/parser/' --shard 0/4
moon run --target native tools/test-differential.mbtx -- --suites compiler --target ES5 --jsdoc none --profile
moon run --target native tools/test-differential.mbtx -- --suites parserunits --filter incrementalParser
moon run --target native tools/test-differential.mbtx -- --suites parserunits --filter 'moduleOptions|incrementalModuleOptions'
moon run --target native tools/test-differential.mbtx -- --suites parserunits --filter 'jsDocParsing|skipJSDocParsing'
moon run --target native tools/test-differential.mbtx -- --suites parserstress --parents
moon run --target native tools/test-differential.mbtx -- --suites parsergenerated --parents
moon run --target native tools/test-differential.mbtx -- --suites declarations,compilersource --parents
```

差分脚本使用支持 WebAssembly GC 和 JS 字符串内建函数的 Node.js 24 以及 MoonBit 工具链。官方测例、解析器单测、编译器源码和声明文件存放在 `tests/upstream/typescript-6.0.3`。首次运行时校验并缓存用于对照的 npm 发布包，`TSPARSER_CACHE_DIR` 可指向已有缓存。默认解析差分也运行生成的深度压力用例。`--target fixture` 展开测例声明的目标版本。

`--matrix` 依次运行四种 JSDoc 模式与两种父节点设置的组合，然后运行 `Latest` 解析和测例目标版本的扫描差分。

测试直接比较官方 API 和 MoonBit 的结果，包括节点及节点列表范围、语法标志、`transformFlags`、字面量、JSDoc、文件名、语言变体、文件引用和诊断。脚本依据上游 `forEachChild` 表审计 175 种节点的命名字段，并在官方 AST 中核对每个子节点实际关联的属性。扫描模式比较 token 与词法诊断。脚本逐个处理虚拟源文件，大文件的参考记录在内存中分批压缩，释放参考树后逐条比较。测试报告包括进程峰值 RSS，且不生成 snapshot。

增量用例对照官方 `updateSourceFile`，比较输出 AST、诊断、文件元数据，并用对象身份核对编辑前后的节点复用关系。解析差分还比较父节点的对象身份，`--parents` 会启用完整的父节点设置。源文件统计默认参与比较，包括 `nodeCount`、`identifierCount` 和驻留表的有序键值对。可用 `--no-statistics` 跳过统计比较。发现差异时脚本返回非零状态。`--profile` 会归集常见差异。

`parserstress` 覆盖深层括号、对象和数组、调用、模板、JSX、JSON、函数及默认参数、类、命名空间、控制流、解构和类型，以及缺失闭合符时的恢复。语句、表达式、类型和 JSX 共用显式解析栈，覆盖 JSX 属性、子表达式和类型实参的交替嵌套。

## 生成上游表

```sh
moon run --target native tools/fetch-upstream.mbtx
node tools/generate-syntax.mjs .cache/typescript-6.0.3/source .cache/typescript-6.0.3/npm
moon fmt
```

语法编号、Unicode 标识符范围和诊断消息表来自固定版本的上游源码。工具脚本使用官方编译器作为差分对照，解析库为独立的 MoonBit 实现。 [TypeScript v6.0.3 发布页](https://github.com/microsoft/TypeScript/releases/tag/v6.0.3)
