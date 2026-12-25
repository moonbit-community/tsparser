// Copyright (c) Microsoft Corporation. All rights reserved.
// Licensed under the Apache License, Version 2.0. See LICENSE.
// Generated from TypeScript v6.0.3 by tools/generate-syntax.mjs.

///|
fn diagnostic_template(code : Int32) -> String {
  match code {
    1002 => "Unterminated string literal."
    1003 => "Identifier expected."
    1005 => "'{0}' expected."
    1007 => "The parser expected to find a '{1}' to match the '{0}' token here."
    1010 => "'*/' expected."
    1011 => "An element access expression should take an argument."
    1012 => "Unexpected token."
    1034 => "'super' must be followed by an argument list or member access."
    1068 =>
      "Unexpected token. A constructor, method, accessor, or property was expected."
    1069 =>
      "Unexpected token. A type parameter name was expected without curly braces."
    1084 => "Invalid 'reference' directive syntax."
    1109 => "Expression expected."
    1110 => "Type expected."
    1121 => "Octal literals are not allowed. Use the syntax '{0}'."
    1124 => "Digit expected."
    1125 => "Hexadecimal digit expected."
    1126 => "Unexpected end of text."
    1127 => "Invalid character."
    1128 => "Declaration or statement expected."
    1129 => "Statement expected."
    1130 => "'case' or 'default' expected."
    1131 => "Property or signature expected."
    1132 => "Enum member expected."
    1134 => "Variable declaration expected."
    1135 => "Argument expression expected."
    1136 => "Property assignment expected."
    1137 => "Expression or comma expected."
    1138 => "Parameter declaration expected."
    1139 => "Type parameter declaration expected."
    1140 => "Type argument expected."
    1142 => "Line break not permitted here."
    1144 => "'{' or ';' expected."
    1145 => "'{' or JSX element expected."
    1146 => "Declaration expected."
    1160 => "Unterminated template literal."
    1161 => "Unterminated regular expression literal."
    1177 => "Binary digit expected."
    1178 => "Octal digit expected."
    1179 => "Unexpected token. '{' expected."
    1180 => "Property destructuring pattern expected."
    1181 => "Array element destructuring pattern expected."
    1185 => "Merge conflict marker encountered."
    1198 =>
      "An extended Unicode escape value must be between 0x0 and 0x10FFFF inclusive."
    1199 => "Unterminated Unicode escape sequence."
    1209 =>
      "Invalid optional chain from new expression. Did you mean to call '{0}()'?"
    1223 => "'{0}' tag already specified."
    1228 =>
      "A type predicate is only allowed in return type position for functions and methods."
    1260 => "Keywords cannot contain escape characters."
    1327 => "String literal with double quotes expected."
    1328 =>
      "Property value can only be string literal, numeric literal, 'true', 'false', 'null', object literal or array literal."
    1350 => "Print the final configuration instead of building."
    1351 =>
      "An identifier or keyword cannot immediately follow a numeric literal."
    1352 => "A bigint literal cannot use exponential notation."
    1353 => "A bigint literal must be an integer."
    1357 => "An enum member name must be followed by a ',', '=', or '}'."
    1359 =>
      "Identifier expected. '{0}' is a reserved word that cannot be used here."
    1369 => "Did you mean '{0}'?"
    1381 => "Unexpected token. Did you mean `{'}'}` or `&rbrace;`?"
    1382 => "Unexpected token. Did you mean `{'>'}` or `&gt;`?"
    1385 =>
      "Function type notation must be parenthesized when used in a union type."
    1386 =>
      "Constructor type notation must be parenthesized when used in a union type."
    1387 =>
      "Function type notation must be parenthesized when used in an intersection type."
    1388 =>
      "Constructor type notation must be parenthesized when used in an intersection type."
    1389 => "'{0}' is not allowed as a variable declaration name."
    1390 => "'{0}' is not allowed as a parameter name."
    1433 =>
      "Neither decorators nor modifiers may be applied to 'this' parameters."
    1434 => "Unexpected keyword or identifier."
    1435 => "Unknown keyword or identifier. Did you mean '{0}'?"
    1436 =>
      "Decorators must precede the name and all keywords of property declarations."
    1437 => "Namespace must be given a name."
    1438 => "Interface must be given a name."
    1439 => "Type alias must be given a name."
    1440 => "Variable declaration not allowed at this location."
    1441 => "Cannot start a function call in a type annotation."
    1442 => "Expected '=' for property initializer."
    1443 => "Module declaration names may only use ' or \" quoted strings."
    1449 =>
      "Preserve unused imported values in the JavaScript output that would otherwise be removed."
    1453 => "`resolution-mode` should be either `require` or `import`."
    1472 => "'catch' or 'finally' expected."
    1475 => "Control what method is used to detect module-format JS files."
    1476 =>
      "\"auto\": Treat files with imports, exports, import.meta, jsx (with jsx: react-jsx), or esm format (with module: node16+) as modules."
    1477 =>
      "An instantiation expression cannot be followed by a property access."
    1478 => "Identifier or string literal expected."
    1487 => "Octal escape sequences are not allowed. Use the syntax '{0}'."
    1488 => "Escape sequence '{0}' is not allowed."
    1489 => "Decimals with leading zeros are not allowed."
    1490 => "File appears to be binary."
    1499 => "Unknown regular expression flag."
    1500 => "Duplicate regular expression flag."
    1501 =>
      "This regular expression flag is only available when targeting '{0}' or later."
    1502 =>
      "The Unicode (u) flag and the Unicode Sets (v) flag cannot be set simultaneously."
    1503 =>
      "Named capturing groups are only available when targeting 'ES2018' or later."
    1504 => "Subpattern flags must be present when there is a minus sign."
    1505 => "Incomplete quantifier. Digit expected."
    1506 => "Numbers out of order in quantifier."
    1507 => "There is nothing available for repetition."
    1508 => "Unexpected '{0}'. Did you mean to escape it with backslash?"
    1509 =>
      "This regular expression flag cannot be toggled within a subpattern."
    1510 =>
      "'\\k' must be followed by a capturing group name enclosed in angle brackets."
    1511 => "'\\q' is only available inside character class."
    1512 => "'\\c' must be followed by an ASCII letter."
    1513 => "Undetermined character escape."
    1514 => "Expected a capturing group name."
    1515 =>
      "Named capturing groups with the same name must be mutually exclusive to each other."
    1516 =>
      "A character class range must not be bounded by another character class."
    1517 => "Range out of order in character class."
    1518 =>
      "Anything that would possibly match more than a single character is invalid inside a negated character class."
    1519 =>
      "Operators must not be mixed within a character class. Wrap it in a nested class instead."
    1520 => "Expected a class set operand."
    1521 => "'\\q' must be followed by string alternatives enclosed in braces."
    1522 =>
      "A character class must not contain a reserved double punctuator. Did you mean to escape it with backslash?"
    1523 => "Expected a Unicode property name."
    1524 => "Unknown Unicode property name."
    1525 => "Expected a Unicode property value."
    1526 => "Unknown Unicode property value."
    1527 => "Expected a Unicode property name or value."
    1528 =>
      "Any Unicode property that would possibly match more than a single character is only available when the Unicode Sets (v) flag is set."
    1529 => "Unknown Unicode property name or value."
    1530 =>
      "Unicode property value expressions are only available when the Unicode (u) flag or the Unicode Sets (v) flag is set."
    1531 =>
      "'\\{0}' must be followed by a Unicode property value expression enclosed in braces."
    1532 =>
      "There is no capturing group named '{0}' in this regular expression."
    1533 =>
      "This backreference refers to a group that does not exist. There are only {0} capturing groups in this regular expression."
    1534 =>
      "This backreference refers to a group that does not exist. There are no capturing groups in this regular expression."
    1535 => "This character cannot be escaped in a regular expression."
    1536 =>
      "Octal escape sequences and backreferences are not allowed in a character class. If this was intended as an escape sequence, use the syntax '{0}' instead."
    1537 =>
      "Decimal escape sequences and backreferences are not allowed in a character class."
    1538 =>
      "Unicode escape sequences are only available when the Unicode (u) flag or the Unicode Sets (v) flag is set."
    1549 =>
      "Ignore the tsconfig found and build with commandline options and files."
    2427 => "Interface name cannot be '{0}'."
    2457 => "Type alias name cannot be '{0}'."
    2458 => "An AMD module cannot have multiple name assignments."
    2657 => "JSX expressions must have one parent element."
    2754 => "'super' may not use type arguments."
    2809 =>
      "Declaration or statement expected. This '=' follows a block of statements, so if you intended to write a destructuring assignment, you might need to wrap the whole assignment in parentheses."
    2819 => "Namespace name cannot be '{0}'."
    5010 =>
      "File specification cannot end in a recursive directory wildcard ('**'): '{0}'."
    5012 => "Cannot read file '{0}': {1}."
    5023 => "Unknown compiler option '{0}'."
    5024 => "Compiler option '{0}' requires a value of type {1}."
    5025 => "Unknown compiler option '{0}'. Did you mean '{1}'?"
    5065 =>
      "File specification cannot contain a parent directory ('..') that appears after a recursive directory wildcard ('**'): '{0}'."
    5072 => "Unknown build option '{0}'."
    5073 => "Build option '{0}' requires a value of type {1}."
    5077 => "Unknown build option '{0}'. Did you mean '{1}'?"
    5078 => "Unknown watch option '{0}'."
    5079 => "Unknown watch option '{0}'. Did you mean '{1}'?"
    5080 => "Watch option '{0}' requires a value of type {1}."
    5083 => "Cannot read file '{0}'."
    5092 => "The root value of a '{0}' file must be an object."
    5093 => "Compiler option '--{0}' may only be used with '--build'."
    5094 => "Compiler option '--{0}' may not be used with '--build'."
    6005 => "Watch input files."
    6017 => "Print this message."
    6019 => "Print the compiler's version."
    6020 =>
      "Compile the project given the path to its configuration file, or to a folder with a 'tsconfig.json'."
    6034 => "KIND"
    6035 => "FILE"
    6036 => "VERSION"
    6037 => "LOCATION"
    6038 => "DIRECTORY"
    6039 => "STRATEGY"
    6040 => "FILE OR DIRECTORY"
    6044 => "Compiler option '{0}' expects an argument."
    6045 => "Unterminated quoted string in response file '{0}'."
    6046 => "Argument for '{0}' option must be: {1}."
    6053 => "File '{0}' not found."
    6061 => "NEWLINE"
    6064 =>
      "Option '{0}' can only be specified in 'tsconfig.json' file or set to 'null' on command line."
    6070 => "Initializes a TypeScript project and creates a tsconfig.json file."
    6114 => "Unknown option 'excludes'. Did you mean 'exclude'?"
    6169 => "Show all compiler options."
    6171 => "Command-line Options"
    6180 => "Enable all strict type-checking options."
    6188 => "Numeric separators are not allowed here."
    6189 => "Multiple consecutive numeric separators are not permitted."
    6230 =>
      "Option '{0}' can only be specified in 'tsconfig.json' file or set to 'false' or 'null' on command line."
    6237 => "Generates an event trace and a list of types."
    6243 =>
      "Interpret optional property types as written, rather than adding 'undefined'."
    6244 => "Modules"
    6245 => "File Management"
    6246 => "Emit"
    6247 => "JavaScript Support"
    6248 => "Type Checking"
    6249 => "Editor Support"
    6250 => "Watch and Build Modes"
    6251 => "Compiler Diagnostics"
    6252 => "Interop Constraints"
    6253 => "Backwards Compatibility"
    6254 => "Language and Environment"
    6255 => "Projects"
    6256 => "Output Formatting"
    6257 => "Completeness"
    6258 =>
      "'{0}' should be set inside the 'compilerOptions' object of the config json file"
    6264 =>
      "Enable importing files with any extension, provided a declaration file is present."
    6266 => "Option '{0}' can only be specified on command line."
    6284 => "File Layout"
    6285 => "Environment Settings"
    6286 => "See also https://aka.ms/tsconfig/module"
    6287 => "For nodejs:"
    6290 => "and npm install -D @types/node"
    6291 => "Other Outputs"
    6292 => "Stricter Typechecking Options"
    6293 => "Style Options"
    6294 => "Recommended Options"
    6364 => "Build one or more projects and their dependencies, if out of date"
    6365 => "Delete the outputs of all projects."
    6367 => "Show what would be built (or deleted, if specified with '--clean')"
    6369 => "Option '--build' must be the first command line argument."
    6370 => "Options '{0}' and '{1}' cannot be combined."
    6407 =>
      "Allow imports to include TypeScript file extensions. Requires '--moduleResolution bundler' and either '--noEmit' or '--emitDeclarationOnly' to be set."
    6408 =>
      "Use the package.json 'exports' field when resolving package imports."
    6409 => "Use the package.json 'imports' field when resolving imports."
    6410 =>
      "Conditions to set in addition to the resolver-specific defaults when resolving imports."
    6411 =>
      "`true` when 'moduleResolution' is 'node16', 'nodenext', or 'bundler'; otherwise `false`."
    6421 =>
      "Rewrite '.ts', '.tsx', '.mts', and '.cts' file extensions in relative import paths to their JavaScript equivalent in output files."
    6503 =>
      "Print names of files that are part of the compilation and then stop processing."
    6600 =>
      "Allow JavaScript files to be a part of your program. Use the 'checkJs' option to get errors from these files."
    6601 =>
      "Allow 'import x from y' when a module doesn't have a default export."
    6602 => "Allow accessing UMD globals from modules."
    6603 => "Disable error reporting for unreachable code."
    6604 => "Disable error reporting for unused labels."
    6605 => "Ensure 'use strict' is always emitted."
    6606 =>
      "Have recompiles in projects that use 'incremental' and 'watch' mode assume that changes within a file will only affect files directly depending on it."
    6607 => "Specify the base directory to resolve non-relative module names."
    6608 =>
      "No longer supported. In early versions, manually set the text encoding for reading files."
    6609 => "Enable error reporting in type-checked JavaScript files."
    6611 =>
      "Enable constraints that allow a TypeScript project to be used with project references."
    6612 =>
      "Generate .d.ts files from TypeScript and JavaScript files in your project."
    6613 => "Specify the output directory for generated declaration files."
    6614 => "Create sourcemaps for d.ts files."
    6615 => "Output compiler performance information after building."
    6617 => "Reduce the number of projects loaded automatically by TypeScript."
    6618 =>
      "Remove the 20mb cap on total source code size for JavaScript files in the TypeScript language server."
    6619 =>
      "Opt a project out of multi-project reference checking when editing."
    6620 =>
      "Disable preferring source files instead of declaration files when referencing composite projects."
    6621 =>
      "Emit more compliant, but verbose and less performant JavaScript for iteration."
    6622 =>
      "Emit a UTF-8 Byte Order Mark (BOM) in the beginning of output files."
    6623 => "Only output d.ts files and not JavaScript files."
    6624 =>
      "Emit design-type metadata for decorated declarations in source files."
    6626 =>
      "Emit additional JavaScript to ease support for importing CommonJS modules. This enables 'allowSyntheticDefaultImports' for type compatibility."
    6628 => "Remove a list of directories from the watch process."
    6629 => "Remove a list of files from the watch mode's processing."
    6630 => "Enable experimental support for legacy experimental decorators."
    6631 =>
      "Print files read during the compilation including why it was included."
    6632 =>
      "Output more detailed compiler performance information after building."
    6634 =>
      "Specify what approach the watcher should use if the system runs out of native file watchers."
    6636 => "Build all projects, including those that appear to be up to date."
    6637 => "Ensure that casing is correct in imports."
    6638 => "Emit a v8 CPU profile of the compiler run for debugging."
    6639 =>
      "Allow importing helper functions from tslib once per project, instead of including them per-file."
    6640 => "Skip building downstream projects on error in upstream project."
    6642 =>
      "Save .tsbuildinfo files to allow for incremental compilation of projects."
    6643 => "Include sourcemap files inside the emitted JavaScript."
    6644 =>
      "Include source code in the sourcemaps inside the emitted JavaScript."
    6645 =>
      "Ensure that each file can be safely transpiled without relying on other imports."
    6646 => "Specify what JSX code is generated."
    6647 =>
      "Specify the JSX factory function used when targeting React JSX emit, e.g. 'React.createElement' or 'h'."
    6648 =>
      "Specify the JSX Fragment reference used for fragments when targeting React JSX emit e.g. 'React.Fragment' or 'Fragment'."
    6649 =>
      "Specify module specifier used to import the JSX factory functions when using 'jsx: react-jsx*'."
    6650 =>
      "Make keyof only return strings instead of string, numbers or symbols. Legacy option."
    6651 =>
      "Specify a set of bundled library declaration files that describe the target runtime environment."
    6652 => "Print the names of emitted files after a compilation."
    6653 => "Print all of the files read during the compilation."
    6654 =>
      "Set the language of the messaging from TypeScript. This does not affect emit."
    6655 =>
      "Specify the location where debugger should locate map files instead of generated locations."
    6656 =>
      "Specify the maximum folder depth used for checking JavaScript files from 'node_modules'. Only applicable with 'allowJs'."
    6657 => "Specify what module code is generated."
    6658 =>
      "Specify how TypeScript looks up a file from a given module specifier."
    6659 => "Set the newline character for emitting files."
    6660 => "Disable emitting files from a compilation."
    6661 =>
      "Disable generating custom helper functions like '__extends' in compiled output."
    6662 => "Disable emitting files if any type checking errors are reported."
    6663 => "Disable truncating types in error messages."
    6664 => "Enable error reporting for fallthrough cases in switch statements."
    6665 =>
      "Enable error reporting for expressions and declarations with an implied 'any' type."
    6666 =>
      "Ensure overriding members in derived classes are marked with an override modifier."
    6667 =>
      "Enable error reporting for codepaths that do not explicitly return in a function."
    6668 => "Enable error reporting when 'this' is given the type 'any'."
    6669 =>
      "Disable adding 'use strict' directives in emitted JavaScript files."
    6670 =>
      "Disable including any library files, including the default lib.d.ts."
    6671 =>
      "Enforces using indexed accessors for keys declared using an indexed type."
    6672 =>
      "Disallow 'import's, 'require's or '<reference>'s from expanding the number of files TypeScript should add to a project."
    6673 => "Disable strict checking of generic signatures in function types."
    6674 => "Add 'undefined' to a type when accessed using an index."
    6675 => "Enable error reporting when local variables aren't read."
    6676 => "Raise an error when a function parameter isn't read."
    6677 => "Deprecated setting. Use 'outFile' instead."
    6678 => "Specify an output folder for all emitted files."
    6679 =>
      "Specify a file that bundles all outputs into one JavaScript file. If 'declaration' is true, also designates a file that bundles all .d.ts output."
    6680 =>
      "Specify a set of entries that re-map imports to additional lookup locations."
    6681 => "Specify a list of language service plugins to include."
    6682 => "Disable erasing 'const enum' declarations in generated code."
    6683 =>
      "Disable resolving symlinks to their realpath. This correlates to the same flag in node."
    6684 => "Disable wiping the console in watch mode."
    6685 =>
      "Enable color and formatting in TypeScript's output to make compiler errors easier to read."
    6686 =>
      "Specify the object invoked for 'createElement'. This only applies when targeting 'react' JSX emit."
    6688 => "Disable emitting comments."
    6689 => "Enable importing .json files."
    6690 => "Specify the root folder within your source files."
    6691 =>
      "Allow multiple folders to be treated as one when resolving modules."
    6692 => "Skip type checking .d.ts files that are included with TypeScript."
    6693 => "Skip type checking all .d.ts files."
    6694 => "Create source map files for emitted JavaScript files."
    6695 =>
      "Specify the root path for debuggers to find the reference source code."
    6697 =>
      "Check that the arguments for 'bind', 'call', and 'apply' methods match the original function."
    6698 =>
      "When assigning functions, check to ensure parameters and the return values are subtype-compatible."
    6699 => "When type checking, take into account 'null' and 'undefined'."
    6700 =>
      "Check for class properties that are declared but not set in the constructor."
    6701 =>
      "Disable emitting declarations that have '@internal' in their JSDoc comments."
    6702 =>
      "Disable reporting of excess property errors during the creation of object literals."
    6703 =>
      "Suppress 'noImplicitAny' errors when indexing objects that lack index signatures."
    6704 =>
      "Synchronously call callbacks and update the state of directory watchers on platforms that don`t support recursive watching natively."
    6705 =>
      "Set the JavaScript language version for emitted JavaScript and include compatible library declarations."
    6706 => "Log paths used during the 'moduleResolution' process."
    6707 => "Specify the path to .tsbuildinfo incremental compilation file."
    6710 => "Specify multiple folders that act like './node_modules/@types'."
    6711 =>
      "Specify type package names to be included without being referenced in a source file."
    6712 => "Emit ECMAScript-standard-compliant class fields."
    6713 => "Enable verbose logging."
    6714 =>
      "Specify how directories are watched on systems that lack recursive file-watching functionality."
    6715 => "Specify how the TypeScript watch mode works."
    6718 =>
      "Specify emit/checking behavior for imports that are only used for types."
    6719 =>
      "Require sufficient annotation on exports so other tools can trivially generate declaration files."
    6720 =>
      "Built-in iterators are instantiated with a 'TReturn' type of 'undefined' instead of 'any'."
    6721 => "Do not allow runtime constructs that are not part of ECMAScript."
    6803 => "Default catch clause variables as 'unknown' instead of 'any'."
    6804 =>
      "Do not transform or elide any imports or exports not marked as type-only, ensuring they are written in the output file's format based on the 'module' setting."
    6805 =>
      "Disable full type checking (only critical parse and emit errors will be reported)."
    6806 => "Check side effect imports."
    6808 => "Enable lib replacement."
    6809 =>
      "Ensure types are ordered stably and deterministically across compilations."
    6905 => "`true`, unless `strict` is `false`"
    6906 => "`false`, unless `composite` is set"
    6907 =>
      "`[\"node_modules\", \"bower_components\", \"jspm_packages\"]`, plus the value of `outDir` if one is specified."
    6908 => "`[]` if `files` is specified, otherwise `[\"**/*\"]`"
    6911 => "Computed from the list of input files"
    6912 => "Platform specific"
    6930 => "`true` for ES2022 and above, including ESNext."
    6931 => "List of file name suffixes to search when resolving a module."
    6932 => "`false`, unless `checkJs` is set"
    8009 => "The '{0}' modifier can only be used in TypeScript files."
    8033 => "A JSDoc '@typedef' comment may not contain multiple '@type' tags."
    8034 => "The tag was first specified here."
    8039 =>
      "A JSDoc '@template' tag may not follow a '@typedef', '@callback', or '@overload' tag"
    17002 => "Expected corresponding JSX closing tag for '{0}'."
    17006 =>
      "An unary expression with the '{0}' operator is not allowed in the left-hand side of an exponentiation expression. Consider enclosing the expression in parentheses."
    17007 =>
      "A type assertion expression is not allowed in the left-hand side of an exponentiation expression. Consider enclosing the expression in parentheses."
    17008 => "JSX element '{0}' has no corresponding closing tag."
    17010 => "Unknown type acquisition option '{0}'."
    17014 => "JSX fragment has no corresponding closing tag."
    17015 => "Expected corresponding closing tag for JSX fragment."
    17018 => "Unknown type acquisition option '{0}'. Did you mean '{1}'?"
    17021 => "Unicode escape sequence cannot appear here."
    18000 => "Circularity detected while resolving configuration: {0}"
    18002 => "The 'files' list in config file '{0}' is empty."
    18003 =>
      "No inputs were found in config file '{0}'. Specified 'include' paths were '{1}' and 'exclude' paths were '{2}'."
    18009 => "Private identifiers cannot be used as parameters."
    18016 => "Private identifiers are not allowed outside class bodies."
    18026 => "'#!' can only be used at the start of a file."
    18029 => "Private identifiers are not allowed in variable declarations."
    18030 => "An optional chain cannot contain private identifiers."
    18051 => "Compiler option '{0}' cannot be given an empty string."
    69010 =>
      "`nodenext` if `module` is `nodenext`; `node16` if `module` is `node16` or `node18`; otherwise, `bundler`."
    95110 => "Visit https://aka.ms/tsconfig to read more about this file"
    _ => "TypeScript diagnostic \{code}."
  }
}
