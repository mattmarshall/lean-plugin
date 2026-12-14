import Polyglot.Core.Lir

/-!
# Lir → Python

A Python 3.9+ projection of `Polyglot.Core.Lir`, the module language rules_lang's
`aion_emit` lowers from. The public atlas ships TypeScript and Rust renderers
but none for Python; this file is the `checked_render_fn` of a custom
`aion_emit_toolchain`:

```python
aion_emit_toolchain(
    name = "python_aion_emit_toolchain",
    atlas = ":lir_python",              # lean_library(srcs = ["LirPython.lean"], deps = ["@rules_lang//lean:atlas"])
    import_module = "LirPython",
    language = "python",
    render_fn = "LirPython.render",
    checked_render_fn = "LirPython.renderChecked",
)
```

Lir is shaped like TypeScript: declarations, record types and small
expressions, with no arithmetic, loops or arrays. That suits contracts
(names, constants, record shapes, docs) and not algorithms. Anything this
renderer cannot express faithfully is a `LowerError`, which fails the build;
it never degrades to a comment.

| Lir | Python |
|---|---|
| `interfaceDecl` | `@dataclass(frozen=True)` class; member docs become `#` lines |
| `enumDecl` | `class N(str, Enum)` |
| `typeAlias` | `N = <type>` |
| `valDecl` | `N: T = e` (a leading `_` when not exported) |
| `comment` | `#` lines, attached to the declaration that follows |
| `.prim .int`, `.named "bigint" []` | `int` |
| `.named "Array" [t]` | `list[t]` |
| `.tern c a b` | `(a if c else b)` |
| `.arrow ps _ (.expr e)` | `(lambda ps: e)` |
| `.raw .python s` | `s`, verbatim |

Rejected: imports and re-exports, default exports, anonymous record types,
interface methods, arrow bodies with statements, raw code for another target,
and identifiers that are not Python identifiers or are Python keywords.
-/

namespace LirPython
open Polyglot.Core

inductive LowerError where
  | wrongTarget (target : Lir.Target) (where_ : String)
  | unsupported (what : String)
  | badIdentifier (name : String)
  deriving Repr, Inhabited

abbrev Lower := Except LowerError

def keywords : List String :=
  ["False", "None", "True", "and", "as", "assert", "async", "await", "break", "class",
   "continue", "def", "del", "elif", "else", "except", "finally", "for", "from", "global",
   "if", "import", "in", "is", "lambda", "nonlocal", "not", "or", "pass", "raise",
   "return", "try", "while", "with", "yield"]

/-- `name` unchanged when it is a usable Python identifier (ASCII subset). -/
def ident (name : String) : Lower String :=
  let ok (c : Char) := c.isAlphanum || c == '_'
  match name.toList with
  | [] => throw (.badIdentifier name)
  | c :: cs =>
    if c.isDigit || !(ok c && cs.all ok) || keywords.contains name then
      throw (.badIdentifier name)
    else pure name

/-- The private spelling of an unexported name. -/
def declName (name : String) (exported : Bool) : Lower String := do
  let n ← ident name
  pure (if exported then n else "_" ++ n)

def hex2 (n : Nat) : String :=
  let d := Nat.toDigits 16 n
  String.ofList (List.replicate (2 - d.length) '0' ++ d)

/-- A double-quoted Python string literal for `s`. -/
def pyString (s : String) : String :=
  let esc (c : Char) : String :=
    if c == '\\' then "\\\\"
    else if c == '"' then "\\\""
    else if c == '\n' then "\\n"
    else if c == '\r' then "\\r"
    else if c == '\t' then "\\t"
    else if c.toNat < 0x20 || c.toNat == 0x7f then "\\x" ++ hex2 c.toNat
    else c.toString
  "\"" ++ String.join (s.toList.map esc) ++ "\""

def prim : Lir.PrimType → String
  | .string => "str"
  | .int => "int"
  | .bool => "bool"
  | .void => "None"
  | .unknown => "object"

partial def type : Lir.TypeExpr → Lower String
  | .prim p => pure (prim p)
  | .named "bigint" [] => pure "int"
  | .named "number" [] => pure "float"
  | .named "string" [] => pure "str"
  | .named "boolean" [] => pure "bool"
  | .named "Array" [t] | .named "ReadonlyArray" [t] => do pure s!"list[{← type t}]"
  | .named "Record" [k, v] => do pure s!"dict[{← type k}, {← type v}]"
  | .named n [] => ident n
  | .named n _ => throw (.unsupported s!"generic type {n}")
  | .record _ => throw (.unsupported "anonymous record type (declare an interface)")
  | .raw .python s => pure s
  | .raw t _ => throw (.wrongTarget t "type")

