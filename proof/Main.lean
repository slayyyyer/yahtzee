import YahtzeeCompute

open Yahtzee.Compute

/-- `lake exe bounds down` or `lake exe bounds up`: print the readings, then the seconds taken. -/
def main (args : List String) : IO UInt32 := do
  let r ← match args with
    | ["down"] => pure Rounding.down
    | ["up"] => pure Rounding.up
    | _ => IO.eprintln "usage: bounds (down | up)"; return 2
  let start ← IO.monoMsNow
  IO.println (" ".intercalate ((readings r).map toString))
  let stop ← IO.monoMsNow
  IO.println s!"{(stop - start) / 1000} seconds"
  return 0
