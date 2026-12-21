import YahtzeeProof
import Lean.Compiler.ExternAttr
import Lean.Compiler.ImplementedByAttr
import Lean.Util.CollectAxioms

/-!
# What the results rest on

Run with `lake env lean CheckAxioms.lean`. It fails if

- a public theorem is missing, or says something different from what is written here;
- a public theorem depends on anything but Lean's three standard axioms and the two calculations;
- any code in the proof tells the compiler to run something other than its own definition.
-/

open Yahtzee Yahtzee.Compute

/-! ## The statements themselves -/

example (σ : Strategy) : expectedScore σ ≤ 34110600530 / 2 ^ 27 := no_strategy_beats σ
example : ∃ σ : Strategy, 34110600494 / 2 ^ 27 ≤ expectedScore σ := some_strategy_reaches
example : 254.1437775 < bestFromCard Card.empty ∧ bestFromCard Card.empty < 254.1437785 :=
  optimum_to_six_places
example : bestFromCard (Card.onlyOpen {.chance}) = 70 / 3 := chance_only

open Lean Meta

/-! ## The axioms -/

/-- The two calculations: the axiom `native_decide` adds for each, and what it may say. -/
def calculations : MetaM (List (Name × Expr)) := do
  let statement (stx : Term) : MetaM Expr := Elab.Term.TermElabM.run' do
    let e ← Elab.Term.elabTermEnsuringType stx (mkSort .zero)
    Elab.Term.synthesizeSyntheticMVarsNoPostponing
    instantiateMVars e
  return [
    (`Yahtzee.lower_readings._native.native_decide.ax_1_1,
      ← statement (← `(decide (readings .down = [34110600494, 3551309095, 3669184981]) = true))),
    (`Yahtzee.upper_readings._native.native_decide.ax_1_1,
      ← statement (← `(decide (readings .up = [34110600530, 3551309099, 3669184986]) = true)))]

/-- Check that `thm` uses only the standard axioms and exactly the calculations in `expected`. -/
def checkAxioms (thm : Name) (expected : List Name) : MetaM Unit := do
  unless (← getEnv).contains thm do throwError "{thm} does not exist"
  let used := (← collectAxioms thm).toList.filter
    (fun ax => !([``propext, ``Classical.choice, ``Quot.sound] : List Name).contains ax)
  for ax in used do
    unless expected.contains ax do throwError "{thm} depends on the unexpected axiom {ax}"
    let some (_, type) := (← calculations).find? (·.1 == ax)
      | throwError "{ax} is not one of the two calculations"
    unless (← getConstInfo ax).type == type do throwError "{ax} says something unexpected"
  for ax in expected do
    unless used.contains ax do throwError "{thm} no longer uses {ax}"
  logInfo m!"{thm}: ok"

/-! ## The compiled code -/

/-- Helpers Lean writes itself: fast constructor numbering and compiled recursion. -/
def isGenerated : Name → Bool
  | .str (.str _ "ctorIdx") "_impl" => true
  | .str _ "_unsafe_rec" => true
  | _ => false

/-- Reject `implemented_by`, `extern`, `unsafe` and `partial` anywhere in the proof,
apart from Lean's own helpers. -/
def checkCode : MetaM Unit := do
  let env ← getEnv
  let mut checked : Nat := 0
  for h : i in [0:env.header.moduleNames.size] do
    let home := env.header.moduleNames[i]
    unless [`YahtzeeCompute, `YahtzeeProof].contains home.getRoot do continue
    for c in env.header.moduleData[i]!.constNames do
      checked := checked + 1
      if let some other := Compiler.getImplementedBy? env c then
        unless isGenerated other && other.getPrefix == c do
          throwError "{c} is compiled as {other}"
      if isExtern env c then throwError "{c} is compiled as outside code"
      let info ← getConstInfo c
      if (info.isUnsafe || info.isPartial) && !isGenerated c then
        throwError "{c} is unsafe or partial"
  if checked == 0 then throwError "found no code to check"
  logInfo m!"{checked} definitions and theorems: no replaced code"

run_meta do
  let lower := `Yahtzee.lower_readings._native.native_decide.ax_1_1
  let upper := `Yahtzee.upper_readings._native.native_decide.ax_1_1
  checkAxioms `Yahtzee.no_strategy_beats [upper]
  checkAxioms `Yahtzee.some_strategy_reaches [lower]
  checkAxioms `Yahtzee.optimum_to_six_places [lower, upper]
  checkAxioms `Yahtzee.chance_only []
  checkCode
