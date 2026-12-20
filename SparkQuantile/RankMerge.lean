module

public import SparkQuantile.Schedule
public import SparkQuantile.Batch

@[expose] public section

namespace SparkQuantile.RankMerge

def credit (s : Nat) := total (fun a => a.weight * (stage a.level).pay s)

@[simp] theorem total_append (f : Atom → Nat) (as bs : List Atom) :
    total f (as ++ bs) = total f as + total f bs := by
  induction as <;> simp_all [total, Nat.add_assoc]

theorem total_perm (f : Atom → Nat) {as bs : List Atom} (h : as.Perm bs) :
    total f as = total f bs := by
  induction h with
  | nil => rfl
  | cons _ _ ih => simp [total, ih]
  | swap => simp only [total]; omega
  | trans _ _ ih jh => exact ih.trans jh

theorem layer_mass (j : Nat) (xs : List Nat) : mass (layer j xs) = xs.length * 2 ^ j := by
  induction xs <;> simp_all [mass, layer, total, Atom.weight, Nat.succ_mul, Nat.add_comm]

theorem layer_rank (j : Nat) (t : Nat → Bool) (xs : List Nat) :
    rank t (layer j xs) = count t xs * 2 ^ j := by
  induction xs with
  | nil => simp [rank, layer, total, count]
  | cons x xs ih =>
    cases ht : t x <;> simp_all [rank, layer, total, Atom.weight, count, Nat.add_mul]

theorem layer_credit (j s : Nat) (xs : List Nat) :
    credit s (layer j xs) = xs.length * 2 ^ j * (stage j).pay s := by
  induction xs <;> simp_all [credit, layer, total, Atom.weight, Nat.succ_mul, Nat.add_mul, Nat.add_comm]

namespace Build
variable {B d : Nat} {raw : List Nat} {as : List Atom}

theorem carry {j x rest} (h : Build B raw (layer j [x, x] ++ rest) d) :
    Build B raw (layer (j + 1) [x] ++ rest) d := by
  have b : Batch [x, x] [x] 0 := by
    simpa using Batch.pair (Nat.le_refl x) (by simp) Batch.nil
  simpa using h.promote b (.inr rfl)

theorem compact {j xs rest} (h : Build B raw (layer j xs ++ rest) d)
    (hs : xs.Pairwise (· ≤ ·)) (hc : xs.length = cap B j) :
    Build B raw (layer (j + 1) (halve xs).1 ++ rest) (d + (halve xs).2 * 2 ^ j) := by
  apply h.promote (halve_ok xs hs _) (.inl hc)
  rw [hc, cap, Nat.mul_assoc, Nat.mul_mod_right]

theorem mass_eq (h : Build B raw as d) : mass as = raw.length := by
  induction h with
  | empty | single => rfl
  | join _ _ ih jh => simp only [mass, total_append, List.length_append] at *; omega
  | perm _ e ih => exact (total_perm _ e).symm.trans ih
  | @promote raw j xs ys rest d loss _ b _ ih =>
    have ap (a b) : mass (a ++ b) = mass a + mass b := total_append _ _ _
    rw [ap, layer_mass, b.sizes.1] at ih
    rw [ap, layer_mass, Nat.pow_succ]
    rw [← ih]; ac_rfl

theorem support (h : Build B raw as d) : ∀ a ∈ as, a.key ∈ raw := by
  induction h with
  | empty => simp
  | single x => simp
  | join _ _ ih jh =>
    intro a ha
    exact List.mem_append.mpr ((List.mem_append.mp ha).imp (ih a) (jh a))
  | perm _ e ih => exact fun a ha => ih a (e.mem_iff.mpr ha)
  | @promote raw j xs ys rest d loss _ b _ ih =>
    intro a ha
    rcases List.mem_append.mp ha with ha|ha
    · obtain ⟨z, hz, rfl⟩ := List.mem_map.mp ha
      exact ih ⟨z, j⟩ (List.mem_append.mpr (.inl (List.mem_map.mpr ⟨z, b.subset z hz, rfl⟩)))
    · exact ih a (List.mem_append.mpr (.inr ha))

theorem certificate (h : Build B raw as d) {t : Nat → Bool} (ht : Cut t) :
    rank t as ≤ count t raw ∧ count t raw ≤ rank t as + d := by
  have ap (a b) : rank t (a ++ b) = rank t a + rank t b := total_append _ _ _
  induction h with
  | empty => exact ⟨.refl, .refl⟩
  | single x => simp [rank, total, count, Atom.weight]
  | join _ _ ih jh => rw [ap, count_append]; omega
  | perm _ e ih =>
    have eq : rank t _ = rank t _ := total_perm (fun a => if t a.key then a.weight else 0) e
    rwa [← eq]
  | @promote raw j xs ys rest d loss _ b _ ih =>
    obtain ⟨a, c⟩ := b.discrepancy ht
    have a' := Nat.mul_le_mul_right (2 ^ j) a
    have c' := Nat.mul_le_mul_right (2 ^ j) c
    rw [ap, layer_rank] at ih
    rw [ap, layer_rank, Nat.pow_succ]
    grind

end Build
end SparkQuantile.RankMerge
