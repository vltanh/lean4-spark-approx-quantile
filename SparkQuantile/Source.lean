import SparkQuantile.Work

/-! Refinement of the three-key model. The merge below uses only comparisons
and two flags recording whether each cursor has advanced. No key values are
special-cased. On this family every mass divided by b is an integer. -/
namespace SparkQuantile.Spark

def emit (advanced : Bool) (n : Nat) (x : Entry) :=
  if advanced then add n x else x

def combine (p q : Nat) (left right : Bool) : List Entry → List Entry → List Entry
  | [], ys => ys
  | x::xs, [] => x::xs
  | x::xs, y::ys =>
    if x.key < y.key then
      emit right q x :: combine p q true right xs (y::ys)
    else
      emit left p y :: combine p q left true (x::xs) ys
termination_by xs ys => xs.length + ys.length

def compress (p : Nat) : List Entry → List Entry
  | [] => []
  | x::xs => x :: scan p xs []

def combineAndCompress (p q : Nat) (xs ys : List Entry) :=
  compress (p+q) (combine p q false false xs ys)

private theorem take_right (p q : Nat) (flag : Bool) (l r tail : List Entry)
    (hn : l ≠ []) (h : ∀ x ∈ r, ∀ y ∈ l, x.key ≤ y.key) :
    combine p q flag true l (r++tail) =
    r.map (emit flag p) ++ combine p q flag true l tail := by
  cases l with
  | nil => contradiction
  | cons a as =>
    induction r with
    | nil => rfl
    | cons b bs ih =>
      have := h b (by simp) a (by simp)
      rw [List.cons_append,combine,if_neg (by omega),ih (by
        intro x hx; exact h x (by simp [hx])),List.map_cons,List.cons_append]

private theorem take_left (p q : Nat) (l r tail : List Entry)
    (hn : r ≠ []) (h : ∀ x ∈ l, ∀ y ∈ r, x.key < y.key) :
    combine p q true true (l++tail) r =
    l.map (add q) ++ combine p q true true tail r := by
  cases r with
  | nil => contradiction
  | cons b bs =>
    induction l with
    | nil => rfl
    | cons a as ih =>
      have := h a (by simp) b (by simp)
      rw [List.cons_append,combine,if_pos this,ih (by
        intro x hx; exact h x (by simp [hx])),List.map_cons,List.cons_append]
      rfl

theorem High.spec {p : Nat} {xs : List Entry} (h : High p xs) :
    xs ≠ [] ∧ ∀ x ∈ xs, x.key = 2 := by
  cases h <;> simp_all

private theorem mids (m p : Nat) : ∀ x ∈ List.replicate m (mid p), x.key = 1 := by
  intro x hx
  have h := (List.mem_replicate.mp hx).2
  rw [h]; rfl

private theorem middle (p q : Nat) (l r u v : List Entry)
    (a : ∀ x ∈ l, x.key = 1) (b : ∀ x ∈ r, x.key = 1)
    (hu : High p u) (hv : High q v) :
    combine p q true true (l ++ u) (r ++ v) =
      (r.map (add p) ++ l.map (add q)) ++ (v.map (add p) ++ u) := by
  obtain ⟨nu,cu⟩ := hu.spec
  obtain ⟨nv,cv⟩ := hv.spec
  rw [take_right p q true (l++u) r v (by simp [nu]) (by
    intro x hx y hy
    rw [b x hx]
    rcases List.mem_append.mp hy with h|h
    · rw [a y h]; decide
    · rw [cu y h]; decide)]
  rw [take_left p q l v u nv (by
    intro x hx y hy; rw [a x hx, cv y hy]; decide)]
  have z := take_right p q true u v [] nu (by
    intro x hx y hy; rw [cu y hy, cv x hx]; decide)
  rw [List.append_nil] at z
  have fin : combine p q true true u [] = u := by cases u <;> rw [combine]
  rw [z,fin]
  simp only [List.append_assoc]
  rfl

def first : Entry := ⟨0,1,0⟩

