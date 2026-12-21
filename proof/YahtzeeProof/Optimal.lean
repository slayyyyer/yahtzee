import Mathlib.Data.Finset.Lattice.Fold
import Mathlib.Algebra.Order.BigOperators.Group.Finset
import Mathlib.Tactic.Positivity
import YahtzeeProof.Strategy

/-!
# Backward induction is optimal

`bestFromCard c` works backwards from the end of the game, always taking the move with the
highest average. No strategy beats it, however it uses the history, and one strategy matches it.
-/

namespace Yahtzee

theorem mean_mono {f g : Dice → ℚ} (h : ∀ d, f d ≤ g d) : mean f ≤ mean g :=
  div_le_div_of_nonneg_right (Finset.sum_le_sum fun d _ => h d) (by norm_num)

/-- The best expected final score from a position. -/
noncomputable def best (p : Position) (unfinished : p.card.openBoxes.Nonempty) : ℚ :=
  let bank : ℚ := p.card.openBoxes.attach.sup' (Finset.attach_nonempty_iff.2 unfinished) fun b =>
    if more : (p.card.bank b.1 p.dice).openBoxes.Nonempty then
      mean fun r => best ⟨p.card.bank b.1 p.dice, r, 2⟩ more
    else (p.card.bank b.1 p.dice).total
  if canReroll : 0 < p.rerolls then
    max bank <| (Finset.univ : Finset (Finset (Fin 5))).sup' Finset.univ_nonempty fun keep =>
      mean fun r => best ⟨p.card, reroll p.dice keep r, p.rerolls - 1⟩ unfinished
  else bank
termination_by (p.card.openBoxes.card, p.rerolls)
decreasing_by
  · exact Prod.Lex.left _ _
      (Card.card_openBoxes_bank_lt (Card.mem_openBoxes.1 b.2) _)
  · exact Prod.Lex.right _ (by omega)

/-- The best expected final score when a turn is about to start with card `c`. -/
noncomputable def bestFromCard (c : Card) : ℚ :=
  if more : c.openBoxes.Nonempty then mean fun r => best ⟨c, r, 2⟩ more else c.total

/-- The best expected final score after making move `m`. -/
noncomputable def moveValue (p : Position) (unfinished : p.card.openBoxes.Nonempty) :
    Move p → ℚ
  | .bank b _ => bestFromCard (p.card.bank b p.dice)
  | .hold keep _ => mean fun r => best ⟨p.card, reroll p.dice keep r, p.rerolls - 1⟩ unfinished

theorem moveValue_le_best (p : Position) (hp) (m : Move p) : moveValue p hp m ≤ best p hp := by
  rw [best]
  cases m with
  | bank b hb =>
    have hmem : b ∈ p.card.openBoxes := Card.mem_openBoxes.2 hb
    have key := Finset.le_sup' (fun b : p.card.openBoxes => bestFromCard (p.card.bank b.1 p.dice))
      (Finset.mem_attach _ ⟨b, hmem⟩)
    simp only [moveValue]
    split
    · exact le_max_of_le_left key
    · exact key
  | hold keep hk =>
    simp only [moveValue, dite_eq_left hk]
    exact le_max_of_le_right (Finset.le_sup' (fun keep => mean fun r =>
      best ⟨p.card, reroll p.dice keep r, p.rerolls - 1⟩ hp) (Finset.mem_univ keep))

