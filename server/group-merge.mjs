import {randomBytes} from 'node:crypto';
import {fingerprint, recruitmentValid, makeRecruitment} from './team-data.mjs';

// This module operates only on canonical server IDs. Never trust client counts,
// approvals, merged conditions, or the LLM's verdict as permission to merge.
export const attendees = p => [...new Set([p.authorId, ...(p.participantIds ?? [])].filter(Boolean))];
export const postFingerprint = p => fingerprint(JSON.stringify(p));
const candidateFingerprint = posts => JSON.stringify(posts.map(postFingerprint));
const text = (v, min = 0) => typeof v === 'string' && v.trim().length >= min && v.length <= 1000;
function distance(a, b) {
  const rad = Math.PI / 180;
  const h = Math.sin((a.latitude - b.latitude) * rad / 2) ** 2
    + Math.cos(a.latitude * rad) * Math.cos(b.latitude * rad)
    * Math.sin((a.longitude - b.longitude) * rad / 2) ** 2;
  return 12742 * Math.asin(Math.sqrt(Math.min(1, Math.max(0, h))));
}
export function assessMerge(posts, now) {
  if (posts.length < 2 || posts.length > 3 || posts.some(p => !p)
    || new Set(posts.map(p => p.id)).size !== posts.length
    || new Set(posts.map(p => p.authorId)).size !== posts.length) return null;
  if (posts.some(p => p.isDemo || p.merged || !p.authorId || !recruitmentValid(p.recruitmentInput, now)
    || !p.recruitmentInput.allowMerge || !p.recruitmentInput.location
    || attendees(p).length >= p.recruitmentInput.minPeople)) return null;
  const inputs = posts.map(p => p.recruitmentInput), anchor = inputs[0];
  if (inputs.some(i => i.sport !== anchor.sport)) return null;
  const members = [...new Set(posts.flatMap(attendees))];
  const minPeople = Math.max(...inputs.map(i => i.minPeople));
  const maxPeople = Math.min(...inputs.map(i => i.maxPeople));
  if (minPeople > maxPeople || members.length < minPeople || members.length > maxPeople) return null;
  const start = Math.max(...inputs.map(i => Date.parse(i.start)));
  const end = Math.min(...inputs.map(i => Date.parse(i.end)));
  if (Math.floor((end - start) / 60000) < 30) return null;
  for (const a of inputs) for (const b of inputs) if (distance(a.location, b.location) > 3) return null;
  const levels = inputs.map(i => ['가볍게', '보통', '강하게'].indexOf(i.intensity));
  if (Math.max(...levels) - Math.min(...levels) > 1) return null;
  const fields = Object.create(null);
  for (const i of inputs) for (const [key, value] of Object.entries(i.fields)) {
    if (value === '무관') continue;
    const old = fields[key];
    if (old == null) fields[key] = value;
    else if (key === '모집 포지션') fields[key] = [...new Set([...old.split(', '), ...value.split(', ')])].sort().join(', ');
    else if (old !== value) return null;
  }
  const input = {...anchor, start: new Date(start).toISOString(), end: new Date(end).toISOString(), minPeople, maxPeople, fields, details: '', allowMerge: false};
  if (!recruitmentValid(input, now)) return null;
  return {posts, members, input, fingerprint: candidateFingerprint(posts)};
}
function overlaps(candidate, posts) {
  return posts.some(p => p.merged && p.recruitmentInput
    && Date.parse(p.recruitmentInput.start) < Date.parse(candidate.input.end)
    && Date.parse(p.recruitmentInput.end) > Date.parse(candidate.input.start)
    && attendees(p).some(id => candidate.members.includes(id)));
}
function currentCandidate(request, posts, now) {
  const candidate = assessMerge(request.postIds.map(id => posts.find(p => p.id === id)), now);
  return candidate && candidate.fingerprint === request.fingerprint && !overlaps(candidate, posts) ? candidate : null;
}
export function expireMergeRequests(ops, now) {
  ops.mergeRequests = (ops.mergeRequests ?? []).map(r => r.state === 'pending' && !currentCandidate(r, ops.posts, now)
    ? {...r, state: 'expired'} : r);
}

