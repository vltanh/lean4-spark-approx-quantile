import Std

/-! The capacity schedule as a countdown. At a stage p, the remaining
reciprocal budget in units of 1/(2B) is p.ticks / p.factor.
Multiplying by a common denominator s keeps all proofs in Nat. -/
namespace SparkQuantile.RankMerge

inductive Stage where
  | front (remaining : Nat)
  | band (r remaining : Nat)
  deriving Repr, DecidableEq

def width (r : Nat) := 4 * 2^r

theorem width_pos (r : Nat) : 0 < width r := Nat.mul_pos (by decide) (Nat.pow_pos (by decide))

def Stage.next : Stage → Stage
  | .front (n+1) => .front n
  | .front 0 => .band 0 (width 0 - 1)
  | .band r (n+1) => .band r n
  | .band r 0 => .band (r+1) (width (r+1) - 1)

def Stage.factor : Stage → Nat
  | .front _ => 2
  | .band r _ => width r * (r+1) * (r+2)

def Stage.ticks : Stage → Nat
  | .front n => n+3
  | .band r n => width r * (r+1) + (n+1)

def stage : Nat → Stage
  | 0 => .front 5
  | j+1 => (stage j).next

def cap (B j : Nat) := 2*B*(stage j).factor

theorem front_capacity (B j : Nat) (hj : j < 6) : cap B j = 4*B := by
  have f : (stage j).factor = 2 := by
    have : j=0 ∨ j=1 ∨ j=2 ∨ j=3 ∨ j=4 ∨ j=5 := by omega
    rcases this with h|h|h|h|h|h <;> subst j <;> rfl
  rw [cap,f]; omega

private theorem within (r : Nat) (h : stage (2+width r) = .band r (width r-1))
    (i : Nat) (hi : i < width r) :
    stage (2+width r+i) = .band r (width r-1-i) := by
  induction i with
  | zero => exact h
  | succ i ih =>
    rw [← Nat.add_assoc,stage,ih (by omega),
      show width r-1-i = width r-1-(i+1)+1 by omega,Stage.next]

theorem band_start (r : Nat) : stage (2+width r) = .band r (width r-1) := by
  induction r with
  | zero => rfl
  | succ r ih =>
    have := width_pos r
    have w : width (r+1) = width r * 2 := by rw [width, width,Nat.pow_succ,Nat.mul_assoc]
    rw [show 2+width (r+1) = (2+width r+(width r-1))+1 by omega,
      stage,within r ih _ (by omega),Nat.sub_self,Stage.next]

theorem band_capacity (B j r : Nat) (lo : 2+width r ≤ j) (hi : j < 2+2*width r) :
    cap B j = 2*B*width r*(r+1)*(r+2) := by
  have h := within r (band_start r) (j-(2+width r)) (by omega)
  rw [Nat.add_sub_of_le lo] at h
  rw [cap,h,Stage.factor]
  simp only [Nat.mul_assoc]

theorem Stage.pos (p : Stage) : 0 < p.factor := by
  cases p with
  | front => exact Nat.zero_lt_succ _
  | band r => exact Nat.mul_pos (Nat.mul_pos (width_pos r) (by omega)) (by omega)

theorem Stage.cross (p : Stage) :
    p.ticks * p.next.factor = p.factor * p.next.ticks + p.next.factor := by
  cases p with
  | front n =>
    cases n with
    | zero => decide
    | succ n => simp only [next,ticks,factor]; omega
  | band r n =>
    cases n with
    | zero =>
      simp only [next,ticks,factor,Nat.sub_add_cancel (width_pos (r+1))]
      grind
    | succ n => simp only [next,ticks,factor]; grind

def Stage.pay (p : Stage) (s : Nat) := p.ticks * (s / p.factor)

theorem Stage.paid {p : Stage} {s : Nat} (a : p.factor ∣ s) :
    p.factor * p.pay s = p.ticks * s := by
  rw [pay,Nat.mul_left_comm,Nat.mul_div_cancel' a]

theorem Stage.step {p : Stage} {s : Nat} (a : p.factor ∣ s) (b : p.next.factor ∣ s) :
    p.factor * p.pay s = p.factor * p.next.pay s + s := by
  apply Nat.eq_of_mul_eq_mul_left p.next.pos
  rw [paid a,Nat.mul_add p.next.factor,Nat.mul_left_comm p.next.factor p.factor,paid b]
  calc
    _ = (p.ticks * p.next.factor) * s := by ac_rfl
    _ = _ := by rw [p.cross, Nat.add_mul, Nat.mul_assoc]

end SparkQuantile.RankMerge
