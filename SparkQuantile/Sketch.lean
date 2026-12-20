import SparkQuantile.Space

namespace SparkQuantile.RankMerge

/-- A nonempty sketch. Accuracy is a shared external parameter. -/
structure Sketch where
  atoms : List Atom
  lo : Nat
  hi : Nat
  n : Nat
  d : Nat
  deriving Repr

def Sketch.single (x : Nat) : Sketch := ⟨[⟨x,0⟩],x,x,1,0⟩

/-- Visit incoming levels low to high, oldest first at each level.
List.mergeSort is stable. Pending promotions are handled depth first. -/
def incoming (xs : List Atom) :=
  xs.reverse.mergeSort (fun a b => a.level ≤ b.level)

def Sketch.merge (l r : Sketch) (A : Nat) : Sketch :=
  let s := run (max 2 A) ⟨l.atoms,incoming r.atoms,l.d+r.d⟩
  ⟨s.acc,min l.lo r.lo,max l.hi r.hi,l.n+r.n,s.charge⟩

def Sketch.answer (s : Sketch) (a q : Nat) := query s.atoms s.lo s.hi s.n s.d a q

structure Valid (A : Nat) (raw : List Nat) (s : Sketch) : Prop where
  built : Build (max 2 A) raw s.atoms s.d
  bounded : Stable (max 2 A) s.atoms
  extrema : Extrema raw s.lo s.hi
  size : s.n = raw.length

theorem valid_single (A x : Nat) : Valid A [x] (.single x) := by
  refine ⟨.single _,?_,.single _,rfl⟩
  intro j
  have hc : 2 ≤ cap (max 2 A) j := by
    rw [cap]
    exact Nat.le_trans (show 2 ≤ 2*max 2 A by omega) (Nat.le_mul_of_pos_right _ (stage j).pos)
  simp only [Sketch.single,load,total]
  split <;> omega

theorem Valid.merge {A xs ys l r} (h : Valid A xs l) (g : Valid A ys r) :
    Valid A (xs++ys) (l.merge r A) := by
  have e : (incoming r.atoms).Perm r.atoms :=
    (List.mergeSort_perm _ _).trans (List.reverse_perm _)
  have p : (l.atoms ++ r.atoms).Perm (incoming r.atoms ++ l.atoms) :=
    List.perm_append_comm.trans (e.symm.append_right _)
  have b := (h.built.join g.built).perm p
  obtain ⟨hb,hs,_⟩ := run_correct ⟨l.atoms,incoming r.atoms,l.d+r.d⟩ b h.bounded
  exact ⟨hb,hs,h.extrema.join g.extrema,by simp [Sketch.merge,h.size,g.size]⟩

/-- Singleton merges include insertions. There is no restriction on tree shape,
multiplicities, leaf count, order or prior knowledge of the final count. -/
inductive Input where
  | row (x : Nat)
  | join (left right : Input)
  deriving Repr

def Input.data : Input → List Nat
  | .row x => [x]
  | .join l r => l.data ++ r.data

def Input.sketch (A : Nat) : Input → Sketch
  | .row x => .single x
  | .join l r => (l.sketch A).merge (r.sketch A) A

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
