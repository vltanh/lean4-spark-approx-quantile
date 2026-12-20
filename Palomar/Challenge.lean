module

public import Std

/-!
# Spark's quantile merge and RankMerge

Each leaf flushes a sorted buffer with a zero, m copies of one and a two. The error fraction is
1 / (2(m + 2)), so a subtree's leaf count is its exact compression threshold.
The cursor merge takes the right key on ties. The specialized summary omits
the protected first zero. Reads charge each input tuple once per merge.
A driver folds n + 1 groups, excluding work inside the groups.

RankMerge uses natural keys and exact counts. An atom at level j has weight
2^j. A full sorted batch promotes the larger member of each pair. A batch
with any unequal pair charges 2^j, while equal carries are free. A cut is
a downward closed set of keys. The query at a/q must return an observed
value with an occurrence in the inclusive floor and ceiling interval.
Space counts retained atoms, excluding the extrema and counters.
-/

@[expose] public section

namespace SparkQuantile

inductive Tree where
  | leaf
  | node (l r : Tree)
  deriving Repr

namespace Tree

def leaves : Tree → Nat
  | .leaf => 1
  | .node l r => l.leaves + r.leaves

/-- Sum of the depths of the leaves. -/
def path : Tree → Nat
  | .leaf => 0
  | .node l r => l.path + r.path + (l.leaves + r.leaves)

end Tree

namespace Spark

structure Entry where
  key : Nat
  g : Nat
  delta : Nat
  deriving Repr, DecidableEq

def add (n : Nat) (x : Entry) : Entry := { x with delta := x.delta + n }

/-- The reverse sweep absorbs a candidate only below the strict threshold. -/
def place (p : Nat) (x : Entry) : List Entry → List Entry
  | [] => [x]
  | y :: ys =>
    if x.g + y.g + y.delta < p then { y with g := x.g + y.g } :: ys
    else x :: y :: ys

def scan (p : Nat) (xs acc : List Entry) := xs.foldr (place p) acc

def run (k : Nat) (xs : List Entry) := xs.filter (fun x => x.key == k)

def mid (p : Nat) : Entry := ⟨1, 1, p - 1⟩

/-- Group by key, taking right keys first. The right minimum stays implicit. -/
def interleave (p q : Nat) (l r : List Entry) : List Entry :=
  (run 0 r ++ (⟨0, 1, 0⟩ :: run 0 l).map (add q)) ++
  ((run 1 r).map (add p) ++ (run 1 l).map (add q)) ++
  ((run 2 r).map (add p) ++ run 2 l)

def merge (p q : Nat) (l r : List Entry) :=
  scan (p + q) (interleave p q l r) []

/-- The three-key specialization omits the protected minimum. -/
def summary (m : Nat) : Tree → List Entry
  | .leaf => List.replicate m (mid 1) ++ [⟨2, 1, 0⟩]
  | .node l r => merge l.leaves r.leaves (summary m l) (summary m r)

/-- Restore the implicit minimum when counting retained tuples. -/
def size (m : Nat) (t : Tree) := (summary m t).length + 1

def emit (advanced : Bool) (n : Nat) (x : Entry) :=
  if advanced then add n x else x

/-- Increase uncertainty exactly when the opposite cursor has advanced but has keys left. -/
def combine (p q : Nat) (left right : Bool) : List Entry → List Entry → List Entry
  | [], ys => ys
  | x :: xs, [] => x :: xs
  | x :: xs, y :: ys =>
    if x.key < y.key then
      emit right q x :: combine p q true right xs (y :: ys)
    else
      emit left p y :: combine p q left true (x :: xs) ys
termination_by xs ys => xs.length + ys.length

def compress (p : Nat) : List Entry → List Entry
  | [] => []
  | x :: xs => x :: scan p xs []

def combineAndCompress (p q : Nat) (xs ys : List Entry) :=
  compress (p + q) (combine p q false false xs ys)

