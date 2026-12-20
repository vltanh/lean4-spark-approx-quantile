import SparkQuantile.Accuracy

/-! An executable reference model. Bins are represented by a flat list,
newest key first at each level. Getting a bin takes a linear scan here.
The Scala implementation uses direct array indexing. -/
namespace SparkQuantile.RankMerge

structure Action where
  keep : List Nat
  up : List Nat
  loss : Nat
  deriving Repr

def push (B j x : Nat) (xs : List Nat) : Action :=
  if xs.head? = some x then ⟨xs.tail,[x],0⟩
  else if (x::xs).length = cap B j then
    let p := halve ((x::xs).mergeSort (· ≤ ·))
    ⟨[],p.1,p.2⟩
  else ⟨x::xs,[],0⟩

private theorem sorted (xs : List Nat) : (xs.mergeSort (· ≤ ·)).Pairwise (· ≤ ·) := by
  have t : ∀ a b c : Nat, decide (a ≤ b) = true → decide (b ≤ c) = true →
      decide (a ≤ c) = true := by simp; intros; omega
  have u : ∀ a b : Nat, (decide (a ≤ b) || decide (b ≤ a)) = true := by
    simp; intros; omega
  simpa only [decide_eq_true_eq] using List.sorted_mergeSort (le:=fun a b => decide (a ≤ b)) t u xs

theorem push_size (B j x : Nat) (xs : List Nat) :
    let p := push B j x xs
    p.keep.length + 2*p.up.length ≤ xs.length+1 ∧
    (xs.length < cap B j → p.keep.length < cap B j) := by
  unfold push
  split
  next h =>
    cases xs with
    | nil => simp at h
    | cons y ys => simp; omega
  next =>
    split
    next h =>
      have he : ((x::xs).mergeSort (· ≤ ·)).length % 2 = 0 := by
        rw [List.length_mergeSort,h,cap,Nat.mul_assoc,Nat.mul_mod_right]
      have f := (halve_ok _ (sorted _) he).sizes.1
      rw [List.length_mergeSort] at f
      simp only [List.length_cons,List.length_nil] at h f ⊢
      omega
    next h =>
      simp only [List.length_cons,List.length_nil] at h ⊢
      omega

theorem push_correct {B j x d : Nat} {raw xs rest}
    (h : Build B raw (layer j (x::xs) ++ rest) d) :
    let p := push B j x xs
    Build B raw (layer (j+1) p.up ++ (layer j p.keep ++ rest)) (d + p.loss * 2^j) := by
  unfold push
  split
  next he =>
    cases xs with
    | nil => simp at he
    | cons y ys =>
      simp only [List.head?_cons,Option.some.injEq] at he
      subst y
      change Build B raw (layer j [x,x] ++ (layer j ys ++ rest)) d at h
      simpa using h.carry
  next =>
    split
    next full =>
      have e := (List.mergeSort_perm (x::xs) (· ≤ ·)).symm
      have p := h.perm ((e.map (fun z => Atom.mk z j)).append_right rest)
      have hc := p.compact (sorted (x::xs)) (by rw [List.length_mergeSort,full])
      simpa [layer] using hc
    next => simpa [layer] using h

def load (j : Nat) := total (fun a => if a.level = j then 1 else 0)

def Stable (B : Nat) (as : List Atom) := ∀ j, load j as < cap B j

def extract (j : Nat) : List Atom → List Nat × List Atom
  | [] => ([],[])
  | a::as =>
    let p := extract j as
    if a.level = j then (a.key::p.1,p.2) else (p.1,a::p.2)

theorem extract_spec (j : Nat) (as : List Atom) :
    let p := extract j as
    as.Perm (layer j p.1 ++ p.2) ∧ load j p.2 = 0 := by
  induction as with
  | nil => exact ⟨.nil,rfl⟩
  | cons a as ih =>
    rw [extract]
    dsimp only
    split
    next h =>
      refine ⟨?_,ih.2⟩
      have pe := ih.1.cons a
      simpa only [layer,List.map_cons,List.cons_append,← h] using pe
    next h =>
      refine ⟨(ih.1.cons a).trans List.perm_middle.symm,?_⟩
      change (if a.level = j then 1 else 0) + load j (extract j as).2 = 0
      rw [if_neg h,ih.2]

theorem load_layer (i j : Nat) (xs : List Nat) (rest : List Atom) :
    load i (layer j xs ++ rest) = (if j=i then xs.length else 0) + load i rest := by
  induction xs with
  | nil => simp [layer]
  | cons x xs ih =>
    simp only [layer,List.map_cons,List.cons_append,load,total,List.length_cons] at ih ⊢
    rw [ih]; split <;> omega

end SparkQuantile.RankMerge
