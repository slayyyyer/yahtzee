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


/-! ## Playing -/

-- Held dice stay and the rest change. A die held once can be released later.
example (d r : Dice) : reroll d {0, 1} r 0 = d 0 ∧ reroll d {0, 1} r 2 = r 2 := by simp [reroll]
example (d r r' : Dice) : reroll (reroll d {0} r) {1} r' 0 = r' 0 := by simp [reroll]

/-- The first open box in the order of `Box`. -/
def firstOpen (c : Card) (h : c.openBoxes.Nonempty) : { b // c.isOpen b } :=
  match hf : [Box.ones, .twos, .threes, .fours, .fives, .sixes, .threeKind, .fourKind,
      .fullHouse, .smallStraight, .largeStraight, .yahtzee, .chance].find? (fun b => c.isOpen b) with
  | some b => ⟨b, by simpa using List.find?_some hf⟩
  | none => False.elim <| by
      obtain ⟨b, hb⟩ := h
      have := List.find?_eq_none.1 hf b (by cases b <;> decide)
      exact this (by simpa [Card.isOpen] using hb)

/-- Bank the first roll. -/
def bankFirst : Strategy := fun _ p hp => .bank (firstOpen p.card hp).1 (firstOpen p.card hp).2

/-- Hold `keep` while a reroll is left, then bank. -/
def alwaysHold (keep : Finset (Fin 5)) : Strategy := fun h p hp =>
  if hr : 0 < p.rerolls then .hold keep hr else bankFirst h p hp

/-- Only Chance is open. -/
abbrev chanceCard : Card := Card.onlyOpen {.chance}

theorem mean_const (x : ℚ) : mean (fun _ => x) = x := by
  simp [mean]

theorem mean_sumOfDice : mean (fun d => (sumOfDice d : ℚ)) = 35 / 2 := by native_decide

theorem chanceCard_open : chanceCard.openBoxes.Nonempty := by decide

theorem chanceCard_bank (d : Dice) :
    ¬ (chanceCard.bank .chance d).openBoxes.Nonempty ∧
      (chanceCard.bank .chance d).total = sumOfDice d := by
  constructor
  · rw [Card.openBoxes_bank]; decide
  · have h : ∀ b, ((chanceCard.bank .chance d).box b).getD 0 = if b = .chance then sumOfDice d else 0 := by
      intro b; cases b <;> simp [Card.bank, Card.onlyOpen, boxScore]
    simp [Card.total, Card.upperTotal, h, upperBoxes]
    simp [Card.bank, Card.onlyOpen]

theorem scoreFrom_bankFirst (h : List Event) (d : Dice) (n : ℕ) :
    scoreFrom bankFirst h ⟨chanceCard, d, n⟩ chanceCard_open = sumOfDice d := by
  have hb : (firstOpen chanceCard chanceCard_open).1 = .chance := by decide
  rw [scoreFrom]
  simp only [bankFirst, hb, (chanceCard_bank d).1, (chanceCard_bank d).2, dite_false]

-- Banking at once, holding everything and holding nothing all average 17.5 on Chance.
example : scoreFromCard bankFirst [] chanceCard = 35 / 2 := by
  rw [scoreFromCard, dite_eq_left chanceCard_open]
  simp only [scoreFrom_bankFirst, mean_sumOfDice]

theorem scoreFrom_alwaysHold_zero (keep) (h : List Event) (d : Dice) :
    scoreFrom (alwaysHold keep) h ⟨chanceCard, d, 0⟩ chanceCard_open = sumOfDice d := by
  have hb : (firstOpen chanceCard chanceCard_open).1 = .chance := by decide
  rw [scoreFrom]
  simp only [alwaysHold, lt_irrefl, dite_false, bankFirst, hb, (chanceCard_bank d).1,
    (chanceCard_bank d).2]

theorem scoreFrom_alwaysHold_succ (keep) (h : List Event) (d : Dice) (n : ℕ) :
    scoreFrom (alwaysHold keep) h ⟨chanceCard, d, n + 1⟩ chanceCard_open =
      mean fun r => scoreFrom (alwaysHold keep)
        (.rolled (reroll d keep r) :: .held keep :: h) ⟨chanceCard, reroll d keep r, n⟩
        chanceCard_open := by
  rw [scoreFrom]
  simp only [alwaysHold, Nat.succ_pos, dite_true, Nat.add_sub_cancel]

example : scoreFromCard (alwaysHold Finset.univ) [] chanceCard = 35 / 2 := by
  have hu (d r : Dice) : reroll d Finset.univ r = d := by ext; simp [reroll]
  rw [scoreFromCard, dite_eq_left chanceCard_open]
  simp only [scoreFrom_alwaysHold_succ _ _ _ 1, scoreFrom_alwaysHold_succ _ _ _ 0,
    scoreFrom_alwaysHold_zero, hu, mean_const, mean_sumOfDice]

example : scoreFromCard (alwaysHold ∅) [] chanceCard = 35 / 2 := by
  have hu (d r : Dice) : reroll d ∅ r = r := by ext; simp [reroll]
  rw [scoreFromCard, dite_eq_left chanceCard_open]
  simp only [scoreFrom_alwaysHold_succ _ _ _ 1, scoreFrom_alwaysHold_succ _ _ _ 0,
    scoreFrom_alwaysHold_zero, hu, mean_const, mean_sumOfDice]

/-! ## One open box: exact answers -/

open Compute

example : bestFromCard (Card.onlyOpen {.chance}) = 70 / 3 := chance_only

/-- Evaluate one box with compiled code. -/
macro "one_box" i:num n:term : tactic => `(tactic|
  (have h := oneBox_eq (i := $i) (N := $n) (by omega) (by native_decide) (by native_decide)
   simp only [boxAt] at h
   rw [h]
   norm_num))

example : bestFromCard (Card.onlyOpen {.ones}) = 455 / 216 := by one_box 0 (455 * 6 ^ 12)
example : bestFromCard (Card.onlyOpen {.sixes}) = 455 / 36 := by one_box 5 (455 * 6 ^ 13)
example : bestFromCard (Card.onlyOpen {.fullHouse}) = 11530925 / 1259712 := by
  one_box 8 (11530925 * 6 ^ 15 / 1259712)
example : bestFromCard (Card.onlyOpen {.largeStraight}) = 1598475995 / 153055008 := by
  one_box 10 (1598475995 * 6 ^ 15 / 153055008)
example : bestFromCard (Card.onlyOpen {.yahtzee}) = 8697425 / 3779136 := by
  one_box 11 (8697425 * 6 ^ 15 / 3779136)

/-! ## Two open boxes: brackets -/

theorem bracket {s : Finset Box} {o lo hi : ℕ} (hs : stateOf (Card.onlyOpen s) = stateAt o 0 0)
    (hp : (Card.onlyOpen s).points = 0) (hv : Valid o 0 0) (hn : slot o 0 0 < 2 ^ 20)
    (hlo : (build .down (2 ^ 27) (2 ^ 20))[slot o 0 0]! = lo)
    (hhi : (build .up (2 ^ 27) (2 ^ 20))[slot o 0 0]! = hi) :
    (lo : ℚ) / 2 ^ 27 ≤ bestFromCard (Card.onlyOpen s) ∧
      bestFromCard (Card.onlyOpen s) ≤ hi / 2 ^ 27 := by
  have h1 := build_down (scale := 2 ^ 27) hv hn
  have h2 := build_up (scale := 2 ^ 27) hv hn
  rw [hlo] at h1
  rw [hhi] at h2
  rw [bestFromCard_eq, hs, hp, div_le_iff₀ (by norm_num), le_div_iff₀ (by norm_num)]
  push_cast at *
  constructor <;> linarith

example : 26.45931463 < bestFromCard (Card.onlyOpen {.ones, .chance}) ∧
    bestFromCard (Card.onlyOpen {.ones, .chance}) < 26.45931467 := by
  have h := bracket (s := {.ones, .chance}) (o := 4097)
    (by simp only [stateOf, stateAt, State.mk.injEq]; decide) (by decide)
    ⟨by omega, by omega, by omega, by decide⟩ (by decide)
    (readings_eq lower_readings).2.1 (readings_eq upper_readings).2.1
  norm_num at h ⊢
  constructor <;> linarith [h.1, h.2]

example : 27.33755842 < bestFromCard (Card.onlyOpen {.yahtzee, .chance}) ∧
    bestFromCard (Card.onlyOpen {.yahtzee, .chance}) < 27.33755847 := by
  have h := bracket (s := {.yahtzee, .chance}) (o := 6144)
    (by simp only [stateOf, stateAt, State.mk.injEq]; decide) (by decide)
    ⟨by omega, by omega, by omega, by decide⟩ (by decide)
    (readings_eq lower_readings).2.2 (readings_eq upper_readings).2.2
  norm_num at h ⊢
  constructor <;> linarith [h.1, h.2]

end Yahtzee.Tests
