module

public import SparkQuantile
public meta import SparkQuantile

@[expose] public section

open SparkQuantile RankMerge

def tree (zig : Bool) : Nat → Tree
  | 0 => .leaf
  | n + 1 => if zig then .node (tree zig n) .leaf
           else .node (tree zig n) (tree zig n)

def sample (kind i : Nat) : Nat :=
  if kind = 0 then (i * 73 + 17) % 251
  else if kind = 1 then (i / 3 + i * i / 40) % 11
  else 17

def batch (kind start : Nat) : Nat → Input
  | 0 => .row (sample kind start)
  | h + 1 => .join (batch kind start h) (batch kind (start + 2 ^ h) h)

def csv (xs : List Nat) := String.intercalate "," (xs.map toString)

def main : IO Unit := do
  for m in [2, 6, 48] do
    for zig in [false, true] do
      for n in [1, 2, 4] do
        let t := tree zig (if zig then 2 ^ n - 1 else n)
        let xs := Spark.evaluate m t
        IO.println (csv ([m + 2, t.leaves, Spark.reads m t, xs.length] ++
          xs.flatMap (fun e => [e.key, e.g, e.delta])))
  for A in [1, 2, 3, 10] do
    for kind in [0, 1, 2] do
      for h in [3, 6, 9] do
        let s := (batch kind 0 h).sketch A
        let ranks := (List.range 252).map (fun x => rank (leKey x) s.atoms)
        let answers := (List.range 17).map (fun i => s.answer i 16)
        IO.println (csv ([A, kind, h, s.n, s.d, s.atoms.length] ++ ranks ++ answers))
