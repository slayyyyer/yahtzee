import YahtzeeProof.Entry

/-!
# One open box

With a single box open, every division is exact at scale `6 ^ 15`, so the lower and upper
bounds meet and give the exact value.
-/

namespace Yahtzee

open Compute

/-- Table values for a full card: 35 points if the upper total reached 63. -/
def finished (scale j : ℕ) : ℕ := if j / 2 = 63 then 35 * scale else 0

theorem sound_finished (r : Rounding) (scale i : ℕ) :
    Sound r scale (finished scale) (2 ^ i) := by
  intro k hk u f hv
  have hik : i = k := by simpa [Nat.testBit_two_pow] using hk
  subst hik
  rw [Nat.xor_self] at hv ⊢
  have h := entry_spec (r := r) (scale := scale) (next := finished scale) (o := 0) (u := u) (f := f)
    (fun k hk => by simp at hk) hv
  have e : finished scale (slot 0 u f) = entry r scale (finished scale) 0 u f := by
    have h1 := hv.2.2.1
    have : slot 0 u f / 2 = u := by simp only [slot]; omega
    simp only [finished, this, entry, ite_true]
  rwa [e]

theorem stateOf_onlyOpen {i : ℕ} (hi : i < 13) :
    stateOf (Card.onlyOpen {boxAt i}) = stateAt (2 ^ i) 0 0 := by
  interval_cases i <;> simp only [stateOf, stateAt, State.mk.injEq] <;> decide

/-- The best expected score with one box open, from the two bounds. -/
theorem oneBox_eq {i N : ℕ} (hi : i < 13)
    (hd : entry .down (6 ^ 15) (finished (6 ^ 15)) (2 ^ i) 0 0 = N)
    (hu : entry .up (6 ^ 15) (finished (6 ^ 15)) (2 ^ i) 0 0 = N) :
    bestFromCard (Card.onlyOpen {boxAt i}) = N / 6 ^ 15 := by
  have hv : Valid (2 ^ i) 0 0 :=
    ⟨by interval_cases i <;> decide, by omega, by omega, by rintro ⟨-, h⟩; omega⟩
  have h1 := entry_down (sound_finished .down (6 ^ 15) i) hv
  have h2 := entry_up (sound_finished .up (6 ^ 15) i) hv
  rw [hd] at h1
  rw [hu] at h2
  have hp : (Card.onlyOpen {boxAt i}).points = 0 := by interval_cases i <;> decide
  rw [bestFromCard_eq, hp, stateOf_onlyOpen hi]
  have := le_antisymm h1 h2
  rw [this]
  push_cast
  field_simp
  ring

/-! ## Chance alone, without trusting the compiler

Chance adds up the dice, so each die can be treated by itself: a die worth less than the average
of a fresh roll should be rolled again. -/

/-- A value that adds `w f` for every die showing face `f`. -/
def linear (w : Fin 6 → ℚ) (c : Counts) : ℚ := ∑ f, w f * c f

theorem throwMean_linear (w : Fin 6 → ℚ) :
    ∀ n h, throwMean (linear w) n h = linear w h + n * ((∑ f, w f) / 6)
  | 0, h => by simp [throwMean]
  | n + 1, h => by
    have step (f : Fin 6) : linear w (h + Pi.single f 1) = linear w h + w f := by
      simp [linear, mul_add, Finset.sum_add_distrib, Pi.single_apply]
    simp only [throwMean, throwMean_linear w n, step, Finset.sum_add_distrib, Finset.sum_const,
      Finset.card_univ, Fintype.card_fin, nsmul_eq_mul]
    push_cast
    ring

theorem size_add_single (h : Counts) (f : Fin 6) : (h + Pi.single f 1).size = h.size + 1 := by
  simp [Counts.size, Finset.sum_add_distrib]

theorem throwMean_congr {V V' : Counts → ℚ} (hV : ∀ c, c.size = 5 → V c = V' c) :
    ∀ n h, h.size + n = 5 → throwMean V n h = throwMean V' n h
  | 0, h, hh => hV h hh
  | n + 1, h, hh => by
    simp only [throwMean]
    congr 1
    refine Finset.sum_congr rfl fun f _ => throwMean_congr hV n _ ?_
    rw [size_add_single]; omega

theorem size_mono {h c : Counts} (hh : h ≤ c) : h.size ≤ c.size :=
  Finset.sum_le_sum fun f _ => hh f

