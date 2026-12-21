import YahtzeeProof.ReduceDice

/-!
# Scorecard shortcuts

The rest of the game depends on only three things: which boxes are open, the upper total
(which can stop at 63), and whether the Yahtzee box holds 50.
-/

namespace Yahtzee

/-- What the future of a game depends on. -/
structure State where
  opens : Finset Box
  upper : ℕ
  flag : Bool

def stateOf (c : Card) : State where
  opens := c.openBoxes
  upper := min 63 c.upperTotal
  flag := decide (c.box .yahtzee = some 50)

/-- Points already certain: everything but the upper bonus. -/
def Card.points (c : Card) : ℕ := ∑ b, (c.box b).getD 0 + 100 * c.extra

/-- The state after banking counts `c` in box `b`. -/
def State.bank (s : State) (b : Box) (c : Counts) : State where
  opens := s.opens.erase b
  upper := if b ∈ upperBoxes then min 63 (s.upper + countScore b c) else s.upper
  flag := if b = .yahtzee then decide (countScore .yahtzee c = 50) else s.flag

/-- Points earned by that bank. -/
def gain (s : State) (b : Box) (c : Counts) : ℕ :=
  countScore b c + if s.flag = true ∧ c.exactly 5 then 100 else 0

/-- The best expected number of points still to come. -/
noncomputable def future (s : State) : ℚ :=
  if more : s.opens.Nonempty then
    throwMean (level (level fun c =>
      s.opens.attach.sup' (Finset.attach_nonempty_iff.2 more) fun b =>
        gain s b.1 c + future (s.bank b.1 c))) 5 0
  else if 63 ≤ s.upper then 35 else 0
termination_by s.opens.card
decreasing_by exact Finset.card_erase_lt_of_mem b.2

/-- Best expected points still to come once the dice must be banked. -/
noncomputable def finalValue (s : State) (more : s.opens.Nonempty) (c : Counts) : ℚ :=
  s.opens.sup' more fun b => gain s b c + future (s.bank b c)

