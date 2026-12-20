module

public import SparkQuantile.Defs

@[expose] public section

namespace SparkQuantile.RankMerge

theorem count_append (t : Nat → Bool) (xs ys : List Nat) :
    count t (xs ++ ys) = count t xs + count t ys := by
  induction xs <;> simp_all [count, Nat.add_assoc]

theorem count_zero {t : Nat → Bool} {xs : List Nat} (h : ∀ x ∈ xs, t x = false) :
    count t xs = 0 := by
  induction xs with
  | nil => rfl
  | cons x xs ih =>
    rw [count, h x (by simp), ih (fun y hy => h y (by simp [hy]))]
    rfl

theorem halve_ok (xs : List Nat) (hs : xs.Pairwise (· ≤ ·)) (he : xs.length % 2 = 0) :
    Batch xs (halve xs).1 (halve xs).2 := by
  match xs with
  | [] => exact .nil
  | [_] => simp at he
  | x :: y :: xs =>
    rw [List.pairwise_cons, List.pairwise_cons] at hs
    have := halve_ok xs hs.2.2 (by simp only [List.length_cons] at he; omega)
    exact .pair (hs.1 y (by simp)) hs.2.1 this

namespace Batch
variable {xs ys : List Nat} {d : Nat}

theorem sizes (h : Batch xs ys d) : xs.length = 2 * ys.length ∧ d ≤ 1 := by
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
    2 * count t ys ≤ count t xs ∧ count t xs ≤ 2 * count t ys + d := by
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
      by_cases he : x = y
      · subst x; simp [hy]; omega
      · rw [ite_eq_right he]; simp; split <;> omega

end Batch
end SparkQuantile.RankMerge
