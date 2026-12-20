module

public import SparkQuantile.Push

@[expose] public section

namespace SparkQuantile.RankMerge

theorem step_fuel (B : Nat) (a : Atom) (acc todo : List Atom) (d : Nat) :
    (step B a acc todo d).fuel < (State.mk acc (a :: todo) d).fuel := by
  have h := (extract_spec a.level acc).1.length_eq
  have g := (push_size B a.level a.key (extract a.level acc).1).1
  simp only [step, State.fuel, List.length_cons, layer, List.length_append, List.length_map] at h ⊢
  omega

theorem step_stable {B : Nat} (a : Atom) {acc : List Atom} (todo : List Atom) (d : Nat)
    (h : Stable B acc) : Stable B (step B a acc todo d).acc := by
  obtain ⟨e, empty⟩ := extract_spec a.level acc
  have p (i) : load i acc =
      load i (layer a.level (extract a.level acc).1 ++ (extract a.level acc).2) :=
    total_perm _ e
  intro i
  have l := h i
  rw [p, load_layer] at l
  dsimp only [step]
  rw [load_layer]
  by_cases he : a.level = i
  · subst i
    simp only [ite_true, empty, Nat.add_zero] at l ⊢
    exact (push_size _ _ _ _).2 l
  · simpa only [ite_eq_right he] using l

theorem step_correct {B d : Nat} {a : Atom} {acc todo raw}
    (h : Build B raw ((a :: todo) ++ acc) d) :
    let s := step B a acc todo d
    Build B raw (s.todo ++ s.acc) s.charge := by
  let b := extract a.level acc
  let p := push B a.level a.key b.1
  have pr : (todo ++ acc).Perm (layer a.level b.1 ++ b.2 ++ todo) :=
    List.perm_append_comm.trans ((extract_spec a.level acc).1.append_right todo)
  rw [List.append_assoc] at pr
  have h' : Build B raw (layer a.level (a.key :: b.1) ++ (b.2 ++ todo)) d :=
    h.perm (pr.cons a)
  have t := push_correct h'
  have perm : (layer a.level p.keep ++ (b.2 ++ todo)).Perm
      (todo ++ (layer a.level p.keep ++ b.2)) := by
    rw [← List.append_assoc]; exact List.perm_append_comm
  dsimp only [step]
  rw [List.append_assoc]
  exact t.perm (perm.append_left _)

private theorem process_correct {B : Nat} {raw : List Nat} (n : Nat) (s : State)
    (enough : s.fuel ≤ n) (h : Build B raw (s.todo ++ s.acc) s.charge) (st : Stable B s.acc) :
    let r := process B n s
    Build B raw r.acc r.charge ∧ Stable B r.acc ∧ r.todo = [] := by
  induction n generalizing s with
  | zero =>
    obtain ⟨acc, todo, d⟩ := s
    cases todo with
    | nil => exact ⟨h, st, rfl⟩
    | cons a todo => simp [State.fuel] at enough
  | succ n ih =>
    obtain ⟨acc, todo, d⟩ := s
    cases todo with
    | nil => exact ⟨h, st, rfl⟩
    | cons a todo =>
      have lt := step_fuel B a acc todo d
      exact ih (step B a acc todo d) (by omega) (step_correct h) (step_stable a todo d st)

theorem run_correct {B : Nat} {raw : List Nat} (s : State)
    (h : Build B raw (s.todo ++ s.acc) s.charge) (st : Stable B s.acc) :
    let r := run B s
    Build B raw r.acc r.charge ∧ Stable B r.acc ∧ r.todo = [] := by
  exact process_correct s.fuel s (Nat.le_refl _) h st

end SparkQuantile.RankMerge
