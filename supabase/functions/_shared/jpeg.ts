/**
 * Checks that bytes really are a JPEG and takes out everything that is not the
 * picture: position, camera, preview image, comments, whatever hangs behind it.
 *
 * Works on the container only and never decodes a pixel. The picture itself
 * stays byte for byte the same, so nothing is lost and no library is needed.
 * What it cannot tell is whether the picture data makes sense: a file with the
 * right frame and noise inside passes and looks like noise.
 */

export interface CleanJpeg {
  bytes: Uint8Array<ArrayBuffer>;
  width: number;
  height: number;
}

export type JpegTrouble = 'not_a_jpeg' | 'rotated_picture';

/** Baseline, extended and progressive. No phone writes the others. */
const FRAMES = [0xc0, 0xc1, 0xc2];
/** Quantisation, Huffman tables, restart interval. */
const TABLES = [0xdb, 0xc4, 0xdd];

export function cleanJpeg(bytes: Uint8Array): CleanJpeg | JpegTrouble {
  if (bytes[0] !== 0xff || bytes[1] !== 0xd8) {
    return 'not_a_jpeg';
  }
  const kept: Uint8Array[] = [bytes.subarray(0, 2)];
  let size: { width: number; height: number } | null = null;
  let scans = 0;
  let at = 2;
  while (at + 1 < bytes.length) {
    if (bytes[at] !== 0xff) {
      return 'not_a_jpeg';
    }
    const marker = bytes[at + 1];
    if (marker === 0xff) {
      at++; // A fill byte.
      continue;
    }
    if (marker === 0xd9) {
      if (size === null || scans === 0) {
        return 'not_a_jpeg';
      }
      kept.push(bytes.subarray(at, at + 2));
      // Whatever follows is not kept, for example the video of a motion photo.
      return { bytes: joined(kept), ...size };
    }
    const length = (bytes[at + 2] << 8) | bytes[at + 3];
    let end = at + 2 + length;
    if (!(length >= 2) || end > bytes.length) {
      return 'not_a_jpeg';
    }
    const body = bytes.subarray(at + 4, end);
    if (FRAMES.includes(marker)) {
      const components = body[5];
      if (size !== null || body[0] !== 8 || (components !== 1 && components !== 3) || body.length !== 6 + 3 * components) {
        return 'not_a_jpeg';
      }
      size = { height: (body[1] << 8) | body[2], width: (body[3] << 8) | body[4] };
      if (size.height === 0 || size.width === 0) {
        return 'not_a_jpeg';
      }
    } else if (marker === 0xda) {
      if (size === null) {
        return 'not_a_jpeg';
      }
      scans++;
      end = endOfScan(bytes, end);
    } else if (marker === 0xe1 && orientationOf(body) !== 1) {
      return 'rotated_picture';
    } else if ((marker >= 0xe0 && marker <= 0xef) || marker === 0xfe) {
      // The colour hint of old Adobe files stays, without it red turns green.
      if (marker !== 0xee || !startsWith(body, 'Adobe') || body.length !== 12) {
        at = end;
        continue;
      }
    } else if (!TABLES.includes(marker)) {
      return 'not_a_jpeg';
    }
    kept.push(bytes.subarray(at, end));
    at = end;
  }
  return 'not_a_jpeg';
}

/** Picture data ends at the first marker that is neither an escaped 0xff nor a restart. */
function endOfScan(bytes: Uint8Array, from: number): number {
  let at = from;
  while (at + 1 < bytes.length) {
    if (bytes[at] === 0xff) {
      const next = bytes[at + 1];
      if (next !== 0x00 && next !== 0xff && !(next >= 0xd0 && next <= 0xd7)) {
        return at;
      }
    }
    at++;
  }
  return bytes.length;
}

/**
 * 1 is upright. A phone held sideways writes the picture lying down and notes
 * it here. Without the note it would lie down for good, and a spot in it would
 * be somewhere else, so such a file is refused instead.
 */
function orientationOf(body: Uint8Array): number {
  if (!startsWith(body, 'Exif\0\0') || body.length < 14) {
    return 1;
  }
  const view = new DataView(body.buffer, body.byteOffset + 6, body.length - 6);
  const little = view.getUint16(0) === 0x4949;
  const first = view.getUint32(4, little);
  if (first + 2 > view.byteLength) {
    return 1;
  }
  const entries = view.getUint16(first, little);
  for (let i = 0; i < entries; i++) {
    const entry = first + 2 + 12 * i;
    if (entry + 12 > view.byteLength) {
      return 1;
    }
    if (view.getUint16(entry, little) === 0x0112) {
      return view.getUint16(entry + 8, little) || 1;
    }
  }
  return 1;
}

function startsWith(body: Uint8Array, word: string): boolean {
  return [...word].every((letter, i) => body[i] === letter.charCodeAt(0));
}

function joined(parts: Uint8Array[]): Uint8Array<ArrayBuffer> {
  const all = new Uint8Array(parts.reduce((sum, part) => sum + part.length, 0));
  let at = 0;
  for (const part of parts) {
    all.set(part, at);
    at += part.length;
  }
  return all;
}