private theorem zeros (p q : Nat) (a b l r : List Entry) (ha : Low a) (hb : Low b)
    (hr : r ≠ []) (pos : ∀ y ∈ r, 0 < y.key) :
    combine p q false false (first :: (a++l)) (first :: (b++r)) =
    first :: ((b ++ (first::a).map (add q)) ++ combine p q true true l r) := by
  rw [combine,if_neg (Nat.lt_irrefl _)]
  rw [take_right p q false _ b r (by simp) (by
    intro x hx y hy
    rw [hb x hx]; omega)]
  have step : combine p q false true (first::(a++l)) r =
      add q first :: combine p q true true (a++l) r := by
    cases r with
    | nil => contradiction
    | cons y ys =>
      rw [combine,if_pos (show first.key < y.key from pos y (by simp))]
      rfl
  rw [step,take_left p q a r l hr (by
    intro x hx y hy; rw [ha x hx]; exact pos y hy)]
  have mapId : emit false p = id := rfl
  rw [mapId,List.map_id,List.map_cons,List.append_assoc,List.cons_append]
  rfl

theorem combine_refines {m p q : Nat} {l r : List Entry}
    (hl : Layout m p l) (hr : Layout m q r) :
    combineAndCompress p q (first::l) (first::r) = first :: merge p q l r := by
  obtain ⟨a,u,ha,_,hu,rfl⟩ := hl
  obtain ⟨b,v,hb,_,hv,rfl⟩ := hr
  obtain ⟨e1,e2,e3⟩ := runs (m:=m*p) ha hu
  obtain ⟨f1,f2,f3⟩ := runs (m:=m*q) hb hv
  unfold combineAndCompress merge interleave
  rw [e1,e2,e3,f1,f2,f3,List.append_assoc,List.append_assoc b]
  rw [zeros p q _ _ _ _ ha hb (by simp [hv.spec.1]) (by
    intro y hy
    rcases List.mem_append.mp hy with h|h
    · rw [mids _ _ y h]; decide
    · rw [hv.spec.2 y h]; decide)]
  rw [middle p q _ _ _ _ (mids _ _) (mids _ _) hu hv,compress]
  simp only [List.append_assoc,first]


/-- Flush one already sorted buffer into an empty summary.
The index i counts the preceding observations. -/
def flush (b : Nat) : Nat → List Nat → List Entry
  | _, [] => []
  | i, x::xs =>
    ⟨x,1,if i=0 ∨ xs=[] then 0 else (i+1)/b⟩ :: flush b (i+1) xs

private def unitEntry (x : Nat) : Entry := ⟨x,1,0⟩

private theorem flush_small (b i : Nat) (xs : List Nat) (h : i + xs.length ≤ b) :
    flush b i xs = xs.map unitEntry := by
  induction xs generalizing i with
  | nil => rfl
  | cons x xs ih =>
    rw [List.length_cons] at h
    rw [flush,ih _ (by omega),List.map_cons]
    split
    · rfl
    next he =>
      have : 0 < xs.length := List.length_pos_iff.mpr (by simp_all)
      rw [Nat.div_eq_of_lt (by omega)]
      rfl

private theorem scan_one (xs : List Nat) :
    scan 1 (xs.map unitEntry) [] = xs.map unitEntry := by
  induction xs with
  | nil => rfl
  | cons x xs ih =>
    rw [List.map_cons]
    change place 1 (unitEntry x) (scan 1 _ []) = _
    rw [ih]
    cases xs with
    | nil => rfl
    | cons y ys =>
      rw [List.map_cons,place,if_neg (by simp [unitEntry])]

def data (m : Nat) : List Nat := 0 :: (List.replicate m 1 ++ [2])

def evaluate (m : Nat) : Tree → List Entry
  | .leaf => compress 1 (flush (m+2) 0 (data m))
  | .node l r => combineAndCompress l.leaves r.leaves (evaluate m l) (evaluate m r)

theorem refinement (m : Nat) (t : Tree) : evaluate m t = first::summary m t := by
  induction t with
  | leaf =>
    rw [evaluate,flush_small _ _ _ (by simp [data]),data,List.map_cons,compress,scan_one]
    rw [List.map_append,List.map_replicate]
    rfl
  | node l r hl hr =>
    rw [evaluate,hl,hr]
    exact combine_refines (layout m l) (layout m r)

theorem counterexample (m : Nat) (t : Tree) :
    run 1 (evaluate m t) = List.replicate (m*t.leaves) (mid t.leaves) ∧
    m*t.leaves + 2 ≤ (evaluate m t).length ∧ (evaluate m t).length ≤ (m+2)*t.leaves := by
  rw [refinement]
  exact ⟨(survival m t).1,(survival m t).2,size_le m t⟩

end SparkQuantile.Spark
