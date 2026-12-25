import assert from 'node:assert/strict';
import { test } from 'node:test';

import { cleanJpeg } from '../_shared/jpeg.ts';
import { exif, jpeg, segment } from './jpeg_files.ts';

const clean = (bytes: Uint8Array) => {
  const result = cleanJpeg(bytes);
  assert.notEqual(typeof result, 'string', `refused: ${result}`);
  return result as Exclude<typeof result, string>;
};

const text = (bytes: Uint8Array) => Buffer.from(bytes).toString('latin1');

test('reads the size from the frame and leaves a bare picture alone', () => {
  const file = jpeg({ width: 1600, height: 1200 });
  const { bytes, width, height } = clean(file);
  assert.deepEqual([width, height], [1600, 1200]);
  assert.deepEqual(Buffer.from(bytes), Buffer.from(file));
});

test('takes out position, camera, preview, comment and whatever hangs behind', () => {
  const extras = [
    exif({ orientation: 1, more: 'GPS 48.137154 11.576124' }),
    segment(0xe1, 'http://ns.adobe.com/xap/1.0/\0<x:xmpmeta>author'),
    segment(0xe2, 'ICC_PROFILE'),
    segment(0xed, 'Photoshop 3.0 caption'),
    segment(0xfe, 'taken by somebody'),
  ];
  const file = jpeg({ extras, behind: 'ftypmp4 <script>alert(1)</script>' });
  assert.match(text(file), /48\.137154/);
  assert.deepEqual(Buffer.from(clean(file).bytes), Buffer.from(jpeg({})));
});

test('keeps the colour hint of Adobe files', () => {
  const hint = segment(0xee, 'Adobe\0\x64\0\0\0\0\0');
  assert.deepEqual(Buffer.from(clean(jpeg({ extras: [hint] })).bytes), Buffer.from(jpeg({ extras: [hint] })));
});

test('reads a progressive picture with several scans and fill bytes', () => {
  assert.equal(clean(jpeg({ frame: 0xc2, scans: 3, fill: true })).width, 640);
});

test('refuses a picture that lies on its side, in both byte orders', () => {
  for (const little of [true, false]) {
    for (const orientation of [2, 3, 6, 8]) {
      assert.equal(cleanJpeg(jpeg({ extras: [exif({ orientation, little })] })), 'rotated_picture');
    }
    clean(jpeg({ extras: [exif({ orientation: 1, little })] }));
  }
});

test('a broken EXIF block neither crashes nor gets through', () => {
  for (const body of ['Exif\0\0', 'Exif\0\0II*\0\xff\xff\xff\xff', 'Exif\0\0II*\0\x08\0\0\0\xff\xff\x12\x01']) {
    assert.deepEqual(Buffer.from(clean(jpeg({ extras: [segment(0xe1, body)] })).bytes), Buffer.from(jpeg({})));
  }
});

test('refuses what is no JPEG', () => {
  const good = jpeg({});
  const files: Record<string, Uint8Array> = {
    empty: new Uint8Array(),
    'two bytes': good.subarray(0, 2),
    PNG: Buffer.from('\x89PNG\r\n\x1a\n', 'latin1'),
    HTML: Buffer.from('<html><script>alert(1)</script>'),
    SVG: Buffer.from('<svg xmlns="http://www.w3.org/2000/svg"/>'),
    'JPEG start, then HTML': Buffer.concat([good.subarray(0, 2), Buffer.from('<html>')]),
    'cut off': good.subarray(0, good.length - 2),
    'cut off in a segment': good.subarray(0, 9),
    'no picture data': jpeg({ scans: 0 }),
    'no frame': jpeg({ frame: null }),
    'two frames': jpeg({ frames: 2 }),
    'height zero': jpeg({ height: 0 }),
    'width zero': jpeg({ width: 0 }),
    'CMYK, four colours': jpeg({ components: 4 }),
    'arithmetic coding': jpeg({ frame: 0xc9 }),
    'height told later': jpeg({ extras: [segment(0xdc, '\x04\xb0')] }),
    'segment length zero': Buffer.concat([good.subarray(0, 2), Buffer.from([0xff, 0xdb, 0, 0]), good.subarray(2)]),
  };
  for (const [name, bytes] of Object.entries(files)) {
    assert.equal(cleanJpeg(bytes), 'not_a_jpeg', name);
  }
});

test('ten thousand damaged files never crash and never grow', () => {
  const file = jpeg({ extras: [exif({ orientation: 1, more: 'x' })], scans: 2 });
  let seed = 7;
  const next = (below: number) => (seed = (seed * 48271) % 2147483647) % below;
  for (let i = 0; i < 10_000; i++) {
    const damaged = Uint8Array.from(file);
    for (let n = next(4) + 1; n > 0; n--) {
      damaged[next(damaged.length)] = next(256);
    }
    const result = cleanJpeg(damaged);
    if (typeof result !== 'string') {
      assert.ok(result.bytes.length <= damaged.length);
    }
  }
});
