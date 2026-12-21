# Lean Yahtzee Proof Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Prove in Lean that the best possible expected score under this game's rules is 254.143778 at six decimals.

**Architecture:** `Rules` and `Strategy` describe the real game with ordered dice and full scorecards. `Optimal`, `ReduceDice` and `ReduceCard` prove that the best score equals a small recurrence. `YahtzeeCompute` brackets that recurrence with whole numbers, `Bounds` proves the bracket is sound, and `Run` and `Result` evaluate it.

**Tech Stack:** Lean 4.37.1, Mathlib v4.37.1, Lake, Node (existing tools only)

**Spec:** `docs/superpowers/specs/2026-12-20-lean-proof-design.md`

## Global Constraints

- Branch `lean-proof`. Never push or open a PR without asking Justin.
- Ask Justin before installing Lean or downloading Mathlib.
- No `sorry` in any commit. No axioms in the public theorems beyond `propext`, `Classical.choice`, `Quot.sound`, and those `native_decide` adds in `YahtzeeProof/Run/`.
- `YahtzeeCompute.lean` imports nothing from Mathlib, uses `Nat` only, and has no `partial`, `unsafe`, `extern`, `implemented_by` or well-founded recursion.
- The game keeps zero dependencies and no build step. Nothing in `src/` refers to `proof/`.
- Rules are this game's, exactly as in the spec's "Rules to encode". They are not the official rules.
- Scale is `2^27`. The full-card integers are `34110600494` (down) and `34110600530` (up).
- Run all `lake` commands from `proof/`.

## Refinements to the spec

- **One die at a time.** Averaging over `n` thrown dice is done by averaging one die `n` times, adding without dividing until the end. This gives the same integers and needs no multinomial weights. A Node trial took 31 seconds per bound, down from 76.
- **Chance-only comes later.** It moves to Task 7, because reading the answer off the small game needs the card reduction first. It still proves 70/3 without a compiler axiom.
- **More files.** `Reduce.lean` becomes two files, `Compute.lean` becomes its own library so it can be precompiled, and the two long computations get a module each so Lake can run them in parallel.

## Review Focus

1. Dice held after roll 1 can be released after roll 2. The rules must not lock them. (Task 3)
2. Five of a kind banked elsewhere while the Yahtzee box is still open earns no +100. (Task 2)
3. An upper total far above 63 earns the 35 points once, and no more. (Task 2)
4. A shipped table containing `NaN` must fail the table check. Naive comparisons against `NaN` are false, so it could slip through. (Task 10)
5. If a public theorem is renamed or missing, the axiom check must fail, not pass quietly. (Task 9)

## Files

```
proof/
  lean-toolchain, lakefile.toml, lake-manifest.json
  YahtzeeCompute.lean          bounds arithmetic (own library, precompiled)
  Main.lean                    `lake exe bounds`: print or export
  YahtzeeProof.lean            imports everything below
  YahtzeeProof/
    Rules.lean  Strategy.lean  Optimal.lean
    ReduceDice.lean  ReduceCard.lean
    Entry.lean  Small.lean  Bounds.lean
    Run/Lower.lean  Run/Upper.lean  Result.lean
  Tests.lean                   examples; may use native_decide
  CheckAxioms.lean
  README.md
tools/check-table.js, tools/test-check-table.js
.github/workflows/proof.yml
```

---

### Task 1: Speed trial

**Files:** Create `proof/lean-toolchain`, `proof/lakefile.toml`, `proof/YahtzeeCompute.lean`, `proof/Main.lean`. Modify `.gitignore`.

**Interfaces — Produces** (namespace `Yahtzee.Compute`):

