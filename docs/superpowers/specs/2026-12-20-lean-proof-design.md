# Lean proof of the optimal Yahtzee score: design

Status: approved by Justin and built. [proof/README.md](../../../proof/README.md)
describes the finished proof.

## What this is

A Lean 4 project, in this repo, that proves two things about this game's rules:

1. No strategy has an expected final score above 254.14377846.
2. Some strategy has an expected final score of at least 254.14377819.

Together they pin the optimal expected score to **254.143778** at six decimals.

In Lean, the public result should read about like this (`2^27` is 134,217,728):

```lean
theorem no_strategy_beats (σ : Strategy) :
    expectedScore σ ≤ 34110600530 / 2^27

theorem some_strategy_reaches :
    ∃ σ : Strategy, 34110600494 / 2^27 ≤ expectedScore σ
```

**Why.** Justin asked for the proof and has not said more about the reason. This
design assumes the proof is the point: the README says "optimal" and "exact",
and this turns those words into something a machine has checked.

## Goals

- Someone who knows Yahtzee but not Lean can read the rules file and agree that
  it describes this game.
- The theorem is about the *game*: physical dice, a scorecard and any strategy.
  It is not a theorem about our solver's recurrence.
- Every assumption the proof rests on is listed, and CI fails if the list grows.
- The README states exactly what is proven, what is only tested, and what is
  neither.

## Not goals

- Proving the JavaScript correct.
- Match-W, which the computer uses in rounds 12 and 13.
- The official-rules value (254.5896) or the strict joker reading.
- The exact optimal score as a fraction. Tight bounds are enough.
- Any change to how the game plays, or a new shipped table.

## What would make this a failure

- Any `sorry`, or an axiom that is not on the list below.
- A theorem whose rules quietly copy the solver's shortcuts, so that a mistake
  in a shortcut would be "proven" too.
- A README line suggesting the whole app is verified.

## What we already know

Measured on 2026-12-20 with throwaway Node scripts. They reused `engine.js` for
scores and dice transitions, so they check its arithmetic, not its rules.

| Fact | Value |
| --- | --- |
| Lower bound, scaled by 2^27 | 34110600494 (254.14377819) |
| Upper bound, scaled by 2^27 | 34110600530 (254.14377846) |
| Widest gap between the bounds in any state | 0.000000276 |
| Largest stored value | below 2^36 |
| Largest intermediate value | below 2^49 |
| Time per bound in Node, one thread | about 76 seconds |
| Largest error in the shipped Float32 table | 0.0000188 |
| Most the shipped table's choices cost in any state | below 0.0000001 points |

The README's **254.143784** is wrong in the sixth decimal. It is what the Float32
table stores for the empty card, after rounding has built up over 13 rounds.

## Rules to encode

These are this game's rules, not the official ones.

**Dice and turns**

- Five six-sided dice. Every roll of the thrown dice is equally likely.
- A turn starts with a forced roll of all five dice.
- After the first and second rolls, the player either banks the dice in an open
  box, or holds any subset and rerolls the rest. Dice held earlier may be
  released. After the third roll, the player must bank.
- The game ends when all 13 boxes are filled.

**Boxes**

| Box | Score |
| --- | --- |
| Ones to Sixes | sum of the dice showing that face |
| Three of a Kind | sum of all dice if at least three match, else 0 |
| Four of a Kind | sum of all dice if at least four match, else 0 |
| Full House | 25 for a three and a two, or for five of a kind, else 0 |
| Small Straight | 30 if the dice contain 1234, 2345 or 3456, else 0 |
| Large Straight | 40 for 12345 or 23456, else 0 |
| Yahtzee | 50 for five of a kind, else 0 |
| Chance | sum of all dice |

**Bonuses**

- Upper bonus: 35 if Ones to Sixes total 63 or more at the end.
- Extra Yahtzee: +100 each time five of a kind is banked while the Yahtzee box
  already holds 50. It may go in any open box, for that box's normal score.
- There is no +100 if the Yahtzee box is open or holds 0.

## Approaches

