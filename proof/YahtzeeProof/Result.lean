import YahtzeeProof.Run.Lower
import YahtzeeProof.Run.Upper
import YahtzeeProof.Bounds

/-!
# The best possible expected score

Under the rules in `Rules.lean` and `Strategy.lean`, the best expected score of a whole game is
254.143778 to six decimals.
-/

namespace Yahtzee

open Compute

theorem stateOf_empty : stateOf Card.empty = stateAt 8191 0 0 := by
  simp only [stateOf, stateAt, State.mk.injEq]; decide

theorem bestFromCard_empty : bestFromCard Card.empty = future (stateAt 8191 0 0) := by
  have hp : Card.empty.points = 0 := by decide
  rw [bestFromCard_eq, hp, stateOf_empty]
  simp

theorem valid_empty : Valid 8191 0 0 := ⟨by omega, by omega, by omega, by decide⟩

theorem best_le : bestFromCard Card.empty ≤ 34110600530 / 2 ^ 27 := by
  have h := build_up (scale := 2 ^ 27) (n := 2 ^ 20) valid_empty (by decide)
  rw [(readings_eq upper_readings).1] at h
  rw [bestFromCard_empty, le_div_iff₀ (by norm_num)]
  push_cast at h
  linarith

theorem le_best : 34110600494 / 2 ^ 27 ≤ bestFromCard Card.empty := by
  have h := build_down (scale := 2 ^ 27) (n := 2 ^ 20) valid_empty (by decide)
  rw [(readings_eq lower_readings).1] at h
  rw [bestFromCard_empty, div_le_iff₀ (by norm_num)]
  push_cast at h
  linarith

/-- **No strategy averages more than 254.14377846 points**, however it uses the history. -/
theorem no_strategy_beats (σ : Strategy) : expectedScore σ ≤ 34110600530 / 2 ^ 27 :=
  (scoreFromCard_le_best σ [] Card.empty).trans best_le

/-- **Some strategy averages at least 254.14377819 points.** -/
theorem some_strategy_reaches : ∃ σ : Strategy, 34110600494 / 2 ^ 27 ≤ expectedScore σ :=
  let ⟨σ, h⟩ := exists_optimal
  ⟨σ, le_best.trans_eq (h [] Card.empty).symm⟩

/-- The best expected score rounds to 254.143778. -/
theorem optimum_to_six_places :
    254.1437775 < bestFromCard Card.empty ∧ bestFromCard Card.empty < 254.1437785 :=
  ⟨lt_of_lt_of_le (by norm_num) le_best, lt_of_le_of_lt best_le (by norm_num)⟩

end Yahtzee
