import YahtzeeProof

/-!
# Worked examples

Known answers that the definitions must reproduce. The public theorems don't use this file.
-/

namespace Yahtzee.Tests

/-- Dice written the way people read them, such as `dice ![1, 1, 3, 4, 6]`. -/
def dice (faces : Fin 5 → ℕ) : Dice := fun i => Fin.ofNat 6 (faces i - 1)

/-! ## Scores, from `tools/test-engine.js` -/

example : boxScore .ones (dice ![1, 1, 3, 4, 6]) = 2 := by decide
example : boxScore .sixes (dice ![6, 6, 6, 2, 1]) = 18 := by decide
example : boxScore .threeKind (dice ![4, 4, 4, 2, 1]) = 15 := by decide
example : boxScore .threeKind (dice ![4, 4, 2, 2, 1]) = 0 := by decide
example : boxScore .fourKind (dice ![5, 5, 5, 5, 2]) = 22 := by decide
example : boxScore .fullHouse (dice ![3, 3, 3, 6, 6]) = 25 := by decide
example : boxScore .fullHouse (dice ![3, 3, 6, 6, 1]) = 0 := by decide
example : boxScore .fullHouse (dice ![2, 2, 2, 2, 2]) = 25 := by decide
example : boxScore .smallStraight (dice ![1, 2, 3, 4, 6]) = 30 := by decide
example : boxScore .smallStraight (dice ![2, 3, 4, 5, 5]) = 30 := by decide
example : boxScore .smallStraight (dice ![1, 2, 3, 5, 6]) = 0 := by decide
example : boxScore .largeStraight (dice ![1, 2, 3, 4, 5]) = 40 := by decide
example : boxScore .largeStraight (dice ![2, 3, 4, 5, 6]) = 40 := by decide
example : boxScore .largeStraight (dice ![1, 2, 3, 4, 4]) = 0 := by decide
example : boxScore .yahtzee (dice ![6, 6, 6, 6, 6]) = 50 := by decide
example : boxScore .chance (dice ![6, 6, 6, 6, 6]) = 30 := by decide

/-! ## Bonuses -/

def fours : Dice := dice ![4, 4, 4, 4, 4]

/-- A full card with `n` points in Ones and nothing anywhere else. -/
def upperCard (n : ℕ) : Card where
  box b := some (if b = .ones then n else 0)
  extra := 0

-- The 35 points need 63, and are paid once however far past 63 the total goes.
example : (upperCard 62).total = 62 := by decide
example : (upperCard 63).total = 98 := by decide
example : (upperCard 105).total = 140 := by decide

-- An extra Yahtzee counts only when the Yahtzee box already holds 50.
example : ((Card.empty.bank .yahtzee fours).bank .chance fours).extra = 1 := by decide
example : ((Card.empty.bank .yahtzee fours).bank .chance fours).total = 170 := by decide
example : ((Card.onlyOpen {.chance}).bank .chance fours).extra = 0 := by decide
example : ((Card.empty.bank .chance fours).bank .yahtzee fours).extra = 0 := by decide

end Yahtzee.Tests
