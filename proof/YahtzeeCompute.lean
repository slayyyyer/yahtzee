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

/-! ## Holds: sets of at most five dice, as six face counts

There are 462 holds, numbered so that smaller holds come first. The last 252 have all five dice.
`Entry.lean` checks everything the proof needs to know about this numbering. -/

/-- The face counts of every hold: six 3-bit counts each, hold 0 in the lowest bits. -/
def packedCounts : Nat :=
  0x14000c0004c001a00084002800110004b0014800590018000830022800910026000c20032400d00040401080050002040082c02120086402200090c024a00944025800a08028900a4002c100b2003000100c040a0104404180110804490114004810122004c0018080609018400641019200680020040808021000a0004010100b0404810190408010430412810510416010820422410900430410c804400120304828121104860124204924125004a04128804b00140205024141005104144805200160105820164006000200308028201108060204208124205008204208808300220208824221008904224808a0024010902024400980030020c02430100c10430480c20032010c82032400d000400110020404010800500020010800b2004880192008080432012880512016080822022480902030480c820400820320828821120860824220924825020a04828820b00840221024841021104844821200860121820864022000900324028901124060904224124905024204908824300920224824921024904924824a00940125020944025800a00228024a01028104a04828200a20128820a24029000b0012c020b0402c800c0004000d000a4004500184010900494014100814022100c04080902094084102414092102804100504084110106004400910094404110414412110804480512084490114004800520084810122004c001800260025801060105804860201820160821824061001900164021904064801a00080006000880102020084002800000010000b0004800190008000430012800510016000820022400900030400c800400020300828021100860024200924025000a04028800b00040201024041001104044801200060101820064002000100304028101104060104204124105004204108804300120204824121004904124804a0014010502014400580020020802420100810420480820022010882022400900030010c02030400c80040002000c800a2004480182010880492014080812022080c020808820920840824120920828021004840821100860024008900924040904124120908024804920824900940028004a00828100a2002c00100024002500104010500484020102014082102404100110014402110404480120006000580086010182006400200000000c000a0004400180010800490014000810022000c00080802090084002410092002800100404080110006000400810090404010410412010800480412080490014000800420080810022000c000800220024801020104804820200820120820824021000900124020904024800a000400050008401010200440018000000080009000400041001200080008040208009000400040041008041001200080008001200208040208009000400000001000200040008001000200000000

/-- How many dice of hold `h` show face `f` (0 to 5). -/
def count (h f : Nat) : Nat := (packedCounts >>> (18 * h + 3 * f)) % 8

/-- Number of holds with fewer than five dice. -/
def firstFull : Nat := 210

/-- The number of the hold with face counts `c`: a sum of binomial coefficients of the running
totals, which lists every set of counts once, by size. -/
def rank (c : Nat → Nat) : Nat :=
  let p0 := c 0
  let p1 := p0 + c 1
  let p2 := p1 + c 2
  let p3 := p2 + c 3
  let p4 := p3 + c 4
  let p5 := p4 + c 5
  p0 + p1 * (p1 + 1) / 2 + p2 * (p2 + 1) * (p2 + 2) / 6 +
    p3 * (p3 + 1) * (p3 + 2) * (p3 + 3) / 24 +
    p4 * (p4 + 1) * (p4 + 2) * (p4 + 3) * (p4 + 4) / 120 +
    p5 * (p5 + 1) * (p5 + 2) * (p5 + 3) * (p5 + 4) * (p5 + 5) / 720

def holdSize (h : Nat) : Nat :=
  count h 0 + count h 1 + count h 2 + count h 3 + count h 4 + count h 5

def addTable : Array Nat :=
  Array.ofFn (n := 462 * 6) fun i =>
    rank fun g => count (i.val / 6) g + if g = i.val % 6 then 1 else 0

def dropTable : Array Nat :=
  Array.ofFn (n := 462 * 6) fun i =>
    if count (i.val / 6) (i.val % 6) = 0 then 462
    else rank fun g => count (i.val / 6) g - if g = i.val % 6 then 1 else 0

/-- `6 ^ (5 - size)`: how many ways the dice not held can land. -/
def waysTable : Array Nat := Array.ofFn (n := 462) fun h => 6 ^ (5 - holdSize h.val)

/-- The hold with one more die showing `face`; at least 462 if it already has five. -/
@[inline] def addDie (hold face : Nat) : Nat := addTable[hold * 6 + face]!

/-- The hold with one fewer die showing `face`; 462 if it has none. -/
@[inline] def dropDie (hold face : Nat) : Nat := dropTable[hold * 6 + face]!

/-! ## Scores -/

/-- Score of face counts `n` in box `box`, numbered 0 to 12 as in `src/engine.js`. -/
def scoreCounts (box : Nat) (n : Nat → Nat) : Nat :=
  let sum := n 0 + 2 * n 1 + 3 * n 2 + 4 * n 3 + 5 * n 4 + 6 * n 5
  let exactly (k : Nat) : Bool :=
    n 0 == k || n 1 == k || n 2 == k || n 3 == k || n 4 == k || n 5 == k
  let atLeast (k : Nat) : Bool :=
    k ≤ n 0 || k ≤ n 1 || k ≤ n 2 || k ≤ n 3 || k ≤ n 4 || k ≤ n 5
  let middle : Bool := 0 < n 2 && 0 < n 3
  match box with
  | 6 => if atLeast 3 then sum else 0
  | 7 => if atLeast 4 then sum else 0
  | 8 => if exactly 5 || (exactly 3 && exactly 2) then 25 else 0
  | 9 =>
    if middle && ((0 < n 0 && 0 < n 1) || (0 < n 1 && 0 < n 4) || (0 < n 4 && 0 < n 5))
    then 30 else 0
  | 10 => if middle && 0 < n 1 && 0 < n 4 && (0 < n 0 || 0 < n 5) then 40 else 0
  | 11 => if exactly 5 then 50 else 0
  | 12 => sum
  | b => (b + 1) * n b

def scoreTable : Array Nat :=
  Array.ofFn (n := 13 * 252) fun i => scoreCounts (i.val / 252) (count (firstFull + i.val % 252))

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
  s * scale + next (slot (opens ^^^ bitTable[box]!) upper' flag')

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
    let b (f : Nat) : Nat := let k := dropDie h f; if k < h then out[k]! else own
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
