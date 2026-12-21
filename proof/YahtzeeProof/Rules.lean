import Mathlib.Algebra.BigOperators.Fin
import Mathlib.Data.Fintype.BigOperators
import Mathlib.Tactic.DeriveFintype

/-!
# The rules of this game

Everything the proof says is about the game described here and in `Strategy.lean`.
Lean can't check that this is the right game, so these two files are written to be read.

These are the rules of the game in this repository. They differ from the official rules in
how an extra Yahtzee may be scored.
-/

namespace Yahtzee

/-- Five dice. Each holds a number from 0 to 5, and the face it shows is that number plus one. -/
abbrev Dice := Fin 5 → Fin 6

/-- The thirteen boxes on a scorecard. -/
inductive Box
  | ones | twos | threes | fours | fives | sixes
  | threeKind | fourKind | fullHouse | smallStraight | largeStraight | yahtzee | chance
  deriving DecidableEq, Fintype

/-- How many dice show face `f + 1`. -/
def howMany (d : Dice) (f : Fin 6) : ℕ := (Finset.univ.filter fun i => d i = f).card

/-- The sum of all five dice. -/
def sumOfDice (d : Dice) : ℕ := ∑ i, ((d i : ℕ) + 1)

/-- Some face appears exactly `n` times. -/
def hasExactly (n : ℕ) (d : Dice) : Prop := ∃ f, howMany d f = n

/-- Some face appears at least `n` times. -/
def hasAtLeast (n : ℕ) (d : Dice) : Prop := ∃ f, n ≤ howMany d f

/-- The dice contain `length` faces in a row. -/
def hasRun (length : ℕ) (d : Dice) : Prop :=
  ∃ start : Fin 6, (start : ℕ) + length ≤ 6 ∧
    ∀ f : Fin 6, start ≤ f → (f : ℕ) < start + length → 0 < howMany d f

/-- All five dice match. -/
def fiveOfAKind (d : Dice) : Prop := hasExactly 5 d

instance (n d) : Decidable (hasExactly n d) := by unfold hasExactly; infer_instance
instance (n d) : Decidable (hasAtLeast n d) := by unfold hasAtLeast; infer_instance
instance (n d) : Decidable (hasRun n d) := by unfold hasRun; infer_instance
instance (d) : Decidable (fiveOfAKind d) := by unfold fiveOfAKind; infer_instance

/-- What the dice score in each box. Five of a kind also counts as a full house. -/
def boxScore (b : Box) (d : Dice) : ℕ :=
  match b with
  | .ones => 1 * howMany d 0
  | .twos => 2 * howMany d 1
  | .threes => 3 * howMany d 2
  | .fours => 4 * howMany d 3
  | .fives => 5 * howMany d 4
  | .sixes => 6 * howMany d 5
  | .threeKind => if hasAtLeast 3 d then sumOfDice d else 0
  | .fourKind => if hasAtLeast 4 d then sumOfDice d else 0
  | .fullHouse => if (hasExactly 3 d ∧ hasExactly 2 d) ∨ fiveOfAKind d then 25 else 0
  | .smallStraight => if hasRun 4 d then 30 else 0
  | .largeStraight => if hasRun 5 d then 40 else 0
  | .yahtzee => if fiveOfAKind d then 50 else 0
  | .chance => sumOfDice d

/-- A scorecard: the points in each filled box (`none` means still open), and how many extra
Yahtzees have been scored. -/
@[ext] structure Card where
  box : Box → Option ℕ
  extra : ℕ

/-- The card at the start of a game. -/
def Card.empty : Card where
  box _ := none
  extra := 0

/-- A card where only the boxes in `s` are open, and every other box was filled with 0. -/
def Card.onlyOpen (s : Finset Box) : Card where
  box b := if b ∈ s then none else some 0
  extra := 0

/-- A box is open if nothing has been written in it. -/
def Card.isOpen (c : Card) (b : Box) : Prop := c.box b = none

instance (c : Card) (b) : Decidable (c.isOpen b) := by unfold Card.isOpen; infer_instance

/-- All the open boxes. -/
def Card.openBoxes (c : Card) : Finset Box := Finset.univ.filter fun b => c.isOpen b

/-- Write the score for dice `d` in box `b`. If they are five of a kind and the Yahtzee box
already holds 50, this is also an extra Yahtzee, whichever box is used. -/
def Card.bank (c : Card) (b : Box) (d : Dice) : Card where
  box := Function.update c.box b (some (boxScore b d))
  extra := c.extra + if fiveOfAKind d ∧ c.box .yahtzee = some 50 then 1 else 0

/-- The six boxes that count toward the upper bonus. -/
def upperBoxes : Finset Box := {.ones, .twos, .threes, .fours, .fives, .sixes}

/-- Points written in the upper boxes so far. -/
def Card.upperTotal (c : Card) : ℕ := ∑ b ∈ upperBoxes, (c.box b).getD 0

/-- The score of a card: its boxes, 35 more if the upper boxes reach 63, and 100 for each
extra Yahtzee. -/
def Card.total (c : Card) : ℕ :=
  ∑ b, (c.box b).getD 0 + (if 63 ≤ c.upperTotal then 35 else 0) + 100 * c.extra

end Yahtzee
