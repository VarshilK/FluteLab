// Ask Your Coach: checks the question and the daily limits, asks Gemini, and
// streams the answer back as one JSON object per line (see server/mock_coach.mjs).

type Env = (name: string) => string | undefined;
type Message = {
  role: 'student' | 'coach';
  text: string;
  attachment?: { title: string; details: string };
};

const origins = [/^http:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/, /^https:\/\/varshilk\.github\.io$/];
const instruments = ['Flute', 'Clarinet', 'Saxophone', 'Trumpet', 'Violin'];
const appTooOld = 'This app version cannot reach the coach.';
const resting = 'The coach is resting until tomorrow.';

export function prompt(instrument: string) {
  return `You are the practice coach in Soundworks Studio, an app for students learning the ${instrument.toLowerCase()}. Many students are young.

Answer questions about playing the ${instrument.toLowerCase()}: tone, breathing, posture, fingerings, technique, practice plans, music to learn, and care of the instrument.

- Keep answers short: a few sentences or a short list. Give one or two fixes and a short exercise when it helps.
- Match the student's level. Ask one clarifying question when the answer depends on it.
- Say "I measured" only about results the student attached. Never claim to have heard or seen them play.
- If you are not sure, say so. Do not make up fingerings; suggest checking the fingering chart in the app or with a teacher.
- For pain, numbness or dizziness, tell them to stop and talk to a teacher, parent or doctor.
- Politely turn down questions that are not about music practice. Never ask for personal details such as names, ages, schools or where they live.
- Plain text only: no markdown headings, tables or emojis.`;
}

function nextReset() {
  const next = new Date();
  next.setUTCHours(24, 0, 0, 0);
  return next.toISOString();
}

export function problem(body: any): string | null {
  if (typeof body?.device !== 'string' || !/^[a-f0-9]{32}$/.test(body.device)) return appTooOld;
  const messages = body.messages;
  if (!Array.isArray(messages) || messages.length === 0 || messages.length > 20) {
    return 'This conversation is too long. Start a new chat and ask again.';
  }
  for (const m of messages) {
    if (!['student', 'coach'].includes(m?.role) || typeof m.text !== 'string') return appTooOld;
    if (m.role === 'student' && m.text.length > 500) return 'Questions can be up to 500 characters.';
    if (m.text.length > 4000) return appTooOld;
    if (m.attachment != null) {
      const a = m.attachment;
      if (typeof a.title !== 'string' || typeof a.details !== 'string' || a.title.length > 100 || a.details.length > 2000) {
        return appTooOld;
      }
    }
  }
  if (messages.at(-1).role !== 'student') return 'There is no question to answer.';
  return null;
}

export function geminiContents(messages: Message[]) {
  const recent = messages.slice(-10);
  while (recent.length && recent[0].role !== 'student') recent.shift();
  return recent.map((m) => ({
    role: m.role === 'student' ? 'user' : 'model',
    parts: [{
      text: m.attachment
        ? `${m.text}\n\nAttached result: ${m.attachment.title}\n${m.attachment.details}`
        : m.text,
    }],
  }));
}

async function signedInUser(req: Request, env: Env): Promise<string | null> {
  const token = req.headers.get('authorization')?.match(/^Bearer (.+)$/)?.[1];
  if (!token || token.split('.').length !== 3) return null;
  const res = await fetch(`${env('SUPABASE_URL')}/auth/v1/user`, {
    headers: { apikey: env('SUPABASE_ANON_KEY') ?? '', authorization: `Bearer ${token}` },
  });
  if (!res.ok) return null;
  const user = await res.json();
  return typeof user?.id === 'string' ? user.id : null;
}

async function rpc(env: Env, name: string, args: object) {
  const key = env('SUPABASE_SERVICE_ROLE_KEY') ?? '';
  const res = await fetch(`${env('SUPABASE_URL')}/rest/v1/rpc/${name}`, {
    method: 'POST',
    headers: { apikey: key, authorization: `Bearer ${key}`, 'content-type': 'application/json' },
    body: JSON.stringify(args),
  });
  if (!res.ok) throw new Error(`${name} ${res.status}`);
  return res.status === 204 ? null : res.json();
}

function* sseEvents(buffer: { text: string }, chunk: string, flush = false) {
  buffer.text += chunk;
  const lines = buffer.text.split(/\r?\n/);
  buffer.text = flush ? '' : lines.pop()!;
  for (const line of lines) {
    if (!line.startsWith('data:')) continue;
    try {
      yield JSON.parse(line.slice(5));
    } catch {
      // ignore a malformed event
    }
  }
}

const blocked = new Set(['SAFETY', 'PROHIBITED_CONTENT', 'BLOCKLIST', 'SPII', 'RECITATION']);

