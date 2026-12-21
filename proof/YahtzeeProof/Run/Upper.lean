import YahtzeeCompute

/-!
# The upper bounds, computed

`native_decide` fills the whole table with compiled code. This takes a minute or two, and it is
one of only two places where the proof trusts Lean's compiler.
-/

namespace Yahtzee

open Compute

theorem upper_readings : readings .up = [34110600530, 3551309099, 3669184986] := by native_decide

end Yahtzee
