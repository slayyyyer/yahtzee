import YahtzeeCompute

/-!
# The lower bounds, computed

`native_decide` fills the whole table with compiled code. This takes a minute or two, and it is
one of only two places where the proof trusts Lean's compiler.
-/

namespace Yahtzee

open Compute

theorem lower_readings : readings .down = [34110600494, 3551309095, 3669184981] := by native_decide

end Yahtzee