```lean
inductive Rounding | down | up
def holds : Array (Array Nat)      -- 462 face-count vectors, by size; the last 252 have five dice
def addDie  (hold face : Nat) : Nat  -- index of hold plus one die; 462 if hold already has five
def dropDie (hold face : Nat) : Nat  -- index of hold minus one die; 462 if that face is absent
def score (box dice : Nat) : Nat     -- box 0..12 in engine.js order, dice 0..251
def slot (opens upper flag : Nat) : Nat := (opens * 64 + upper) * 2 + flag
def entry (r : Rounding) (scale : Nat) (next : Nat → Nat) (opens upper flag : Nat) : Nat
def build (r : Rounding) (scale n : Nat) : Array Nat
def readings (r : Rounding) : List Nat  -- slots 8191, 4097, 6144 (upper 0, flag 0) at scale 2^27
```

- [ ] **Step 1: Ask Justin, then install elan** with the Windows commands in the elan README. Verify: `lean --version` in `proof/` prints 4.37.1.
- [ ] **Step 2: Create the Lake project.** `lean-toolchain` is `leanprover/lean4:v4.37.1`. `lakefile.toml` declares library `YahtzeeCompute` with `precompileModules = true` and executable `bounds` with root `Main`. Leave Mathlib out until Task 2. Add `proof/.lake/` to `.gitignore`.
- [ ] **Step 3: Write `Main.lean`.** `lake exe bounds down` and `lake exe bounds up` each print `readings` for that rounding, separated by spaces, then the elapsed seconds on a second line.
- [ ] **Step 4: Implement `YahtzeeCompute.lean`.** The recurrence for one state is not obvious from the signatures:

```
v[d]  := max over open boxes b of
           (score b d + (100 if flag = 1 and d is five of a kind)) * scale + next (slot opens' upper' flag')
repeat twice:
  A[h] := v[h] if size h = 5, else sum over faces f of A[addDie h f]      -- largest holds first
  M[h] := max of round(A[h] / 6^(5 - size h)) and every M[dropDie h f]    -- smallest holds first
  v[d] := M[d]
entry := round(A[empty] / 7776), with A recomputed from the final v
```

  `opens'` clears bit `b`; `upper'` is `min 63 (upper + score)` for boxes 0–5; `flag'` becomes 1 only when box 11 is banked for 50. With `opens = 0`, `entry` is `35 * scale` if `upper = 63`, else 0. `build` uses `Nat.fold` and pushes one entry per slot in order, with 0 for invalid slots (bit 11 open and flag 1). `Nat.fold` avoids a million-deep recursion. Compute the entry before the `push`, so the array is never copied.

- [ ] **Step 5: Run both at once.** `lake build bounds`, then start `lake exe bounds down` and `lake exe bounds up` together.
  Expected: `34110600494 3551309095 3669184981` and `34110600530 3551309099 3669184986`.
- [ ] **Step 6: Apply the time gate.** Pass if the two together finish within 30 minutes. If not, solve masks with equal numbers of open boxes in parallel with `Task`, and rerun. If it still misses, **stop and take the timings to Justin**.
- [ ] **Step 7: Commit** `feat(proof): compute Yahtzee score bounds in Lean`, with both timings in the message body.

### Task 2: The rules

**Files:** Create `proof/YahtzeeProof/Rules.lean`, `proof/YahtzeeProof.lean`, `proof/Tests.lean`. Modify `proof/lakefile.toml` (Mathlib `v4.37.1`; libraries `YahtzeeProof` and `Tests`).

**Interfaces — Produces** (namespace `Yahtzee`):

```lean
abbrev Dice := Fin 5 → Fin 6         -- the face shown is value + 1
inductive Box | ones | twos | threes | fours | fives | sixes | threeKind | fourKind
              | fullHouse | smallStraight | largeStraight | yahtzee | chance
def boxScore (b : Box) (d : Dice) : ℕ
def fiveOfAKind (d : Dice) : Prop
structure Card where box : Box → Option ℕ; extra : ℕ
def Card.empty : Card
def Card.onlyOpen (s : Finset Box) : Card   -- every other box filled with 0
def Card.isOpen (c : Card) (b : Box) : Prop := c.box b = none
def Card.openBoxes (c : Card) : Finset Box
def Card.bank (c : Card) (b : Box) (d : Dice) : Card
def Card.total (c : Card) : ℕ               -- boxes + 35 if upper ≥ 63 + 100 * extra
```

