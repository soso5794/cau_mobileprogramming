import test from 'node:test';
import assert from 'node:assert/strict';
import {mkdtempSync, rmSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {createSharedStore} from '../test/support/verified-store.mjs';
import {createAiServer} from './index.mjs';
import {assessMerge} from './group-merge.mjs';

const pass = 'TestPassword123!';
const now = Date.parse('2030-06-01T00:00:00Z');
const input = overrides => ({sport: '농구', place: '학교 코트', start: '2030-06-02T09:00:00Z', end: '2030-06-02T11:00:00Z',
  minPeople: 2, maxPeople: 6, intensity: '보통', fields: {'경기 방식': '3대3'}, details: '', allowMerge: true,
  location: {name: '학교 코트', latitude: 37.5, longitude: 127}, ...overrides});
async function setup(t, options = {}) {
  const s = createSharedStore({path: ':memory:', operator: null, now: () => now, ...options});
  t.after(() => s.close());
  const members = [];
  for (const name of ['alpha', 'bravo', 'guest', 'outsider']) members.push(await s.handle('signup', {email: name + '@example.test', nickname: name, password: pass, agreed: true}));
  return {s, members, a: members[0], b: members[1], guest: members[2], outsider: members[3]};
}
async function publish(s, user, overrides) {
  const result = await s.handle('publish', {input: input(overrides), draft: {title: '농구 모집', body: '함께 운동해요', conditions: []}}, user.token);
  return result.operations.posts[0].id;
}
async function request(s, user, postIds, terms = '') {
  const state = await s.handle('state', {}, user.token);
  return s.handle('merge-request', {postIds, fingerprint: JSON.stringify(postIds.map(id => state.operations.posts.find(p => p.id === id).mergeFingerprint)), terms}, user.token);
}
const rejects = code => e => e.message === code;

test('shared merge needs every member approval, resets votes on counter, filters private IDs and blocks replay', async t => {
  const {s, a, b, guest, outsider} = await setup(t);
  const first = await publish(s, a, {minPeople: 3, details: '휴식 없음'});
  await s.handle('participate', {postId: first, join: true}, guest.token);
  const second = await publish(s, b, {minPeople: 3, details: '휴식 필요'});
  let state = await request(s, a, [first, second], '2분 휴식');
  let r = state.operations.mergeRequests[0];
  assert.equal(r.requiredIds.length, 3);
  const bView = await s.handle('state', {}, b.token);
  assert.equal(bView.operations.mergeRequests[0].fingerprint, r.fingerprint);
  for (const user of [a, b, guest, outsider]) {
    const view = await s.handle('state', {}, user.token);
    for (const other of [a, b, guest, outsider].filter(u => u !== user)) assert.ok(!JSON.stringify(view).includes(other.profile.email));
  }
  assert.equal((await s.handle('state', {}, outsider.token)).operations.mergeRequests.length, 0);
  await assert.rejects(s.handle('merge-respond', {requestId: r.id, revision: 1, action: 'accept'}, outsider.token), rejects('FORBIDDEN'));
  await assert.rejects(s.handle('merge-respond', {requestId: r.id, revision: 1, action: 'counter', terms: '변조'}, guest.token), rejects('FORBIDDEN'));
  state = await s.handle('merge-respond', {requestId: r.id, revision: 1, action: 'counter', terms: '3분 휴식'}, b.token);
  r = state.operations.mergeRequests[0];
  assert.equal(r.revision, 2); assert.deepEqual(r.approvedIds, [b.profile.id]);
  await assert.rejects(s.handle('merge-respond', {requestId: r.id, revision: 1, action: 'accept'}, a.token), rejects('MERGE_STALE'));
  await s.handle('merge-respond', {requestId: r.id, revision: 2, action: 'accept'}, a.token);
  const results = await Promise.allSettled([1, 2].map(() => s.handle('merge-respond', {requestId: r.id, revision: 2, action: 'accept'}, guest.token)));
  assert.equal(results.filter(r => r.status === 'fulfilled').length, 1);
  state = await s.handle('state', {}, a.token);
  assert.equal(state.operations.mergeRequests[0].state, 'completed');
  assert.equal(state.operations.posts.length, 1);
  assert.equal(state.operations.posts[0].participantIds.length, 3);
  assert.equal(state.operations.posts[0].recruitmentInput.details, '3분 휴식');
  assert.equal(state.operations.posts[0].merged, true);
  await assert.rejects(s.handle('participate', {postId: state.operations.posts[0].id, join: true}, outsider.token), rejects('POST_UNAVAILABLE'));
});

test('participant changes expire requests and old candidate fingerprints cannot be resubmitted', async t => {
  const {s, a, b, guest} = await setup(t);
  const first = await publish(s, a), second = await publish(s, b);
  const initial = await request(s, a, [first, second]);
  const r = initial.operations.mergeRequests[0];
  await s.handle('participate', {postId: first, join: true}, guest.token);
  assert.equal((await s.handle('state', {}, a.token)).operations.mergeRequests[0].state, 'expired');
  await assert.rejects(s.handle('merge-respond', {requestId: r.id, revision: 1, action: 'accept'}, b.token), rejects('MERGE_STALE'));
  await assert.rejects(s.handle('merge-request', {postIds: [first, second], fingerprint: r.fingerprint, terms: ''}, a.token), rejects('MERGE_STALE'));
});

test('simultaneous joins enforce capacity and cannot impersonate another participant', async t => {
  const {s, a, b, guest} = await setup(t);
  const postId = await publish(s, a, {minPeople: 2, maxPeople: 2});
  const results = await Promise.allSettled([b, guest].map(u => s.handle('participate', {postId, join: true, memberId: a.profile.id}, u.token)));
  assert.equal(results.filter(r => r.status === 'fulfilled').length, 1);
  assert.equal(results.find(r => r.status === 'rejected').reason.message, 'POST_FULL');
  const winner = results[0].status === 'fulfilled' ? b : guest;
  await s.handle('participate', {postId, join: true}, winner.token);
  await s.handle('participate', {postId, join: false}, winner.token);
  assert.equal((await s.handle('state', {}, a.token)).operations.posts[0].participantIds.length, 1);
  await assert.rejects(s.handle('participate', {postId, join: false}, a.token), rejects('FORBIDDEN'));
});

test('server independently validates distance, time, sport, intensity, capacity, selected fields and allowMerge', () => {
  const p = (id, overrides = {}) => ({id, authorId: id, isDemo: false, recruitmentInput: input(overrides)});
  assert.ok(assessMerge([p('a'), p('b')], now));
  for (const invalid of [
    {location: {name: '학교 코트', latitude: 38, longitude: 127}},
    {start: '2030-06-02T10:45:00Z'}, {sport: '축구'}, {allowMerge: false},
    {minPeople: 1, maxPeople: 1}, {fields: {'경기 방식': '5대5'}},
  ]) assert.equal(assessMerge([p('a'), p('b', invalid)], now), null);
  assert.equal(assessMerge([p('a', {intensity: '가볍게'}), p('b', {intensity: '강하게'})], now), null);
  assert.equal(assessMerge([p('a'), p('a')], now), null);
  assert.equal(assessMerge([p('a'), p('b')], now + 3 * 86400000), null);
  assert.equal(assessMerge(['a', 'b', 'c'].map(id => p(id, {minPeople: 3})), now).members.length, 3);
});

test('duplicate requests, invalid terms, unrelated owner and forged fingerprint fail without writes', async t => {
  const {s, a, b, outsider} = await setup(t);
  const first = await publish(s, a, {details: '휴식 필요'}), second = await publish(s, b);
  await assert.rejects(request(s, a, [first, second]), rejects('INVALID_MERGE'));
  await assert.rejects(request(s, outsider, [first, second], '조건'), rejects('FORBIDDEN'));
  const state = await request(s, a, [first, second], '조건 확인');
  await assert.rejects(request(s, a, [first, second], '조건 확인'), rejects('MERGE_DUPLICATE'));
  await assert.rejects(s.handle('merge-request', {postIds: [first, second], fingerprint: 'forged', terms: '조건'}, a.token), rejects('MERGE_STALE'));
  const r = state.operations.mergeRequests[0];
  await s.handle('merge-respond', {requestId: r.id, revision: 1, action: 'reject'}, b.token);
  assert.equal((await s.handle('state', {}, a.token)).operations.mergeRequests[0].state, 'rejected');
  assert.equal((await s.handle('state', {}, a.token)).operations.posts.length, 2);
});

test('completing a merge expires competing requests', async t => {
  const {s, a, b, guest} = await setup(t);
  const first = await publish(s, a), second = await publish(s, b), third = await publish(s, guest);
  const r = (await request(s, a, [first, second])).operations.mergeRequests[0];
  await request(s, a, [first, third]);
  await s.handle('merge-respond', {requestId: r.id, revision: 1, action: 'accept'}, b.token);
  const requests = (await s.handle('state', {}, a.token)).operations.mergeRequests;
  assert.equal(requests.find(x => x.id === r.id).state, 'completed');
  assert.equal(requests.find(x => x.id !== r.id).state, 'expired');
});

test('pending requests expire when their exercise time passes', async t => {
  let clock = now;
  const {s, a, b} = await setup(t, {now: () => clock});
  const first = await publish(s, a), second = await publish(s, b);
  const r = (await request(s, a, [first, second])).operations.mergeRequests[0];
  clock += 3 * 86400000;
  assert.equal((await s.handle('state', {}, a.token)).operations.mergeRequests[0].state, 'expired');
  await assert.rejects(s.handle('merge-respond', {requestId: r.id, revision: 1, action: 'accept'}, b.token), rejects('MERGE_STALE'));
});

test('merge state and sessions survive SQLite close and reopen', async t => {
  const dir = mkdtempSync(join(tmpdir(), 'assist-merge-'));
  t.after(() => rmSync(dir, {recursive: true, force: true}));
  const options = {path: join(dir, 'test.sqlite'), operator: null, now: () => now};
  let s = createSharedStore(options); t.after(() => s.close());
  const a = await s.handle('signup', {email: 'a@example.test', nickname: '회원에이', password: pass, agreed: true});
  const b = await s.handle('signup', {email: 'b@example.test', nickname: '회원비', password: pass, agreed: true});
  const first = await publish(s, a), second = await publish(s, b);
  const r = (await request(s, a, [first, second])).operations.mergeRequests[0];
  s.close(); s = createSharedStore(options);
  assert.equal((await s.handle('state', {}, b.token)).operations.mergeRequests[0].id, r.id);
  await s.handle('merge-respond', {requestId: r.id, revision: 1, action: 'accept'}, b.token);
  s.close(); s = createSharedStore(options);
  assert.equal((await s.handle('state', {}, a.token)).operations.posts[0].merged, true);
});

test('merge AI endpoint requires a session even for direct replies; HTTPS origin preflight is allowed', async t => {
  const {s, a} = await setup(t);
  let providerCalls = 0;
  const server = createAiServer({shared: s, publicUrl: 'https://team.example.test', apiKey: '', fetchImpl: async () => {providerCalls++; throw Error();}});
  await new Promise(r => server.listen(0, '127.0.0.1', r));
  t.after(() => new Promise(r => server.close(r)));
  const url = `http://127.0.0.1:${server.address().port}/api/group-merge/review`;
  const options = await fetch(url, {method: 'OPTIONS', headers: {Origin: 'https://team.example.test'}});
  assert.equal(options.status, 204);
  const call = token => fetch(url, {method: 'POST', headers: {'Content-Type': 'application/json', ...(token ? {Authorization: 'Bearer ' + token} : {})}, body: JSON.stringify({extras: ['', ''], proposal: ''})});
  assert.equal((await call()).status, 401);
  assert.equal((await call(a.token)).status, 200);
  assert.equal(providerCalls, 0);
});
