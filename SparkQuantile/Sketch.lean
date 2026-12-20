module

public import SparkQuantile.Space

@[expose] public section

namespace SparkQuantile.RankMerge

theorem valid_single (A x : Nat) : Valid A [x] (.single x) := by
  refine ⟨.single _, ?_, .single _, rfl⟩
  intro j
  have hc : 2 ≤ cap (max 2 A) j := by
    rw [cap]
    exact Nat.le_trans (show 2 ≤ 2 * max 2 A by omega) (Nat.le_mul_of_pos_right _ (stage j).pos)
  simp only [Sketch.single, load, total]
  split <;> omega

theorem Valid.merge {A xs ys l r} (h : Valid A xs l) (g : Valid A ys r) :
    Valid A (xs ++ ys) (l.merge r A) := by
  have e : (incoming r.atoms).Perm r.atoms :=
    (List.mergeSort_perm _ _).trans (List.reverse_perm _)
  have p : (l.atoms ++ r.atoms).Perm (incoming r.atoms ++ l.atoms) :=
    List.perm_append_comm.trans (e.symm.append_right _)
  have b := (h.built.join g.built).perm p
  obtain ⟨hb, hs, _⟩ := run_correct ⟨l.atoms, incoming r.atoms, l.d + r.d⟩ b h.bounded
  exact ⟨hb, hs, h.extrema.join g.extrema, by simp [Sketch.merge, h.size, g.size]⟩

theorem Input.valid (t : Input) (A : Nat) : Valid A t.data (t.sketch A) := by
  induction t with
  | row x => exact valid_single A x
  | join _ _ hl hr => exact hl.merge hr

theorem Input.accuracy (t : Input) {A : Nat} (hA : 0 < A)
    (a q : Nat) (hq : 0 < q) (ha : a ≤ q) :
    let v := (t.sketch A).answer a q
    v ∈ t.data ∧ ∃ r, occurs t.data v r ∧ Accept A t.data.length a q r := by
  have h := t.valid A
  dsimp only [Sketch.answer]
  rw [h.size]
  exact h.built.accuracy h.extrema hA (by omega) a q hq ha

theorem Input.space (t : Input) (A : Nat) :
    (t.sketch A).atoms.length ≤ spaceBound (max 2 A) t.data.length :=
  (t.valid A).built.space (t.valid A).bounded (by omega)

end SparkQuantile.RankMerge
