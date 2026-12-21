import Mathlib.Algebra.Order.Interval.Finset.Basic
import Mathlib.Data.Pi.Interval
import Mathlib.Tactic.Ring
import YahtzeeProof.Optimal

/-!
# Dice shortcuts

Only the number of dice showing each face matters. This file replaces ordered dice by face
counts, sets of held dice by smaller face counts, and a roll of several dice by rolling them
one at a time.
-/

namespace Yahtzee

/-- How many dice show each face. -/
abbrev Counts := Fin 6 → ℕ

/-- The number of dice counted. -/
def Counts.size (c : Counts) : ℕ := ∑ f, c f

def countsOf (d : Dice) : Counts := howMany d

/-- Face counts of the held dice only. -/
def heldCounts (d : Dice) (keep : Finset (Fin 5)) : Counts :=
  fun f => (keep.filter fun i => d i = f).card

/-! ## Scores depend only on counts -/

def Counts.total (c : Counts) : ℕ := ∑ f : Fin 6, ((f : ℕ) + 1) * c f
def Counts.exactly (n : ℕ) (c : Counts) : Prop := ∃ f, c f = n
def Counts.atLeast (n : ℕ) (c : Counts) : Prop := ∃ f, n ≤ c f
def Counts.run (length : ℕ) (c : Counts) : Prop :=
  ∃ start : Fin 6, (start : ℕ) + length ≤ 6 ∧
    ∀ f : Fin 6, start ≤ f → (f : ℕ) < start + length → 0 < c f

instance (n c) : Decidable (Counts.exactly n c) := by unfold Counts.exactly; infer_instance
instance (n c) : Decidable (Counts.atLeast n c) := by unfold Counts.atLeast; infer_instance
instance (n c) : Decidable (Counts.run n c) := by unfold Counts.run; infer_instance

/-- `boxScore`, computed from face counts. -/
def countScore (b : Box) (c : Counts) : ℕ :=
  match b with
  | .ones => 1 * c 0
  | .twos => 2 * c 1
  | .threes => 3 * c 2
  | .fours => 4 * c 3
  | .fives => 5 * c 4
  | .sixes => 6 * c 5
  | .threeKind => if c.atLeast 3 then c.total else 0
  | .fourKind => if c.atLeast 4 then c.total else 0
  | .fullHouse => if (c.exactly 3 ∧ c.exactly 2) ∨ c.exactly 5 then 25 else 0
  | .smallStraight => if c.run 4 then 30 else 0
  | .largeStraight => if c.run 5 then 40 else 0
  | .yahtzee => if c.exactly 5 then 50 else 0
  | .chance => c.total

theorem sumOfDice_eq (d : Dice) : sumOfDice d = (countsOf d).total := by
  unfold sumOfDice Counts.total countsOf howMany
  rw [← Finset.sum_fiberwise_of_maps_to (s := Finset.univ) (t := Finset.univ) (g := d)
    (fun _ _ => Finset.mem_univ _)]
  refine Finset.sum_congr rfl fun f _ => ?_
  rw [Finset.sum_congr rfl (g := fun _ => (f : ℕ) + 1)
    (fun i hi => by rw [(Finset.mem_filter.1 hi).2]), Finset.sum_const, smul_eq_mul, mul_comm]

theorem countScore_countsOf (b : Box) (d : Dice) : countScore b (countsOf d) = boxScore b d := by
  cases b <;> simp only [countScore, boxScore, ← sumOfDice_eq] <;> rfl

/-! ## Sizes -/

theorem size_heldCounts (d : Dice) (keep : Finset (Fin 5)) :
    (heldCounts d keep).size = keep.card :=
  (Finset.card_eq_sum_card_fiberwise (f := d) (t := Finset.univ)
    (fun _ _ => Finset.mem_coe.2 (Finset.mem_univ _))).symm

theorem heldCounts_univ (d : Dice) : heldCounts d Finset.univ = countsOf d := rfl

theorem size_countsOf (d : Dice) : (countsOf d).size = 5 := by
  rw [← heldCounts_univ, size_heldCounts]; rfl

theorem heldCounts_le (d : Dice) (keep : Finset (Fin 5)) : heldCounts d keep ≤ countsOf d :=
  fun _ => Finset.card_le_card (Finset.filter_subset_filter _ (Finset.subset_univ _))

