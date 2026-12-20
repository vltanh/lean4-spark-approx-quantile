module

public meta import Lean.Elab.Command
meta import SparkQuantile
import all SparkQuantile
import all SparkQuantile.Accuracy
import all SparkQuantile.Batch
import all SparkQuantile.Budget
import all SparkQuantile.Defs
import all SparkQuantile.Push
import all SparkQuantile.RankMerge
import all SparkQuantile.Run
import all SparkQuantile.Schedule
import all SparkQuantile.Selection
import all SparkQuantile.Sketch
import all SparkQuantile.Source
import all SparkQuantile.Space
import all SparkQuantile.Spark
import all SparkQuantile.Work
import all Palomar.Solution

/-! Check transitive axiom dependencies, including private helpers and compiled proof terms. -/

open Lean Elab Command in
elab "#audit" : command => do
  let env ← getEnv
  let allowed := [``propext, ``Classical.choice, ``Quot.sound]
  let mut checked := false
  for m in env.header.moduleNames, data in env.header.moduleData do
    if (`SparkQuantile).isPrefixOf m || m == `Palomar.Solution then
      for name in data.constNames do
        let axioms ← liftCoreM <| collectAxioms name
        for ax in axioms do
          unless allowed.contains ax do
            throwError m!"{name} depends on {ax}"
        checked := true
  unless checked do
    throwError "No declarations found for the axiom audit"
  logInfo "Library and Solution depend only on permitted axioms."

#audit

open SparkQuantile

namespace Examples

def balanced : Nat → Tree
  | 0 => .leaf
  | h + 1 => .node (balanced h) (balanced h)

#guard (Spark.evaluate 48 (balanced 4)).length == 776
#guard Spark.reads 48 (balanced 4) == 3174
#guard (Spark.evaluate 48 (Spark.fold Spark.singles 15)).length == 776
#guard Spark.driver 48 Spark.singles 15 == 6609

open RankMerge
#guard (List.range 19).map (cap 2) ==
  [8, 8, 8, 8, 8, 8, 32, 32, 32, 32, 192, 192, 192, 192, 192, 192, 192, 192, 768]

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
  | h + 1 => .join (copies h) (copies h)

#guard ((copies 8).sketch 2).atoms == [⟨17, 8⟩]
#guard ((copies 8).sketch 2).d == 0
#guard ((copies 8).sketch 2).answer 13 19 == 17

end Examples
