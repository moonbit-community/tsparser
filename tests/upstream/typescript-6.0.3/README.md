# TypeScript v6.0.3 差分测试输入

- `tests/cases/` 保留官方发布标签中的七个测例目录。
- `src/testRunner/unittests/` 保留提取 JSON、正则、增量编辑和 JSDoc 输入所需的五个官方单测。
- `src/compiler/` 保留参与差分的编译器 TypeScript 源文件。`parser.ts` 还用于核对 AST 子节点字段。
- `declarations/` 来自官方 npm 发布包，包含参与差分的声明文件。

原始文件保留上游字节和换行格式。上游许可与第三方声明随目录保留。 [TypeScript v6.0.3](https://github.com/microsoft/TypeScript/releases/tag/v6.0.3)
