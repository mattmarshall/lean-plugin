import Lean.Data.Json

/-!
# Conformance vectors

Helpers for a Lean `main` that prints conformance vectors as JSON Lines. Each
line is one `lean.conformance.v1.Vector` message (see `vector.proto`) in proto3
JSON form:

    {"name": "step/17", "fn": "step", "args": [...], "expected": ...}

Encoding rules, chosen so Python and TypeScript can decode every value exactly:

- Integers (`Nat`, `Int`, `UIntN`, `Fin n`) are bare JSON numbers. Python reads
  them exactly; the TypeScript harness parses integer literals to `bigint` from
  their source text, so values above 2^53 survive.
- `Float` must not go through `toJson`: Lean prints it with limited precision
  (`toJson (0.1 + 0.2)` is `0.3`). Use `f64`, which carries the IEEE-754 bits.
- Structures and inductives use `deriving ToJson`. Name constructor arguments
  so the encoding is self-describing: `| rect (w h : Nat)` becomes
  `{"rect": {"h": 3, "w": 4}}`, and a nullary constructor becomes `"ctor"`.
- `Option` encodes `none` as `null`, so avoid `Option (Option α)` at the
  boundary; wrap the inner layer in a named structure instead.
- Never encode `HashMap`/`HashSet` iteration order. Sort first.

Copy this file into your Lean tree unchanged; the plugin's `translate` skill
assumes these names.
-/

namespace Conformance
open Lean

/-- Exact encoding of an IEEE-754 double: its 64-bit pattern as a decimal string. -/
def f64 (x : Float) : Json :=
  Json.mkObj [("f64", Json.str (toString x.toBits))]

/-- One conformance vector. `name` must be unique within the file. -/
def vector (name fn : String) (args : List Json) (expected : Json) : Json :=
  Json.mkObj [
    ("name", Json.str name),
    ("fn", Json.str fn),
    ("args", Json.arr args.toArray),
    ("expected", expected)
  ]

/-- Print one vector per line. -/
def emit (vectors : List Json) : IO Unit := do
  for v in vectors do
    IO.println v.compress

/-- Number a family of vectors as `fn/0`, `fn/1`, … -/
def family (fn : String) (cases : List (List Json × Json)) : List Json :=
  (cases.zipIdx).map fun ((args, expected), i) =>
    vector s!"{fn}/{i}" fn args expected

end Conformance
