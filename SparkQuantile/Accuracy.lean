import SparkQuantile.Selection

namespace SparkQuantile.RankMerge

/-- The literal interval [floor((a/q - 1/A)n), ceil((a/q + 1/A)n)].
Integer Euclidean division by a positive denominator rounds down.
The lower bound can be negative. -/
def Accept (A n a q r : Nat) : Prop :=
  (((a : Int)*A - q)*n) / ((q : Int)*A) ≤ (r : Int) ∧
  (r : Int) ≤ -((-(((a : Int)*A + q)*n)) / ((q : Int)*A))

private theorem accept {A n a q r : Nat} (hA : 0 < A) (hq : 0 < q)
    (l : a*A*n < q*A*r + q*n + q*A) (u : q*A*r < a*A*n + q*n + q*A) :
    Accept A n a q r := by
  have hp : (0 : Int) < (q : Int)*A := Int.mul_pos (by omega) (by omega)
  have l' : (a : Int)*A*n < (q : Int)*A*r + (q : Int)*n + (q : Int)*A := by
    exact_mod_cast l
  have u' : (q : Int)*A*r < (a : Int)*A*n + (q : Int)*n + (q : Int)*A := by
    exact_mod_cast u
  unfold Accept
  constructor
  · rw [Int.ediv_le_iff_le_mul hp,Int.sub_mul,Int.mul_comm (r : Int)]
    omega
  · have e (x y : Int) : x ≤ -y ↔ y ≤ -x := by omega
    rw [e,Int.ediv_le_iff_le_mul hp,Int.add_mul,Int.neg_mul,
        Int.mul_comm (r : Int)]
    omega

/-- max(0, ceil(a n / q - d/2)). Natural subtraction clips at zero. -/
def target (n a q d : Nat) := (2*a*n + 2*q - 1 - q*d) / (2*q)

theorem target_bounds (n a q d : Nat) (hq : 0 < q) (ha : a ≤ q) :
    let k := target n a q d
    k ≤ n ∧ 2*a*n ≤ 2*q*k + q*d ∧ (0 < k → 2*q*k + q*d < 2*a*n + 2*q) := by
  let z := 2*a*n + 2*q - 1 - q*d
  let k := target n a q d
  have h : 0 < 2*q := by omega
  have l : k*(2*q) ≤ z := (Nat.le_div_iff_mul_le h).mp (Nat.le_refl _)
  have u : z < (k+1)*(2*q) := (Nat.div_lt_iff_lt_mul h).mp (Nat.lt_succ_self k)
  rw [Nat.mul_comm k] at l
  rw [Nat.add_mul,Nat.one_mul,Nat.mul_comm k] at u
  have hi : k ≤ n := by
    have h' := Nat.mul_le_mul_right n (Nat.mul_le_mul_left 2 ha)
    apply Nat.le_of_lt_succ
    change z/(2*q) < n+1
    rw [Nat.div_lt_iff_lt_mul h,Nat.add_mul,Nat.one_mul,Nat.mul_comm n]
    unfold z
    omega
  refine ⟨hi,?_,?_⟩
  · change 2*a*n ≤ 2*q*k + q*d
    unfold z at u
    omega
  · intro hk
    have pos := Nat.mul_pos h hk
    change 0 < 2*q*k at pos
    change 2*q*k + q*d < _
    unfold z at l
    omega

theorem target_accuracy {A n a q d r : Nat} (hA : 0 < A) (hq : 0 < q) (ha : a ≤ q)
    (hd : A*d ≤ 2*n) (hk : 0 < target n a q d)
    (hl : target n a q d ≤ r) (hr : r ≤ target n a q d + d) :
    Accept A n a q r := by
  obtain ⟨_,l,u⟩ := target_bounds n a q d hq ha
  have h₁ := Nat.mul_le_mul_left A l
  have h₂ := Nat.mul_lt_mul_of_pos_left (u hk) hA
  have h₃ := Nat.mul_le_mul_left q hd
  have h₄ := Nat.mul_le_mul_left (q*A) hl
  have h₅ := Nat.mul_le_mul_left (q*A) hr
  have := Nat.mul_pos hq hA
  apply accept hA hq <;> grind