partial def expr : Lir.Expr → Lower String
  | .str s => pure (pyString s)
  | .int i => pure (toString i)
  | .bool b => pure (if b then "True" else "False")
  | .nullLit => pure "None"
  | .ident n => ident n
  | .obj fields => do
    let parts ← fields.mapM fun (k, v) => do
      let value ← match v with
        | some e => expr e
        | none => ident k
      pure s!"{pyString k}: {value}"
    pure ("{" ++ ", ".intercalate parts ++ "}")
  | .call f args => do pure s!"{← expr f}({", ".intercalate (← args.mapM expr)})"
  | .dot e n => do pure s!"{← expr e}.{← ident n}"
  | .tern c a b => do pure s!"({← expr a} if {← expr c} else {← expr b})"
  | .arrow params _ (.expr body) => do
    let names ← params.mapM fun (n, _, _) => ident n
    pure s!"(lambda {", ".intercalate names}: {← expr body})"
  | .arrow _ _ (.block _) => throw (.unsupported "arrow function with a statement body")
  | .raw .python s => pure s
  | .raw t _ => throw (.wrongTarget t "expression")

def commentLines : Lir.Comment → List String
  | .line s => [s]
  | .block ls => ls
  | .docBlock ls => ls

def hashLines (indent : String) (c : Lir.Comment) : List String :=
  (commentLines c).map fun l => if l.isEmpty then indent ++ "#" else indent ++ "# " ++ l

/-- One declaration's lines; `true` when it is a comment that attaches to the next. -/
def decl : Lir.TopDecl → Lower (List String × Bool)
  | .comment c => pure (hashLines "" c, true)
  | .typeAlias n exp t => do pure ([s!"{← declName n exp} = {← type t}"], false)
  | .valDecl n exp ty e => do
    let lhs ← declName n exp
    let rhs ← expr e
    match ty with
    | some t => pure ([s!"{lhs}: {← type t} = {rhs}"], false)
    | none => pure ([s!"{lhs} = {rhs}"], false)
  | .interfaceDecl n exp members => do
    let body ← members.mapM fun m => do
      if m.params.isSome then throw (.unsupported s!"method {m.name} in interface {n}")
      let doc := match m.doc with
        | some c => hashLines "    " c
        | none => []
      pure (doc ++ [s!"    {← ident m.name}: {← type m.type}"])
    let body := if body.isEmpty then ["    pass"] else body.flatten
    pure (["@dataclass(frozen=True)", s!"class {← declName n exp}:"] ++ body, false)
  | .enumDecl n exp cases => do
    let body ← cases.mapM fun (k, v) => do pure s!"    {← ident k} = {pyString v}"
    let body := if body.isEmpty then ["    pass"] else body
    pure ([s!"class {← declName n exp}(str, Enum):"] ++ body, false)
  | .reExportAll .. | .reExportNamed .. | .reExportMixed .. => throw (.unsupported "re-export")
  | .defaultExport _ => throw (.unsupported "default export")
  | .raw .python s => pure (s.splitOn "\n", false)
  | .raw t _ => throw (.wrongTarget t "declaration")

/-- Render `m` as a Python module, or say exactly what it cannot express. -/
def renderChecked (m : Lir.Module) : Lower String := do
  unless m.imports.isEmpty do throw (.unsupported "imports")
  let decls ← m.decls.mapM decl
  let uses (p : Lir.TopDecl → Bool) := m.decls.any p
  let prelude :=
    ["from __future__ import annotations"] ++
    (if uses (fun | .interfaceDecl .. => true | _ => false) then ["from dataclasses import dataclass"] else []) ++
    (if uses (fun | .enumDecl .. => true | _ => false) then ["from enum import Enum"] else [])
  -- A comment sits directly on the declaration after it; declarations are
  -- separated by one blank line.
  let (blocks, pending) := decls.foldl (init := (([] : List (List String)), ([] : List String)))
    fun (blocks, pending) (lines, attaches) =>
      if attaches then (blocks, pending ++ lines) else (blocks ++ [pending ++ lines], [])
  let blocks := if pending.isEmpty then blocks else blocks ++ [pending]
  let header := m.comments.flatMap (hashLines "")
  let sections := [header, prelude].filter (!·.isEmpty) ++ blocks
  pure ("\n\n".intercalate (sections.map ("\n".intercalate ·)) ++ "\n")

/-- The unchecked `render_fn` rules_lang also requires; failures become a
Python syntax error so they cannot be imported by accident. -/
def render (m : Lir.Module) : String :=
  match renderChecked m with
  | .ok s => s
  | .error e => s!"raise SystemExit({pyString s!"LirPython lowering failed: {repr e}"})\n"

end LirPython