def first : Entry := ⟨0, 1, 0⟩

/-- Flush a sorted buffer into an empty summary. The index counts preceding rows. -/
def flush (b : Nat) : Nat → List Nat → List Entry
  | _, [] => []
  | i, x :: xs =>
    ⟨x, 1, if i = 0 ∨ xs = [] then 0 else (i + 1) / b⟩ :: flush b (i + 1) xs

def data (m : Nat) : List Nat := 0 :: (List.replicate m 1 ++ [2])

def evaluate (m : Nat) : Tree → List Entry
  | .leaf => compress 1 (flush (m + 2) 0 (data m))
  | .node l r => combineAndCompress l.leaves r.leaves (evaluate m l) (evaluate m r)

/-- Each nonempty merge reads both input lists. -/
def reads (m : Nat) : Tree → Nat
  | .leaf => 0
  | .node l r => reads m l + reads m r + (size m l + size m r)

def fold (g : Nat → Tree) : Nat → Tree
  | 0 => g 0
  | n + 1 => .node (fold g n) (g (n + 1))

/-- Count reads at the driver after it receives the group summaries. -/
def driver (m : Nat) (g : Nat → Tree) : Nat → Nat
  | 0 => 0
  | n + 1 => driver m g n + (size m (fold g n) + size m (g (n + 1)))

def singles (_ : Nat) : Tree := .leaf

end Spark

namespace RankMerge

/-- Countdown within the initial levels and then within bands of doubling width. -/
inductive Stage where
  | front (remaining : Nat)
  | band (r remaining : Nat)
  deriving Repr, DecidableEq

def width (r : Nat) := 4 * 2 ^ r

def Stage.next : Stage → Stage
  | .front (n + 1) => .front n
  | .front 0 => .band 0 (width 0 - 1)
  | .band r (n + 1) => .band r n
  | .band r 0 => .band (r + 1) (width (r + 1) - 1)

def Stage.factor : Stage → Nat
  | .front _ => 2
  | .band r _ => width r * (r + 1) * (r + 2)

def stage : Nat → Stage
  | 0 => .front 5
  | j + 1 => (stage j).next

def cap (B j : Nat) := 2 * B * (stage j).factor

def Cut (t : Nat → Bool) := ∀ x y, x ≤ y → t y = true → t x = true

def count (t : Nat → Bool) : List Nat → Nat
  | [] => 0
  | x :: xs => (if t x then 1 else 0) + count t xs

inductive Batch : List Nat → List Nat → Nat → Prop
  | nil : Batch [] [] 0
  | pair {x y : Nat} {xs ys : List Nat} {d : Nat}
    (h : x ≤ y) (ordered : ∀ z ∈ xs, y ≤ z) (tail : Batch xs ys d) :
    Batch (x :: y :: xs) (y :: ys) (if x = y then d else 1)

/-- Keep each upper partner and charge once if any pair differs. -/
def halve : List Nat → List Nat × Nat
  | x :: y :: xs =>
    let r := halve xs
    (y :: r.1, if x = y then r.2 else 1)
  | _ => ([], 0)

structure Atom where
  key : Nat
  level : Nat
  deriving Repr, DecidableEq

def Atom.weight (a : Atom) := 2 ^ a.level

def layer (j : Nat) (xs : List Nat) := xs.map (fun x => Atom.mk x j)

def total (f : Atom → Nat) : List Atom → Nat
  | [] => 0
  | a :: as => f a + total f as

def mass := total Atom.weight

def rank (t : Nat → Bool) := total (fun a => if t a.key then a.weight else 0)