theorem sup'_attach {α : Type*} (s : Finset α) (h : s.Nonempty) (f : α → ℚ) :
    s.attach.sup' (Finset.attach_nonempty_iff.2 h) (fun b => f b.1) = s.sup' h f :=
  le_antisymm
    (Finset.sup'_le _ _ fun b _ => Finset.le_sup' f b.2)
    (Finset.sup'_le _ _ fun b hb =>
      Finset.le_sup' (fun b : s => f b.1) (Finset.mem_attach _ ⟨b, hb⟩))

theorem future_of_open (s : State) (more : s.opens.Nonempty) :
    future s = throwMean (level (level (finalValue s more))) 5 0 := by
  rw [future, dite_eq_left more]
  congr 3
  funext c
  exact sup'_attach s.opens more fun b => gain s b c + future (s.bank b c)

theorem future_of_closed (s : State) (done : ¬ s.opens.Nonempty) :
    future s = if 63 ≤ s.upper then 35 else 0 := by
  rw [future, dite_eq_right done]

/-! ## Banking on a card matches banking on its state -/

theorem sum_bank (c : Card) (b : Box) (d : Dice) (hb : c.isOpen b) (s : Finset Box) :
    ∑ x ∈ s, ((c.bank b d).box x).getD 0 =
      ∑ x ∈ s, (c.box x).getD 0 + if b ∈ s then boxScore b d else 0 := by
  have h (x : Box) : ((c.bank b d).box x).getD 0 =
      (c.box x).getD 0 + if x = b then boxScore b d else 0 := by
    by_cases hx : x = b
    · subst hx
      have : c.box x = none := hb
      simp [Card.bank, this]
    · simp [Card.bank, hx]
  simp only [h, Finset.sum_add_distrib, Finset.sum_ite_eq']

theorem stateOf_bank (c : Card) (b : Box) (d : Dice) (hb : c.isOpen b) :
    stateOf (c.bank b d) = (stateOf c).bank b (countsOf d) := by
  unfold stateOf State.bank
  congr 1
  · exact Card.openBoxes_bank c b d
  · unfold Card.upperTotal
    rw [sum_bank c b d hb, countScore_countsOf]
    split <;> simp only <;> omega
  · by_cases h : b = .yahtzee
    · subst h
      simp [Card.bank, countScore_countsOf]
    · simp [Card.bank, h, Ne.symm h]

theorem points_bank (c : Card) (b : Box) (d : Dice) (hb : c.isOpen b) :
    (c.bank b d).points = c.points + gain (stateOf c) b (countsOf d) := by
  have h5 : (countsOf d).exactly 5 ↔ fiveOfAKind d := Iff.rfl
  unfold Card.points gain
  rw [sum_bank c b d hb, countScore_countsOf]
  simp only [Finset.mem_univ, ite_true, stateOf, decide_eq_true_eq, h5, Card.bank]
  by_cases h : fiveOfAKind d ∧ c.box .yahtzee = some 50
  · simp only [h, and_self, ite_true]
    ring
  · have h' : ¬ (c.box .yahtzee = some 50 ∧ fiveOfAKind d) := fun x => h ⟨x.2, x.1⟩
    simp only [h, h', ite_false]
    ring

/-! ## The full game equals the small game -/

theorem best_eq (c : Card) (d : Dice) (n : ℕ) (hc : c.openBoxes.Nonempty) :
    best ⟨c, d, n⟩ hc =
      if 0 < n then
        max (c.openBoxes.sup' hc fun b => bestFromCard (c.bank b d))
          ((Finset.univ : Finset (Finset (Fin 5))).sup' Finset.univ_nonempty fun keep =>
            mean fun r => best ⟨c, reroll d keep r, n - 1⟩ hc)
      else c.openBoxes.sup' hc fun b => bestFromCard (c.bank b d) := by
  have h := sup'_attach c.openBoxes hc fun b => bestFromCard (c.bank b d)
  rw [best]
  simp only [← h]
  split <;> rfl

theorem bestFromCard_eq (c : Card) : bestFromCard c = c.points + future (stateOf c) := by
  by_cases hc : c.openBoxes.Nonempty
  · set s := stateOf c with hs
    have ho : s.opens.Nonempty := hc
    let P : Counts → ℚ := fun x => (c.points : ℚ) + finalValue s ho x
    have bank (d : Dice) :
        (c.openBoxes.sup' hc fun b => bestFromCard (c.bank b d)) = P (countsOf d) := by
      have h1 : ∀ b ∈ c.openBoxes, bestFromCard (c.bank b d) =
          (c.points : ℚ) + (gain s b (countsOf d) + future (s.bank b (countsOf d))) := by
        intro b hb
        have hb' : c.isOpen b := Card.mem_openBoxes.1 hb
        rw [bestFromCard_eq (c.bank b d), stateOf_bank c b d hb', points_bank c b d hb']
        push_cast
        ring
      rw [Finset.sup'_congr hc rfl h1]
      exact (Finset.apply_sup'_eq_sup'_comp hc ((c.points : ℚ) + ·)
        fun x y => (max_add_add_left _ x y).symm).symm
    have b0 (d : Dice) : best ⟨c, d, 0⟩ hc = P (countsOf d) := by
      rw [best_eq, ite_eq_right (lt_irrefl 0), bank]
    have b1 (d : Dice) : best ⟨c, d, 1⟩ hc = level P (countsOf d) := by
      rw [best_eq, ite_eq_left Nat.one_pos, bank]
      simp only [Nat.sub_self, b0]
      rw [max_keep_eq_level, max_eq_right (le_level P d)]
    have b2 (d : Dice) : best ⟨c, d, 2⟩ hc = level (level P) (countsOf d) := by
      rw [best_eq, ite_eq_left Nat.two_pos, bank]
      simp only [Nat.reduceSub, b1]
      rw [max_keep_eq_level, max_eq_right ((le_level P d).trans (le_level (level P) d))]
    have e1 : level P = fun x => (c.points : ℚ) + level (finalValue s ho) x :=
      funext fun x => level_add _ _ x
    have e2 : level (level P) = fun x => (c.points : ℚ) + level (level (finalValue s ho)) x := by
      rw [e1]; exact funext fun x => level_add _ _ x
    rw [bestFromCard, dite_eq_left hc]
    simp only [b2]
    rw [mean_roll, e2, throwMean_add, future_of_open s ho]
  · rw [bestFromCard, dite_eq_right hc, future_of_closed _ hc]
    have h : (63 ≤ (stateOf c).upper) ↔ 63 ≤ c.upperTotal := by
      simp only [stateOf]; omega
    simp only [h, Card.total, Card.points]
    split <;> push_cast <;> ring
termination_by c.openBoxes.card
decreasing_by exact Card.card_openBoxes_bank_lt hb' d

end Yahtzee
