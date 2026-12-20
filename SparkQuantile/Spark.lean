import Std

/-!
An exact-arithmetic specialization of Spark's sorted merge and reverse sweep.
Every input partition is 0, followed by m copies of 1, followed by 2. Thus
b = m+2, ε = 1/(2b), and n/b at every node is its number of leaves.
Ties go to the right child. The protected first tuple (0,1,0) is implicit.
-/
namespace SparkQuantile

inductive Tree where
  | leaf
  | node (l r : Tree)
  deriving Repr

namespace Tree

def leaves : Tree → Nat
  | .leaf => 1
  | .node l r => l.leaves + r.leaves

theorem positive (t : Tree) : 0 < t.leaves := by
  induction t <;> simp_all [leaves] <;> omega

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

/-- Process a candidate to the left of the current survivor. Strict comparison. -/
def place (p : Nat) (x : Entry) : List Entry → List Entry
  | [] => [x]
  | y :: ys =>
    if x.g + y.g + y.delta < p then { y with g := x.g + y.g } :: ys
    else x :: y :: ys

def scan (p : Nat) (xs acc : List Entry) := xs.foldr (place p) acc

def run (k : Nat) (xs : List Entry) := xs.filter (fun x => x.key == k)

def mid (p : Nat) : Entry := ⟨1, 1, p-1⟩

/-- l and r exclude their first zero. The right child's first zero becomes
the protected minimum. The left child's first zero is restored and incremented.
For each key, all right occurrences precede all left occurrences. Therefore
exactly the left zeros, both middle runs and right twos are bracketed. -/
def interleave (p q : Nat) (l r : List Entry) : List Entry :=
  (run 0 r ++ (⟨0,1,0⟩ :: run 0 l).map (add q)) ++
  ((run 1 r).map (add p) ++ (run 1 l).map (add q)) ++
  ((run 2 r).map (add p) ++ run 2 l)

def merge (p q : Nat) (l r : List Entry) :=
  scan (p+q) (interleave p q l r) []

/-- After local insertion all deltas are zero. Only the last insertion
reaches b and it is a maximum. At threshold 1 no absorption is possible. -/
def summary (m : Nat) : Tree → List Entry
  | .leaf => List.replicate m (mid 1) ++ [⟨2,1,0⟩]
  | .node l r => merge l.leaves r.leaves (summary m l) (summary m r)

def size (m : Nat) (t : Tree) := (summary m t).length + 1

/-- A high run of a nonleaf has a blocking first tuple and a final survivor. -/
inductive High : Nat → List Entry → Prop
  | one : High 1 [⟨2,1,0⟩]
  | many (a d : Nat) (h : a ≤ d) : High (a+2) [⟨2,1,d⟩, ⟨2,a+1,0⟩]

def Low (xs : List Entry) := ∀ x ∈ xs, x.key = 0

def Layout (m p : Nat) (xs : List Entry) :=
  ∃ a z, Low a ∧ (∀ x ∈ a, 0 < x.g) ∧ High p z ∧ xs = a ++ List.replicate (m*p) (mid p) ++ z

theorem High.of_bounds (n d w : Nat) (h₁ : n ≥ 2) (h₂ : n = w + 1)
    (h₃ : n ≤ d + 2) : High n [⟨2,1,d⟩, ⟨2,w,0⟩] := by
  obtain ⟨a, rfl⟩ : ∃ a, n = a + 2 := ⟨n - 2, by omega⟩
  rw [show w = a+1 by omega]
  exact High.many a d (by omega)

theorem high_merge {p q : Nat} {l r : List Entry} (hl : High p l) (hr : High q r) :
    High (p+q) (scan (p+q) (r.map (add p) ++ l) []) := by
  cases hl <;> cases hr <;>
    simp (disch := omega) [scan, add, place, if_pos, if_neg]
  all_goals apply High.of_bounds <;> omega

def Blocked (p : Nat) (xs : List Entry) :=
  ∃ x rest, xs = x :: rest ∧ p ≤ 1 + x.g + x.delta

theorem High.blocked {p : Nat} {z : List Entry} (hz : High p z) : Blocked p z := by
  cases hz <;> simp [Blocked] <;> omega

theorem scan_mid {p : Nat} {z : List Entry} (hz : Blocked p z) (n : Nat) :
    scan p (List.replicate n (mid p)) z = List.replicate n (mid p) ++ z ∧
    Blocked p (List.replicate n (mid p) ++ z) := by
  induction n with
  | zero => simpa [scan] using hz
  | succ n ih =>
    rw [List.replicate_succ, List.cons_append]
    change place p (mid p) (scan p _ _) = _ ∧ _
    rw [ih.1]
    obtain ⟨x, tail, he, hb⟩ := ih.2
    rw [he]
    simp [place, mid, Blocked, Nat.not_lt.mpr hb]
    omega

