// A stand-in for the coach server. It answers with canned text, so the app can
// be tested without an Anthropic account. Run: node server/mock_coach.mjs
//
// It speaks the same protocol as the real server will:
//   POST /coach/chat  {"device": "...", "messages": [{"role": "student" | "coach",
//                      "text": "...", "attachment": {"title", "details"}}]}
//   200: one JSON object per line: {"text": "..."} pieces, then {"done": true}
//   Any problem: {"error": "a message the app can show"}, with "retry": false
//   when trying again cannot help
//   Limits: "until" (when they reset) on a limit error, and "left" with "until"
//   on each "done", so the app can stop asking before the limit is hit
//
// Questions starting with /fail, /cut or /slow test those failures.

import http from 'node:http';

const port = Number(process.env.PORT ?? 8787);
const perDevice = Number(process.env.PER_DEVICE ?? 5);
const perDay = Number(process.env.PER_DAY ?? 200);
const origins = [/^http:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/, /^https:\/\/varshilk\.github\.io$/];

let day = '';
let total = 0;
const used = new Map();

const resetTime = () => {
  const next = new Date();
  next.setUTCHours(24, 0, 0, 0);
  return next.toISOString();
};

function countToday(device) {
  const today = new Date().toISOString().slice(0, 10);
  if (today !== day) {
    day = today;
    total = 0;
    used.clear();
  }
  if (total >= perDay) return 'The coach is resting until tomorrow.';
  if ((used.get(device) ?? 0) >= perDevice) {
    return `You have used your ${perDevice} questions for today. The coach is resting until tomorrow.`;
  }
  total++;
  used.set(device, (used.get(device) ?? 0) + 1);
  return null;
}

function problem(body) {
  const messages = body?.messages;
  if (typeof body?.device !== 'string' || !/^[a-f0-9]{32}$/.test(body.device)) {
    return 'This app version cannot reach the coach.';
  }
  if (!Array.isArray(messages) || messages.length === 0 || messages.length > 20) {
    return 'This conversation is too long. Clear it and ask again.';
  }
  for (const m of messages) {
    if (!['student', 'coach'].includes(m?.role) || typeof m.text !== 'string') {
      return 'This app version cannot reach the coach.';
    }
    if (m.text.length > 500) return 'Questions can be up to 500 characters.';
  }
  if (messages.at(-1).role !== 'student') return 'There is no question to answer.';
  return null;
}

function answer(question, attachment) {
  const parts = [
    'Test reply from the local stand-in coach, not a real answer.',
    `You asked: "${question}"`,
  ];
  if (attachment) parts.push(`Attached result: ${attachment.title}.`);
  parts.push(
    'The real coach will answer here, a few words at a time, the way this ' +
      'reply is arriving.',
  );
  return parts.join('\n\n');
}

const wait = (ms) => new Promise((r) => setTimeout(r, ms));

http
  .createServer(async (req, res) => {
    const origin = req.headers.origin;
    if (origin && origins.some((o) => o.test(origin))) {
      res.setHeader('access-control-allow-origin', origin);
      res.setHeader('access-control-allow-headers', 'content-type');
      res.setHeader('vary', 'origin');
    }
    if (req.method === 'OPTIONS') return res.writeHead(204).end();
    const send = (status, event) =>
      res
        .writeHead(status, { 'content-type': 'application/x-ndjson' })
        .end(JSON.stringify(event) + '\n');
    if (req.method !== 'POST' || req.url !== '/coach/chat') {
      return send(404, { error: 'Not found.' });
    }

    let raw = '';
    for await (const chunk of req) {
      raw += chunk;
      if (raw.length > 20000) return send(413, { error: 'This conversation is too long. Clear it and ask again.' });
    }
    let body;
    try {
      body = JSON.parse(raw);
    } catch {
      return send(400, { error: 'This app version cannot reach the coach.' });
    }
    const wrong = problem(body);
    if (wrong) return send(400, { error: wrong });
    const limit = countToday(body.device);
    if (limit) return send(429, { error: limit, retry: false, until: resetTime() });

    const last = body.messages.at(-1);
    const question = last.text.trim();
    console.log(`${new Date().toISOString()} ${body.device.slice(0, 6)} asked ${question.length} characters`);

    res.writeHead(200, { 'content-type': 'application/x-ndjson', 'cache-control': 'no-store' });
    let open = true;
    res.on('close', () => (open = false));
    const words = answer(question, last.attachment).split(/(?<= )/);
    const pause = question.startsWith('/slow') ? 400 : 40;
    for (const [i, word] of words.entries()) {
      if (!open) return;
      if (question.startsWith('/fail') && i === 8) {
        return res.end(JSON.stringify({ error: 'Test failure from the stand-in coach.' }) + '\n');
      }
      if (question.startsWith('/cut') && i === 8) return res.destroy();
      res.write(JSON.stringify({ text: word }) + '\n');
      await wait(pause);
    }
    const left = Math.max(0, Math.min(perDevice - used.get(body.device), perDay - total));
    res.end(JSON.stringify({ done: true, left, until: resetTime() }) + '\n');
  })
  .listen(port, () => console.log(`Stand-in coach on http://localhost:${port}/coach/chat`));
