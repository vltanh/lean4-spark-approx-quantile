module

public import SparkQuantile.RankMerge

@[expose] public section

namespace SparkQuantile.RankMerge

private theorem drop {B j s loss : Nat} {xs ys : List Nat}
    (b : Batch xs ys loss) (ok : xs.length = cap B j ∨ loss = 0)
    (a : (stage j).factor ∣ s) (c : (stage (j + 1)).factor ∣ s) :
    credit s (layer (j + 1) ys) + 2 * B * (loss * 2 ^ j) * s ≤ credit s (layer j xs) := by
  have step : (stage j).factor * (stage j).pay s =
      (stage j).factor * (stage (j + 1)).pay s + s := Stage.step a c
  have w : ys.length * 2 ^ (j + 1) = xs.length * 2 ^ j := by
    rw [b.sizes.1, Nat.pow_succ]; ac_rfl
  rw [layer_credit, layer_credit, w]
  rcases ok with full | rfl
  · rw [full, cap]
    have bound := Nat.mul_le_mul_right s (Nat.mul_le_mul_left (2 * B)
      (Nat.mul_le_mul_right (2 ^ j) b.sizes.2))
    have paid := congrArg (fun n => 2 * B * n * 2 ^ j) step
    grind
  · simp only [Nat.zero_mul, Nat.mul_zero, Nat.add_zero]
    apply Nat.mul_le_mul_left
    exact Nat.le_of_mul_le_mul_left (by rw [step]; omega) (stage j).pos

/-- A witness denominator need only cover the finitely many stages
in this trace. The actual algorithm stores neither s nor the potential. -/
theorem Build.potential {B d : Nat} {raw : List Nat} {as : List Atom} (h : Build B raw as d) :
    ∃ u : Nat, 0 < u ∧ ∀ s, u ∣ s →
      credit s as + 2 * B * d * s ≤ 4 * raw.length * s := by
  have ap (s a b) : credit s (a ++ b) = credit s a + credit s b := total_append _ _ _
  induction h with
  | empty => exact ⟨1, by decide, fun s _ => by simp [credit, total]⟩
  | single x =>
    refine ⟨2, by decide, ?_⟩
    intro s hs
    have h2 := Nat.mul_div_cancel' hs
    simp only [credit, total, Atom.weight, stage, Stage.pay, Stage.ticks, Stage.factor,
      List.length_cons, List.length_nil, Nat.pow_zero]
    omega
  | join _ _ ih jh =>
    obtain ⟨u, hu, pu⟩ := ih
    obtain ⟨v, hv, pv⟩ := jh
    refine ⟨u * v, Nat.mul_pos hu hv, ?_⟩
    intro s hs
    have h := pu s (Nat.dvd_trans (Nat.dvd_mul_right u v) hs)
    have k := pv s (Nat.dvd_trans (Nat.dvd_mul_left v u) hs)
    rw [ap, List.length_append]
    simp only [Nat.mul_add, Nat.add_mul]
    omega
  | perm _ e ih =>
    obtain ⟨u, hu, pu⟩ := ih
    refine ⟨u, hu, ?_⟩
    intro s hs
    have eq : credit s _ = credit s _ :=
      total_perm (fun a => a.weight * (stage a.level).pay s) e
    rw [← eq]
    exact pu s hs
  | @promote raw j xs ys rest d loss _ b ok ih =>
    obtain ⟨u, hu, pu⟩ := ih
    let p := stage j
    let q := stage (j + 1)
    refine ⟨u * (p.factor * q.factor), Nat.mul_pos hu (Nat.mul_pos p.pos q.pos), ?_⟩
    intro s hs
    have h := pu s (Nat.dvd_trans (Nat.dvd_mul_right _ _) hs)
    have h' : p.factor * q.factor ∣ s := Nat.dvd_trans (Nat.dvd_mul_left _ _) hs
    have payment := drop b ok (Nat.dvd_trans (Nat.dvd_mul_right _ _) h')
      (Nat.dvd_trans (Nat.dvd_mul_left _ _) h')
    rw [ap] at h
    rw [ap, Nat.mul_add (2 * B), Nat.add_mul]
    omega

theorem Build.budget {B d : Nat} {raw : List Nat} {as : List Atom} (h : Build B raw as d) :
    B * d ≤ 2 * raw.length := by
  obtain ⟨u, hu, pu⟩ := h.potential
  have bound := pu u (Nat.dvd_refl u)
  have a : 2 * B * d ≤ 4 * raw.length :=
    Nat.le_of_mul_le_mul_right (Nat.le_trans (Nat.le_add_left _ _) bound) hu
  rw [Nat.mul_assoc] at a
  omega

end SparkQuantile.RankMerge