theorem exists_moveValue_eq_best (p : Position) (hp) : ∃ m : Move p, moveValue p hp m = best p hp := by
  obtain ⟨b, -, hb⟩ := Finset.exists_mem_eq_sup' (Finset.attach_nonempty_iff.2 hp)
    (fun b : p.card.openBoxes => bestFromCard (p.card.bank b.1 p.dice))
  obtain ⟨keep, -, hkeep⟩ := Finset.exists_mem_eq_sup'
    (Finset.univ_nonempty : (Finset.univ : Finset (Finset (Fin 5))).Nonempty)
    (fun keep => mean fun r => best ⟨p.card, reroll p.dice keep r, p.rerolls - 1⟩ hp)
  have hopen : p.card.isOpen b.1 := Card.mem_openBoxes.1 b.2
  rw [best]
  by_cases hk : 0 < p.rerolls
  · simp only [dite_eq_left hk]
    rcases le_total ((Finset.univ : Finset (Finset (Fin 5))).sup' Finset.univ_nonempty fun keep =>
        mean fun r => best ⟨p.card, reroll p.dice keep r, p.rerolls - 1⟩ hp)
      (p.card.openBoxes.attach.sup' (Finset.attach_nonempty_iff.2 hp)
        fun b => bestFromCard (p.card.bank b.1 p.dice)) with h | h
    · exact ⟨.bank b.1 hopen, hb.symm.trans (max_eq_left h).symm⟩
    · exact ⟨.hold keep hk, hkeep.symm.trans (max_eq_right h).symm⟩
  · simp only [dite_eq_right hk]
    exact ⟨.bank b.1 hopen, hb.symm⟩

theorem scoreFrom_le_best (σ : Strategy) (h : List Event) (p : Position) (hp) :
    scoreFrom σ h p hp ≤ best p hp := by
  rw [scoreFrom]
  split
  next b hb _ =>
    refine le_trans ?_ (moveValue_le_best p hp (.bank b hb))
    simp only [moveValue, bestFromCard]
    split
    · exact mean_mono fun r => scoreFrom_le_best σ _ _ _
    · exact le_rfl
  next keep hk _ =>
    refine le_trans ?_ (moveValue_le_best p hp (.hold keep hk))
    exact mean_mono fun r => scoreFrom_le_best σ _ _ _
termination_by (p.card.openBoxes.card, p.rerolls)
decreasing_by
  · exact Prod.Lex.left _ _ (Card.card_openBoxes_bank_lt (by assumption) _)
  · exact Prod.Lex.right _ (by omega)

/-- **No strategy beats backward induction.** -/
theorem scoreFromCard_le_best (σ : Strategy) (h : List Event) (c : Card) :
    scoreFromCard σ h c ≤ bestFromCard c := by
  unfold scoreFromCard bestFromCard
  split
  · exact mean_mono fun r => scoreFrom_le_best σ _ _ _
  · exact le_rfl

/-- The strategy that always makes a best move. It ignores the history. -/
noncomputable def optimal : Strategy := fun _ p hp => (exists_moveValue_eq_best p hp).choose

theorem scoreFrom_optimal (h : List Event) (p : Position) (hp) :
    scoreFrom optimal h p hp = best p hp := by
  have spec : moveValue p hp (optimal h p hp) = best p hp :=
    (exists_moveValue_eq_best p hp).choose_spec
  rw [scoreFrom]
  split
  next b hb hm =>
    rw [hm] at spec
    rw [← spec]
    simp only [moveValue, bestFromCard]
    split
    · exact congrArg mean (funext fun r => scoreFrom_optimal _ _ _)
    · rfl
  next keep hk hm =>
    rw [hm] at spec
    rw [← spec]
    exact congrArg mean (funext fun r => scoreFrom_optimal _ _ _)
termination_by (p.card.openBoxes.card, p.rerolls)
decreasing_by
  · exact Prod.Lex.left _ _ (Card.card_openBoxes_bank_lt (by assumption) _)
  · exact Prod.Lex.right _ (by omega)

/-- **Some strategy achieves the backward-induction value**, from every card. -/
theorem exists_optimal : ∃ σ : Strategy, ∀ h c, scoreFromCard σ h c = bestFromCard c := by
  refine ⟨optimal, fun h c => ?_⟩
  unfold scoreFromCard bestFromCard
  split
  · exact congrArg mean (funext fun r => scoreFrom_optimal _ _ _)
  · rfl

end Yahtzee
