// Run: node --test supabase/functions/coach/handler_test.ts
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { geminiContents, handle } from './handler.ts';

const device = 'a'.repeat(32);
const vars: Record<string, string> = {
  SUPABASE_URL: 'https://db.test',
  SUPABASE_ANON_KEY: 'anon',
  SUPABASE_SERVICE_ROLE_KEY: 'service',
  GEMINI_API_KEY: 'gemini-key',
};
const env = (name: string) => vars[name];

type Fake = { left?: number; gemini?: (body: any) => Response; user?: string };
let calls: { url: string; body: any; headers: Headers }[] = [];

function fake({ left = 4, gemini, user }: Fake) {
  calls = [];
  globalThis.fetch = (async (input: string, init: RequestInit = {}) => {
    const body = init.body ? JSON.parse(String(init.body)) : null;
    calls.push({ url: String(input), body, headers: new Headers(init.headers) });
    if (String(input).endsWith('/auth/v1/user')) {
      return user ? Response.json({ id: user }) : new Response('{}', { status: 401 });
    }
    if (String(input).endsWith('/rpc/coach_take')) return Response.json(left);
    if (String(input).endsWith('/rpc/coach_refund')) return new Response(null, { status: 204 });
    return gemini!(body);
  }) as typeof fetch;
}

const sse = (...events: object[]) =>
  new Response(events.map((e) => `data: ${JSON.stringify(e)}\r\n\r\n`).join(''), {
    headers: { 'content-type': 'text/event-stream' },
  });
const piece = (text: string, finishReason?: string) => ({
  candidates: [{ content: { role: 'model', parts: [{ text }] }, ...(finishReason ? { finishReason } : {}) }],
});

function ask(body: object, headers: Record<string, string> = {}) {
  return handle(
    new Request('https://fn.test/coach', {
      method: 'POST',
      headers: { 'content-type': 'application/json', origin: 'https://varshilk.github.io', ...headers },
      body: JSON.stringify(body),
    }),
    env,
  );
}

async function lines(res: Response) {
  return (await res.text()).trim().split('\n').map((l) => JSON.parse(l));
}

const question = { device, instrument: 'Clarinet', messages: [{ role: 'student', text: 'How do I warm up?' }] };

test('streams the answer and the questions left', async () => {
  fake({ left: 2, gemini: () => sse(piece('Long '), piece('tones.', 'STOP')) });
  const res = await ask(question);
  assert.equal(res.headers.get('access-control-allow-origin'), 'https://varshilk.github.io');
  const out = await lines(res);
  assert.deepEqual(out.slice(0, 2), [{ text: 'Long ' }, { text: 'tones.' }]);
  assert.equal(out[2].done, true);
  assert.equal(out[2].left, 2);
  const g = calls.find((c) => c.url.includes('generativelanguage'))!;
  assert.match(g.url, /gemini-3\.5-flash-lite:streamGenerateContent\?alt=sse$/);
  assert.equal(g.headers.get('x-goog-api-key'), 'gemini-key');
  assert.match(g.body.systemInstruction.parts[0].text, /clarinet/);
  assert.deepEqual(g.body.contents, [{ role: 'user', parts: [{ text: 'How do I warm up?' }] }]);
  const take = calls.find((c) => c.url.endsWith('/rpc/coach_take'))!;
  assert.deepEqual(take.body, { who: `device:${device}`, per_who: 3, per_day: 120 });
});

test('signed-in students are counted by account', async () => {
  fake({ user: 'u1', gemini: () => sse(piece('Hi', 'STOP')) });
  await lines(await ask(question, { authorization: 'Bearer a.b.c' }));
  const take = calls.find((c) => c.url.endsWith('/rpc/coach_take'))!;
  assert.deepEqual(take.body, { who: 'user:u1', per_who: 10, per_day: 120 });
});

test('limits stop the question before Gemini', async () => {
  fake({ left: -1 });
  let res = await ask(question);
  assert.equal(res.status, 429);
  let [event] = await lines(res);
  assert.match(event.error, /Sign in for more/);
  assert.equal(event.retry, false);
  assert.ok(event.until);
  fake({ left: -2 });
  [event] = await lines(await ask(question));
  assert.equal(event.error, 'The coach is resting until tomorrow.');
  assert.ok(!calls.some((c) => c.url.includes('generativelanguage')));
});

test('bad requests are refused', async () => {
  fake({});
  for (const body of [
    { ...question, device: 'x' },
    { ...question, messages: [] },
    { ...question, messages: [{ role: 'student', text: 'a'.repeat(501) }] },
    { ...question, messages: [{ role: 'coach', text: 'hi' }] },
  ]) {
    const res = await ask(body);
    assert.equal(res.status, 400);
  }
  assert.equal(calls.length, 0);
});

test('blocked and failed answers give the question back', async () => {
  fake({ gemini: () => sse({ promptFeedback: { blockReason: 'SAFETY' } }) });
  let out = await lines(await ask(question));
  assert.match(out[0].error, /cannot help/);
  assert.ok(calls.some((c) => c.url.endsWith('/rpc/coach_refund')));

  fake({ gemini: () => new Response('{"error":{}}', { status: 429 }) });
  const res = await ask(question);
  assert.equal(res.status, 502);
  out = await lines(res);
  assert.match(out[0].error, /busy/);
  assert.ok(calls.some((c) => c.url.endsWith('/rpc/coach_refund')));
});

test('thought parts are not shown', async () => {
  fake({
    gemini: () =>
      sse({ candidates: [{ content: { parts: [{ text: 'thinking...', thought: true }, { text: 'Answer' }] }, finishReason: 'STOP' }] }),
  });
  const out = await lines(await ask(question));
  assert.deepEqual(out[0], { text: 'Answer' });
});

test('only recent turns are sent, starting with a question', () => {
  const messages = Array.from({ length: 13 }, (_, i) => ({
    role: (i % 2 ? 'coach' : 'student') as 'coach' | 'student',
    text: `m${i}`,
  }));
  messages[12] = { role: 'student', text: 'last', attachment: { title: 'Vibrato', details: '5.2 Hz' } } as any;
  const contents = geminiContents(messages);
  assert.equal(contents[0].role, 'user');
  assert.ok(contents.length <= 10);
  assert.equal(contents.at(-1)!.parts[0].text, 'last\n\nAttached result: Vibrato\n5.2 Hz');
});

test('without a Gemini key the coach says it is not set up', async () => {
  fake({});
  delete vars.GEMINI_API_KEY;
  const [event] = await lines(await ask(question));
  vars.GEMINI_API_KEY = 'gemini-key';
  assert.equal(event.error, 'The coach is not set up yet.');
});