/-- A trace includes pending atoms. Permutations allow buffer extraction and sorting. -/
inductive Build (B : Nat) : List Nat → List Atom → Nat → Prop
  | empty : Build B [] [] 0
  | single (x : Nat) : Build B [x] [⟨x, 0⟩] 0
  | join {xs ys as bs d e} : Build B xs as d → Build B ys bs e →
      Build B (xs ++ ys) (as ++ bs) (d + e)
  | perm {xs as bs d} : Build B xs as d → as.Perm bs → Build B xs bs d
  | promote {raw j xs ys rest d loss} :
      Build B raw (layer j xs ++ rest) d → Batch xs ys loss →
      (xs.length = cap B j ∨ loss = 0) →
      Build B raw (layer (j + 1) ys ++ rest) (d + loss * 2 ^ j)

def ltKey (v x : Nat) := decide (x < v)
def leKey (v x : Nat) := decide (x ≤ v)

/-- Possible one-based ranks of v in the raw input, allowing ties. -/
def occurs (raw : List Nat) (v r : Nat) :=
  count (ltKey v) raw < r ∧ r ≤ count (leKey v) raw

def select : List Atom → Nat → Nat
  | [], _ => 0
  | x :: xs, k => if k ≤ x.weight then x.key else select xs (k - x.weight)

def before (a b : Atom) := decide (a.key ≤ b.key)
def lookup (xs : List Atom) (k : Nat) := select (xs.mergeSort before) k

/-- Integer division rounds down. Negating the floor of the negative rounds up. -/
def Accept (A n a q r : Nat) : Prop :=
  (((a : Int) * A - q) * n) / ((q : Int) * A) ≤ (r : Int) ∧
  (r : Int) ≤ -((-(((a : Int) * A + q) * n)) / ((q : Int) * A))

/-- Compute max(0, ⌈aN/q − d/2⌉) using natural division. -/
def target (n a q d : Nat) := (2 * a * n + 2 * q - 1 - q * d) / (2 * q)

structure Extrema (xs : List Nat) (lo hi : Nat) : Prop where
  low : lo ∈ xs
  high : hi ∈ xs
  range : ∀ x ∈ xs, lo ≤ x ∧ x ≤ hi

def query (as : List Atom) (lo hi n d a q : Nat) : Nat :=
  if a = q then hi
  else if target n a q d = 0 then lo
  else lookup as (target n a q d)

structure Action where
  keep : List Nat
  up : List Nat
  loss : Nat
  deriving Repr

/-- A level stores its most recent key at the head. Equal keys carry first. -/
def push (B j x : Nat) (xs : List Nat) : Action :=
  if xs.head? = some x then ⟨xs.tail, [x], 0⟩
  else if (x :: xs).length = cap B j then
    let p := halve ((x :: xs).mergeSort (· ≤ ·))
    ⟨[], p.1, p.2⟩
  else ⟨x :: xs, [], 0⟩

def load (j : Nat) := total (fun a => if a.level = j then 1 else 0)

def Stable (B : Nat) (as : List Atom) := ∀ j, load j as < cap B j

def extract (j : Nat) : List Atom → List Nat × List Atom
  | [] => ([], [])
  | a :: as =>
    let p := extract j as
    if a.level = j then (a.key :: p.1, p.2) else (p.1, a :: p.2)

structure State where
  acc : List Atom
  todo : List Atom
  charge : Nat
  deriving Repr

def State.fuel (s : State) := s.acc.length + 2 * s.todo.length

def step (B : Nat) (a : Atom) (acc todo : List Atom) (d : Nat) : State :=
  let b := extract a.level acc
  let p := push B a.level a.key b.1
  ⟨layer a.level p.keep ++ b.2, layer (a.level + 1) p.up ++ todo, d + p.loss * 2 ^ a.level⟩

/-- Each step spends fuel. The execution theorem guarantees an empty queue. -/
def process (B : Nat) : Nat → State → State
  | 0, s => s
  | _ + 1, ⟨acc, [], d⟩ => ⟨acc, [], d⟩
  | n + 1, ⟨acc, a :: todo, d⟩ => process B n (step B a acc todo d)

def run (B : Nat) (s : State) := process B s.fuel s

def levelBound (B H : Nat) := 2 * B * H * (H.log2 + 2) * (H.log2 + 2)

