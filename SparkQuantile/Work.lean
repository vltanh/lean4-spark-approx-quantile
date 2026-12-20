import SparkQuantile.Spark

namespace SparkQuantile.Spark

private theorem scan_bound (p : Nat) (l acc : List Entry) :
    (scan p l acc).length ≤ l.length + acc.length := by
  induction l with
  | nil => simp [scan]
  | cons x xs ih =>
    change (place p x (scan p xs acc)).length ≤ _
    have step (a : List Entry) : (place p x a).length ≤ a.length + 1 := by
      cases a with
      | nil => simp [place]
      | cons y ys => simp only [place]; split <;> simp
    have := step (scan p xs acc)
    simp only [List.length_cons]
    omega

private theorem partition (m : Nat) (t : Tree) :
    let l := summary m t
    (run 0 l).length + (run 1 l).length + (run 2 l).length = l.length := by
  obtain ⟨a,z,ha,_,hz,e⟩ := layout m t
  obtain ⟨u,v,w⟩ := runs (m:=m*t.leaves) ha hz
  simp only [e,u,v,w,List.length_append]

theorem size_le (m : Nat) (t : Tree) : size m t ≤ (m+2)*t.leaves := by
  induction t with
  | leaf => simp [size, summary, Tree.leaves]
  | node l r hl hr =>
    have i := scan_bound (l.leaves+r.leaves)
      (interleave l.leaves r.leaves (summary m l) (summary m r)) []
    have pl := partition m l
    have pr := partition m r
    simp only [size, Tree.leaves, summary, merge, Nat.mul_add] at hl hr ⊢
    simp only [interleave, List.length_append, List.length_map, List.length_cons,
      List.length_nil] at i ⊢
    omega

/-- Total number of input tuples read by nonempty binary merges. -/
def reads (m : Nat) : Tree → Nat
  | .leaf => 0
  | .node l r => reads m l + reads m r + (size m l + size m r)

theorem tree_cost (m : Nat) (t : Tree) :
    m*t.path ≤ reads m t ∧ reads m t ≤ (m+2)*t.path := by
  induction t with
  | leaf => simp [Tree.path,reads]
  | node l r hl hr =>
    have := (survival m l).2
    have := (survival m r).2
    have := size_le m l
    have := size_le m r
    simp only [Tree.path,reads,Nat.mul_add]
    omega

/-- n counts merges, so the driver receives n+1 groups. -/
def fold (g : Nat → Tree) : Nat → Tree
  | 0 => g 0
  | n+1 => .node (fold g n) (g (n+1))

/-- Only the work after the group summaries have arrived. -/
def driver (m : Nat) (g : Nat → Tree) : Nat → Nat
  | 0 => 0
  | n+1 => driver m g n + (size m (fold g n) + size m (g (n+1)))

theorem fold_leaves {g : Nat → Tree} {k : Nat} (h : ∀ i, (g i).leaves = k) (n : Nat) :
    (fold g n).leaves = k*(n+1) := by
  induction n with
  | zero => simp [fold,h]
  | succ n ih =>
    rw [fold,Tree.leaves,ih,h,Nat.mul_succ k (n+1)]

/-- The exact sum of subtree masses is k*n*(n+3)/2.
Group shapes and the order of the groups are unrestricted. -/
theorem driver_cost (m : Nat) {g : Nat → Tree} {k : Nat}
    (h : ∀ i, (g i).leaves = k) (n : Nat) :
    m*k*(n*(n+3)) ≤ 2*driver m g n ∧
    2*driver m g n ≤ (m+2)*k*(n*(n+3)) := by
  induction n with
  | zero => simp [driver]
  | succ n ih =>
    have a := (survival m (fold g n)).2
    have b := (survival m (g (n+1))).2
    have c := size_le m (fold g n)
    have d := size_le m (g (n+1))
    rw [fold_leaves h] at a c
    rw [h] at b d
    rw [driver]
    grind

def singles (_ : Nat) : Tree := .leaf

/-- P = n+1 partitions. -/
theorem sequential (m n : Nat) :
    m*(n*(n+3)) ≤ 2*driver m singles n ∧
    2*driver m singles n ≤ (m+2)*(n*(n+3)) := by
  simpa using driver_cost m (g:=singles) (k:=1) (fun _ => rfl) n