/-- Nonempty input summaries store their actual extrema separately. -/
structure Extrema (xs : List Nat) (lo hi : Nat) : Prop where
  low : lo ∈ xs
  high : hi ∈ xs
  range : ∀ x ∈ xs, lo ≤ x ∧ x ≤ hi

theorem Extrema.single (x : Nat) : Extrema [x] x x := by constructor <;> simp

theorem Extrema.join {xs ys l u l' u'} (h : Extrema xs l u) (g : Extrema ys l' u') :
    Extrema (xs++ys) (min l l') (max u u') := by
  constructor
  · rcases Nat.le_total l l' with a|a
    · rw [Nat.min_eq_left a]; exact List.mem_append_left _ h.low
    · rw [Nat.min_eq_right a]; exact List.mem_append_right _ g.low
  · rcases Nat.le_total u u' with a|a
    · rw [Nat.max_eq_right a]; exact List.mem_append_right _ g.high
    · rw [Nat.max_eq_left a]; exact List.mem_append_left _ h.high
  · intro x hx
    rcases List.mem_append.mp hx with hh|hh
    · have := h.range x hh; omega
    · have := g.range x hh; omega

theorem Extrema.ends {xs l u} (e : Extrema xs l u) :
    occurs xs l 1 ∧ occurs xs u xs.length := by
  have all (ys : List Nat) (h : ∀ y ∈ ys, y ≤ u) :
      count (leKey u) ys = ys.length := by
    induction ys with
    | nil => rfl
    | cons y ys ih =>
      have hh := h y (by simp)
      rw [count,ih (fun z hz => h z (by simp [hz]))]
      simp [leKey,hh,Nat.add_comm]
  have h0 : count (ltKey l) xs = 0 := count_zero (by
    intro y hy
    simp [ltKey,(e.range y hy).1])
  have h1 := all xs (fun y hy => (e.range y hy).2)
  have := (counts _ _).2 e.low
  have := (counts _ _).2 e.high
  unfold occurs
  omega

def query (as : List Atom) (lo hi n d a q : Nat) : Nat :=
  if a = q then hi
  else if target n a q d = 0 then lo
  else lookup as (target n a q d)

/-- Simultaneous deterministic accuracy, including ties and both endpoints.
A may be any positive accuracy at most B, in particular B = max 2 A.
All probabilities are exact rationals and the query uses only the summary. -/
theorem Build.accuracy {B d lo hi : Nat} {raw : List Nat} {as : List Atom}
    (h : Build B raw as d) (e : Extrema raw lo hi)
    {A : Nat} (hA : 0 < A) (hB : A ≤ B) (a q : Nat) (hq : 0 < q) (ha : a ≤ q) :
    let v := query as lo hi raw.length d a q
    v ∈ raw ∧ ∃ r, occurs raw v r ∧ Accept A raw.length a q r := by
  have hd := Nat.le_trans (Nat.mul_le_mul_right d hB) h.budget
  have pos := Nat.mul_pos hq hA
  dsimp only [query]
  split
  · subst a
    refine ⟨e.high,raw.length,e.ends.2,accept hA hq ?_ ?_⟩ <;> omega
  · obtain ⟨k,l,_⟩ := target_bounds raw.length a q d hq ha
    split
    next he =>
      rw [he,Nat.mul_zero,Nat.zero_add] at l
      have h₁ := Nat.mul_le_mul_left A l
      have h₂ := Nat.mul_le_mul_left q hd
      have hn : 0 < raw.length := List.length_pos_of_mem e.low
      have h₃ := Nat.mul_pos hq hn
      have := Nat.zero_le (a*A*raw.length)
      refine ⟨e.low,1,e.ends.1,accept hA hq ?_ ?_⟩ <;> grind
    next he =>
      have hk := Nat.pos_of_ne_zero he
      obtain ⟨v,r,o,l',u'⟩ := h.lookup_ok hk k
      exact ⟨v,r,o,target_accuracy hA hq ha hd hk l' u'⟩

end SparkQuantile.RankMerge