export function applyGroupAction(ops, action, data, account, now, fail) {
  expireMergeRequests(ops, now);
  if (action === 'delete-own-post') {
    const p = ops.posts.find(p => p.id === data.postId);
    if (!p || p.isDemo || p.merged || !p.recruitmentInput) fail('POST_DELETE_UNAVAILABLE', 409);
    if (p.authorId !== account.id) fail('FORBIDDEN', 403);
    ops.posts = ops.posts.filter(post => post.id !== p.id);
    expireMergeRequests(ops, now);
    return;
  }
  if (action === 'participate') {
    const p = ops.posts.find(p => p.id === data.postId), i = p?.recruitmentInput;
    if (typeof data.join !== 'boolean' || !p || p.isDemo || p.merged || !p.authorId || !i || Date.parse(i.start) <= now) fail('POST_UNAVAILABLE');
    if (p.authorId === account.id) fail('FORBIDDEN', 403);
    const members = new Set(attendees(p));
    if (data.join && !members.has(account.id) && members.size >= i.maxPeople) fail('POST_FULL', 409);
    const before = members.has(account.id);
    if (data.join) members.add(account.id); else members.delete(account.id);
    if (before === data.join) return;
    p.participantIds = [...members];
    expireMergeRequests(ops, now);
    return;
  }
  if (action === 'merge-request') {
    if (!Array.isArray(data.postIds) || data.postIds.length < 2 || data.postIds.length > 3 || !data.postIds.every(id => typeof id === 'string')) fail('INVALID_MERGE');
    const posts = data.postIds.map(id => ops.posts.find(p => p.id === id));
    if (!posts[0] || posts[0].authorId !== account.id) fail('FORBIDDEN', 403);
    const c = assessMerge(posts, now);
    if (!c || c.fingerprint !== data.fingerprint || overlaps(c, ops.posts)) fail('MERGE_STALE', 409);
    if (!text(data.terms, c.posts.some(p => p.recruitmentInput.details.trim()) ? 1 : 0)) fail('INVALID_MERGE');
    if (ops.mergeRequests.some(r => r.state === 'pending' && r.postIds.length === data.postIds.length && r.postIds.every(id => data.postIds.includes(id)))) fail('MERGE_DUPLICATE', 409);
    // Preserve all pending requests; retain a bounded history of terminal ones.
    ops.mergeRequests = [...ops.mergeRequests.filter(r => r.state === 'pending'), ...ops.mergeRequests.filter(r => r.state !== 'pending').slice(0, 500)];
    if (ops.mergeRequests.filter(r => r.state === 'pending').length >= 1000) fail('LIMIT_REACHED', 409);
    const request = {id: 'merge-' + randomBytes(12).toString('hex'), postIds: data.postIds,
      fingerprint: c.fingerprint, initiator: account.id,
      requiredIds: account.role === 'demo' ? [account.id] : c.members,
      approvedIds: [account.id], terms: data.terms.trim(), revision: 1, state: 'pending'};
    if (account.role === 'demo') {
      // Each DEMO visitor has an isolated workspace. Synthetic example authors
      // cannot sign in to approve, so their consent is simulated only inside
      // that visitor's sandbox. Real members still require every real attendee.
      const input = {...c.input, details: request.terms};
      const merged = makeRecruitment(input, {
        title: `${input.sport} DEMO 병합 체험 모임`,
        body: request.terms || '예시 회원의 시연 동의가 처리된 병합 모임입니다.',
        conditions: [],
      }, {id: account.id});
      if (!merged) fail('INVALID_MERGE');
      merged.id = 'demo-merged-' + randomBytes(10).toString('hex');
      merged.merged = true;
      merged.participantIds = c.members.filter(id => id !== account.id);
      merged.people = `${c.members.length}/${input.maxPeople}명`;
      request.state = 'completed';
      ops.posts = [merged, ...ops.posts.filter(p => !data.postIds.includes(p.id))];
    }
    ops.mergeRequests.unshift(request);
    return;
  }
  const r = ops.mergeRequests.find(r => r.id === data.requestId);
  if (!r || !r.requiredIds.includes(account.id)) fail('FORBIDDEN', 403);
  if (r.state !== 'pending' || r.revision !== data.revision) fail('MERGE_STALE', 409);
  const c = currentCandidate(r, ops.posts, now);
  if (!c) fail('MERGE_STALE', 409);
  if (data.action === 'reject') r.state = 'rejected';
  else if (data.action === 'counter') {
    if (!c.posts.some(p => p.authorId === account.id)) fail('FORBIDDEN', 403);
    if (!text(data.terms, 1)) fail('INVALID_MERGE');
    r.terms = data.terms.trim(); r.revision++; r.approvedIds = [account.id];
  } else if (data.action === 'accept') {
    r.approvedIds = [...new Set([...r.approvedIds, account.id])];
    if (r.requiredIds.every(id => r.approvedIds.includes(id))) {
      const input = {...c.input, details: r.terms};
      const merged = makeRecruitment(input, {title: `${input.sport} 병합 확정 모임`, body: r.terms || '모든 참가자가 병합 조건에 동의했습니다.', conditions: []}, {id: r.initiator});
      merged.id = 'merged-' + r.id; merged.merged = true; merged.participantIds = c.members;
      merged.people = `${c.members.length}/${input.maxPeople}명`;
      ops.posts = [merged, ...ops.posts.filter(p => !r.postIds.includes(p.id))];
      r.state = 'completed';
      expireMergeRequests(ops, now);
    }
  } else fail('INVALID_MERGE');
}
