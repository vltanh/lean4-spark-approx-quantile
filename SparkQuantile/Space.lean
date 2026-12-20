import SparkQuantile.Run

namespace SparkQuantile.RankMerge

def levelBound (B H : Nat) := 2*B*H*(H.log2+2)*(H.log2+2)

theorem cap_le (B j H : Nat) (hj : j < H) : cap B j ≤ levelBound B H := by
  unfold levelBound
  by_cases hf : j < 6
  · rw [front_capacity _ _ hf]
    have a := Nat.mul_le_mul_left (2*B) (show 1 ≤ H by omega)
    have b := Nat.mul_le_mul a (show 2 ≤ H.log2+2 by omega)
    exact Nat.le_trans (show 4*B ≤ 2*B*1*2 by omega)
      (Nat.le_trans b (Nat.le_mul_of_pos_right _ (by omega)))
  · let r := (j-2).log2-2
    have hl : 2 ≤ (j-2).log2 := (Nat.le_log2 (by omega)).mpr (by simp; omega)
    have e : width r = 2^(j-2).log2 := by
      rw [width,show (4 : Nat) = 2^2 by decide,← Nat.pow_add,show 2+r = (j-2).log2 by
        unfold r; omega]
    have lo : 2+width r ≤ j := by
      rw [e]; have := Nat.log2_self_le (n:=j-2) (by omega); omega
    have hi : j < 2+2*width r := by
      have := Nat.lt_log2_self (n:=j-2)
      rw [Nat.pow_succ] at this
      rw [e]; omega
    have hr : r ≤ H.log2 := (Nat.le_log2 (by omega)).mpr (by unfold width at lo; omega)
    rw [band_capacity _ _ _ lo hi]
    exact Nat.mul_le_mul (Nat.mul_le_mul (Nat.mul_le_mul_left _ (by omega))
      (by omega)) (by omega)

def below (k : Nat) := total (fun a => if a.level < k then 1 else 0)

theorem below_step (as : List Atom) (k : Nat) :
    below (k+1) as = below k as + load k as := by
  induction as with
  | nil => rfl
  | cons a as ih =>
    simp only [below,total,load] at ih ⊢
    rw [ih]; split <;> split <;> split <;> omega

theorem sparse {as : List Atom} {B : Nat} (h : Stable B as) (H k : Nat) (hk : k ≤ H) :
    below k as ≤ k * levelBound B H := by
  induction k with
  | zero =>
    simp only [Nat.zero_mul]
    suffices below 0 as = 0 by omega
    clear h
    induction as <;> simp_all [below,total]
  | succ k ih =>
    have := Nat.lt_of_lt_of_le (h k) (cap_le B k H hk)
    have := ih (by omega)
    rw [below_step,Nat.succ_mul]
    omega

theorem mass_tail (as : List Atom) (H : Nat) :
    as.length ≤ mass as ∧
    as.length * 2^H ≤ below H as * 2^H + mass as := by
  induction as with
  | nil => simp [mass,total]
  | cons a as ih =>
    have := Nat.pow_pos (n:=a.level) (show 0 < 2 by decide)
    simp only [List.length_cons,Nat.succ_mul,below,mass,total,Atom.weight] at ih ⊢
    split
    · rw [Nat.add_mul,Nat.one_mul]; omega
    next he =>
      have := Nat.pow_le_pow_right (show 0 < 2 by decide) (Nat.le_of_not_gt he)
      rw [Nat.zero_add]; omega

def spaceBound (B n : Nat) :=
  let H := (n/B).log2+1
  min n (H * levelBound B H + B)

/-- All stable states, at every node. This counts stored representatives.
The first H levels have bounded occupancy. Above them fewer than B
representatives are possible by mass conservation. -/
theorem Build.space {B d : Nat} {raw : List Nat} {as : List Atom}
    (h : Build B raw as d) (st : Stable B as) (hb : 0 < B) :
    as.length ≤ spaceBound B raw.length := by
  let H := (raw.length/B).log2+1
  have high : raw.length < B * 2^H := by
    rw [Nat.mul_comm]
    exact (Nat.div_lt_iff_lt_mul hb).mp Nat.lt_log2_self
  obtain ⟨a,b⟩ := mass_tail as H
  rw [h.mass_eq] at a b
  have lo := Nat.mul_le_mul_right (2^H) (sparse st H H (Nat.le_refl _))
  apply Nat.le_min.mpr
  refine ⟨a,?_⟩
  change as.length ≤ H * levelBound B H + B
  apply Nat.le_of_mul_le_mul_right _ (Nat.pow_pos (show 0 < 2 by decide) (n:=H))
  rw [Nat.add_mul]
  omega

end SparkQuantile.RankMerge