theorem scan_low {a z : List Entry} {p : Nat} (ha : Low a)
    (hp : ∀ x ∈ a, 0 < x.g) (hz : Blocked p z) :
    ∃ out, Low out ∧ (∀ x ∈ out, 0 < x.g) ∧ scan p a z = out ++ z := by
  induction a with
  | nil => exact ⟨[], by simp [Low], by simp, rfl⟩
  | cons x xs ih =>
    have hx := ha x (by simp)
    have gx := hp x (by simp)
    obtain ⟨out,ho,hg,e⟩ := ih (fun t ht => ha t (by simp [ht]))
      (fun t ht => hp t (by simp [ht]))
    change ∃ _, _ ∧ _ ∧ place p x (scan p xs z) = _
    rw [e]
    cases out with
    | nil =>
      obtain ⟨y,ys,rfl,hb⟩ := hz
      exact ⟨[x], by simp [Low,hx], by simp [gx], by simp [place,show ¬ x.g+y.g+y.delta < p by omega]⟩
    | cons y ys =>
      simp only [Low, List.forall_mem_cons] at ho hg
      rw [List.cons_append, place]
      split
      · exact ⟨{ y with g := x.g+y.g } :: ys, by simp [Low,ho.1]; exact ho.2,
          by simp only [List.forall_mem_cons]; exact ⟨by omega, hg.2⟩, rfl⟩
      · exact ⟨x :: y :: ys, by simp [Low,ho.1,hx]; exact ho.2,
          by simp only [List.forall_mem_cons]; exact ⟨gx,hg⟩, rfl⟩


theorem runs {m p : Nat} {a z : List Entry} (ha : Low a) (hz : High p z) :
    let l := a ++ List.replicate m (mid p) ++ z
    run 0 l = a ∧ run 1 l = List.replicate m (mid p) ∧ run 2 l = z := by
  have la : run 0 a = a ∧ run 1 a = [] ∧ run 2 a = [] := by
    induction a with
    | nil => simp [run]
    | cons x xs ih =>
      have h := ha x (by simp)
      specialize ih (fun t ht => ha t (by simp [ht]))
      simp_all [run]
  have lm : run 0 (List.replicate m (mid p)) = [] ∧
      run 1 (List.replicate m (mid p)) = List.replicate m (mid p) ∧
      run 2 (List.replicate m (mid p)) = [] := by
    induction m with
    | zero => simp [run]
    | succ m ih =>
      rw [List.replicate_succ]
      simp [run,mid] at ih ⊢
  unfold run at *
  cases hz <;> simp [la.1, la.2.1, la.2.2, lm.1, lm.2.1, lm.2.2]

private theorem replicate_add {α : Type} (a b : Nat) (x : α) :
    List.replicate (a+b) x = List.replicate a x ++ List.replicate b x := by
  induction a with
  | zero => simp
  | succ a ih => rw [Nat.succ_add, List.replicate_succ, ih, List.replicate_succ, List.cons_append]

theorem layout_merge {m p q : Nat} {l r : List Entry}
    (hp : 0 < p) (hq : 0 < q) (hl : Layout m p l) (hr : Layout m q r) :
    Layout m (p+q) (merge p q l r) := by
  obtain ⟨a,u,ha,ga,hu,rfl⟩ := hl
  obtain ⟨b,v,hb,gb,hv,rfl⟩ := hr
  obtain ⟨e1,e2,e3⟩ := runs (m:=m*p) ha hu
  obtain ⟨f1,f2,f3⟩ := runs (m:=m*q) hb hv
  unfold merge interleave
  rw [e1,e2,e3,f1,f2,f3,List.map_replicate,List.map_replicate]
  have h₁ : add p (mid q) = mid (p+q) := by simp [add,mid]; omega
  have h₂ : add q (mid p) = mid (p+q) := by simp [add,mid]; omega
  rw [h₁, h₂, ← replicate_add, Nat.add_comm (m*q), ← Nat.mul_add]
  let lows := b ++ (⟨0,1,0⟩ :: a).map (add q)
  have lo : Low lows := by
    simp only [Low,lows,List.forall_mem_append,List.forall_mem_map,List.forall_mem_cons]
    exact ⟨hb,rfl,ha⟩
  have gl : ∀ x ∈ lows, 0 < x.g := by
    simp only [lows,List.forall_mem_append,List.forall_mem_map,List.forall_mem_cons]
    exact ⟨gb,Nat.zero_lt_succ 0,ga⟩
  have hi := high_merge hu hv
  obtain ⟨hm,bar⟩ := scan_mid hi.blocked (m*(p+q))
  obtain ⟨out,low,pos,eq⟩ := scan_low lo gl bar
  refine ⟨out,_,low,pos,hi,?_⟩
  unfold scan at *
  rw [List.foldr_append, List.foldr_append, hm, eq, List.append_assoc]

theorem layout (m : Nat) (t : Tree) : Layout m t.leaves (summary m t) := by
  induction t with
  | leaf => exact ⟨[],_, by simp [Low], by simp, High.one, by simp [summary,Tree.leaves]⟩
  | node l r hl hr => exact layout_merge l.positive r.positive hl hr

/-- The complete middle run survives, with g = 1 and Δ = p-1 on every tuple. -/
theorem survival (m : Nat) (t : Tree) :
    run 1 (summary m t) = List.replicate (m*t.leaves) (mid t.leaves) ∧
    m*t.leaves + 2 ≤ size m t := by
  obtain ⟨a,z,ha,_,hz,e⟩ := layout m t
  unfold size
  rw [e]
  refine ⟨(runs ha hz).2.1, ?_⟩
  have hz' : 1 ≤ z.length := by obtain ⟨x,xs,rfl,_⟩ := hz.blocked; simp
  simp only [List.length_append,List.length_replicate]
  omega

end Spark
end SparkQuantile
