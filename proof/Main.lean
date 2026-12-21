import YahtzeeCompute

open Yahtzee.Compute

/-- Eight bytes, lowest first. -/
def pushUInt64 (bytes : ByteArray) (n : Nat) : ByteArray :=
  Nat.fold 8 (init := bytes) fun i _ out => out.push (n >>> (8 * i)).toUInt8

/-- Print the readings and the seconds taken. -/
def printReadings (r : Rounding) : IO UInt32 := do
  let start ← IO.monoMsNow
  IO.println (" ".intercalate ((readings r).map toString))
  let stop ← IO.monoMsNow
  IO.println s!"{(stop - start) / 1000} seconds"
  return 0

/-- Write every table entry, for `tools/check-table.js`. -/
def exportTable (r : Rounding) (file : String) : IO UInt32 := do
  let table := build r (2 ^ 27) (2 ^ 20)
  IO.FS.writeBinFile file (table.foldl pushUInt64 (ByteArray.emptyWithCapacity (2 ^ 23)))
  IO.println s!"wrote {table.size} entries to {file}"
  return 0

/-- `lake exe bounds (down | up) [--export FILE]` -/
def main (args : List String) : IO UInt32 :=
  match args with
  | ["down"] => printReadings .down
  | ["up"] => printReadings .up
  | ["down", "--export", file] => exportTable .down file
  | ["up", "--export", file] => exportTable .up file
  | _ => do IO.eprintln "usage: bounds (down | up) [--export FILE]"; return 2
