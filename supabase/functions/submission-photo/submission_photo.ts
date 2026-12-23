import { type FunctionSetup, handlerFor, onlyFields, Refusal } from '../_shared/http.ts';
import { cleanJpeg, type CleanJpeg } from '../_shared/jpeg.ts';
import { Project, SqlRefusal } from '../_shared/project.ts';

/** Where people upload. Nobody but this function reads it. */
const INBOX = 'submission-photos';
/** Checked photos. Every request asks the database whether it may be seen. */
const PHOTOS = 'story-photos';
const LONGEST = 1600;
const SHORTEST = 600;
/** For the device that loaded it. No cache in between may answer for the database. */
const CACHE = 'private, max-age=3600';

/** What the database says about a photo of the person asking. */
interface Announced {
  state: string;
  path: string;
  byte_size: number;
  sha256: string;
}

/**
 * Checks a photo a person has just uploaded: `confirm`. The clean copy goes
 * where the editors and later everybody can see it, the original is deleted.
 *
 * `sweep` deletes files nobody needs any more. It takes no more than the public
 * key, because it does the same whoever asks and however often.
 */
export function submissionPhotoHandler(setup: FunctionSetup): (request: Request) => Promise<Response> {
  const project = new Project(setup);
  return handlerFor(setup, async (body, request) => {
    if (body.action === 'sweep') {
      onlyFields(body, ['action']);
      return { deleted: await sweep(project) };
    }
    onlyFields(body, ['action', 'media_id']);
    if (body.action !== 'confirm' || typeof body.media_id !== 'string') {
      throw new Refusal('invalid_request');
    }
    try {
      return { media_id: body.media_id, state: await confirm(project, request, body.media_id) };
    } catch (error) {
      throw error instanceof SqlRefusal ? refusalOf(error) : error;
    } finally {
      await sweep(project).catch(() => {
        // The next call does it.
      });
    }
  });
}

async function confirm(project: Project, request: Request, id: string): Promise<string> {
  const ask = async () => await project.callAs(request, 'photo_to_check', { p_media_id: id }) as Announced;
  const announced = await ask();
  if (announced.state !== 'reserved') {
    return announced.state;
  }
  const file = await project.load(INBOX, announced.path);
  if (file === null) {
    // Two calls at once: the other one was faster and has cleared the inbox.
    const { state } = await ask();
    if (state !== 'reserved') {
      return state;
    }
    throw new Refusal('wrong_file');
  }
  let photo: CleanJpeg;
  try {
    photo = await checked(file, announced);
  } catch (error) {
    await project.remove(INBOX, [announced.path]);
    throw error;
  }
  await project.store(PHOTOS, announced.path, photo.bytes, CACHE);
  return await project.callAsServer('finish_photo_check', {
    p_media_id: id,
    p_measured: { byte_size: photo.bytes.length, width: photo.width, height: photo.height, sha256: await sha256(photo.bytes) },
  }) as string;
}

async function checked(file: Uint8Array<ArrayBuffer>, announced: Announced): Promise<CleanJpeg> {
  if (file.length !== announced.byte_size || await sha256(file) !== announced.sha256) {
    throw new Refusal('wrong_file');
  }
  const photo = cleanJpeg(file);
  if (typeof photo === 'string') {
    throw new Refusal(photo);
  }
  if (Math.max(photo.width, photo.height) > LONGEST || Math.min(photo.width, photo.height) < SHORTEST) {
    throw new Refusal('wrong_dimensions');
  }
  return photo;
}

/** The original of a checked photo is among the files that are due. */
async function sweep(project: Project): Promise<number> {
  const due = await project.callAsServer('due_photo_files', {}) as Record<string, string[]>;
  for (const bucket of [INBOX, PHOTOS]) {
    await project.remove(bucket, due[bucket]);
  }
  return due[INBOX].length + due[PHOTOS].length;
}

async function sha256(bytes: Uint8Array<ArrayBuffer>): Promise<string> {
  const digest = new Uint8Array(await crypto.subtle.digest('SHA-256', bytes));
  return Array.from(digest, (byte) => byte.toString(16).padStart(2, '0')).join('');
}

function refusalOf({ code, message }: SqlRefusal): Refusal {
  switch (code) {
    case '42501':
      return new Refusal(message === 'photo not accessible' ? 'forbidden' : 'sign_in_required');
    case '22P02':
      return new Refusal('invalid_request');
    case '40001':
      return new Refusal('conflict');
    default:
      return new Refusal('upstream_down');
  }
}