/-- The mass bound controls levels at or above H. -/
def spaceBound (B n : Nat) :=
  let H := (n / B).log2 + 1
  min n (H * levelBound B H + B)

structure Sketch where
  atoms : List Atom
  lo : Nat
  hi : Nat
  n : Nat
  d : Nat
  deriving Repr

def Sketch.single (x : Nat) : Sketch := ⟨[⟨x, 0⟩], x, x, 1, 0⟩

/-- Push the incoming keys in increasing level order, oldest first within each level. -/
def incoming (xs : List Atom) :=
  xs.reverse.mergeSort (fun a b => a.level ≤ b.level)

/-- The receiver is the left child. Both children use the same accuracy. -/
def Sketch.merge (l r : Sketch) (A : Nat) : Sketch :=
  let s := run (max 2 A) ⟨l.atoms, incoming r.atoms, l.d + r.d⟩
  ⟨s.acc, min l.lo r.lo, max l.hi r.hi, l.n + r.n, s.charge⟩

def Sketch.answer (s : Sketch) (a q : Nat) := query s.atoms s.lo s.hi s.n s.d a q

structure Valid (A : Nat) (raw : List Nat) (s : Sketch) : Prop where
  built : Build (max 2 A) raw s.atoms s.d
  bounded : Stable (max 2 A) s.atoms
  extrema : Extrema raw s.lo s.hi
  size : s.n = raw.length

/-- A nonempty merge tree. Merging a singleton implements insertion. -/
inductive Input where
  | row (x : Nat)
  | join (left right : Input)
  deriving Repr

def Input.data : Input → List Nat
  | .row x => [x]
  | .join l r => l.data ++ r.data

def Input.sketch (A : Nat) : Input → Sketch
  | .row x => .single x
  | .join l r => (l.sketch A).merge (r.sketch A) A

end RankMerge
end SparkQuantile

open SparkQuantile

namespace SparkQuantileChallenge

open Spark

/-- The cursor evaluation agrees with the grouped runs at every node. -/
theorem refinement (m : Nat) (t : Tree) : evaluate m t = first :: summary m t := by
  sorry

/-- Interior survival and root size for the tied input on every tree. -/
theorem counterexample (m : Nat) (t : Tree) :
    run 1 (evaluate m t) = List.replicate (m * t.leaves) (mid t.leaves) ∧
    m * t.leaves + 2 ≤ (evaluate m t).length ∧ (evaluate m t).length ≤ (m + 2) * t.leaves := by
  sorry

/-- Total input reads are bounded by the sum of leaf depths times m and m + 2. -/
theorem tree_cost (m : Nat) (t : Tree) :
    m * t.path ≤ reads m t ∧ reads m t ≤ (m + 2) * t.path := by
  sorry

/-- The driver receives groups of k leaves each, in any order and of any shape. -/
theorem driver_cost (m : Nat) {g : Nat → Tree} {k : Nat}
    (h : ∀ i, (g i).leaves = k) (n : Nat) :
    m * k * (n * (n + 3)) ≤ 2 * driver m g n ∧
    2 * driver m g n ≤ (m + 2) * k * (n * (n + 3)) := by
  sorry

/-- A fold of singleton partitions has quadratic cost for fixed positive m. -/
theorem sequential (m n : Nat) :
    m * (n * (n + 3)) ≤ 2 * driver m singles n ∧
    2 * driver m singles n ≤ (m + 2) * (n * (n + 3)) := by
  sorry

/-- The driver folds n + 1 groups of n + 1 partitions. Size refers to the root. -/
theorem depth_two (m n : Nat) (g : Nat → Tree) (h : ∀ i, (g i).leaves = n + 1) :
    (m * (n + 1) * (n * (n + 3)) ≤ 2 * driver m g n ∧
    2 * driver m g n ≤ (m + 2) * (n + 1) * (n * (n + 3))) ∧
    m * ((n + 1) * (n + 1)) + 2 ≤ size m (fold g n) ∧
    size m (fold g n) ≤ (m + 2) * ((n + 1) * (n + 1)) := by
  sorry

