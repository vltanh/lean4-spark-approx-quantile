module

public import SparkQuantile

public section

open SparkQuantile

namespace SparkQuantileChallenge

open Spark

theorem refinement (m : Nat) (t : Tree) : evaluate m t = first :: summary m t := by
  exact Spark.refinement m t

theorem counterexample (m : Nat) (t : Tree) :
    run 1 (evaluate m t) = List.replicate (m * t.leaves) (mid t.leaves) ∧
    m * t.leaves + 2 ≤ (evaluate m t).length ∧ (evaluate m t).length ≤ (m + 2) * t.leaves := by
  exact Spark.counterexample m t

theorem tree_cost (m : Nat) (t : Tree) :
    m * t.path ≤ reads m t ∧ reads m t ≤ (m + 2) * t.path := by
  exact Spark.tree_cost m t

theorem driver_cost (m : Nat) {g : Nat → Tree} {k : Nat}
    (h : ∀ i, (g i).leaves = k) (n : Nat) :
    m * k * (n * (n + 3)) ≤ 2 * driver m g n ∧
    2 * driver m g n ≤ (m + 2) * k * (n * (n + 3)) := by
  exact Spark.driver_cost m h n

theorem sequential (m n : Nat) :
    m * (n * (n + 3)) ≤ 2 * driver m singles n ∧
    2 * driver m singles n ≤ (m + 2) * (n * (n + 3)) := by
  exact Spark.sequential m n

theorem depth_two (m n : Nat) (g : Nat → Tree) (h : ∀ i, (g i).leaves = n + 1) :
    (m * (n + 1) * (n * (n + 3)) ≤ 2 * driver m g n ∧
    2 * driver m g n ≤ (m + 2) * (n + 1) * (n * (n + 3))) ∧
    m * ((n + 1) * (n + 1)) + 2 ≤ size m (fold g n) ∧
    size m (fold g n) ≤ (m + 2) * ((n + 1) * (n + 1)) := by
  exact Spark.depth_two m n g h

theorem no_log_bound (C K : Nat) :
    ∃ k, K ≤ k ∧ 3 ≤ k ∧ ∀ m, 2 ≤ m →
      let P := k * k
      let c := C * ((P).log2 + 1)
      c * (m + 2) * P < driver m singles (P - 1) ∧
      ∀ g : Nat → Tree, (∀ i, (g i).leaves = k) →
        c * (m + 2) * k < driver m g (k - 1) ∧
        c * (m + 2) * k < size m (fold g (k - 1)) := by
  exact Spark.no_log_bound C K

end SparkQuantileChallenge

namespace SparkQuantileChallenge

open RankMerge

theorem front_capacity (B j : Nat) (hj : j < 6) : cap B j = 4 * B := by
  exact RankMerge.front_capacity B j hj

theorem band_capacity (B j r : Nat) (lo : 2 + width r ≤ j) (hi : j < 2 + 2 * width r) :
    cap B j = 2 * B * width r * (r + 1) * (r + 2) := by
  exact RankMerge.band_capacity B j r lo hi

theorem mass_eq {B d : Nat} {raw : List Nat} {as : List Atom}
    (h : Build B raw as d) : mass as = raw.length := by
  exact RankMerge.Build.mass_eq h

theorem support {B d : Nat} {raw : List Nat} {as : List Atom}
    (h : Build B raw as d) : ∀ a ∈ as, a.key ∈ raw := by
  exact RankMerge.Build.support h

theorem certificate {B d : Nat} {raw : List Nat} {as : List Atom}
    (h : Build B raw as d) {t : Nat → Bool} (ht : Cut t) :
    rank t as ≤ count t raw ∧ count t raw ≤ rank t as + d := by
  exact RankMerge.Build.certificate h ht

theorem budget {B d : Nat} {raw : List Nat} {as : List Atom} (h : Build B raw as d) :
    B * d ≤ 2 * raw.length := by
  exact RankMerge.Build.budget h

theorem lookup_ok {B d : Nat} {raw : List Nat} {as : List Atom} (h : Build B raw as d)
    {k : Nat} (hk : 0 < k) (hn : k ≤ raw.length) :
    lookup as k ∈ raw ∧ ∃ r, occurs raw (lookup as k) r ∧ k ≤ r ∧ r ≤ k + d := by
  exact RankMerge.Build.lookup_ok h hk hn

theorem run_correct {B : Nat} {raw : List Nat} (s : State)
    (h : Build B raw (s.todo ++ s.acc) s.charge) (st : Stable B s.acc) :
    let r := run B s
    Build B raw r.acc r.charge ∧ Stable B r.acc ∧ r.todo = [] := by
  exact RankMerge.run_correct s h st

theorem valid (t : Input) (A : Nat) : Valid A t.data (t.sketch A) := by
  exact RankMerge.Input.valid t A

theorem accuracy (t : Input) {A : Nat} (hA : 0 < A)
    (a q : Nat) (hq : 0 < q) (ha : a ≤ q) :
    let v := (t.sketch A).answer a q
    v ∈ t.data ∧ ∃ r, occurs t.data v r ∧ Accept A t.data.length a q r := by
  exact RankMerge.Input.accuracy t hA a q hq ha

theorem space (t : Input) (A : Nat) :
    (t.sketch A).atoms.length ≤ spaceBound (max 2 A) t.data.length := by
  exact RankMerge.Input.space t A

end SparkQuantileChallenge