- [ ] **Step 1: Write failing tests in `Tests.lean`.** Port all 16 scoring checks from `tools/test-engine.js` lines 49–64 as `example : boxScore … = … := by decide`, then add:

```lean
-- upper bonus: 62 gives none, 63 gives 35, 105 still gives 35
example : (upperCard 62).total = 62 := by decide
example : (upperCard 63).total = 98 := by decide
example : (upperCard 105).total = 140 := by decide
-- extra Yahtzee: only when the Yahtzee box already holds 50
example : ((Card.empty.bank .yahtzee fours).bank .chance fours).extra = 1 := by decide
example : (((Card.onlyOpen {.chance})).bank .chance fours).extra = 0 := by decide
example : ((Card.empty.bank .chance fours).bank .yahtzee fours).extra = 0 := by decide
```

  `fours` is five 4s. `upperCard n` is a test helper: a card with `n` points in Ones, every other box holding 0, and no extras.

- [ ] **Step 2: Run** `lake exe cache get` then `lake build Tests`. Expected: FAIL, unknown identifiers.
- [ ] **Step 3: Implement `Rules.lean`.** Write it for a reader who knows Yahtzee and not Lean: one plain-English comment per definition, no tactics, no reuse from `YahtzeeCompute`.
- [ ] **Step 4: Run** `lake build Tests`. Expected: PASS.
- [ ] **Step 5: Commit** `feat(proof): state the game's rules`.

### Task 3: Strategies and expected score

**Files:** Create `proof/YahtzeeProof/Strategy.lean`. Modify `proof/Tests.lean`.

**Interfaces — Consumes:** Task 2. **Produces:**

```lean
structure Position where card : Card; dice : Dice; rerolls : Fin 3
inductive Move (p : Position)
  | bank (b : Box) (h : p.card.isOpen b)
  | hold (keep : Finset (Fin 5)) (h : 0 < p.rerolls)
inductive Event | rolled (d : Dice) | held (keep : Finset (Fin 5)) | banked (b : Box)
abbrev Strategy := List Event → (p : Position) → p.card.openBoxes.Nonempty → Move p
def mean (f : Dice → ℚ) : ℚ := (∑ d, f d) / 7776
def reroll (d : Dice) (keep : Finset (Fin 5)) (r : Dice) : Dice := fun i => if i ∈ keep then d i else r i
def scoreFrom (σ : Strategy) (h : List Event) (p : Position) (hp : p.card.openBoxes.Nonempty) : ℚ
def scoreFromCard (σ : Strategy) (h : List Event) (c : Card) : ℚ
def expectedScore (σ : Strategy) : ℚ := scoreFromCard σ [] Card.empty
```

  History is newest first, and `rolled` records all five dice after the roll. A turn starts with `rerolls = 2`. `scoreFromCard` returns `c.total` when no box is open. Recursion decreases on (number of open boxes, rerolls).

- [ ] **Step 1: Write failing tests.**

```lean
-- held dice stay, the rest change; a later hold may keep a different set
example : reroll d {0, 1} r 0 = d 0 ∧ reroll d {0, 1} r 2 = r 2 := by simp [reroll]
example : reroll (reroll d {0} r) {1} r' 0 = r' 0 := by simp [reroll]
-- on a Chance-only card, all three average 17.5
example : scoreFromCard bankFirst [] (Card.onlyOpen {.chance}) = 35 / 2 := …
example : scoreFromCard keepAll   [] (Card.onlyOpen {.chance}) = 35 / 2 := …
example : scoreFromCard keepNone  [] (Card.onlyOpen {.chance}) = 35 / 2 := …
```

  `bankFirst` banks at once. `keepAll` and `keepNone` hold every die or no dice while rerolls remain, then bank. All three pick the first open box in `Box` order.

