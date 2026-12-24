import assert from 'node:assert/strict';
import { test } from 'node:test';

import { deleteAccountHandler } from '../delete-account/delete_account.ts';
import { APP_KEY, FakeProvider, type SentRequest, setup } from './support.ts';

const ACCOUNT = 'a1111111-1111-4111-8111-111111111111';
const OTHER = 'b2222222-2222-4222-8222-222222222222';
const OPERATION = '7d0f0a52-0000-4000-8000-000000000002';
const TOKEN = 'token-of-the-person';
const SECRET = 'sb_secret_test';
const ASK = { operation_id: OPERATION };

const refusal = (code: string, message: string, status = 400) => Response.json({ code, message }, { status });
const nothing = () => new Response(null, { status: 204 });

type Step = 'ready' | 'close_my_account' | 'list_account_files' | 'storage' | 'erase_closed_account' | 'login' | 'finish_account_erasure';

/**
 * Database, storage and sign-in service with the rules of the migration: a step
 * refuses if the one before is missing. `broken` is a step that fails.
 */
class FakeProject {
  closed = new Set<string>();
  erased = new Set<string>();
  finished = new Set<string>();
  logins = new Set([ACCOUNT, OTHER]);
  files: Record<string, string[]> = {};
  filesPerRound = 2;
  role = false;
  busy = false;
  broken: Step | null = null;
  problems: [string, string][] = [];
  answers: Partial<Record<Step, () => Response | Promise<Response>>> = {};

  readonly provider: FakeProvider = new FakeProvider(() => this.#answer(this.provider.requests.at(-1)!));
  readonly env: Record<string, string | undefined>;

  constructor(env: Record<string, string | undefined> = {}) {
    this.env = { SUPABASE_URL: 'http://project.test/', SUPABASE_SECRET_KEYS: JSON.stringify({ default: SECRET }), ...env };
  }

  ask(body: unknown, headers: Record<string, string> = { authorization: `Bearer ${TOKEN}` }): Promise<Response> {
    return setup(deleteAccountHandler, this.provider, this.env).ask(body, headers);
  }

  steps(): string[] {
    return this.provider.requests.map((request) => stepOf(request));
  }

  #answer(request: SentRequest): Response | Promise<Response> {
    const step = stepOf(request) as Step;
    const body = JSON.parse(request.body ?? '{}');
    if (this.answers[step]) {
      return this.answers[step]();
    }
    if (this.broken === step) {
      return new Response('broken pipe: a1111111 anna@example.test', { status: 500 });
    }
    switch (step as string) {
      case 'close_my_account': {
        if (this.role) {
          return refusal('55000', 'active role must be revoked before account deletion');
        }
        const run = !this.busy && !this.finished.has(ACCOUNT);
        this.closed.add(ACCOUNT);
        return Response.json({ api_version: 1, data: { account_id: ACCOUNT, state: this.finished.has(ACCOUNT) ? 'deleted' : 'closed', run } });
      }
      case 'list_open_erasures':
        return Response.json([...this.closed].filter((account) => !this.finished.has(account)));
      case 'list_account_files': {
        const left = Object.entries(this.files).filter(([, names]) => names.length > 0);
        return Response.json(Object.fromEntries(left.map(([bucket, names]) => [bucket, names.slice(0, this.filesPerRound)])));
      }
      case 'storage': {
        const bucket = decodeURIComponent(request.url.split('/').at(-1)!);
        this.files[bucket] = this.files[bucket].filter((name) => !body.prefixes.includes(name));
        return Response.json([]);
      }
      case 'note_erasure_problem':
        this.problems.push([body.p_user, body.p_problem]);
        return nothing();
      case 'ready':
        return refusal('55000', 'account not closed');
      case 'erase_closed_account':
        if (!this.closed.has(body.p_user)) {
          return refusal('55000', 'account not closed');
        }
        this.erased.add(body.p_user);
        return nothing();
      case 'login': {
        const account = request.url.split('/').at(-1)!;
        if (!this.erased.has(account)) {
          return Response.json({ code: 500, error_code: 'unexpected_failure' }, { status: 500 });
        }
        return this.logins.delete(account) ? Response.json({}) : Response.json({ error_code: 'user_not_found' }, { status: 404 });
      }
      case 'finish_account_erasure':
        if (this.logins.has(body.p_user)) {
          return refusal('55000', 'login still exists');
        }
        this.finished.add(body.p_user);
        return nothing();
      default:
        return refusal('PGRST202', 'unknown');
    }
  }
}

