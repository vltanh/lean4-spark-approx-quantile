import SparkQuantile.Budget

namespace SparkQuantile.RankMerge

def ltKey (v x : Nat) := decide (x < v)
def leKey (v x : Nat) := decide (x ≤ v)

theorem lt_cut (v : Nat) : Cut (ltKey v) := by
  simp only [Cut,ltKey,decide_eq_true_eq]; omega

theorem le_cut (v : Nat) : Cut (leKey v) := by
  simp only [Cut,leKey,decide_eq_true_eq]; omega

def occurs (raw : List Nat) (v r : Nat) :=
  count (ltKey v) raw < r ∧ r ≤ count (leKey v) raw

theorem counts (v : Nat) (xs : List Nat) :
    count (ltKey v) xs ≤ count (leKey v) xs ∧
    (v ∈ xs → count (ltKey v) xs < count (leKey v) xs) := by
  induction xs with
  | nil => simp [count]
  | cons x xs ih =>
    simp only [List.mem_cons,count,ltKey,leKey,decide_eq_true_eq] at *
    by_cases h : v ∈ xs
    · have := ih.2 h; split <;> split <;> omega
    · simp only [h,or_false]; split <;> split <;> omega

def select : List Atom → Nat → Nat
  | [], _ => 0
  | x::xs, k => if k ≤ x.weight then x.key else select xs (k-x.weight)

private theorem lt_zero (v : Nat) (xs : List Atom) (h : ∀ x ∈ xs, v ≤ x.key) :
    rank (ltKey v) xs = 0 := by
  induction xs with
  | nil => rfl
  | cons x xs ih =>
    have e := ih (fun y hy => h y (by simp [hy]))
    have := h x (by simp)
    simp only [rank,total,ltKey,decide_eq_true_eq] at e ⊢
    rw [e,if_neg (by omega)]

theorem select_ok (xs : List Atom) (k : Nat)
    (hs : xs.Pairwise (fun a b => a.key ≤ b.key)) (hk : 0 < k) (hm : k ≤ mass xs) :
    let v := select xs k
    (∃ a ∈ xs, a.key = v) ∧ rank (ltKey v) xs < k ∧ k ≤ rank (leKey v) xs := by
  induction xs generalizing k with
  | nil => simp [mass,total] at hm; omega
  | cons x xs ih =>
    rw [List.pairwise_cons] at hs
    have r (t) : rank t (x::xs) = (if t x.key then x.weight else 0) + rank t xs := rfl
    change k ≤ x.weight + mass xs at hm
    dsimp only
    rw [select]
    split
    · refine ⟨⟨x,by simp,rfl⟩,?_⟩
      rw [r,r,lt_zero _ _ hs.1]
      simp [ltKey,leKey]; omega
    · obtain ⟨⟨a,ha,e⟩,l,u⟩ := ih (k-x.weight) hs.2 (by omega) (by omega)
      have h := hs.1 a ha
      rw [e] at h
      refine ⟨⟨a,by simp [ha],e⟩,?_⟩
      rw [r,r,if_pos (show leKey _ x.key = true from decide_eq_true h)]
      split <;> omega

def before (a b : Atom) := decide (a.key ≤ b.key)
def lookup (xs : List Atom) (k : Nat) := select (xs.mergeSort before) k

/-- The selected representative is observed. Some occurrence, allowing
ties, lies between the target k and the target plus the total charge. -/
theorem Build.lookup_ok {B d : Nat} {raw : List Nat} {as : List Atom} (h : Build B raw as d)
    {k : Nat} (hk : 0 < k) (hn : k ≤ raw.length) :
    lookup as k ∈ raw ∧ ∃ r, occurs raw (lookup as k) r ∧ k ≤ r ∧ r ≤ k+d := by
  have hs : (as.mergeSort before).Pairwise (fun a b => a.key ≤ b.key) := by
    have t : ∀ a b c, before a b = true → before b c = true → before a c = true := by
      simp only [before,decide_eq_true_eq]; intros; omega
    have u : ∀ a b, (before a b || before b a) = true := by
      simp only [before,Bool.or_eq_true,decide_eq_true_eq]; intros; omega
    simpa only [before,decide_eq_true_eq] using List.sorted_mergeSort t u as
  have h' := h.perm (List.mergeSort_perm as before).symm
  obtain ⟨⟨a,ha,e⟩,l,u⟩ := select_ok _ k hs hk (by rw [h'.mass_eq]; exact hn)
  have obs : lookup as k ∈ raw := by rw [lookup,← e]; exact h'.support a ha
  have l' := (h'.certificate (lt_cut (lookup as k))).2
  have u' := (h'.certificate (le_cut (lookup as k))).1
  have cc := (counts _ _).2 obs
  refine ⟨obs,max k (count (ltKey (lookup as k)) raw + 1),?_⟩
  unfold occurs
  unfold lookup at *
  omega

end SparkQuantile.RankMerge