- [ ] **Step 2: Run** `lake build Tests`. Expected: FAIL, unknown identifiers.
- [ ] **Step 3: Implement `Strategy.lean`** in the same reader-first style as `Rules.lean`.
- [ ] **Step 4: Run** `lake build Tests`. Expected: PASS.
- [ ] **Step 5: Ask Justin to read `Rules.lean` and `Strategy.lean`** and confirm they describe the game. Nothing later can catch a mistake here.
- [ ] **Step 6: Commit** `feat(proof): define strategies and expected score`.

### Task 4: Backward induction is optimal

**Files:** Create `proof/YahtzeeProof/Optimal.lean`.

**Interfaces — Consumes:** Task 3. **Produces:**

```lean
def best (p : Position) (hp : p.card.openBoxes.Nonempty) : ℚ
def bestFromCard (c : Card) : ℚ
theorem scoreFromCard_le_best (σ : Strategy) (h : List Event) (c : Card) :
    scoreFromCard σ h c ≤ bestFromCard c
theorem exists_optimal : ∃ σ : Strategy, ∀ h c, scoreFromCard σ h c = bestFromCard c
```

- [ ] **Step 1: State both theorems** and define `best` as the maximum over every legal bank and, if `rerolls > 0`, every `keep`, using the same recursion as `scoreFrom`.
- [ ] **Step 2: Prove `mean_mono`** (`(∀ d, f d ≤ g d) → mean f ≤ mean g`), then `scoreFromCard_le_best` by induction on the recursion measure, for all histories at once.
- [ ] **Step 3: Prove `exists_optimal`** with the strategy that ignores history and picks a maximizing move by `Finset.exists_mem_eq_sup'`.
- [ ] **Step 4: Verify.** `lake build YahtzeeProof` passes with no `sorry` warning.
- [ ] **Step 5: Commit** `feat(proof): prove backward induction is optimal`.

### Task 5: Dice shortcuts

**Files:** Create `proof/YahtzeeProof/ReduceDice.lean`.

**Interfaces — Consumes:** Tasks 2–4. **Produces:**

```lean
abbrev Counts := Fin 6 → ℕ
def Counts.size (c : Counts) : ℕ
def countsOf (d : Dice) : Counts
def heldCounts (d : Dice) (keep : Finset (Fin 5)) : Counts
def countScore (b : Box) (c : Counts) : ℕ
def throwMean (v : Counts → ℚ) : ℕ → Counts → ℚ
  | 0, h => v h
  | n + 1, h => (∑ f, throwMean v n (h + Pi.single f 1)) / 6
def level (v : Counts → ℚ) (c : Counts) : ℚ   -- max over h ≤ c of throwMean v (5 - h.size) h
theorem countScore_countsOf (b d) : countScore b (countsOf d) = boxScore b d
theorem mean_reroll (v d keep) :
    mean (fun r => v (countsOf (reroll d keep r))) = throwMean v (5 - keep.card) (heldCounts d keep)
theorem max_keep_eq_level (v d) :
    Finset.univ.sup' ⟨∅, Finset.mem_univ _⟩
      (fun keep => mean (fun r => v (countsOf (reroll d keep r)))) = level v (countsOf d)
theorem le_level (v d) : v (countsOf d) ≤ level v (countsOf d)   -- banking early never helps
```

- [ ] **Step 1: State the definitions and theorems.**
- [ ] **Step 2: Prove `countScore_countsOf`** by cases on the box.
- [ ] **Step 3: Prove `mean_reroll`** by induction on the number of dice not kept, splitting one die off the sum each time.
- [ ] **Step 4: Prove `max_keep_eq_level`.** Every `keep` gives some `h ≤ countsOf d`, and every such `h` comes from some `keep`.
- [ ] **Step 5: Prove `le_level`** by taking `h = countsOf d`, where no dice are thrown.
- [ ] **Step 6: Verify** with `lake build YahtzeeProof`, then **commit** `feat(proof): reduce ordered dice to face counts`.

