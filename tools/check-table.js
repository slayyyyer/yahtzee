/*
 * Compare the shipped table with the bounds proven in proof/.
 *
 *   node tools/check-table.js --lower=FILE --upper=FILE
 *
 * proof/README.md shows how to export the two files. This is a test, not a
 * proof: the export and this script are ordinary code.
 */
'use strict';

const fs = require('fs');
const { loadOptimalTable } = require('./load-table.js');

const TABLE_SIZE = 1048576;
const SCALE = 2 ** 27;
const TOLERANCE = 0.00005;
const YAHTZEE_BIT = 1 << 11;

/** The Yahtzee box cannot be open and hold 50 at the same time. */
function isValidSlot(slot) {
  const bits = slot >> 7;
  const flag = slot & 1;
  return !(flag && (bits & YAHTZEE_BIT));
}

/**
 * `lower` and `upper` are BigUint64Arrays scaled by 2^27. An entry passes only
 * if it is finite and no further than `tolerance` outside its bounds.
 * Returns { checked, failures, worst }, where `worst` is the largest distance
 * outside the bounds among finite entries.
 */
function checkTable(table, lower, upper, tolerance) {
  for (const [name, array] of [['table', table], ['lower bounds', lower], ['upper bounds', upper]]) {
    if (array.length !== TABLE_SIZE) {
      throw new Error('The ' + name + ' has ' + array.length + ' entries; expected ' + TABLE_SIZE + '.');
    }
  }

  let checked = 0;
  let failures = 0;
  let worst = 0;
  for (let slot = 0; slot < TABLE_SIZE; slot++) {
    if (!isValidSlot(slot)) continue;
    if (lower[slot] > upper[slot]) {
      throw new Error('The lower bound is above the upper bound at slot ' + slot + '.');
    }
    checked++;
    const value = table[slot];
    if (!Number.isFinite(value)) { failures++; continue; }
    const outside = Math.max(0, Number(lower[slot]) / SCALE - value, value - Number(upper[slot]) / SCALE);
    if (outside > worst) worst = outside;
    if (outside > tolerance) failures++;
  }
  return { checked, failures, worst };
}

function readBounds(file) {
  const buf = fs.readFileSync(file);
  if (buf.length !== TABLE_SIZE * 8) {
    throw new Error(file + ' has ' + buf.length + ' bytes; expected ' + TABLE_SIZE * 8 + '.');
  }
  const out = new BigUint64Array(TABLE_SIZE);
  for (let i = 0; i < TABLE_SIZE; i++) out[i] = buf.readBigUInt64LE(i * 8);
  return out;
}

function main() {
  const files = {};
  for (const arg of process.argv.slice(2)) {
    const match = /^--(lower|upper)=(.+)$/.exec(arg);
    if (!match) throw new Error('Unknown argument: ' + arg);
    files[match[1]] = match[2];
  }
  if (!files.lower || !files.upper) {
    throw new Error('Usage: node tools/check-table.js --lower=FILE --upper=FILE');
  }
  const table = loadOptimalTable();
  if (!table) throw new Error('tools/optimal-table.bin is missing.');

  const result = checkTable(table, readBounds(files.lower), readBounds(files.upper), TOLERANCE);
  console.log('Checked ' + result.checked + ' states: ' + result.failures + ' failures, worst ' +
    result.worst.toFixed(7) + ' outside the proven bounds (allowed ' + TOLERANCE + ').');
  if (result.failures) process.exitCode = 1;
}

if (require.main === module) {
  try {
    main();
  } catch (err) {
    console.error(err.message);
    process.exitCode = 1;
  }
}

module.exports = { checkTable };