/-! ## Rolling one die at a time -/

/-- Average of `v` after throwing `n` more dice, one at a time, on top of counts `h`. -/
def throwMean (v : Counts → ℚ) : ℕ → Counts → ℚ
  | 0, h => v h
  | n + 1, h => (∑ f : Fin 6, throwMean v n (h + Pi.single f 1)) / 6

/-- Averaging over all rolls is unchanged if one die is rolled again by itself. -/
theorem mean_update (F : Dice → ℚ) (j : Fin 5) :
    mean F = mean fun r => (∑ x : Fin 6, F (Function.update r j x)) / 6 := by
  have key : ∑ p : Dice × Fin 6, F (Function.update p.1 j p.2) = ∑ p : Dice × Fin 6, F p.1 := by
    refine Fintype.sum_equiv
      (Function.Involutive.toPerm (fun p : Dice × Fin 6 => (Function.update p.1 j p.2, p.1 j)) ?_)
      _ _ (fun p => rfl)
    intro p
    simp
  rw [Fintype.sum_prod_type, Fintype.sum_prod_type] at key
  simp only [Finset.sum_const, Finset.card_univ, Fintype.card_fin, nsmul_eq_mul] at key
  rw [← Finset.mul_sum] at key
  unfold mean
  rw [← Finset.sum_div, key]
  push_cast
  ring

theorem mean_sum (g : Fin 6 → Dice → ℚ) :
    mean (fun r => (∑ x, g x r) / 6) = (∑ x, mean (g x)) / 6 := by
  unfold mean
  rw [← Finset.sum_div, Finset.sum_comm, ← Finset.sum_div]
  ring

theorem mean_reroll_compl (v : Counts → ℚ) (thrown : Finset (Fin 5)) :
    ∀ d : Dice, mean (fun r => v (countsOf (reroll d thrownᶜ r))) =
      throwMean v thrown.card (heldCounts d thrownᶜ) := by
  induction thrown using Finset.induction_on with
  | empty =>
    intro d
    have h (r : Dice) : reroll d Finset.univ r = d := by ext; simp [reroll]
    simp only [Finset.compl_empty, h, Finset.card_empty, throwMean, heldCounts_univ]
    simp [mean]
  | insert j s hj ih =>
    intro d
    have h1 (r : Dice) (x : Fin 6) :
        reroll d (insert j s)ᶜ (Function.update r j x) = reroll (Function.update d j x) sᶜ r := by
      funext i
      by_cases hi : i = j
      · subst hi; simp [reroll, hj]
      · simp [reroll, hi]
    have h2 (x : Fin 6) :
        heldCounts (Function.update d j x) sᶜ = heldCounts d (insert j s)ᶜ + Pi.single x 1 := by
      have hs : sᶜ = insert j (insert j s)ᶜ := by
        ext i; by_cases hi : i = j
        · subst hi; simp [hj]
        · simp [hi]
      funext f
      have hc : ((insert j s)ᶜ.filter fun i => Function.update d j x i = f) =
          (insert j s)ᶜ.filter fun i => d i = f := by
        refine Finset.filter_congr fun i hi => ?_
        have : i ≠ j := fun e => by subst e; simp at hi
        rw [Function.update_of_ne this]
      simp only [heldCounts, Pi.add_apply]
      rw [hs, Finset.filter_insert, Function.update_self, hc]
      by_cases hf : x = f
      · subst hf
        rw [ite_eq_left rfl, Finset.card_insert_of_notMem (by simp), Pi.single_eq_same]
      · rw [ite_eq_right hf, Pi.single_eq_of_ne (Ne.symm hf), add_zero]
    rw [mean_update _ j]
    simp only [h1]
    rw [mean_sum, Finset.card_insert_of_notMem hj]
    simp only [throwMean, ih, h2]

/-- Rerolling the dice not held is the same as throwing that many dice one at a time. -/
theorem mean_reroll (v : Counts → ℚ) (d : Dice) (keep : Finset (Fin 5)) :
    mean (fun r => v (countsOf (reroll d keep r))) =
      throwMean v (5 - keep.card) (heldCounts d keep) := by
  have h := mean_reroll_compl v keepᶜ d
  rwa [compl_compl, Finset.card_compl, Fintype.card_fin] at h

