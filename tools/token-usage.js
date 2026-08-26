#!/usr/bin/env node
// Sum token usage from Claude Code session transcripts.
//
//   node tools/token-usage.js                 all projects
//   node tools/token-usage.js <project-dir>   one project
//   node tools/token-usage.js --sessions      break down every session
//   node tools/token-usage.js --selftest      run the built-in check
//
// Transcripts live in ~/.claude/projects/<encoded-cwd>/<session-id>.jsonl.
// Each assistant line carries message.usage for one API response.

const fs = require('fs');
const path = require('path');
const os = require('os');

const args = process.argv.slice(2);
const showSessions = args.includes('--sessions');
const target = args.find(a => !a.startsWith('--'));
const root = target || path.join(os.homedir(), '.claude', 'projects');

const fmt = n => n.toLocaleString('en-US');
const pad = (n, w = 13) => fmt(n).padStart(w);
const empty = () => ({ input: 0, output: 0, cacheWrite: 0, cacheRead: 0, requests: 0 });
const add = (a, b) => {
  a.input += b.input; a.output += b.output;
  a.cacheWrite += b.cacheWrite; a.cacheRead += b.cacheRead;
  a.requests += b.requests;
  return a;
};
const total = t => t.input + t.output + t.cacheWrite + t.cacheRead;

// One usage record per API response. Retries and sidechain echoes repeat the
// same message.id, so count each id once or the totals inflate.
function readSession(file) {
  const t = empty();
  const seen = new Set();
  let first = null, last = null;
  const models = {};

  for (const line of fs.readFileSync(file, 'utf8').split('\n')) {
    if (!line.trim()) continue;
    let entry;
    try { entry = JSON.parse(line); } catch { continue; }

    if (entry.timestamp) { first = first || entry.timestamp; last = entry.timestamp; }

    const usage = entry.message && entry.message.usage;
    if (!usage) continue;

    const id = entry.message.id || entry.uuid;
    if (id) {
      if (seen.has(id)) continue;
      seen.add(id);
    }
    const rec = {
      input: usage.input_tokens || 0,
      output: usage.output_tokens || 0,
      cacheWrite: usage.cache_creation_input_tokens || 0,
      cacheRead: usage.cache_read_input_tokens || 0,
      requests: 1,
    };
    add(t, rec);

    const model = entry.message.model || 'unknown';
    models[model] = add(models[model] || empty(), rec);
  }
  return { file, first, last, models, ...t };
}

function collect(dir) {
  const projects = [];
  const walk = d => {
    const files = fs.readdirSync(d, { withFileTypes: true });
    const jsonl = files.filter(f => f.isFile() && f.name.endsWith('.jsonl'));
    if (jsonl.length) {
      projects.push({
        name: path.basename(d),
        sessions: jsonl.map(f => readSession(path.join(d, f.name))),
      });
    }
    for (const f of files) if (f.isDirectory()) walk(path.join(d, f.name));
  };
  walk(dir);
  return projects;
}

function report(projects) {
  const grand = empty();
  const byModel = {};

  projects.sort((a, b) =>
    b.sessions.reduce((s, x) => s + total(x), 0) - a.sessions.reduce((s, x) => s + total(x), 0));

  for (const p of projects) {
    const t = empty();
    for (const s of p.sessions) {
      add(t, s);
      for (const [m, v] of Object.entries(s.models)) {
        byModel[m] = add(byModel[m] || empty(), v);
      }
    }
    add(grand, t);

    console.log(`\n${p.name}`);
    console.log(`  sessions ${p.sessions.length} · requests ${fmt(t.requests)} · total ${fmt(total(t))}`);
    console.log(`  input ${fmt(t.input)} · cache write ${fmt(t.cacheWrite)} · cache read ${fmt(t.cacheRead)} · output ${fmt(t.output)}`);

    if (!showSessions) continue;
    for (const s of [...p.sessions].sort((a, b) => total(b) - total(a))) {
      const id = path.basename(s.file, '.jsonl');
      const span = `${(s.first || '?').slice(0, 16)} ~ ${(s.last || '?').slice(0, 16)}`;
      console.log(`    ${id}  ${span}`);
      console.log(`      req ${pad(s.requests, 6)} · in ${pad(s.input)} · cw ${pad(s.cacheWrite)} · cr ${pad(s.cacheRead)} · out ${pad(s.output)} · total ${pad(total(s))}`);
    }
  }

  console.log('\nBy model');
  for (const [m, v] of Object.entries(byModel).sort((a, b) => b[1].output - a[1].output)) {
    console.log(`  ${m}: requests ${fmt(v.requests)} · output ${fmt(v.output)} · total ${fmt(total(v))}`);
  }

  console.log('\nTotal');
  console.log(`  requests    ${pad(grand.requests)}`);
  console.log(`  input       ${pad(grand.input)}`);
  console.log(`  cache write ${pad(grand.cacheWrite)}`);
  console.log(`  cache read  ${pad(grand.cacheRead)}`);
  console.log(`  output      ${pad(grand.output)}`);
  console.log(`  sum         ${pad(total(grand))}`);
  console.log('\nCache reads bill at a fraction of plain input, so the sum is not a cost figure.');
  console.log('Output and cache write are what move the bill.');
}

function selftest() {
  const assert = require('assert');
  const tmp = path.join(os.tmpdir(), `token-usage-selftest-${process.pid}.jsonl`);
  const u = (i, o, cw, cr) => ({ input_tokens: i, output_tokens: o, cache_creation_input_tokens: cw, cache_read_input_tokens: cr });
  fs.writeFileSync(tmp, [
    JSON.stringify({ timestamp: '2026-01-01T00:00:00Z', message: { id: 'a', model: 'opus', usage: u(10, 20, 30, 40) } }),
    JSON.stringify({ timestamp: '2026-01-01T00:01:00Z', message: { id: 'a', model: 'opus', usage: u(10, 20, 30, 40) } }), // duplicate id
    JSON.stringify({ timestamp: '2026-01-01T00:02:00Z', message: { id: 'b', model: 'opus', usage: u(1, 2, 3, 4) } }),
    JSON.stringify({ timestamp: '2026-01-01T00:03:00Z', type: 'user', message: { role: 'user' } }),          // no usage
    'not json',                                                                                              // survivable
    '',
  ].join('\n'));

  const s = readSession(tmp);
  assert.strictEqual(s.requests, 2, 'duplicate message.id must be counted once');
  assert.strictEqual(s.models.opus.requests, 2, 'per-model totals come from records, not sessions');
  assert.strictEqual(total(s.models.opus), 110);
  assert.strictEqual(s.input, 11);
  assert.strictEqual(s.output, 22);
  assert.strictEqual(s.cacheWrite, 33);
  assert.strictEqual(s.cacheRead, 44);
  assert.strictEqual(total(s), 110);
  assert.strictEqual(s.first, '2026-01-01T00:00:00Z');
  assert.strictEqual(s.last, '2026-01-01T00:03:00Z');
  fs.unlinkSync(tmp);
  console.log('selftest ok');
}

if (args.includes('--selftest')) {
  selftest();
} else if (!fs.existsSync(root)) {
  console.error(`not found: ${root}`);
  process.exit(1);
} else {
  const projects = collect(root);
  if (!projects.length) { console.error(`no .jsonl transcripts under ${root}`); process.exit(1); }
  report(projects);
}
