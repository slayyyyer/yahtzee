import YahtzeeProof
import Lean.Util.CollectAxioms

/-!
# What the results rest on

Run with `lake env lean CheckAxioms.lean`. It fails if a public theorem is missing, says something
different from what is written here, or depends on anything unexpected.
-/

open Yahtzee

/-! The statements themselves. -/

example (σ : Strategy) : expectedScore σ ≤ 34110600530 / 2 ^ 27 := no_strategy_beats σ
example : ∃ σ : Strategy, 34110600494 / 2 ^ 27 ≤ expectedScore σ := some_strategy_reaches
example : bestFromCard (Card.onlyOpen {.chance}) = 70 / 3 := chance_only

open Lean

/-- The modules allowed to trust the compiler. -/
def computed : List Name := [`YahtzeeProof.Run.Lower, `YahtzeeProof.Run.Upper]

def checkAxioms (thm : Name) (allowComputed : Bool) : CoreM Unit := do
  let env ← getEnv
  unless env.contains thm do throwError "{thm} does not exist"
  for ax in ← collectAxioms thm do
    if [``propext, ``Classical.choice, ``Quot.sound].contains ax then continue
    let home := (env.getModuleIdxFor? ax).map fun i => env.header.moduleNames[i.toNat]!
    if allowComputed && computed.any (some · == home) then continue
    throwError "{thm} depends on the unexpected axiom {ax}"
  logInfo m!"{thm}: ok"

run_cmd Elab.Command.liftCoreM do
  checkAxioms `Yahtzee.no_strategy_beats true
  checkAxioms `Yahtzee.some_strategy_reaches true
  checkAxioms `Yahtzee.optimum_to_six_places true
  checkAxioms `Yahtzee.chance_only false