### Task 6: Card shortcuts

**Files:** Create `proof/YahtzeeProof/ReduceCard.lean`.

**Interfaces — Consumes:** Tasks 2–5. **Produces:**

```lean
structure State where opens : Finset Box; upper : ℕ; flag : Bool
def stateOf (c : Card) : State       -- upper capped at 63; flag ↔ Yahtzee box holds 50
def Card.points (c : Card) : ℕ       -- filled boxes + 100 * extra, without the 35
def State.bank (s : State) (b : Box) (c : Counts) : State
def gain (s : State) (b : Box) (c : Counts) : ℕ   -- box score, +100 if flag and five of a kind
def future (s : State) : ℚ
theorem bestFromCard_eq (c : Card) : bestFromCard c = c.points + future (stateOf c)
```

  `future s` is 35 or 0 when no box is open. Otherwise it is `throwMean (level (level final)) 5 0`, where `final c` is the maximum over open `b` of `gain s b c + future (s.bank b c)`.

- [ ] **Step 1: State the definitions and `bestFromCard_eq`.**
- [ ] **Step 2: Prove the commuting lemmas:** `stateOf (c.bank b d) = (stateOf c).bank b (countsOf d)` and `(c.bank b d).points = c.points + gain (stateOf c) b (countsOf d)`, both for open `b`. The first contains the argument that the upper total can stop at 63.
- [ ] **Step 3: Prove `bestFromCard_eq`** by induction on the number of open boxes, using `max_keep_eq_level` twice and `le_level` to drop early banking.
- [ ] **Step 4: Verify** with `lake build YahtzeeProof`, then **commit** `feat(proof): reduce scorecards to small states`.

### Task 7: One entry is sound, and the one-box answers

**Files:** Create `proof/YahtzeeProof/Entry.lean`, `proof/YahtzeeProof/Small.lean`. Modify `proof/Tests.lean`.

**Interfaces — Consumes:** Tasks 1, 6. **Produces:**

```lean
def stateAt (opens upper flag : ℕ) : State
def Valid (opens upper flag : ℕ) : Prop   -- opens < 8192, upper ≤ 63, flag ≤ 1, not (bit 11 open and flag = 1)
def Sound (r : Rounding) (scale : ℕ) (next : ℕ → ℕ) (opens : ℕ) : Prop
  -- for every valid state with a smaller mask: next ≤ scale * future for down, ≥ for up
theorem entry_down (hs : Sound .down scale next opens) (hv : Valid opens upper flag) :
    (entry .down scale next opens upper flag : ℚ) ≤ scale * future (stateAt opens upper flag)
theorem entry_up (hs : Sound .up scale next opens) (hv : Valid opens upper flag) :
    scale * future (stateAt opens upper flag) ≤ (entry .up scale next opens upper flag : ℚ)
theorem chance_only : bestFromCard (Card.onlyOpen {.chance}) = 70 / 3
```

- [ ] **Step 1: Prove the index tables correct** with `decide +kernel`: `holds` lists every count vector of size at most 5 once, and `addDie`, `dropDie` and `score` match `Counts` and `countScore`.
- [ ] **Step 2: Prove the two passes.** `A[h]` equals `6^(5 - size h)` times the scaled `throwMean`, and `M[h]` is the maximum over all `h' ≤ h`.
- [ ] **Step 3: Prove `entry_down` and `entry_up`.** Each division rounds the safe way, and `max`, sums and `throwMean` are monotone.
- [ ] **Step 4: Prove `chance_only`.** At scale `6^15` every division is exact for one open box, so the two bounds meet. Evaluate with `decide +kernel`. If that takes over 10 minutes, use this argument instead: with only Chance open the dice are independent, and one die with two optional rerolls averages 14/3.
- [ ] **Step 5: Check** that `#print axioms Yahtzee.chance_only` lists only `propext`, `Classical.choice` and `Quot.sound`.
- [ ] **Step 6: Add the other one-box answers to `Tests.lean`** the same way (`native_decide` allowed): Ones 455/216, Sixes 455/36, Full House 11530925/1259712, Large Straight 1598475995/153055008, Yahtzee 8697425/3779136. Run `lake build Tests`. Expected: PASS.
- [ ] **Step 7: Commit** `feat(proof): prove one table entry sound and Chance-only is 70/3`.