/-- One square partition count violates the proposed logarithmic bounds together. -/
theorem no_log_bound (C K : Nat) :
    ∃ k, K ≤ k ∧ 3 ≤ k ∧ ∀ m, 2 ≤ m →
      let P := k * k
      let c := C * ((P).log2 + 1)
      c * (m + 2) * P < driver m singles (P - 1) ∧
      ∀ g : Nat → Tree, (∀ i, (g i).leaves = k) →
        c * (m + 2) * k < driver m g (k - 1) ∧
        c * (m + 2) * k < size m (fold g (k - 1)) := by
  sorry

end SparkQuantileChallenge

namespace SparkQuantileChallenge

open RankMerge

/-- Capacity at the initial levels. -/
theorem front_capacity (B j : Nat) (hj : j < 6) : cap B j = 4 * B := by
  sorry

/-- Capacity in a band of width 4 times a power of two. -/
theorem band_capacity (B j r : Nat) (lo : 2 + width r ≤ j) (hi : j < 2 + 2 * width r) :
    cap B j = 2 * B * width r * (r + 1) * (r + 2) := by
  sorry

/-- Retained mass equals the number of observations. -/
theorem mass_eq {B d : Nat} {raw : List Nat} {as : List Atom}
    (h : Build B raw as d) : mass as = raw.length := by
  sorry

/-- Every retained key occurs in the raw input. -/
theorem support {B d : Nat} {raw : List Nat} {as : List Atom}
    (h : Build B raw as d) : ∀ a ∈ as, a.key ∈ raw := by
  sorry

/-- The charge bounds the deficit simultaneously at every cut. -/
theorem certificate {B d : Nat} {raw : List Nat} {as : List Atom}
    (h : Build B raw as d) {t : Nat → Bool} (ht : Cut t) :
    rank t as ≤ count t raw ∧ count t raw ≤ rank t as + d := by
  sorry

/-- The charge fits the integer error budget. -/
theorem budget {B d : Nat} {raw : List Nat} {as : List Atom} (h : Build B raw as d) :
    B * d ≤ 2 * raw.length := by
  sorry

/-- An integer target k selects an observed key of rank between k and k + d. -/
theorem lookup_ok {B d : Nat} {raw : List Nat} {as : List Atom} (h : Build B raw as d)
    {k : Nat} (hk : 0 < k) (hn : k ≤ raw.length) :
    lookup as k ∈ raw ∧ ∃ r, occurs raw (lookup as k) r ∧ k ≤ r ∧ r ≤ k + d := by
  sorry

/-- Processing empties the queue and preserves the trace and occupancy bounds. -/
theorem run_correct {B : Nat} {raw : List Nat} (s : State)
    (h : Build B raw (s.todo ++ s.acc) s.charge) (st : Stable B s.acc) :
    let r := run B s
    Build B raw r.acc r.charge ∧ Stable B r.acc ∧ r.todo = [] := by
  sorry

/-- Every tree computes a valid sketch, including its count and extrema. -/
theorem valid (t : Input) (A : Nat) : Valid A t.data (t.sketch A) := by
  sorry

/-- Every rational query meets the rank interval, including ties and endpoints. -/
theorem accuracy (t : Input) {A : Nat} (hA : 0 < A)
    (a q : Nat) (hq : 0 < q) (ha : a ≤ q) :
    let v := (t.sketch A).answer a q
    v ∈ t.data ∧ ∃ r, occurs t.data v r ∧ Accept A t.data.length a q r := by
  sorry

/-- The retained length obeys the finite capacity and mass bound. -/
theorem space (t : Input) (A : Nat) :
    (t.sketch A).atoms.length ≤ spaceBound (max 2 A) t.data.length := by
  sorry

end SparkQuantileChallenge