theorem mean_roll (v : Counts → ℚ) : mean (fun r => v (countsOf r)) = throwMean v 5 0 := by
  have h := mean_reroll v (fun _ => 0) ∅
  have e (r : Dice) : reroll (fun _ => 0) ∅ r = r := by ext; simp [reroll]
  have z : heldCounts (fun _ => 0) ∅ = 0 := by funext f; simp [heldCounts]
  simpa only [e, z, Finset.card_empty, Nat.sub_zero] using h

/-! ## Choosing what to hold -/

/-- Best average over every hold contained in `c`, throwing the remaining dice. -/
def level (v : Counts → ℚ) (c : Counts) : ℚ :=
  (Finset.Icc 0 c).sup' ⟨c, Finset.mem_Icc.2 ⟨fun _ => Nat.zero_le _, le_rfl⟩⟩
    fun h => throwMean v (5 - h.size) h

/-- Every smaller face count is the count of some set of held dice. -/
theorem exists_keep (d : Dice) (h : Counts) (hh : h ≤ countsOf d) :
    ∃ keep, heldCounts d keep = h := by
  choose s hs hc using fun f =>
    Finset.exists_subset_card_eq (s := Finset.univ.filter fun i => d i = f) (hh f)
  refine ⟨Finset.univ.biUnion s, funext fun f => ?_⟩
  rw [← hc f, heldCounts]
  congr 1
  ext i
  simp only [Finset.mem_filter, Finset.mem_biUnion, Finset.mem_univ, true_and]
  constructor
  · rintro ⟨⟨g, hg⟩, rfl⟩
    have : d i = g := (Finset.mem_filter.1 (hs g hg)).2
    rwa [this]
  · exact fun hi => ⟨⟨f, hi⟩, (Finset.mem_filter.1 (hs f hi)).2⟩

theorem max_keep_eq_level (v : Counts → ℚ) (d : Dice) :
    (Finset.univ : Finset (Finset (Fin 5))).sup' Finset.univ_nonempty
      (fun keep => mean fun r => v (countsOf (reroll d keep r))) = level v (countsOf d) := by
  apply le_antisymm
  · refine Finset.sup'_le _ _ fun keep _ => ?_
    rw [mean_reroll, ← size_heldCounts d keep]
    exact Finset.le_sup' (fun h : Counts => throwMean v (5 - h.size) h)
      (Finset.mem_Icc.2 ⟨fun _ => Nat.zero_le _, heldCounts_le d keep⟩)
  · refine Finset.sup'_le _ _ fun h hh => ?_
    obtain ⟨keep, rfl⟩ := exists_keep d h (Finset.mem_Icc.1 hh).2
    rw [size_heldCounts, ← mean_reroll]
    exact Finset.le_sup' (fun keep => mean fun r => v (countsOf (reroll d keep r)))
      (Finset.mem_univ keep)

/-- Holding all five dice is one of the choices, so an extra reroll never hurts. -/
theorem le_level (v : Counts → ℚ) (d : Dice) : v (countsOf d) ≤ level v (countsOf d) :=
  calc v (countsOf d) = throwMean v (5 - (countsOf d).size) (countsOf d) := by
        rw [size_countsOf]; rfl
    _ ≤ level v (countsOf d) :=
        Finset.le_sup' (fun h : Counts => throwMean v (5 - h.size) h)
          (Finset.mem_Icc.2 ⟨fun _ => Nat.zero_le _, le_rfl⟩)

/-! ## Adding a constant -/

theorem throwMean_add (a : ℚ) (v : Counts → ℚ) :
    ∀ n h, throwMean (fun c => a + v c) n h = a + throwMean v n h
  | 0, _ => rfl
  | n + 1, h => by
    simp only [throwMean, throwMean_add a v n, Finset.sum_add_distrib, Finset.sum_const,
      Finset.card_univ, Fintype.card_fin, nsmul_eq_mul]
    push_cast
    ring

theorem level_add (a : ℚ) (v : Counts → ℚ) (c : Counts) :
    level (fun c => a + v c) c = a + level v c := by
  unfold level
  simp only [throwMean_add]
  exact (Finset.apply_sup'_eq_sup'_comp _ (a + ·) fun x y => (max_add_add_left a x y).symm).symm

end Yahtzee