### Task 8: The whole table, and the two computations

**Files:** Create `proof/YahtzeeProof/Bounds.lean`, `proof/YahtzeeProof/Run/Lower.lean`, `proof/YahtzeeProof/Run/Upper.lean`. Modify `proof/Tests.lean`.

**Interfaces — Consumes:** Tasks 1, 7. **Produces:**

```lean
theorem build_down (hv : Valid o u f) (hn : slot o u f < n) :
    ((build .down scale n)[slot o u f]! : ℚ) ≤ scale * future (stateAt o u f)
theorem build_up (hv : Valid o u f) (hn : slot o u f < n) :
    scale * future (stateAt o u f) ≤ ((build .up scale n)[slot o u f]! : ℚ)
theorem lower_readings : readings .down = [34110600494, 3551309095, 3669184981]   -- Run/Lower
theorem upper_readings : readings .up   = [34110600530, 3551309099, 3669184986]   -- Run/Upper
```

- [ ] **Step 1: Prove `build_down` and `build_up`** by induction on `n`. A smaller mask always has a smaller slot, so earlier entries supply `Sound`.
- [ ] **Step 2: Prove the two readings** by `native_decide`, one per module.
- [ ] **Step 3: Time it.** `lake build YahtzeeProof` should take about as long as Task 1's runs. If it is far slower, Lean is interpreting the code: fix `precompileModules` before going on.
- [ ] **Step 4: Add the two-box brackets to `Tests.lean`:** Ones and Chance between 26.45931463 and 26.45931467; Yahtzee and Chance between 27.33755842 and 27.33755847. Run `lake build Tests`. Expected: PASS.
- [ ] **Step 5: Commit** `feat(proof): prove and compute the score bounds`.

### Task 9: The result, the axiom check, and proof that it can fail

**Files:** Create `proof/YahtzeeProof/Result.lean`, `proof/CheckAxioms.lean`, `proof/README.md`.

**Interfaces — Consumes:** Tasks 4, 6, 8. **Produces:**

```lean
theorem no_strategy_beats (σ : Strategy) : expectedScore σ ≤ 34110600530 / 2^27
theorem some_strategy_reaches : ∃ σ : Strategy, 34110600494 / 2^27 ≤ expectedScore σ
theorem optimum_to_six_places :
    254.1437775 < bestFromCard Card.empty ∧ bestFromCard Card.empty < 254.1437785
```

- [ ] **Step 1: Write `CheckAxioms.lean`.** For both public theorems it collects axioms and raises an error on `sorryAx`, on any axiom outside the three standard ones unless it was declared in `YahtzeeProof.Run.Lower` or `YahtzeeProof.Run.Upper`, and on a theorem name it can't find. For `chance_only` it allows only the three standard ones.
- [ ] **Step 2: Run** `lake env lean CheckAxioms.lean`. Expected: FAIL, because `no_strategy_beats` does not exist. This covers Review Focus 5.
- [ ] **Step 3: Prove the three theorems.** Rerun Step 2's command. Expected: PASS.
- [ ] **Step 4: Prove it can fail,** in a scratch copy of `proof/` outside the repo. Remove the +100 bonus from `Rules.lean` only and build, then from `YahtzeeCompute.lean` only and build. Expected: both builds FAIL.
- [ ] **Step 5: Write `proof/README.md`:** the two theorems in plain English, the trust list from the spec, how to build, build time, and Step 4's results.
- [ ] **Step 6: Commit** `feat(proof): prove the optimal expected score`.