/** The check before anything else is the erasing step without an account. */
function stepOf({ url, body }: SentRequest): string {
  const { pathname } = new URL(url);
  if (pathname.endsWith('/erase_closed_account') && JSON.parse(body!).p_user === null) {
    return 'ready';
  }
  return pathname.startsWith('/storage/') ? 'storage' : pathname.startsWith('/auth/') ? 'login' : pathname.split('/').at(-1)!;
}

const read = async (answer: Response) => [answer.status, await answer.json()];

test('closes, clears the files, erases, deletes the login, finishes', async () => {
  const project = new FakeProject();
  project.files = { 'submission-photos': ['a.jpg', 'b.jpg', 'c.jpg'] };
  assert.deepEqual(await read(await project.ask(ASK)), [200, { state: 'deleted' }]);
  assert.deepEqual(project.steps(), [
    'ready', 'close_my_account',
    'list_account_files', 'storage', 'list_account_files', 'storage', 'list_account_files',
    'erase_closed_account', 'login', 'finish_account_erasure',
  ]);
  assert.deepEqual([...project.logins], [OTHER]);
});

test('closes with the token of the person, does the rest with the secret key', async () => {
  const project = new FakeProject();
  await project.ask(ASK);
  const close = project.provider.requests.find((request) => stepOf(request) === 'close_my_account')!;
  const rest = project.provider.requests.filter((request) => request !== close);
  assert.equal(close.headers.apikey, APP_KEY);
  assert.equal(close.headers.authorization, `Bearer ${TOKEN}`);
  assert.deepEqual(JSON.parse(close.body!), { p_operation: OPERATION, p_remove_stories: false });
  assert.ok(rest.length > 0);
  for (const request of rest) {
    assert.equal(request.headers.apikey, SECRET);
    assert.equal(request.headers.authorization, undefined);
  }
});

test('passes on the wish to take the published stories along, and only a clear one', async () => {
  for (const wish of [true, false]) {
    const project = new FakeProject();
    assert.equal((await project.ask({ ...ASK, remove_stories: wish })).status, 200);
    const close = project.provider.requests.find((request) => stepOf(request) === 'close_my_account')!;
    assert.equal(JSON.parse(close.body!).p_remove_stories, wish);
  }
  for (const wish of ['true', 1, null, {}]) {
    const project = new FakeProject();
    assert.deepEqual(await read(await project.ask({ ...ASK, remove_stories: wish })), [400, { error: 'invalid_request' }]);
    assert.deepEqual(project.steps(), []);
  }
});

test('the login goes for good, no soft delete', async () => {
  const project = new FakeProject();
  await project.ask(ASK);
  const login = project.provider.requests.find((request) => stepOf(request) === 'login')!;
  assert.equal(login.method, 'DELETE');
  assert.equal(login.url, `http://project.test/auth/v1/admin/users/${ACCOUNT}`);
  assert.deepEqual(JSON.parse(login.body!), { should_soft_delete: false });
});

test('an old secret key goes into both headers', async () => {
  const project = new FakeProject({ SUPABASE_SECRET_KEYS: undefined, SUPABASE_SERVICE_ROLE_KEY: 'old.jwt.key' });
  await project.ask(ASK);
  assert.equal(project.provider.requests[0].headers.apikey, 'old.jwt.key');
  assert.equal(project.provider.requests[0].headers.authorization, 'Bearer old.jwt.key');
});

test('nobody can name an account: a foreign one in the question is refused', async () => {
  for (const body of [{ ...ASK, user_id: OTHER }, { ...ASK, account_id: OTHER }, { action: 'sweep', user_id: OTHER }, { ...ASK, action: 'sweep' }]) {
    const project = new FakeProject();
    assert.deepEqual(await read(await project.ask(body)), [400, { error: 'invalid_request' }]);
    assert.deepEqual(project.steps(), []);
  }
});

