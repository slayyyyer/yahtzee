import Mathlib.Data.Nat.Bitwise
import Mathlib.Data.Nat.Cast.Order.Field
import Mathlib.Algebra.BigOperators.Fin
import Mathlib.Tactic.FieldSimp
import Mathlib.Tactic.FinCases
import Mathlib.Tactic.IntervalCases
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.Push
import YahtzeeCompute
import YahtzeeProof.ReduceCard

/-!
# One table entry is sound

If the entries for states with fewer open boxes are bounds, so is the next one.
-/

namespace Yahtzee

open Compute

/-! ## Rounded bounds -/

/-- `a` is on the safe side of `x`: below it when rounding down, above it when rounding up. -/
def Bd (r : Rounding) (a : ℕ) (x : ℚ) : Prop :=
  match r with
  | .down => (a : ℚ) ≤ x
  | .up => x ≤ a

theorem Bd.exact (r) (a : ℕ) : Bd r a a := by cases r <;> exact le_refl (a : ℚ)

theorem Bd.add {r a b x y} (h : Bd r a x) (k : Bd r b y) : Bd r (a + b) (x + y) := by
  cases r <;> simp only [Bd, Nat.cast_add] at * <;> linarith

theorem Bd.max {r a b x y} (h : Bd r a x) (k : Bd r b y) : Bd r (Max.max a b) (Max.max x y) := by
  cases r <;> simp only [Bd, Nat.cast_max] at * <;> exact max_le_max h k

theorem Bd.div {r a x} (h : Bd r a x) {d : ℕ} (hd : 0 < d) : Bd r (r.div a d) (x / d) := by
  have hq : (0 : ℚ) < d := by exact_mod_cast hd
  cases r
  · simp only [Bd, Rounding.div] at *
    exact le_trans Nat.cast_div_le (div_le_div_of_nonneg_right h hq.le)
  · simp only [Bd, Rounding.div] at *
    rw [div_le_iff₀ hq]
    refine h.trans ?_
    have key : a ≤ (a + (d - 1)) / d * d := by
      have := Nat.div_add_mod (a + (d - 1)) d
      have := Nat.mod_lt (a + (d - 1)) hd
      rw [mul_comm]; omega
    exact_mod_cast key

/-! ## Filling an array from left to right -/

