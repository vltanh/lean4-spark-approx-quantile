import SparkQuantile

open SparkQuantile

-- Proof dependencies, reported transitively by Lean.
#print axioms Spark.refinement
#print axioms Spark.counterexample
#print axioms Spark.tree_cost
#print axioms Spark.sequential
#print axioms Spark.depth_two
#print axioms Spark.no_log_bound
#print axioms RankMerge.front_capacity
#print axioms RankMerge.band_capacity
#print axioms RankMerge.Build.certificate
#print axioms RankMerge.Build.budget
#print axioms RankMerge.Input.valid
#print axioms RankMerge.Input.accuracy
#print axioms RankMerge.Input.space

-- Executable regression checks. The theorems above are independent of these tests.
namespace Examples

def balanced : Nat → Tree
  | 0 => .leaf
  | h+1 => .node (balanced h) (balanced h)

#guard (Spark.evaluate 48 (balanced 4)).length == 776
#guard Spark.reads 48 (balanced 4) == 3174
#guard (Spark.evaluate 48 (Spark.fold Spark.singles 15)).length == 776
#guard Spark.driver 48 Spark.singles 15 == 6609

open RankMerge
#guard (List.range 19).map (cap 2) ==
  [8,8,8,8,8,8,32,32,32,32,192,192,192,192,192,192,192,192,768]

def eight : Input :=
  .join (.join (.join (.row 1) (.row 2)) (.join (.row 3) (.row 4)))
        (.join (.join (.row 5) (.row 6)) (.join (.row 7) (.row 8)))

#guard (eight.sketch 2).d == 1
#guard (eight.sketch 2).atoms.length == 4
#guard (eight.sketch 2).answer 1 2 == 4
#guard (eight.sketch 2).answer 0 1 == 1
#guard (eight.sketch 2).answer 1 1 == 8
#guard (eight.sketch 2).answer 1 20 == 1

def copies : Nat → Input
  | 0 => .row 17
  | h+1 => .join (copies h) (copies h)

#guard ((copies 8).sketch 2).atoms == [⟨17,8⟩]
#guard ((copies 8).sketch 2).d == 0
#guard ((copies 8).sketch 2).answer 13 19 == 17

end Examples