theorem level_congr {V V' : Counts → ℚ} (hV : ∀ c, c.size = 5 → V c = V' c) {c : Counts}
    (hc : c.size = 5) : Yahtzee.level V c = Yahtzee.level V' c := by
  refine Finset.sup'_congr _ rfl fun h hh => throwMean_congr hV _ _ ?_
  have := size_mono (Finset.mem_Icc.1 hh).2
  omega

/-- One reroll raises each die to at least the average of a fresh one. -/
theorem level_linear (w : Fin 6 → ℚ) {c : Counts} (hc : c.size = 5) :
    Yahtzee.level (linear w) c = linear (fun f => max (w f) ((∑ g, w g) / 6)) c := by
  set m := (∑ g, w g) / 6
  have value {h : Counts} (hh : h ≤ c) : throwMean (linear w) (5 - h.size) h =
      ∑ f, (w f * h f + m * ((c f : ℚ) - h f)) := by
    have hs : ((5 - h.size : ℕ) : ℚ) = ∑ f, ((c f : ℚ) - h f) := by
      rw [Nat.cast_sub (hc ▸ size_mono hh), Finset.sum_sub_distrib, ← hc]
      simp only [Counts.size, Nat.cast_sum]
    rw [throwMean_linear, hs, Finset.sum_add_distrib, ← Finset.mul_sum, linear, mul_comm m]
  apply le_antisymm
  · refine Finset.sup'_le _ _ fun h hh => ?_
    have hle := (Finset.mem_Icc.1 hh).2
    rw [value hle]
    refine Finset.sum_le_sum fun f _ => ?_
    have h1 : (h f : ℚ) ≤ c f := by exact_mod_cast hle f
    have h2 : (0 : ℚ) ≤ h f := Nat.cast_nonneg _
    nlinarith [mul_le_mul_of_nonneg_right (le_max_left (w f) m) h2,
      mul_le_mul_of_nonneg_right (le_max_right (w f) m) (sub_nonneg.2 h1)]
  · let h : Counts := fun f => if m ≤ w f then c f else 0
    have hle : h ≤ c := fun f => by simp only [h]; split <;> omega
    refine le_trans (le_of_eq ?_) (Finset.le_sup'
      (fun h : Counts => throwMean (linear w) (5 - h.size) h)
      (Finset.mem_Icc.2 ⟨fun _ => Nat.zero_le _, hle⟩))
    rw [value hle]
    refine Finset.sum_congr rfl fun f _ => ?_
    by_cases hf : m ≤ w f
    · simp [h, hf]
    · simp [h, hf, max_eq_right (not_le.1 hf).le]

/-- **With only Chance open, the best expected score is exactly 70/3.** -/
theorem chance_only : bestFromCard (Card.onlyOpen {.chance}) = 70 / 3 := by
  have hp : (Card.onlyOpen {.chance}).points = 0 := by decide
  have more : (stateOf (Card.onlyOpen {.chance})).opens.Nonempty := by decide
  have hopen : (stateOf (Card.onlyOpen {.chance})).opens = {.chance} := by decide
  have final : finalValue _ more = linear fun f => (f : ℚ) + 1 := by
    funext c
    have hclosed : ¬ ((stateOf (Card.onlyOpen {.chance})).bank .chance c).opens.Nonempty := by
      simp [State.bank, hopen]
    have hu : ((stateOf (Card.onlyOpen {.chance})).bank .chance c).upper = 0 := by
      simp only [State.bank]
      rw [ite_eq_right (by decide)]
      decide
    have hflag : (stateOf (Card.onlyOpen {.chance})).flag = false := by decide
    simp only [finalValue, hopen, Finset.sup'_singleton, gain, hflag, countScore, Counts.total,
      future_of_closed _ hclosed, hu, linear]
    push_cast
    simp
  have e1 {c : Counts} (hc : c.size = 5) := level_linear (fun f => (f : ℚ) + 1) hc
  rw [bestFromCard_eq, hp, future_of_open _ more, final,
    throwMean_congr (fun c hc => (level_congr (fun c hc => e1 hc) hc).trans (level_linear _ hc))
      5 0 (by simp [Counts.size]), throwMean_linear]
  simp only [linear, Fin.sum_univ_six, Pi.zero_apply]
  norm_num [max_def]

end Yahtzee