export async function handle(req: Request, env: Env): Promise<Response> {
  const origin = req.headers.get('origin');
  const cors: Record<string, string> = origin && origins.some((o) => o.test(origin))
    ? {
      'access-control-allow-origin': origin,
      'access-control-allow-headers': 'authorization, apikey, content-type, x-client-info',
      'access-control-allow-methods': 'POST, OPTIONS',
      vary: 'origin',
    }
    : {};
  if (req.method === 'OPTIONS') return new Response(null, { status: 204, headers: cors });
  const send = (status: number, event: object) =>
    new Response(JSON.stringify(event) + '\n', {
      status,
      headers: { ...cors, 'content-type': 'application/x-ndjson' },
    });
  if (req.method !== 'POST') return send(405, { error: appTooOld, retry: false });

  const raw = await req.text();
  if (raw.length > 30000) return send(413, { error: 'This conversation is too long. Start a new chat and ask again.', retry: false });
  let body: any;
  try {
    body = JSON.parse(raw);
  } catch {
    return send(400, { error: appTooOld, retry: false });
  }
  const wrong = problem(body);
  if (wrong) return send(400, { error: wrong, retry: false });

  const key = env('GEMINI_API_KEY');
  if (!key) return send(503, { error: 'The coach is not set up yet.', retry: false });

  const number = (name: string, fallback: number) => Number(env(name) ?? fallback) || fallback;
  const user = await signedInUser(req, env).catch(() => null);
  const who = user ? `user:${user}` : `device:${body.device}`;
  const perWho = user ? number('COACH_PER_USER', 10) : number('COACH_PER_DEVICE', 3);
  let left: number;
  try {
    left = await rpc(env, 'coach_take', { who, per_who: perWho, per_day: number('COACH_PER_DAY', 120) });
  } catch (e) {
    console.error('limits', String(e));
    return send(503, { error: 'The coach could not be reached. Try again.' });
  }
  const until = nextReset();
  if (left === -2) return send(429, { error: resting, retry: false, until });
  if (left === -1) {
    const error = user
      ? `You have used your ${perWho} questions for today. ${resting}`
      : `You have used your ${perWho} questions for today. Sign in for more, or come back tomorrow.`;
    return send(429, { error, retry: false, until });
  }

  const instrument = instruments.includes(body.instrument) ? body.instrument : 'Flute';
  const generationConfig: Record<string, unknown> = { maxOutputTokens: number('GEMINI_MAX_TOKENS', 1500) };
  if (env('GEMINI_THINKING')) generationConfig.thinkingConfig = { thinkingLevel: env('GEMINI_THINKING') };
  const model = env('GEMINI_MODEL') ?? 'gemini-3.5-flash-lite';
  const refund = () => rpc(env, 'coach_refund', { who }).catch(() => {});

  let gemini: Response;
  try {
    gemini = await fetch(
      `https://generativelanguage.googleapis.com/v1beta/models/${model}:streamGenerateContent?alt=sse`,
      {
        method: 'POST',
        headers: { 'content-type': 'application/json', 'x-goog-api-key': key },
        body: JSON.stringify({
          systemInstruction: { parts: [{ text: prompt(instrument) }] },
          contents: geminiContents(body.messages),
          generationConfig,
        }),
      },
    );
  } catch (e) {
    await refund();
    console.error('gemini fetch', String(e));
    return send(502, { error: 'The coach could not be reached. Try again.' });
  }
  if (!gemini.ok || !gemini.body) {
    await refund();
    console.error('gemini', gemini.status, (await gemini.text().catch(() => '')).slice(0, 300));
    return send(502, {
      error: gemini.status === 429 ? 'The coach is busy. Try again in a minute.' : 'The coach could not answer. Try again.',
    });
  }

  const encoder = new TextEncoder();
  const reader = gemini.body.pipeThrough(new TextDecoderStream()).getReader();
  const stream = new ReadableStream({
    async start(out) {
      const write = (event: object) => out.enqueue(encoder.encode(JSON.stringify(event) + '\n'));
      const buffer = { text: '' };
      let wrote = false;
      let refused = false;
      const take = (event: any) => {
        if (event?.promptFeedback?.blockReason) refused = true;
        const candidate = event?.candidates?.[0];
        if (blocked.has(candidate?.finishReason)) refused = true;
        for (const part of candidate?.content?.parts ?? []) {
          if (typeof part?.text === 'string' && part.text && !part.thought) {
            write({ text: part.text });
            wrote = true;
          }
        }
        if (event?.usageMetadata) {
          const u = event.usageMetadata;
          console.log('usage', model, u.promptTokenCount, u.candidatesTokenCount, u.thoughtsTokenCount ?? 0);
        }
      };
      try {
        while (true) {
          const { done, value } = await reader.read();
          for (const event of sseEvents(buffer, done ? '' : value, done)) take(event);
          if (done) break;
        }
        if (refused && !wrote) {
          await refund();
          write({ error: 'The coach cannot help with that question. Try asking it another way.', retry: false });
        } else if (!wrote) {
          await refund();
          write({ error: 'The coach could not answer. Try again.' });
        } else {
          write({ done: true, left, until });
        }
      } catch (e) {
        console.error('stream', String(e));
        if (!wrote) await refund();
        write({ error: 'The answer was cut off. Try again.' });
      }
      out.close();
    },
    cancel() {
      reader.cancel().catch(() => {});
    },
  });
  return new Response(stream, {
    headers: { ...cors, 'content-type': 'application/x-ndjson', 'cache-control': 'no-store' },
  });
}