test('without a proper operation_id nothing is asked', async () => {
  for (const body of [{}, { operation_id: null }, { operation_id: 1 }, { operation_id: 'x' }, { operation_id: `${OPERATION}0` }, { action: 'delete' }, []]) {
    const project = new FakeProject();
    assert.equal((await project.ask(body)).status, 400);
    assert.deepEqual(project.steps(), []);
  }
});

test('without a session nothing is asked, the public key is none', async () => {
  for (const authorization of [undefined, `Bearer ${APP_KEY}`, 'Basic abc', 'Bearer ']) {
    const project = new FakeProject();
    assert.deepEqual(await read(await project.ask(ASK, authorization === undefined ? {} : { authorization })), [401, { error: 'sign_in_required' }]);
    assert.deepEqual(project.steps(), []);
  }
});

test('what the database says about the person', async () => {
  const cases: [Response, number, string][] = [
    [refusal('PGRST301', 'JWT expired', 401), 401, 'sign_in_required'],
    [refusal('42501', 'permission denied for function close_my_account', 401), 401, 'sign_in_required'],
    [refusal('42501', 'account required', 403), 403, 'guest'],
    [refusal('42501', 'recent sign-in required', 403), 401, 'recent_sign_in_required'],
    [refusal('55000', 'active role must be revoked before account deletion'), 409, 'active_role'],
    [refusal('PGRST202', 'Could not find the function', 404), 503, 'not_configured'],
    [refusal('XX000', 'something with anna@example.test'), 502, 'upstream_down'],
    [new Response('<html>', { status: 502 }), 502, 'upstream_down'],
    [Response.json({ data: { state: 'closed' } }), 502, 'upstream_down'],
    [Response.json(null), 502, 'upstream_down'],
    [Response.json({ data: { account_id: ACCOUNT, state: 'strange' } }), 502, 'upstream_down'],
  ];
  for (const [answer, status, error] of cases) {
    const project = new FakeProject();
    project.answers.close_my_account = () => answer;
    assert.deepEqual(await read(await project.ask(ASK)), [status, { error }]);
    assert.deepEqual(project.steps(), ['ready', 'close_my_account']);
  }
});

test('whoever does not hear back does not claim that nothing happened', async () => {
  const project = new FakeProject();
  project.answers.close_my_account = () => Promise.reject(new TypeError('connection reset'));
  assert.deepEqual(await read(await project.ask(ASK)), [502, { error: 'upstream_down' }]);
});

test('without the secret key the account is not even closed', async () => {
  for (const env of [{ SUPABASE_SECRET_KEYS: undefined }, { SUPABASE_SECRET_KEYS: 'x' }, { SUPABASE_URL: undefined }]) {
    const project = new FakeProject(env);
    assert.deepEqual(await read(await project.ask(ASK)), [503, { error: 'not_configured' }]);
    assert.equal(project.closed.size, 0);
  }
});

test('a secret key that does not work never closes an account', async () => {
  for (const answer of [Response.json({ message: 'Invalid API key' }, { status: 401 }), refusal('PGRST202', 'Could not find the function', 404), nothing()]) {
    const project = new FakeProject();
    project.answers.ready = () => answer;
    assert.deepEqual(await read(await project.ask(ASK)), [503, { error: 'not_configured' }]);
    assert.deepEqual(project.steps(), ['ready']);
    assert.equal(project.closed.size, 0);
  }
});

const PROBLEM: Partial<Record<Step, string>> = {
  list_account_files: 'files', storage: 'files', erase_closed_account: 'data', login: 'login', finish_account_erasure: 'finish',
};

const LATER: Step[] = ['list_account_files', 'storage', 'erase_closed_account', 'login', 'finish_account_erasure'];

