/-!
# Bounds arithmetic

Whole-number lower and upper bounds on the value of every small game state.
`YahtzeeProof/Entry.lean` and `YahtzeeProof/Bounds.lean` prove that they are bounds.

This file imports nothing, uses only `Nat`, and is compiled to native code.
-/

namespace Yahtzee.Compute

/-- Which way every division is rounded. -/
inductive Rounding
  | down
  | up
  deriving DecidableEq, Repr

/-- `a / d`, rounded down or up. -/
@[inline] def Rounding.div (r : Rounding) (a d : Nat) : Nat :=
  match r with
  | .down => a / d
  | .up => (a + (d - 1)) / d

/-! ## Holds: sets of at most five dice, as six face counts -/

/-- Every way to write `total` as `faces` face counts. -/
def vectors : (faces total : Nat) → List (List Nat)
  | 0, 0 => [[]]
  | 0, _ + 1 => []
  | faces + 1, total =>
    (List.range (total + 1)).flatMap fun k => (vectors faces (total - k)).map (k :: ·)

def holdList : List (List Nat) := (List.range 6).flatMap (vectors 6)

/-- The 462 holds, by size. The last 252 have all five dice. -/
def holds : Array (Array Nat) := (holdList.map List.toArray).toArray

/-- Number of holds with fewer than five dice. -/
def firstFull : Nat := 210

def holdSize (h : Nat) : Nat := (holds[h]!).foldl (· + ·) 0

def addTable : Array Nat :=
  Array.ofFn (n := 462 * 6) fun i =>
    let c := holds[i.val / 6]!
    let f := i.val % 6
    (holds.findIdx? (· == c.set! f (c[f]! + 1))).getD 462

def dropTable : Array Nat :=
  Array.ofFn (n := 462 * 6) fun i =>
    let c := holds[i.val / 6]!
    let f := i.val % 6
    if c[f]! = 0 then 462
    else (holds.findIdx? (· == c.set! f (c[f]! - 1))).getD 462

/-- `6 ^ (5 - size)`: how many ways the dice not held can land. -/
def waysTable : Array Nat := Array.ofFn (n := 462) fun h => 6 ^ (5 - holdSize h.val)

/-- Index of the hold with one more die showing `face`; 462 if it already has five. -/
@[inline] def addDie (hold face : Nat) : Nat := addTable[hold * 6 + face]!

/-- Index of the hold with one fewer die showing `face`; 462 if it has none. -/
@[inline] def dropDie (hold face : Nat) : Nat := dropTable[hold * 6 + face]!

/-! ## Scores -/

/-- Score of face counts `c` in box `box`, numbered 0 to 12 as in `src/engine.js`. -/
def scoreCounts (box : Nat) (c : Array Nat) : Nat :=
  let n (f : Nat) : Nat := c[f]!
  let sum := n 0 + 2 * n 1 + 3 * n 2 + 4 * n 3 + 5 * n 4 + 6 * n 5
  let some' (k : Nat) : Bool := (List.range 6).any fun f => n f == k
  let atLeast (k : Nat) : Bool := (List.range 6).any fun f => k ≤ n f
  let run (start len : Nat) : Bool := (List.range len).all fun i => 0 < n (start + i)
  match box with
  | 6 => if atLeast 3 then sum else 0
  | 7 => if atLeast 4 then sum else 0
  | 8 => if some' 5 || (some' 3 && some' 2) then 25 else 0
  | 9 => if run 0 4 || run 1 4 || run 2 4 then 30 else 0
  | 10 => if run 0 5 || run 1 5 then 40 else 0
  | 11 => if some' 5 then 50 else 0
  | 12 => sum
  | b => (b + 1) * n b

def scoreTable : Array Nat :=
  Array.ofFn (n := 13 * 252) fun i => scoreCounts (i.val / 252) (holds[firstFull + i.val % 252]!)

/-- Score of box `box` for five-dice result `dice` (0 to 251). -/
@[inline] def score (box dice : Nat) : Nat := scoreTable[box * 252 + dice]!

/-! ## One turn -/

