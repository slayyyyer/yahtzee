import Mathlib.Algebra.BigOperators.Field
import Mathlib.Algebra.Order.Field.Rat
import YahtzeeProof.Rules

/-!
# Playing the game

How a turn works, what a strategy is, and what its expected score means.
Like `Rules.lean`, this file is written to be read: Lean can't check that it is the right game.
-/

namespace Yahtzee

/-- A moment when the player must choose: their card, the dice on the table, and how many
rerolls are left this turn (2 after the first roll, 0 after the third). -/
structure Position where
  card : Card
  dice : Dice
  rerolls : ℕ

/-- The legal choices at a position. Score the dice in an open box, or, if a reroll is left,
hold any of the five dice and roll the rest. Dice held earlier in the turn may be rolled. -/
inductive Move (p : Position)
  | bank (b : Box) (open_ : p.card.isOpen b)
  | hold (keep : Finset (Fin 5)) (canReroll : 0 < p.rerolls)

/-- Something that happened in the game. `rolled` records all five dice after a roll. -/
inductive Event
  | rolled (d : Dice)
  | held (keep : Finset (Fin 5))
  | banked (b : Box)

/-- A strategy picks a legal move at every position of an unfinished game. It may use everything
that has happened so far, given as a list with the newest event first. -/
abbrev Strategy := List Event → (p : Position) → p.card.openBoxes.Nonempty → Move p

/-- The average of `f` over all 7,776 equally likely rolls of five dice. -/
def mean (f : Dice → ℚ) : ℚ := (∑ d, f d) / 7776

/-- The dice after a reroll: held dice stay, and the others come from the new roll `r`. -/
def reroll (d : Dice) (keep : Finset (Fin 5)) (r : Dice) : Dice :=
  fun i => if i ∈ keep then d i else r i

@[simp] theorem Card.mem_openBoxes {c : Card} {b : Box} : b ∈ c.openBoxes ↔ c.box b = none := by
  rw [Card.openBoxes, Finset.mem_filter]
  exact and_iff_right (Finset.mem_univ b)

theorem Card.openBoxes_bank (c : Card) (b : Box) (d : Dice) :
    (c.bank b d).openBoxes = c.openBoxes.erase b := by
  ext x
  by_cases hx : x = b <;> simp [Card.bank, hx]

theorem Card.card_openBoxes_bank_lt {c : Card} {b : Box} (hb : c.isOpen b) (d : Dice) :
    (c.bank b d).openBoxes.card < c.openBoxes.card := by
  rw [Card.openBoxes_bank]
  exact Finset.card_erase_lt_of_mem (Card.mem_openBoxes.2 hb)

/-- The expected final score from a position, playing strategy `σ` with history `h`.

* After banking, the game is over if no box is open. Otherwise a new turn starts with a roll of
  all five dice and two rerolls.
* After holding, the other dice are rolled and one reroll is used up. -/
def scoreFrom (σ : Strategy) (h : List Event) (p : Position)
    (unfinished : p.card.openBoxes.Nonempty) : ℚ :=
  match σ h p unfinished with
  | .bank b _ =>
    let card := p.card.bank b p.dice
    if more : card.openBoxes.Nonempty then
      mean fun r => scoreFrom σ (.rolled r :: .banked b :: h) ⟨card, r, 2⟩ more
    else card.total
  | .hold keep _ =>
    mean fun r =>
      let d := reroll p.dice keep r
      scoreFrom σ (.rolled d :: .held keep :: h) ⟨p.card, d, p.rerolls - 1⟩ unfinished
termination_by (p.card.openBoxes.card, p.rerolls)
decreasing_by
  · exact Prod.Lex.left _ _ (Card.card_openBoxes_bank_lt (by assumption) _)
  · exact Prod.Lex.right _ (by omega)

/-- The expected final score when a turn is about to start with card `c`. -/
def scoreFromCard (σ : Strategy) (h : List Event) (c : Card) : ℚ :=
  if more : c.openBoxes.Nonempty then
    mean fun r => scoreFrom σ (.rolled r :: h) ⟨c, r, 2⟩ more
  else c.total

/-- The expected final score of a whole game played with strategy `σ`. -/
def expectedScore (σ : Strategy) : ℚ := scoreFromCard σ [] Card.empty

end Yahtzee