theorem fold_push_spec {n : ℕ} (F : ℕ → Array ℕ → ℕ) (P : ℕ → ℕ → Prop)
    (step : ∀ i < n, ∀ out : Array ℕ, out.size = i → (∀ j < i, P j out[j]!) → P i (F i out)) :
    ∀ m ≤ n, ∀ init : Array ℕ, init = #[] →
      (Nat.fold m (fun i _ out => out.push (F i out)) init).size = m ∧
      ∀ j < m, P j (Nat.fold m (fun i _ out => out.push (F i out)) init)[j]! := by
  intro m
  induction m with
  | zero => intro _ init h; subst h; simp
  | succ m ih =>
    intro hm init h
    obtain ⟨hs, hP⟩ := ih (by omega) init h
    rw [Nat.fold_succ]
    set T := Nat.fold m (fun i _ out => out.push (F i out)) init
    refine ⟨by rw [Array.size_push, hs], fun j hj => ?_⟩
    rw [getElem!_pos _ j (by rw [Array.size_push, hs]; exact hj), Array.getElem_push]
    split
    next h' =>
      have := hP j (by omega)
      rwa [getElem!_pos _ j h'] at this
    next h' =>
      have : j = m := by omega
      subst this
      exact step j (by omega) T hs hP

/-! ## The numbering of holds -/

/-- Face counts of hold `h`. -/
def countAt (h : ℕ) : Counts := fun f => count h f

theorem size_countAt (h : ℕ) : (countAt h).size = holdSize h := by
  simp only [Counts.size, countAt, holdSize, Fin.sum_univ_six]; rfl

theorem sizes_check : (List.range 462).all (fun h =>
    if h < 210 then Nat.ble (holdSize h) 4 else holdSize h == 5) = true := by decide +kernel

theorem add_check : (List.range 210).all (fun h => (List.range 6).all fun f =>
    let k := rank fun g => count h g + if g = f then 1 else 0
    Nat.blt h k && Nat.blt k 462 &&
      (List.range 6).all fun g => count k g == count h g + if g = f then 1 else 0) = true := by
  decide +kernel

theorem drop_check : (List.range 462).all (fun h => (List.range 6).all fun f => count h f == 0 ||
    let k := rank fun g => count h g - if g = f then 1 else 0
    Nat.blt k h &&
      (List.range 6).all fun g => count h g == count k g + if g = f then 1 else 0) = true := by
  decide +kernel

theorem size_lt {h : ℕ} (hh : h < 210) : (countAt h).size ≤ 4 := by
  have := List.all_eq_true.1 sizes_check h (List.mem_range.2 (by omega))
  rw [size_countAt]
  simpa [hh] using this

theorem size_full {h : ℕ} (hh : 210 ≤ h) (h' : h < 462) : (countAt h).size = 5 := by
  have := List.all_eq_true.1 sizes_check h (List.mem_range.2 h')
  rw [size_countAt]
  simpa [Nat.not_lt.2 hh] using this

theorem getElem!_ofFn {n : ℕ} (f : Fin n → ℕ) (i : ℕ) (hi : i < n) :
    (Array.ofFn f)[i]! = f ⟨i, hi⟩ := by
  rw [getElem!_pos _ i (by simpa using hi), Array.getElem_ofFn]

theorem countAt_eq_add {a b f : ℕ} (hf : f < 6)
    (h : (List.range 6).all (fun g => count a g == count b g + if g = f then 1 else 0) = true) :
    countAt a = countAt b + Pi.single ⟨f, hf⟩ 1 := by
  funext g
  have := List.all_eq_true.1 h g (List.mem_range.2 g.2)
  simp only [beq_iff_eq] at this
  simp only [countAt, Pi.add_apply, this, Pi.single_apply, Fin.ext_iff]

theorem addDie_spec {h f : ℕ} (hh : h < 210) (hf : f < 6) :
    h < addDie h f ∧ addDie h f < 462 ∧ countAt (addDie h f) = countAt h + Pi.single ⟨f, hf⟩ 1 := by
  have e : addDie h f = rank fun g => count h g + if g = f then 1 else 0 := by
    have h1 : (h * 6 + f) / 6 = h := by omega
    have h2 : (h * 6 + f) % 6 = f := by omega
    rw [addDie, addTable, getElem!_ofFn _ _ (by omega)]
    simp only [h1, h2]
  have := List.all_eq_true.1 (List.all_eq_true.1 add_check h (List.mem_range.2 hh)) f
    (List.mem_range.2 hf)
  simp only [← e, Bool.and_eq_true, Nat.blt_eq] at this
  exact ⟨this.1.1, this.1.2, countAt_eq_add hf this.2⟩

theorem dropDie_zero {h f : ℕ} (hh : h < 462) (hf : f < 6) (h0 : count h f = 0) :
    ¬ dropDie h f < h := by
  have h1 : (h * 6 + f) / 6 = h := by omega
  have h2 : (h * 6 + f) % 6 = f := by omega
  rw [dropDie, dropTable, getElem!_ofFn _ _ (by omega)]
  simp only [h1, h2, h0, ite_true]
  omega

theorem dropDie_spec {h f : ℕ} (hh : h < 462) (hf : f < 6) (h0 : count h f ≠ 0) :
    dropDie h f < h ∧ countAt h = countAt (dropDie h f) + Pi.single ⟨f, hf⟩ 1 := by
  have e : dropDie h f = rank fun g => count h g - if g = f then 1 else 0 := by
    have h1 : (h * 6 + f) / 6 = h := by omega
    have h2 : (h * 6 + f) % 6 = f := by omega
    rw [dropDie, dropTable, getElem!_ofFn _ _ (by omega)]
    simp only [h1, h2, h0, ite_false]
  have := List.all_eq_true.1 (List.all_eq_true.1 drop_check h (List.mem_range.2 hh)) f
    (List.mem_range.2 hf)
  simp only [← e, Bool.or_eq_true, beq_iff_eq, h0, false_or, Bool.and_eq_true, Nat.blt_eq] at this
  exact ⟨this.1, countAt_eq_add hf this.2⟩

theorem ways_spec {h : ℕ} (hh : h < 462) : waysTable[h]! = 6 ^ (5 - (countAt h).size) := by
  rw [waysTable, getElem!_ofFn _ _ hh, size_countAt]

/-! ## Averages -/

/-- `v` bounds `scale * V` on five-dice results. -/
def Bounds5 (r : Rounding) (scale : ℕ) (v : Array ℕ) (V : Counts → ℚ) : Prop :=
  ∀ d < 252, Bd r v[d]! (scale * V (countAt (210 + d)))

theorem sums_spec {r scale v V} (hv : Bounds5 r scale v V) :
    ∀ j < 462, Bd r (sums v)[j]! (6 ^ (5 - (countAt (461 - j)).size) *
      (scale * throwMean V (5 - (countAt (461 - j)).size) (countAt (461 - j)))) := by
  refine (fold_push_spec (n := 462) _ (fun j a => Bd r a (6 ^ (5 - (countAt (461 - j)).size) *
      (scale * throwMean V (5 - (countAt (461 - j)).size) (countAt (461 - j))))) ?_ 462 le_rfl _
      (by simp)).2
  intro j hj out _ ih
  generalize hh : 461 - j = h
  have hff : firstFull = 210 := rfl
  by_cases h210 : 210 ≤ h
  · rw [ite_eq_left (hff ▸ h210), hff]
    rw [size_full h210 (by omega)]
    have := hv (h - 210) (by omega)
    rw [show 210 + (h - 210) = h by omega] at this
    simpa [throwMean] using this
  · rw [ite_eq_right (hff ▸ h210)]
    have hlt : h < 210 := by omega
    have hs := size_lt hlt
    obtain ⟨n, hn⟩ : ∃ n, 5 - (countAt h).size = n + 1 := ⟨4 - (countAt h).size, by omega⟩
    have one (f : ℕ) (hf : f < 6) : Bd r out[461 - addDie h f]!
        (6 ^ n * (scale * throwMean V n (countAt h + Pi.single ⟨f, hf⟩ 1))) := by
      obtain ⟨h1, h2, h3⟩ := addDie_spec hlt hf
      have := ih (461 - addDie h f) (by omega)
      rw [show 461 - (461 - addDie h f) = addDie h f by omega, h3] at this
      have hz : 5 - (countAt h + Pi.single (⟨f, hf⟩ : Fin 6) 1).size = n := by
        have : (countAt h + Pi.single (⟨f, hf⟩ : Fin 6) 1).size = (countAt h).size + 1 := by
          simp [Counts.size, Finset.sum_add_distrib]
        omega
      rwa [hz] at this
    have all := ((((one 0 (by omega)).add (one 1 (by omega))).add (one 2 (by omega))).add
      (one 3 (by omega))).add (one 4 (by omega)) |>.add (one 5 (by omega))
    rw [hn]
    convert all using 1
    simp only [throwMean, Fin.sum_univ_six, pow_succ]
    simp only [show (⟨0, by omega⟩ : Fin 6) = 0 from rfl, show (⟨1, by omega⟩ : Fin 6) = 1 from rfl,
      show (⟨2, by omega⟩ : Fin 6) = 2 from rfl, show (⟨3, by omega⟩ : Fin 6) = 3 from rfl,
      show (⟨4, by omega⟩ : Fin 6) = 4 from rfl, show (⟨5, by omega⟩ : Fin 6) = 5 from rfl]
    ring

/-! ## Best hold -/

/-- `level`, computed by removing one die at a time. -/
theorem level_step (V : Counts → ℚ) (c : Counts) (L : Fin 6 → ℚ)
    (h0 : ∀ f, c f = 0 → L f = throwMean V (5 - c.size) c)
    (h1 : ∀ f, c f ≠ 0 → ∃ e, c = e + Pi.single f 1 ∧ L f = Yahtzee.level V e) :
    Yahtzee.level V c = max (throwMean V (5 - c.size) c)
      (max (L 0) (max (L 1) (max (L 2) (max (L 3) (max (L 4) (L 5)))))) := by
  have own : throwMean V (5 - c.size) c ≤ Yahtzee.level V c :=
    Finset.le_sup' (fun h : Counts => throwMean V (5 - h.size) h)
      (Finset.mem_Icc.2 ⟨fun _ => Nat.zero_le _, le_rfl⟩)
  have hL (f : Fin 6) : L f ≤ Yahtzee.level V c := by
    by_cases hf : c f = 0
    · rw [h0 f hf]; exact own
    · obtain ⟨e, he, hl⟩ := h1 f hf
      rw [hl]
      refine Finset.sup'_le _ _ fun h hh => ?_
      refine Finset.le_sup' (fun h : Counts => throwMean V (5 - h.size) h)
        (Finset.mem_Icc.2 ⟨fun _ => Nat.zero_le _, (Finset.mem_Icc.1 hh).2.trans ?_⟩)
      rw [he]; exact fun g => Nat.le_add_right _ _
  have hM (f : Fin 6) : L f ≤ max (L 0) (max (L 1) (max (L 2) (max (L 3) (max (L 4) (L 5))))) := by
    fin_cases f <;> simp [le_max_iff]
  apply le_antisymm
  · refine Finset.sup'_le _ _ fun h hh => ?_
    have hle := (Finset.mem_Icc.1 hh).2
    by_cases heq : h = c
    · subst heq; exact le_max_left _ _
    · obtain ⟨f, hf⟩ : ∃ f, h f < c f := by
        by_contra hcon
        push Not at hcon
        exact heq (le_antisymm hle hcon)
      obtain ⟨e, he, hl⟩ := h1 f (by omega)
      refine le_trans ?_ ((hM f).trans (le_max_right _ _))
      rw [hl]
      refine Finset.le_sup' (fun h : Counts => throwMean V (5 - h.size) h)
        (Finset.mem_Icc.2 ⟨fun _ => Nat.zero_le _, fun g => ?_⟩)
      have hg := hle g
      rw [he] at hg hf
      simp only [Pi.add_apply] at hg hf
      by_cases hgf : g = f
      · rw [hgf]
        rw [Pi.single_eq_same] at hf
        exact Nat.lt_succ_iff.1 hf
      · rwa [Pi.single_eq_of_ne hgf, add_zero] at hg
  · exact max_le own (max_le (hL 0) (max_le (hL 1) (max_le (hL 2) (max_le (hL 3)
      (max_le (hL 4) (hL 5))))))

theorem bests_spec {r scale v V} (hv : Bounds5 r scale v V) :
    ∀ h < 462, Bd r (bests r (sums v))[h]! (scale * Yahtzee.level V (countAt h)) := by
  refine (fold_push_spec (n := 462) _
    (fun h a => Bd r a (scale * Yahtzee.level V (countAt h))) ?_ 462 le_rfl _ (by simp)).2
  intro h hh out _ ih
  have hscale : (0 : ℚ) ≤ scale := Nat.cast_nonneg _
  have own : Bd r (r.div (sums v)[461 - h]! waysTable[h]!)
      (scale * throwMean V (5 - (countAt h).size) (countAt h)) := by
    have := sums_spec hv (461 - h) (by omega)
    rw [show 461 - (461 - h) = h by omega] at this
    rw [ways_spec hh]
    have hd := this.div (d := 6 ^ (5 - (countAt h).size)) (by positivity)
    convert hd using 1
    push_cast
    field_simp
  let L : Fin 6 → ℚ := fun f =>
    if count h f = 0 then throwMean V (5 - (countAt h).size) (countAt h)
    else Yahtzee.level V (countAt (dropDie h f))
  have each (f : ℕ) (hf : f < 6) : Bd r
      (if dropDie h f < h then out[dropDie h f]! else r.div (sums v)[461 - h]! waysTable[h]!)
      (scale * L ⟨f, hf⟩) := by
    by_cases h0 : count h f = 0
    · simp only [L, h0, dropDie_zero hh hf h0, ite_true, ite_false]
      exact own
    · have hd := (dropDie_spec hh hf h0).1
      simp only [L, h0, hd, ite_true, ite_false]
      exact ih _ hd
  rw [level_step V (countAt h) L (fun f hf => by simp only [L]; exact ite_eq_left hf)
    (fun f hf => ⟨countAt (dropDie h f), (dropDie_spec hh f.2 hf).2,
      by simp only [L]; exact ite_eq_right hf⟩)]
  simp only [mul_max_of_nonneg _ _ hscale]
  exact own.max ((each 0 (by omega)).max ((each 1 (by omega)).max ((each 2 (by omega)).max
    ((each 3 (by omega)).max ((each 4 (by omega)).max (each 5 (by omega)))))))

theorem level_spec {r scale v V} (hv : Bounds5 r scale v V) :
    Bounds5 r scale (Compute.level r v) (Yahtzee.level V) := by
  refine (fold_push_spec (n := 252) _
    (fun d a => Bd r a (scale * Yahtzee.level V (countAt (210 + d)))) ?_ 252 le_rfl _ (by simp)).2
  intro d hd out _ _
  exact bests_spec hv (210 + d) (by omega)

/-! ## Boxes and scores -/

/-- The number of a box in `YahtzeeCompute.lean`. -/
def boxNum : Box → ℕ
  | .ones => 0 | .twos => 1 | .threes => 2 | .fours => 3 | .fives => 4 | .sixes => 5
  | .threeKind => 6 | .fourKind => 7 | .fullHouse => 8 | .smallStraight => 9
  | .largeStraight => 10 | .yahtzee => 11 | .chance => 12

def boxAt : ℕ → Box
  | 0 => .ones | 1 => .twos | 2 => .threes | 3 => .fours | 4 => .fives | 5 => .sixes
  | 6 => .threeKind | 7 => .fourKind | 8 => .fullHouse | 9 => .smallStraight
  | 10 => .largeStraight | 11 => .yahtzee | _ => .chance

theorem boxNum_lt (b : Box) : boxNum b < 13 := by cases b <;> decide
theorem boxAt_boxNum (b : Box) : boxAt (boxNum b) = b := by cases b <;> rfl
theorem boxNum_boxAt {i : ℕ} (hi : i < 13) : boxNum (boxAt i) = i := by
  interval_cases i <;> rfl
theorem boxNum_eq_iff {i : ℕ} (hi : i < 13) (b : Box) : boxNum b = i ↔ b = boxAt i :=
  ⟨fun h => by rw [← h, boxAt_boxNum], fun h => by rw [h, boxNum_boxAt hi]⟩

theorem scoreCounts_eq {i : ℕ} (hi : i < 13) (n : ℕ → ℕ) :
    scoreCounts i n = countScore (boxAt i) fun f => n f := by
  interval_cases i <;>
    simp [scoreCounts, countScore, boxAt, Counts.total, Counts.exactly, Counts.atLeast,
      Counts.run, Fin.sum_univ_six, Fin.exists_fin_succ, Fin.forall_fin_succ, or_assoc] <;>
    refine if_congr ?_ rfl rfl <;> tauto

theorem score_spec {i d : ℕ} (hi : i < 13) (hd : d < 252) :
    score i d = countScore (boxAt i) (countAt (210 + d)) := by
  have h1 : (i * 252 + d) / 252 = i := by omega
  have h2 : (i * 252 + d) % 252 = d := by omega
  rw [score, scoreTable, getElem!_ofFn _ _ (by omega)]
  simp only [h1, h2, firstFull]
  exact scoreCounts_eq hi _

theorem score_yahtzee {d : ℕ} (hd : d < 252) :
    score 11 d = 50 ↔ (countAt (210 + d)).exactly 5 := by
  rw [score_spec (by omega) hd]
  simp only [boxAt, countScore]
  split <;> simp_all

/-! ## States as numbers -/

def stateAt (opens upper flag : ℕ) : State where
  opens := Finset.univ.filter fun b => opens.testBit (boxNum b) = true
  upper := upper
  flag := decide (flag = 1)

/-- Numbers that describe a state. The Yahtzee box can't be both open and holding 50. -/
def Valid (opens upper flag : ℕ) : Prop :=
  opens < 8192 ∧ upper ≤ 63 ∧ flag ≤ 1 ∧ ¬ (opens.testBit 11 = true ∧ flag = 1)

/-- `next` bounds every valid state that has one fewer open box. -/
def Sound (r : Rounding) (scale : ℕ) (next : ℕ → ℕ) (opens : ℕ) : Prop :=
  ∀ i, opens.testBit i = true → ∀ u f, Valid (opens ^^^ 2 ^ i) u f →
    Bd r (next (slot (opens ^^^ 2 ^ i) u f)) (scale * future (stateAt (opens ^^^ 2 ^ i) u f))

theorem mem_stateAt {o u f : ℕ} {b : Box} :
    b ∈ (stateAt o u f).opens ↔ o.testBit (boxNum b) = true := by
  simp [stateAt]

theorem testBit_clear (o i j : ℕ) (h : o.testBit i = true) :
    (o ^^^ 2 ^ i).testBit j = (o.testBit j && decide (j ≠ i)) := by
  rw [Nat.testBit_xor, Nat.testBit_two_pow]
  by_cases hj : i = j
  · subst hj; simp [h]
  · simp [hj, Ne.symm hj]

theorem clear_lt {o i : ℕ} (h : o.testBit i = true) : o ^^^ 2 ^ i < o := by
  refine Nat.lt_of_testBit i ?_ h fun j hj => ?_
  · rw [testBit_clear o i i h]; simp
  · rw [testBit_clear o i j h]; simp [Nat.ne_of_gt hj]

theorem opens_nonempty {o u f : ℕ} (ho : o < 8192) (h0 : o ≠ 0) :
    (stateAt o u f).opens.Nonempty := by
  by_contra hcon
  refine h0 (Nat.eq_of_testBit_eq fun i => ?_)
  rw [Nat.zero_testBit]
  by_cases hi : i < 13
  · by_contra hb
    refine hcon ⟨boxAt i, mem_stateAt.2 ?_⟩
    rw [boxNum_boxAt hi]
    simpa using hb
  · exact Nat.testBit_lt_two_pow (lt_of_lt_of_le ho
      (le_trans (by norm_num : 8192 ≤ 2 ^ 13) (Nat.pow_le_pow_right (by omega) (by omega))))

/-- The numbers `bankValue` looks up describe the state after banking. -/
theorem stateAt_bank {o u f i d : ℕ} (hv : Valid o u f) (hi : i < 13) (hd : d < 252)
    (ho : o.testBit i = true) :
    let s := score i d
    let u' := if i < 6 then min 63 (u + s) else u
    let f' := if i = 11 then (if s = 50 then 1 else 0) else f
    Valid (o ^^^ 2 ^ i) u' f' ∧
      stateAt (o ^^^ 2 ^ i) u' f' = (stateAt o u f).bank (boxAt i) (countAt (210 + d)) := by
  intro s u' f'
  obtain ⟨h1, h2, h3, h4⟩ := hv
  have hs : s = countScore (boxAt i) (countAt (210 + d)) := score_spec hi hd
  constructor
  · refine ⟨(clear_lt ho).trans h1, ?_, ?_, ?_⟩
    · simp only [u']; split <;> omega
    · simp only [f']; split
      · split <;> omega
      · exact h3
    · rintro ⟨hb, hf⟩
      rw [testBit_clear o i 11 ho] at hb
      simp only [Bool.and_eq_true, decide_eq_true_eq] at hb
      simp only [f', Ne.symm hb.2, ite_false] at hf
      exact h4 ⟨hb.1, hf⟩
  · have hup : boxAt i ∈ upperBoxes ↔ i < 6 := by interval_cases i <;> decide
    have hy : boxAt i = .yahtzee ↔ i = 11 := by interval_cases i <;> decide
    unfold stateAt State.bank
    simp only [State.mk.injEq]
    refine ⟨?_, ?_, ?_⟩
    · ext b
      simp only [Finset.mem_filter, Finset.mem_univ, true_and, Finset.mem_erase,
        testBit_clear o i _ ho, Bool.and_eq_true, decide_eq_true_eq, ne_eq, boxNum_eq_iff hi]
      exact and_comm
    · simp only [hup, u', hs]
    · by_cases h11 : i = 11
      · subst h11
        have e : countScore .yahtzee (countAt (210 + d)) = s := hs.symm
        simp only [f', boxAt, ite_true, e]
        by_cases h50 : s = 50 <;> simp [h50]
      · simp only [f', h11, hy, ite_false]

/-! ## Banking -/

theorem bankValue_spec {r scale next o u f i d} (hs : Sound r scale next o) (hv : Valid o u f)
    (hi : i < 13) (hd : d < 252) (ho : o.testBit i = true) :
    Bd r (bankValue scale next o u f d i) (scale * (countScore (boxAt i) (countAt (210 + d)) +
      future ((stateAt o u f).bank (boxAt i) (countAt (210 + d))))) := by
  have hb : bitTable[i]! = 2 ^ i := getElem!_ofFn _ _ hi
  obtain ⟨h1, h2⟩ := stateAt_bank hv hi hd ho
  have h3 := hs i ho _ _ h1
  rw [h2] at h3
  have h4 := (Bd.exact r (score i d * scale)).add h3
  simp only [bankValue, hb]
  convert h4 using 1
  rw [score_spec hi hd]
  push_cast
  ring

/-- What a left-to-right maximum over the open boxes finds. -/
theorem fold_max_spec (o : ℕ) (val : ℕ → ℕ) (n : ℕ) :
    let m := Nat.fold n (fun i _ best => if o.testBit i then max best (val i) else best) 0
    (∀ i < n, o.testBit i = true → val i ≤ m) ∧
      (m = 0 ∨ ∃ i < n, o.testBit i = true ∧ m = val i) := by
  induction n with
  | zero => simp
  | succ n ih =>
    simp only [Nat.fold_succ] at *
    set m := Nat.fold n (fun i _ best => if o.testBit i then max best (val i) else best) 0
    obtain ⟨h1, h2⟩ := ih
    by_cases hb : o.testBit n = true
    · simp only [hb, ite_true]
      refine ⟨fun i hi hib => ?_, ?_⟩
      · rcases Nat.lt_succ_iff_lt_or_eq.1 hi with h | h
        · exact (h1 i h hib).trans (le_max_left _ _)
        · subst h; exact le_max_right _ _
      · rcases le_total m (val n) with h | h
        · exact .inr ⟨n, by omega, hb, max_eq_right h⟩
        · rw [max_eq_left h]
          exact h2.imp id fun ⟨i, hi, h⟩ => ⟨i, by omega, h⟩
    · simp only [hb]
      refine ⟨fun i hi hib => ?_, h2.imp id fun ⟨i, hi, h⟩ => ⟨i, by omega, h⟩⟩
      rcases Nat.lt_succ_iff_lt_or_eq.1 hi with h | h
      · exact h1 i h hib
      · subst h; exact absurd hib hb

theorem finals_spec {r scale next o u f} (hs : Sound r scale next o) (hv : Valid o u f)
    (more : (stateAt o u f).opens.Nonempty) :
    Bounds5 r scale (finals scale next o u f) (finalValue (stateAt o u f) more) := by
  refine (fold_push_spec (n := 252) _
    (fun d a => Bd r a (scale * finalValue (stateAt o u f) more (countAt (210 + d))))
    ?_ 252 le_rfl _ (by simp)).2
  intro d hd out _ _
  set c := countAt (210 + d) with hc
  set bonus := if (decide (f = 1) && decide (score 11 d = 50)) = true then 100 * scale else 0
    with hbonus
  obtain ⟨hall, hatt⟩ := fold_max_spec o (bankValue scale next o u f d) 13
  set m := Nat.fold 13 (fun i _ best =>
    if o.testBit i then max best (bankValue scale next o u f d i) else best) 0
  have hgain (b : Box) : (gain (stateAt o u f) b c : ℚ) * scale =
      countScore b c * scale + bonus := by
    have e : ((stateAt o u f).flag = true ∧ c.exactly 5) ↔
        (decide (f = 1) && decide (score 11 d = 50)) = true := by
      simp only [stateAt, Bool.and_eq_true, decide_eq_true_eq, score_yahtzee hd, hc]
    simp only [gain, e, hbonus]
    split <;> push_cast <;> ring
  have each (i : ℕ) (hi : i < 13) (ho : o.testBit i = true) :
      Bd r (bonus + bankValue scale next o u f d i) (scale * (gain (stateAt o u f) (boxAt i) c +
        future ((stateAt o u f).bank (boxAt i) c))) := by
    have := (Bd.exact r bonus).add (bankValue_spec hs hv hi hd ho)
    convert this using 1
    rw [mul_add, mul_comm (scale : ℚ) (gain _ _ _), hgain]
    ring
  have hmem (i : ℕ) (hi : i < 13) (ho : o.testBit i = true) : boxAt i ∈ (stateAt o u f).opens :=
    mem_stateAt.2 (by rwa [boxNum_boxAt hi])
  have hscale : (0 : ℚ) ≤ scale := Nat.cast_nonneg _
  have hle (i : ℕ) (hi : i < 13) (ho : o.testBit i = true) :
      (scale : ℚ) * (gain (stateAt o u f) (boxAt i) c + future ((stateAt o u f).bank (boxAt i) c)) ≤
        scale * finalValue (stateAt o u f) more c :=
    mul_le_mul_of_nonneg_left (Finset.le_sup'
      (fun b => (gain (stateAt o u f) b c : ℚ) + future ((stateAt o u f).bank b c))
      (hmem i hi ho)) hscale
  change Bd r (bonus + m) _
  cases r with
  | up =>
    obtain ⟨b, hb, he⟩ := Finset.exists_mem_eq_sup' more
      (fun b => (gain (stateAt o u f) b c : ℚ) + future ((stateAt o u f).bank b c))
    have ho := mem_stateAt.1 hb
    have h := each _ (boxNum_lt b) ho
    rw [boxAt_boxNum] at h
    have hm : ((bonus + bankValue scale next o u f d (boxNum b) : ℕ) : ℚ) ≤ (bonus + m : ℕ) := by
      exact_mod_cast Nat.add_le_add_left (hall _ (boxNum_lt b) ho) _
    simp only [Bd, finalValue] at *
    rw [he]
    exact h.trans hm
  | down =>
    have pick : ∃ i < 13, o.testBit i = true ∧ m ≤ bankValue scale next o u f d i := by
      rcases hatt with h | ⟨i, hi, ho, h⟩
      · obtain ⟨b, hb⟩ := more
        exact ⟨boxNum b, boxNum_lt b, mem_stateAt.1 hb, by omega⟩
      · exact ⟨i, hi, ho, h.le⟩
    obtain ⟨i, hi, ho, h⟩ := pick
    have hm : ((bonus + m : ℕ) : ℚ) ≤ (bonus + bankValue scale next o u f d i : ℕ) := by
      exact_mod_cast Nat.add_le_add_left h _
    exact hm.trans ((each i hi ho).trans (hle i hi ho))

/-! ## The entry -/

theorem entry_spec {r scale next o u f} (hs : Sound r scale next o) (hv : Valid o u f) :
    Bd r (entry r scale next o u f) (scale * future (stateAt o u f)) := by
  by_cases h0 : o = 0
  · subst h0
    have hn : ¬ (stateAt 0 u f).opens.Nonempty := by
      rintro ⟨b, hb⟩
      simp [mem_stateAt] at hb
    rw [future_of_closed _ hn, entry, ite_eq_left rfl]
    have hu : 63 ≤ (stateAt 0 u f).upper ↔ u = 63 := by
      have := hv.2.1
      simp only [stateAt]; omega
    simp only [hu]
    split
    · convert Bd.exact r (35 * scale) using 1
      push_cast; ring
    · convert Bd.exact r 0 using 1
      simp
  · have more := opens_nonempty (u := u) (f := f) hv.1 h0
    have h1 := sums_spec (level_spec (level_spec (finals_spec hs hv more))) 461 (by omega)
    have z : countAt (461 - 461) = 0 := by
      funext g; fin_cases g <;> decide +kernel
    have zs : (0 : Counts).size = 0 := by simp [Counts.size]
    rw [z, zs] at h1
    have h2 := h1.div (d := 7776) (by norm_num)
    rw [entry, ite_eq_right h0, future_of_open _ more]
    convert h2 using 1
    push_cast
    ring

theorem entry_down {scale next o u f} (hs : Sound .down scale next o) (hv : Valid o u f) :
    (entry .down scale next o u f : ℚ) ≤ scale * future (stateAt o u f) := entry_spec hs hv

theorem entry_up {scale next o u f} (hs : Sound .up scale next o) (hv : Valid o u f) :
    scale * future (stateAt o u f) ≤ (entry .up scale next o u f : ℚ) := entry_spec hs hv

end Yahtzee