/-- Where a state is stored: open boxes as 13 bits, upper total to 63, Yahtzee flag. -/
@[inline] def slot (opens upper flag : Nat) : Nat := (opens * 64 + upper) * 2 + flag

/-- `2 ^ box`, looked up because `Nat.pow` is slow in compiled code. -/
def bitTable : Array Nat := Array.ofFn (n := 13) fun box => 2 ^ box.val

/-- Value of banking result `dice` in box `box`: points now plus the rest of the game. -/
@[inline] def bankValue (scale : Nat) (next : Nat → Nat) (opens upper flag dice box : Nat) : Nat :=
  let s := score box dice
  let upper' := if box < 6 then min 63 (upper + s) else upper
  let flag' := if box = 11 then (if s = 50 then 1 else 0) else flag
  s * scale + next (slot (opens - bitTable[box]!) upper' flag')

/-- Best bank for each of the 252 results, with 100 more for an extra Yahtzee. -/
@[inline] def finals (scale : Nat) (next : Nat → Nat) (opens upper flag : Nat) : Array Nat :=
  Nat.fold 252 (init := Array.mkEmpty 252) fun dice _ out =>
    let bonus := if flag = 1 && score 11 dice = 50 then 100 * scale else 0
    out.push <| bonus + Nat.fold 13 (init := 0) fun box _ best =>
      if opens.testBit box then max best (bankValue scale next opens upper flag dice box) else best

/-- Total of `v` over every way the dice not held can land, one die at a time.
Entry `j` belongs to hold `461 - j`, so each hold comes after those with one more die. -/
def sums (v : Array Nat) : Array Nat :=
  Nat.fold 462 (init := Array.mkEmpty 462) fun j _ out =>
    let h := 461 - j
    out.push <|
      if firstFull ≤ h then v[h - firstFull]!
      else
        let a (f : Nat) : Nat := out[461 - addDie h f]!
        a 0 + a 1 + a 2 + a 3 + a 4 + a 5

/-- For each hold, the best average over every hold contained in it. -/
def bests (r : Rounding) (total : Array Nat) : Array Nat :=
  Nat.fold 462 (init := Array.mkEmpty 462) fun h _ out =>
    let own := r.div total[461 - h]! waysTable[h]!
    let b (f : Nat) : Nat := let k := dropDie h f; if k < h then out[k]! else 0
    out.push <| max own <| max (b 0) <| max (b 1) <| max (b 2) <| max (b 3) <| max (b 4) (b 5)

/-- One optional reroll: from values after it to values before it. -/
def level (r : Rounding) (v : Array Nat) : Array Nat :=
  let m := bests r (sums v)
  Nat.fold 252 (init := Array.mkEmpty 252) fun d _ out => out.push m[firstFull + d]!

/-- Bound on `scale` times the value of a state, given bounds for states with fewer open boxes. -/
def entry (r : Rounding) (scale : Nat) (next : Nat → Nat) (opens upper flag : Nat) : Nat :=
  if opens = 0 then (if upper = 63 then 35 * scale else 0)
  else
    let v := level r (level r (finals scale next opens upper flag))
    r.div (sums v)[461]! 7776

/-! ## The whole table -/

/-- The entry for table position `i`. The Yahtzee box can't be both open and holding 50. -/
def cell (r : Rounding) (scale : Nat) (next : Nat → Nat) (i : Nat) : Nat :=
  let opens := i / 128
  let flag := i % 2
  if opens.testBit 11 && flag = 1 then 0
  else entry r scale next opens (i / 2 % 64) flag

/-- The first `n` entries, in order. -/
def build (r : Rounding) (scale n : Nat) : Array Nat :=
  Nat.fold n (init := Array.mkEmpty n) fun i _ table =>
    let x := cell r scale (fun j => table[j]!) i
    table.push x

/-- The full card, then only Ones and Chance open, then only Yahtzee and Chance open. -/
def readings (r : Rounding) : List Nat :=
  let table := build r (2 ^ 27) (2 ^ 20)
  [table[slot 8191 0 0]!, table[slot 4097 0 0]!, table[slot 6144 0 0]!]

end Yahtzee.Compute
