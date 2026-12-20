import SparkQuantile.Push

namespace SparkQuantile.RankMerge

structure State where
  acc : List Atom
  todo : List Atom
  charge : Nat
  deriving Repr

def State.fuel (s : State) := s.acc.length + 2*s.todo.length

def step (B : Nat) (a : Atom) (acc todo : List Atom) (d : Nat) : State :=
  let b := extract a.level acc
  let p := push B a.level a.key b.1
  ⟨layer a.level p.keep ++ b.2, layer (a.level+1) p.up ++ todo, d + p.loss * 2^a.level⟩

theorem step_fuel (B : Nat) (a : Atom) (acc todo : List Atom) (d : Nat) :
    (step B a acc todo d).fuel < (State.mk acc (a::todo) d).fuel := by
  have h := (extract_spec a.level acc).1.length_eq
  have g := (push_size B a.level a.key (extract a.level acc).1).1
  simp only [step,State.fuel,List.length_cons,layer,List.length_append,List.length_map] at h ⊢
  omega

/-- A push can trigger further pushes, always before the next incoming key.
Every call consumes at least one unit of fuel, including cascading carries. -/
def run (B : Nat) (s : State) : State :=
  match s with
  | ⟨_,[],_⟩ => s
  | ⟨acc,a::todo,d⟩ => run B (step B a acc todo d)
termination_by s.fuel
decreasing_by exact step_fuel _ _ _ _ _

theorem step_stable {B : Nat} (a : Atom) {acc : List Atom} (todo : List Atom) (d : Nat)
    (h : Stable B acc) : Stable B (step B a acc todo d).acc := by
  obtain ⟨e,empty⟩ := extract_spec a.level acc
  have p (i) : load i acc =
      load i (layer a.level (extract a.level acc).1 ++ (extract a.level acc).2) :=
    total_perm _ e
  intro i
  have l := h i
  rw [p,load_layer] at l
  dsimp only [step]
  rw [load_layer]
  by_cases he : a.level = i
  · subst i
    simp only [if_true,empty,Nat.add_zero] at l ⊢
    exact (push_size _ _ _ _).2 l
  · simpa only [if_neg he] using l

theorem step_correct {B d : Nat} {a : Atom} {acc todo raw}
    (h : Build B raw ((a::todo) ++ acc) d) :
    let s := step B a acc todo d
    Build B raw (s.todo ++ s.acc) s.charge := by
  let b := extract a.level acc
  let p := push B a.level a.key b.1
  have pr : (todo ++ acc).Perm (layer a.level b.1 ++ b.2 ++ todo) :=
    List.perm_append_comm.trans ((extract_spec a.level acc).1.append_right todo)
  rw [List.append_assoc] at pr
  have h' : Build B raw (layer a.level (a.key::b.1) ++ (b.2 ++ todo)) d :=
    h.perm (pr.cons a)
  have t := push_correct h'
  have perm : (layer a.level p.keep ++ (b.2 ++ todo)).Perm
      (todo ++ (layer a.level p.keep ++ b.2)) := by
    rw [← List.append_assoc]; exact List.perm_append_comm
  dsimp only [step]
  rw [List.append_assoc]
  exact t.perm (perm.append_left _)

theorem run_correct {B : Nat} {raw : List Nat} (s : State)
    (h : Build B raw (s.todo ++ s.acc) s.charge) (st : Stable B s.acc) :
    let r := run B s
    Build B raw r.acc r.charge ∧ Stable B r.acc ∧ r.todo = [] := by
  match s with
  | ⟨acc,[],d⟩ => rw [run]; exact ⟨h,st,rfl⟩
  | ⟨acc,a::todo,d⟩ =>
    rw [run]
    exact run_correct (step B a acc todo d) (step_correct h) (step_stable a todo d st)
termination_by s.fuel
decreasing_by exact step_fuel _ _ _ _ _

end SparkQuantile.RankMerge
