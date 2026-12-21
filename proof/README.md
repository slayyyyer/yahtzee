# The best possible Yahtzee score, proven

This is a [Lean 4](https://lean-lang.org) proof about the game in this repository. It says:

1. **No strategy averages more than 254.14377846 points**, however cleverly it uses what has
   happened in the game so far.
2. **Some strategy averages at least 254.14377819 points.**

So the best possible expected score is **254.143778** to six decimals. In Lean, from
[`Result.lean`](YahtzeeProof/Result.lean):

```lean
theorem no_strategy_beats (σ : Strategy) : expectedScore σ ≤ 34110600530 / 2 ^ 27
theorem some_strategy_reaches : ∃ σ : Strategy, 34110600494 / 2 ^ 27 ≤ expectedScore σ
```

## What you have to trust

- **That the rules are the right ones.** They are in [`Rules.lean`](YahtzeeProof/Rules.lean) and
  [`Strategy.lean`](YahtzeeProof/Strategy.lean), which are written to be read. Lean can't check
  that they describe this game.
- **Lean's kernel** and its three standard axioms.
- **Lean's compiler.** It runs the two big calculations in `YahtzeeProof/Run/`. Everything else is
  checked by the kernel alone.

`CheckAxioms.lean` fails if a result changes, if it comes to depend on any other axiom, or if code in
the proof tells the compiler to run something other than its own definition. It catches accidents;
someone who edits the check itself can still defeat it.

## What it does not cover

- The JavaScript in this repository. `tools/check-table.js` tests the shipped table against the
  proven bounds, but that is a test, not a proof.
- Match-W, which the computer uses in rounds 12 and 13 to win more often rather than score more.
- The official rules, which treat an extra Yahtzee differently.
- Strategies that make random choices. Mixing strategies can't beat the best one, but that step
  isn't written down in Lean.

## How it works

| File | What it proves |
| --- | --- |
| `Optimal.lean` | Working backwards from the end of the game is optimal |
| `ReduceDice.lean` | Only the count of each face matters, and banking early never helps |
| `ReduceCard.lean` | Only the open boxes, the upper total to 63 and the Yahtzee flag matter |
| `Entry.lean`, `Bounds.lean` | The whole-number table stays on the safe side of the true values |
| `Run/Lower.lean`, `Run/Upper.lean` | The two calculations |
| `Result.lean` | The theorems above |

`YahtzeeCompute.lean` holds the arithmetic. It rounds every division down for one table and up
for the other, so the true value is always between them. `Small.lean` also proves that a card with
only Chance open is worth exactly 70/3, without using the compiler.

## Building it

Install [elan](https://github.com/leanprover/elan), then run these in this folder:

```bash
lake exe cache get              # prebuilt Mathlib, several GB
lake build                      # the proof and its worked examples
lake env lean CheckAxioms.lean  # what the results rest on
```

The two calculations take about two minutes when run side by side on a 16-thread desktop.

To test the shipped table, export both bounds and compare from the repository root:

```bash
cd proof
lake exe bounds down --export .lake/lower.bin
lake exe bounds up --export .lake/upper.bin
cd ..
node tools/check-table.js --lower=proof/.lake/lower.bin --upper=proof/.lake/upper.bin
```

## Checking that it can fail

The +100 bonus for an extra Yahtzee was removed in two scratch copies on 2026-12-21:

- **From `Rules.lean` only:** the build stops in `ReduceCard.lean`, because the arithmetic no longer
  matches the game.
- **From `YahtzeeCompute.lean` only:** the build stops in `Entry.lean`, and Lean also reports that
  both calculated results are false.

`CheckAxioms.lean` was tested the same way on three more copies, and it rejected each one:

- `Run/Upper.lean` states its result as an axiom instead of calculating it.
- `YahtzeeCompute.lean` uses `implemented_by` to return the expected numbers.
- `optimum_to_six_places` is weakened to "between 254 and 255".