| | Approach | Gives up |
| --- | --- | --- |
| 1 | **Math only.** Prove that backward induction is optimal and skip the number. | The headline result |
| 2 | **Math plus compiled check.** Lean proves the method, then runs compiled code to get the bounds. | You must also trust Lean's compiler |
| 3 | **Kernel only.** Same theorem, with the number checked by Lean's small trusted core. | Probably impractical: over 10 billion basic steps |

**Picked: 2.** Justin chose it after seeing all three. Approach 3 stays possible
later, because only the last step would change.

## How the proof fits together

```
Rules       ordered dice, a full scorecard, strategies that see everything
  │  1. backward induction is optimal
Best value  defined on the full game
  │  2. the shortcuts lose nothing
Small game  252 dice results × (open boxes, upper total to 63, Yahtzee flag)
  │  3. rounding down stays below, rounding up stays above
Bounds      whole-number arithmetic only
  │  4. run it
Result      34110600494 and 34110600530
```

### 1. Backward induction is optimal

A strategy may look at the entire history of the game: every roll, hold and
bank so far. It can only return legal moves. `expectedScore` is a plain finite
average over equally likely rolls, so no measure theory is needed.

Prove that every strategy scores at most the backward-induction value, and that
one strategy achieves it. This is the hardest part of the project.

### 2. The shortcuts lose nothing

The solver uses five shortcuts. Each needs its own lemma:

- **Dice order doesn't matter.** 7,776 ordered rolls become 252 results, each
  weighted by how many ordered rolls produce it.
- **Holding is by face, not by die.** Subsets of dice become 462 hold patterns.
- **Banking early never helps.** Holding all five dice is worth at least as much,
  so the solver can treat every turn as having three rolls.
- **The upper total can stop at 63.** Beyond that it changes nothing.
- **The rest of the card doesn't matter.** Future value depends only on the open
  boxes, the capped upper total, and whether the Yahtzee box holds 50.

### 3. The bounds are sound

Every value is multiplied by 2^27 and stored as a whole number. Each average is
a weighted sum divided by a power of 6, rounded down for the lower table and up
for the upper table. That happens three times per turn. Prove by induction that
the true value always lies between the two tables.

Use Lean's `Nat`, not fixed-width integers. The values are small enough for `Nat`
to be fast, and there is no overflow to reason about.

### 4. Run it

`native_decide` runs the compiled bounds and checks the two final integers.

Compute each of the 462 hold values once per level, then take the best allowed
hold for each dice result. That is about 4,368 multiplications per level. The
existing JavaScript recomputes shared holds and would be much slower here.

## Layout

```
proof/
  lakefile.toml, lean-toolchain
  YahtzeeProof/
    Rules.lean      the game; written to be read
    Strategy.lean   histories, strategies, expected score
    Optimal.lean    part 1
    Reduce.lean     part 2
    Compute.lean    the bounds code; does not import Mathlib
    Bounds.lean     part 3
    Small.lean      small cases with known answers
    Result.lean     part 4 and the two public theorems
  README.md         what is proven, what is trusted, how to run it
tools/check-table.js
```

The game itself keeps its zero-dependency, no-build setup. `proof/` is separate,
and nothing in `src/` refers to it.

- Pin Lean and Mathlib to matching releases. Both have a 4.37.1 release today.
- `Compute.lean` must run as compiled code. By default Lean may *interpret*
  imported definitions, which would be far slower. Setting `precompileModules`
  on a small library without Mathlib is the expected fix.
- Don't depend on MDPLib. It covers related theory, but it is pinned to a Lean
  release candidate and has no file for finite-horizon optimality. It is fine as
  a reference.

## What has to be trusted

- Lean's kernel and its three standard axioms: `propext`, `Classical.choice` and
  `Quot.sound`.
- Lean's compiler, through the axioms that `native_decide` adds.
- That `Rules.lean` describes this game. Only a person can check that.

CI runs `#print axioms` on both public theorems. It fails if it sees `sorryAx`,
or any axiom other than the three above and the expected `native_decide` ones
from `Result.lean`.

