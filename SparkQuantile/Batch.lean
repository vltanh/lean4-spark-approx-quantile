import Std

namespace SparkQuantile.RankMerge

/-- A downward-closed Boolean predicate, including strict and inclusive prefixes. -/
def Cut (t : Nat → Bool) := ∀ x y, x ≤ y → t y = true → t x = true

def count (t : Nat → Bool) : List Nat → Nat
  | [] => 0
  | x::xs => (if t x then 1 else 0) + count t xs

theorem count_append (t : Nat → Bool) (xs ys : List Nat) :
    count t (xs++ys) = count t xs + count t ys := by
  induction xs <;> simp_all [count, Nat.add_assoc]

theorem count_zero {t : Nat → Bool} {xs : List Nat} (h : ∀ x ∈ xs, t x = false) :
    count t xs = 0 := by
  induction xs with
  | nil => rfl
  | cons x xs ih =>
    rw [count,h x (by simp), ih (fun y hy => h y (by simp [hy]))]
    rfl

/-- Keep each upper partner. Charge once if any pair is unequal. -/
inductive Batch : List Nat → List Nat → Nat → Prop
  | nil : Batch [] [] 0
  | pair {x y : Nat} {xs ys : List Nat} {d : Nat}
    (h : x ≤ y) (ordered : ∀ z ∈ xs, y ≤ z) (tail : Batch xs ys d) :
    Batch (x::y::xs) (y::ys) (if x=y then d else 1)

def halve : List Nat → List Nat × Nat
  | x::y::xs =>
    let r := halve xs
    (y::r.1, if x=y then r.2 else 1)
  | _ => ([],0)

theorem halve_ok (xs : List Nat) (hs : xs.Pairwise (· ≤ ·)) (he : xs.length % 2 = 0) :
    Batch xs (halve xs).1 (halve xs).2 := by
  match xs with
  | [] => exact .nil
  | [_] => simp at he
  | x::y::xs =>
    rw [List.pairwise_cons,List.pairwise_cons] at hs
    have := halve_ok xs hs.2.2 (by simp only [List.length_cons] at he; omega)
    exact .pair (hs.1 y (by simp)) hs.2.1 this

namespace Batch
variable {xs ys : List Nat} {d : Nat}

theorem sizes (h : Batch xs ys d) : xs.length = 2*ys.length ∧ d ≤ 1 := by
  induction h with
  | nil => simp
  | pair _ _ _ ih => simp only [List.length_cons]; split <;> omega

theorem subset (h : Batch xs ys d) : ∀ z ∈ ys, z ∈ xs := by
  induction h with
  | nil => simp
  | pair _ _ _ ih =>
    intro z hz
    simp only [List.mem_cons] at hz ⊢
    exact .inr (hz.imp_right (ih z))

/-- The same charge bounds every cut simultaneously, regardless of batch size. -/
theorem discrepancy {t : Nat → Bool} (h : Batch xs ys d) (ht : Cut t) :
    2*count t ys ≤ count t xs ∧ count t xs ≤ 2*count t ys + d := by
  induction h with
  | nil => simp [count]
  | @pair x y xs ys d hxy ho tail ih =>
    simp only [count]
    cases hy : t y with
    | true =>
      rw [ht x y hxy hy]
      have := tail.sizes.2
      simp only [↓reduceIte]; split <;> omega
    | false =>
      have hc : count t xs = 0 := count_zero (by
        intro z hz
        cases hc : t z with
        | false => rfl
        | true => exact absurd (ht y z (ho z hz) hc) (by simp [hy]))
      by_cases he : x=y
      · subst x; simp [hy]; omega
      · rw [if_neg he]; simp; split <;> omega

end Batch
end SparkQuantile.RankMerge
