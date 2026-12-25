import assert from 'node:assert/strict';
import { readdirSync, readFileSync } from 'node:fs';
import { test } from 'node:test';

const ROOT = new URL('../', import.meta.url);

/**
 * Node reads `x as number <= 0`, the edge runtime refuses to start the function
 * with it (E-970). So these tests were green while the function was dead.
 */
test('no comparison right behind an `as`, the edge runtime cannot parse it', () => {
  const files = readdirSync(ROOT, { recursive: true, encoding: 'utf8' })
    .filter((name) => name.endsWith('.ts') && !name.startsWith('tests'));
  assert.ok(files.length > 5);
  const found = files.flatMap((name) =>
    readFileSync(new URL(name.replaceAll('\\', '/'), ROOT), 'utf8').split('\n')
      .flatMap((line, i) => /\bas \w+ (<|>)/.test(line) ? [`${name}:${i + 1}`] : [])
  );
  assert.deepEqual(found, []);
});