## Connecting it to the shipped table

The bounds code can also export both full tables. `tools/check-table.js` then
checks that all 786,432 valid entries in `tools/optimal-table.bin` are within
0.00005 of the proven range. The worst error measured so far is 0.0000188.

This is a **test, not a proof**: the export and the script are ordinary code. The
README must say so.

## Order of work

Each step must pass before the next one starts.

0. **Speed trial.** Install Lean, write the bounds code with no proofs, and run
   it compiled on Windows. Pass: it prints exactly 34110600494 and 34110600530,
   in 30 minutes or less in total. This comes first because it is the cheapest
   way to find out that approach 2 won't work.
1. **Chance-only game.** Prove parts 1 and 2 for general play, then apply them to
   a card where only Chance is open. Pass: the optimum is exactly **70/3**, with
   no compiler axiom.
2. **Full card.** Finish the shortcut lemmas for the upper total and Yahtzee flag.
   Pass: the one-box answers below.
3. **Bounds.** Prove part 3 for every state. Pass: the two-box brackets below.
4. **Result.** Both public theorems and the axiom check.
5. **Table check, CI and README.**

If step 0 is too slow, solve masks with the same number of open boxes in
parallel, since they don't depend on each other. If it still misses 30 minutes,
stop and bring the numbers back to Justin.

## Known answers to test against

Except for Chance in step 1, these may use `native_decide`. They are checks on the
work, and the public theorems don't depend on them.

One box open, every other box closed at 0:

| Open box | Exact optimum |
| --- | --- |
| Ones | 455/216 |
| Sixes | 455/36 |
| Full House | 11530925/1259712 |
| Large Straight | 1598475995/153055008 |
| Yahtzee | 8697425/3779136 |
| Chance | 70/3 |

Two boxes open, as a bracket:

| Open boxes | Between |
| --- | --- |
| Ones, Chance | 26.45931463 and 26.45931467 |
| Yahtzee, Chance | 27.33755842 and 27.33755847 |

Also:

- Port the scoring examples from `tools/test-engine.js` as Lean examples.
- **Prove the check can fail.** Remove the +100 bonus on a scratch copy and
  confirm that `Result.lean` no longer builds. Record the outcome in
  `proof/README.md`. This is the same idea as the bad migration in
  `migration-lab`.

## CI

- The existing Node workflow stays as it is.
- A new workflow runs when `proof/`, the shipped table or the check script
  changes. It builds the proofs, checks the axioms and runs the table check.
- If the full run is too slow for every push, build everything except
  `Result.lean` on each push and run the rest on demand and before merging.

## README changes

- Change 254.143784 to **254.143778** in `README.md`, the comments in
  `src/engine.js`, and the expected value in `tools/test-engine.js`. Mention once
  that the Float32 table stores 254.143784.
- Leave dated reports, the PDFs and generated files alone. They record what was
  measured at the time.
- "786,432 reachable states" should say **valid**. The count includes states that
  can't occur, such as an upper total of 50 with all six upper boxes open.
- Once step 4 passes, add:

> The optimal expected score is proven in Lean to lie between 254.14377819 and
> 254.14377846 for these rules. The proof trusts Lean's compiler for the final
> computation. It does not cover the JavaScript or Match-W; the shipped table is
> tested against the proven bounds.

## Calls I made

Justin hasn't confirmed these. Any of them can change.

- The proof lives in this repo under `proof/`, not in a repo of its own.
- Strategies are deterministic. Mixing strategies at random can't beat the best
  one, but proving that is an optional extra, and the README won't claim it.
- The time limit is 30 minutes for the full computation.
- The table tolerance is 0.00005.
- The number correction ships with the proof, though it could go out on its own
  today.

## Left to the builder

- How histories and strategies are represented internally, as long as the public
  theorem covers strategies that see the full history.
- Whether proofs work in rationals or reals.
- Lemma names, tactics, and how files are split beyond the layout above.
- How the axiom check is scripted.

Installing Lean and Mathlib downloads several gigabytes, so ask Justin first.
