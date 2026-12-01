// The Tree-sitter Rust parser and highlights query, loaded once per build:
// web-tree-sitter must be initialised only once, a second Parser.init()
// invalidates the languages already loaded. The grammar ships as
// WebAssembly, so the build compiles nothing natively.
import { readFileSync } from "node:fs";
import { createRequire } from "node:module";
import highlights from "tree-sitter-rust/queries/highlights.scm?raw";
import { Language, Parser, Query } from "web-tree-sitter";

const require = createRequire(import.meta.url);

await Parser.init();
const rust = await Language.load(readFileSync(require.resolve("tree-sitter-rust/tree-sitter-rust.wasm")));

export const rustParser = new Parser();
rustParser.setLanguage(rust);

export const rustHighlights = new Query(rust, highlights);
