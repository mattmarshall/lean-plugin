import LirPython

/-! Guards for `LirPython`: each supported construct renders as documented and
each unsupported one is a typed error. Compiling this file runs them. -/

namespace LirPythonTest
open Polyglot.Core LirPython

def ok (m : Lir.Module) : Option String :=
  match renderChecked m with
  | .ok s => some s
  | .error _ => none

def rejects (m : Lir.Module) : Bool := (ok m).isNone

def one (d : Lir.TopDecl) : Option String := ok { decls := [d] }

def nat : Lir.TypeExpr := .named "bigint" []

#guard one (.valDecl "ANSWER" true (some (.prim .int)) (.int 42)) ==
  some "from __future__ import annotations\n\nANSWER: int = 42\n"
#guard one (.valDecl "hidden" false none (.int (-3))) ==
  some "from __future__ import annotations\n\n_hidden = -3\n"
#guard one (.valDecl "S" true none (.str "a\"b\\c\nd\x01")) ==
  some "from __future__ import annotations\n\nS = \"a\\\"b\\\\c\\nd\\x01\"\n"
#guard one (.typeAlias "Loads" true (.named "Array" [nat])) ==
  some "from __future__ import annotations\n\nLoads = list[int]\n"
#guard one (.valDecl "F" true none
    (.arrow [("x", .prim .bool, false)] none (.expr (.tern (.ident "x") (.int 1) (.int 0))))) ==
  some "from __future__ import annotations\n\nF = (lambda x: (1 if x else 0))\n"
#guard one (.valDecl "O" true none (.obj [("a", some (.bool true)), ("b", none)])) ==
  some "from __future__ import annotations\n\nO = {\"a\": True, \"b\": b}\n"
#guard ok {
    comments := [.line "Generated."]
    decls := [
      .comment (.docBlock ["Settings."]),
      .interfaceDecl "Config" true [{ name := "capacity", doc := some (.line "Most tokens."), type := nat }],
      .enumDecl "Mode" true [("Fast", "fast")]] } ==
  some ("# Generated.\n\nfrom __future__ import annotations\nfrom dataclasses import dataclass\n" ++
    "from enum import Enum\n\n# Settings.\n@dataclass(frozen=True)\nclass Config:\n" ++
    "    # Most tokens.\n    capacity: int\n\nclass Mode(str, Enum):\n    Fast = \"fast\"\n")

-- Everything it cannot say faithfully is an error, never a comment.
#guard rejects { decls := [.raw .typescript "export const x = 1;"] }
#guard rejects { decls := [.valDecl "x" true none (.raw .rust "1u8")] }
#guard rejects { decls := [.typeAlias "R" true (.record [("a", false, .prim .int)])] }
#guard rejects { decls := [.valDecl "class" true none (.int 1)] }
#guard rejects { decls := [.valDecl "kebab-case" true none (.int 1)] }
#guard rejects { decls := [.valDecl "f" true none (.arrow [] none (.block [.retStmt (.int 1)]))] }
#guard rejects { imports := [.namedImp ["x"] "./x.ts"], decls := [] }
#guard rejects { decls := [.defaultExport (.int 1)] }
#guard rejects { decls := [.interfaceDecl "I" true [{ name := "m", params := some [], type := .prim .void }]] }

end LirPythonTest