for (const step of LATER) {
  test(`a crash at ${step}: closed, and the next run finishes`, async () => {
    const project = new FakeProject();
    project.files = { photos: ['a.jpg'] };
    project.broken = step;
    const answer = await project.ask(ASK);
    const text = await answer.text();
    assert.equal(answer.status, 202);
    assert.equal(text, '{"state":"closed"}');
    assert.deepEqual(project.steps().slice(-2), [step, 'note_erasure_problem']);
    assert.deepEqual(project.problems, [[ACCOUNT, PROBLEM[step]]]);
    assert.deepEqual(await read(await project.ask({ action: 'sweep' }, {})), [200, { state: 'open', open: 1 }]);
    project.broken = null;
    assert.deepEqual(await read(await project.ask({ action: 'sweep' }, {})), [200, { state: 'done', open: 0 }]);
    assert.deepEqual([...project.finished], [ACCOUNT]);
    assert.deepEqual([...project.logins], [OTHER]);
    assert.deepEqual(project.files, { photos: [] });
  });

  test(`a crash at ${step}: the same call again finishes as well`, async () => {
    const project = new FakeProject();
    project.files = { photos: ['a.jpg'] };
    project.broken = step;
    assert.equal((await project.ask(ASK)).status, 202);
    project.broken = null;
    assert.deepEqual(await read(await project.ask(ASK)), [200, { state: 'deleted' }]);
    assert.deepEqual([...project.finished], [ACCOUNT]);
  });
}

test('after the end the same call says deleted and does nothing', async () => {
  const project = new FakeProject();
  await project.ask(ASK);
  project.provider.requests.length = 0;
  assert.deepEqual(await read(await project.ask(ASK)), [200, { state: 'deleted' }]);
  assert.deepEqual(project.steps(), ['ready', 'close_my_account']);
});

test('while another call is at it, this one only says closed', async () => {
  const project = new FakeProject();
  project.busy = true;
  assert.deepEqual(await read(await project.ask(ASK)), [202, { state: 'closed' }]);
  assert.deepEqual(project.steps(), ['ready', 'close_my_account']);
});

test('files that do not go away end the attempt instead of running for ever', async () => {
  const project = new FakeProject();
  project.files = { photos: ['a.jpg'] };
  project.answers.storage = () => Response.json([]);
  assert.equal((await project.ask(ASK)).status, 202);
  assert.equal(project.steps().filter((step) => step === 'storage').length, 50);
  assert.ok(!project.steps().includes('login'));
});

test('sweep needs no session, never closes anybody, and one stuck account does not stop the next', async () => {
  const project = new FakeProject();
  assert.deepEqual(await read(await project.ask({ action: 'sweep' }, {})), [200, { state: 'done', open: 0 }]);
  assert.deepEqual(project.steps(), ['list_open_erasures']);
  project.closed = new Set([OTHER, ACCOUNT]);
  let first = true;
  project.answers.list_account_files = () => {
    const stuck = first;
    first = false;
    return stuck ? new Response('', { status: 500 }) : Response.json({});
  };
  assert.deepEqual(await read(await project.ask({ action: 'sweep' }, {})), [200, { state: 'open', open: 1 }]);
  assert.deepEqual([...project.finished], [ACCOUNT]);
  assert.deepEqual([...project.logins], [OTHER]);
});

test('ready only if key and database are, and it changes nothing', async () => {
  const project = new FakeProject();
  assert.deepEqual(await read(await project.ask({ action: 'ready' }, {})), [200, { state: 'ready' }]);
  assert.deepEqual(JSON.parse(project.provider.requests[0].body!), { p_user: null });
  for (const answer of [refusal('PGRST202', 'Could not find the function', 404), refusal('42501', 'permission denied for function erase_closed_account', 401), nothing()]) {
    const old = new FakeProject();
    old.answers.ready = () => answer;
    assert.deepEqual(await read(await old.ask({ action: 'ready' }, {})), [503, { error: 'not_configured' }]);
  }
  assert.equal((await new FakeProject({ SUPABASE_SECRET_KEYS: undefined }).ask({ action: 'ready' }, {})).status, 503);
});

test('no answer names account, address or cause, and nothing is logged', async (context) => {
  const spies = (['log', 'info', 'warn', 'error', 'debug'] as const).map((name) => context.mock.method(console, name, () => {}));
  for (const broken of [null, 'close_my_account', ...LATER] as (Step | null)[]) {
    const project = new FakeProject();
    project.files = { photos: ['a.jpg'] };
    project.broken = broken;
    const text = await (await project.ask(ASK)).text();
    assert.doesNotMatch(text, /a1111111|anna|broken|photos/);
  }
  assert.ok(spies.every((spy) => spy.mock.callCount() === 0));
});
