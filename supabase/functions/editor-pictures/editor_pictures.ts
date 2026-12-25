import { type FunctionSetup, handlerFor, onlyFields, record, Refusal } from '../_shared/http.ts';
import { cleanJpeg, type CleanJpeg } from '../_shared/jpeg.ts';
import { Project, SqlRefusal } from '../_shared/project.ts';

const BUCKET = 'published-media';
/**
 * The two sizes of every picture. The app opens a story with the small one: 800
 * pixels are still sharp enough at the top of the page, 480 were not. A picture
 * at quality 80 stays well below both limits, and they keep one careless export
 * from eating the monthly traffic of everybody. The bucket allows the larger.
 */
const LARGE = { longest: 1600, maxBytes: 1024 * 1024 };
const SMALL = { longest: 800, maxBytes: 300 * 1024 };
/** Both files in base64, and the texts. */
const MAX_REQUEST_BYTES = Math.ceil((LARGE.maxBytes + SMALL.maxBytes) / 3) * 4 + 64 * 1024;
/**
 * Without a paid plan nothing can clear the CDN, so this is how long a
 * withdrawn picture can still be loaded by someone who kept its address. The
 * app keeps no picture on the phone, a longer time would only save the CDN work.
 */
const CACHE = 'max-age=3600';

/**
 * Puts a picture of the editors into the public bucket, or takes one back.
 *
 * The database cannot look into a file. This does, and it is the only one with
 * the key to write there. Who may is still decided by the database, which gets
 * the token of the person asking.
 */
export function editorPicturesHandler(setup: FunctionSetup): (request: Request) => Promise<Response> {
  const project = new Project(setup);
  return handlerFor(setup, async (body, request) => {
    try {
      const answer = body.action === 'withdraw'
        ? await withdraw(project, request, body)
        : await publish(project, request, body);
      await sweep(project);
      return answer;
    } catch (error) {
      throw error instanceof SqlRefusal ? refusalOf(error) : error;
    }
  }, { maxBytes: MAX_REQUEST_BYTES });
}

async function publish(project: Project, request: Request, body: Record<string, unknown>): Promise<unknown> {
  onlyFields(body, ['action', 'operation', 'picture', 'large', 'small']);
  if (body.action !== 'publish' || typeof body.operation !== 'string') {
    throw new Refusal('invalid_request');
  }
  const large = pictureIn(body.large, LARGE);
  const small = pictureIn(body.small, SMALL);
  // Same proportions, up to a rounded pixel: a spot has to be the same in both.
  if (Math.abs(large.width * small.height - small.width * large.height) > Math.max(large.width, large.height)) {
    throw new Refusal('wrong_dimensions');
  }
  const picture = {
    ...record(body.picture),
    file_sha256: await sha256(large.bytes, small.bytes),
  };
  // Same operation, same picture, and never other files: the fingerprint is part of the receipt.
  const receipt = record(await project.callAs(request, 'register_picture', { p_payload: picture, p_operation: body.operation }));
  const id = record(receipt.data).media_id;
  if (typeof id !== 'string') {
    throw new Refusal('upstream_down');
  }
  await Promise.all([
    project.store(BUCKET, `${id}_${LARGE.longest}.jpg`, large.bytes, CACHE),
    project.store(BUCKET, `${id}_${SMALL.longest}.jpg`, small.bytes, CACHE),
  ]);
  const state = await project.callAsServer('finish_picture', {
    p_media_id: id,
    p_large: await measured(large),
    p_small: await measured(small),
  });
  return { media_id: id, state, width: large.width, height: large.height };
}

async function withdraw(project: Project, request: Request, body: Record<string, unknown>): Promise<unknown> {
  onlyFields(body, ['action', 'operation', 'media_id', 'reason']);
  await project.callAs(request, 'withdraw_picture', {
    p_media_id: body.media_id,
    p_reason: body.reason,
    p_operation: body.operation,
  });
  return { media_id: body.media_id, state: 'blocked' };
}

/**
 * Deletes files no finished picture points to: withdrawn ones and those of an
 * upload that broke off. If it fails, the next call does it.
 */
async function sweep(project: Project): Promise<void> {
  try {
    await project.remove(BUCKET, await project.callAsServer('unused_picture_files', {}) as string[]);
  } catch {
    // The picture is published or withdrawn all the same.
  }
}

function pictureIn(value: unknown, { longest, maxBytes }: { longest: number; maxBytes: number }): CleanJpeg {
  if (typeof value !== 'string') {
    throw new Refusal('invalid_request');
  }
  // Before decoding: a decoded file is a second copy in memory.
  if (value.length > Math.ceil(maxBytes / 3) * 4) {
    throw new Refusal('file_too_large');
  }
  let bytes: Uint8Array;
  try {
    bytes = Uint8Array.from(atob(value), (letter) => letter.charCodeAt(0));
  } catch {
    throw new Refusal('invalid_request');
  }
  if (bytes.length > maxBytes) {
    throw new Refusal('file_too_large');
  }
  const picture = cleanJpeg(bytes);
  if (typeof picture === 'string') {
    throw new Refusal(picture);
  }
  if (Math.max(picture.width, picture.height) > longest || Math.min(picture.width, picture.height) < 120) {
    throw new Refusal('wrong_dimensions');
  }
  return picture;
}

async function measured({ bytes, width, height }: CleanJpeg): Promise<Record<string, unknown>> {
  return { byte_size: bytes.length, width, height, sha256: await sha256(bytes) };
}

async function sha256(...parts: Uint8Array<ArrayBuffer>[]): Promise<string> {
  const digest = new Uint8Array(await crypto.subtle.digest('SHA-256', await new Blob(parts).arrayBuffer()));
  return Array.from(digest, (byte) => byte.toString(16).padStart(2, '0')).join('');
}

function refusalOf({ code, message }: SqlRefusal): Refusal {
  switch (code) {
    case '42501':
      return new Refusal(message === 'editor role required' ? 'forbidden' : 'sign_in_required');
    case '22023':
    case '22P02':
      return new Refusal('invalid_request');
    case '40001':
    case '55000':
      return new Refusal('conflict');
    default:
      return new Refusal('upstream_down');
  }
}
