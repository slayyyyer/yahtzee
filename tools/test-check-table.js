/*
 * Tests for the comparison between the shipped table and the proven bounds.
 *   node tools/test-check-table.js
 */
'use strict';

const assert = require('assert');
const { checkTable } = require('./check-table.js');

const SIZE = 1048576;
const SCALE = 2 ** 27;
const TOLERANCE = 0.00005;
const FULL_CARD = 8191 * 128;
// Only the Yahtzee box is open, yet the flag says it already holds 50.
const INVALID_SLOT = 2048 * 128 + 1;

let passed = 0;
function ok(name, fn) {
  try {
    fn();
    passed++;
    console.log('  ok  ' + name);
  } catch (err) {
    console.error('  FAIL ' + name);
    console.error(err && err.stack ? err.stack : err);
    process.exitCode = 1;
  }
}

/** Every value is 100, and the bounds sit just either side of it. */
function sample() {
  return {
    table: new Float32Array(SIZE).fill(100),
    lower: new BigUint64Array(SIZE).fill(BigInt(100 * SCALE - 10)),
    upper: new BigUint64Array(SIZE).fill(BigInt(100 * SCALE + 10))
  };
}

function run(s) { return checkTable(s.table, s.lower, s.upper, TOLERANCE); }

ok('a table inside its bounds passes', () => {
  const result = run(sample());
  assert.strictEqual(result.checked, 786432);
  assert.strictEqual(result.failures, 0);
  assert.strictEqual(result.worst, 0);
});

ok('a value too far above its bound fails', () => {
  const s = sample();
  s.table[FULL_CARD] = 100.0001;
  assert.strictEqual(run(s).failures, 1);
});

ok('a value too far below its bound fails', () => {
  const s = sample();
  s.table[FULL_CARD] = 99.9999;
  assert.strictEqual(run(s).failures, 1);
});

ok('NaN fails', () => {
  const s = sample();
  s.table[FULL_CARD] = NaN;
  assert.strictEqual(run(s).failures, 1);
});

ok('states that cannot occur are skipped', () => {
  const s = sample();
  s.table[INVALID_SLOT] = 12345;
  assert.strictEqual(run(s).failures, 0);
});

ok('arrays of the wrong length are rejected', () => {
  const s = sample();
  assert.throws(() => checkTable(s.table.subarray(1), s.lower, s.upper, TOLERANCE), /entries/);
  assert.throws(() => checkTable(s.table, s.lower.subarray(1), s.upper, TOLERANCE), /entries/);
  assert.throws(() => checkTable(s.table, s.lower, s.upper.subarray(1), TOLERANCE), /entries/);
});

ok('bounds given the wrong way round are rejected', () => {
  const s = sample();
  assert.throws(() => checkTable(s.table, s.upper, s.lower, TOLERANCE), /lower bound is above/);
});

console.log('\n' + passed + ' checks passed.');