/-- P = (n+1)^2 partitions. Both the final memory lower bound and
the time bounds concern the driver alone. -/
theorem depth_two (m n : Nat) (g : Nat → Tree) (h : ∀ i, (g i).leaves = n+1) :
    (m*(n+1)*(n*(n+3)) ≤ 2*driver m g n ∧
    2*driver m g n ≤ (m+2)*(n+1)*(n*(n+3))) ∧
    m*((n+1)*(n+1)) + 2 ≤ size m (fold g n) ∧
    size m (fold g n) ≤ (m+2)*((n+1)*(n+1)) := by
  refine ⟨driver_cost m h n, ?_⟩
  rw [← fold_leaves h n]
  exact ⟨(survival m _).2,size_le m _⟩



private theorem sq_pow (d : Nat) : (d+4)*(d+4) ≤ 2^(d+4) := by
  induction d with
  | zero => decide
  | succ n ih =>
    rw [Nat.succ_add, Nat.pow_succ]
    have := Nat.zero_le (n*n)
    grind

private theorem big_side (C K : Nat) :
    ∃ k, K ≤ k ∧ 3 ≤ k ∧ C*((k*k).log2+1) < k := by
  let d := 4*C + K
  refine ⟨2^(d+4), ?_⟩
  rw [← Nat.pow_add, Nat.log2_two_pow]
  have := sq_pow d
  unfold d at *
  have := Nat.zero_le (K*K)
  have := Nat.zero_le (C*C)
  have := Nat.zero_le (C*K)
  grind

private theorem beats {x s c n : Nat} (hx : 0 < x) (hn : 0 < n)
    (h : c < n+1) (hwork : x*(n*(n+3)) ≤ 2*s) : c*x < 2*s := by
  have h' : c < n*(n+3) := by
    rw [Nat.mul_add]; omega
  exact Nat.lt_of_lt_of_le (Nat.mul_lt_mul_of_pos_right h' hx) (by
    rw [Nat.mul_comm (n*(n+3))]; exact hwork)

/-- For every putative constant C and lower cutoff K there is a square P=k²,
k ≥ K, beating even log₂(P)+1 in all three driver bounds at once.
The conclusion is uniform in b=m+2 ≥ 4, including b=P. -/
theorem no_log_bound (C K : Nat) :
    ∃ k, K ≤ k ∧ 3 ≤ k ∧ ∀ m, 2 ≤ m →
      let P := k*k
      let c := C * ((P).log2 + 1)
      c * (m+2) * P < driver m singles (P-1) ∧
      ∀ g : Nat → Tree, (∀ i, (g i).leaves = k) →
        c * (m+2) * k < driver m g (k-1) ∧
        c * (m+2) * k < size m (fold g (k-1)) := by
  obtain ⟨k,hK,hk,hc⟩ := big_side (4*C) K
  refine ⟨k,hK,hk,?_⟩
  intro m hm
  let P := k*k
  let c := C*(P.log2+1)
  have hc' : 4*c < k := by unfold c P; rwa [← Nat.mul_assoc]
  have hP : k ≤ P := Nat.le_mul_of_pos_left k (by omega)
  have hmp : 0 < m*k := Nat.mul_pos (by omega) (by omega)
  have h₁ := Nat.mul_le_mul_left c (show m+2 ≤ 2*m by omega)
  have h₂ := Nat.mul_le_mul_right k h₁
  change c*(m+2)*P < _ ∧ _
  constructor
  · have hsq' := Nat.mul_le_mul_right P h₁
    have hsqmul := Nat.mul_le_mul_right P (show 4*c ≤ P-1 by omega)
    have hstrict : 4*c*P < (P-1)*(P-1+3) := by
      have hP1 : P-1+3 = P+2 := by omega
      rw [hP1,Nat.mul_add (P-1)]; omega
    have bs := Nat.lt_of_lt_of_le (Nat.mul_lt_mul_of_pos_left hstrict (show 0 < m by omega))
      (sequential m (P-1)).1
    grind
  · intro g hg
    have ht : ∀ i, (g i).leaves = k-1+1 := by intro i; rw [hg]; omega
    have hw := (driver_cost m ht (k-1)).1
    rw [show k-1+1=k by omega] at hw
    have bs := beats hmp (by omega) (c:=4*c) (by omega) hw
    have hs := (survival m (fold g (k-1))).2
    rw [fold_leaves hg, show k-1+1=k by omega] at hs
    have hlt := Nat.mul_lt_mul_of_pos_right hc' hmp
    grind

end SparkQuantile.Spark
