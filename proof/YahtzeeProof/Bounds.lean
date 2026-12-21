import YahtzeeProof.Entry

/-!
# Every table entry is sound

The table is filled in order, and banking always leads to an earlier position.
-/

namespace Yahtzee

open Compute

theorem slot_lt {o u f : ℕ} (hv : Valid o u f) {o' u' f' : ℕ} 
    (h : o < o') : slot o u f < slot o' u' f' := by
  have h1 := hv.2.1
  have h2 := hv.2.2.1
  simp only [slot]; omega

theorem cell_eq {o u f : ℕ} (hv : Valid o u f) (r scale next) :
    cell r scale next (slot o u f) = entry r scale next o u f := by
  have h1 := hv.2.1
  have h2 := hv.2.2.1
  have e1 : slot o u f / 128 = o := by simp only [slot]; omega
  have e2 : slot o u f / 2 % 64 = u := by simp only [slot]; omega
  have e3 : slot o u f % 2 = f := by simp only [slot]; omega
  have h4 : ¬ ((o.testBit 11 && decide (f = 1)) = true) := by
    simpa only [Bool.and_eq_true, decide_eq_true_eq] using hv.2.2.2
  simp only [cell, e1, e2, e3]
  exact ite_eq_right h4

theorem build_spec (r : Rounding) (scale n : ℕ) :
    ∀ j < n, ∀ o u f, slot o u f = j → Valid o u f →
      Bd r (build r scale n)[j]! (scale * future (stateAt o u f)) := by
  refine (fold_push_spec (n := n) _
    (fun j a => ∀ o u f, slot o u f = j → Valid o u f → Bd r a (scale * future (stateAt o u f)))
    ?_ n le_rfl _ (by simp)).2
  rintro i _ out _ ih o u f rfl hv
  rw [cell_eq hv]
  refine entry_spec (fun k hk u' f' hv' => ?_) hv
  exact ih _ (slot_lt hv' (clear_lt hk)) _ _ _ rfl hv'

theorem build_down {scale n o u f : ℕ} (hv : Valid o u f) (hn : slot o u f < n) :
    ((build .down scale n)[slot o u f]! : ℚ) ≤ scale * future (stateAt o u f) :=
  build_spec .down scale n _ hn _ _ _ rfl hv

theorem build_up {scale n o u f : ℕ} (hv : Valid o u f) (hn : slot o u f < n) :
    scale * future (stateAt o u f) ≤ ((build .up scale n)[slot o u f]! : ℚ) :=
  build_spec .up scale n _ hn _ _ _ rfl hv

theorem readings_eq {r : Rounding} {a b c : ℕ} (h : readings r = [a, b, c]) :
    (build r (2 ^ 27) (2 ^ 20))[slot 8191 0 0]! = a ∧
      (build r (2 ^ 27) (2 ^ 20))[slot 4097 0 0]! = b ∧
      (build r (2 ^ 27) (2 ^ 20))[slot 6144 0 0]! = c := by
  simpa only [readings, List.cons.injEq, and_true] using h

end Yahtzee