### Task 10: Check the shipped table

**Files:** Create `tools/check-table.js`, `tools/test-check-table.js`. Modify `proof/Main.lean`.

**Interfaces — Consumes:** `build` (Task 1), `loadOptimalTable` (`tools/load-table.js`). **Produces:**

```js
// lower/upper: BigUint64Array scaled by 2^27. Returns { checked, failures, worst }
function checkTable(table, lower, upper, tolerance)
```

`lake exe bounds down --export FILE` writes all 1,048,576 entries as little-endian 64-bit unsigned integers; same for `up`.

- [ ] **Step 1: Write failing tests in `tools/test-check-table.js`,** using synthetic arrays of full size and the `ok(name, fn)` style of `test-engine.js`:
  - a table inside the bounds gives `{ checked: 786432, failures: 0 }`;
  - one entry 0.0001 above its upper bound gives `failures: 1`;
  - one `NaN` entry gives `failures: 1`;
  - a wrong value in an invalid slot (bit 11 open, flag 1) gives `failures: 0`;
  - a table or bounds array of the wrong length throws.
- [ ] **Step 2: Run** `node tools/test-check-table.js`. Expected: FAIL, module not found.
- [ ] **Step 3: Implement `checkTable`** and a command line: `node tools/check-table.js --lower=FILE --upper=FILE`, tolerance `0.00005`, exit code 1 on any failure. An entry passes only if it is finite and within the tolerance of its range.
- [ ] **Step 4: Run the tests.** Expected: PASS.
- [ ] **Step 5: Add `--export` to `Main.lean`,** export both tables to `proof/.lake/` at the same time, and run the check. Expected: 786432 checked, 0 failures, worst about 0.0000185.
- [ ] **Step 6: Commit** `feat: test the shipped table against the proven bounds`.

### Task 11: CI

**Files:** Create `.github/workflows/proof.yml`.

- [ ] **Step 1: Write the workflow.** It runs on pushes touching `proof/**`, `tools/optimal-table.bin`, either `check-table` script or the workflow itself, and on manual dispatch. It has read-only permissions and uses `leanprover/lean-action@v1` with `lake-package-directory: proof` and `use-mathlib-cache: true`. Steps: build `YahtzeeProof` and `Tests`, run `CheckAxioms.lean`, run `test-check-table.js`, export both tables, run `check-table.js`.
- [ ] **Step 2: Commit** `ci: build and check the Lean proof`.
- [ ] **Step 3: Ask Justin before pushing.** After the push, confirm both workflows pass. If the proof job takes over 20 minutes, build only through `Bounds.lean` on pushes, and run the full job on manual dispatch and on pull requests.

### Task 12: Correct and document the number

**Files:** Modify `README.md`, `src/engine.js` (two comments), `tools/test-engine.js` (`REPO_FULL_VALUE`).

- [ ] **Step 1: Change 254.143784 to 254.143778** in those three files. In `README.md`, say once, beside the table description, that the shipped Float32 table stores 254.143784 because of rounding.
- [ ] **Step 2: Change "786,432 reachable states" to "786,432 valid states"** in `README.md`.
- [ ] **Step 3: Add the spec's README paragraph** ("The optimal expected score is proven in Lean…") after the table section, linking to `proof/README.md`. Add `proof/` and the two new tools to the project layout.
- [ ] **Step 4: Verify.** `node tools/test-engine.js` prints `61 checks passed.` `git diff --stat main -- reports pdfs src/optimal-table.js tools/optimal-table.bin` prints nothing.
- [ ] **Step 5: Commit** `docs: state the proven optimal score`.
