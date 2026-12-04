import test from 'node:test';
import assert from 'node:assert/strict';
import {createSharedStore} from '../test/support/verified-store.mjs';
import {fingerprint} from './team-data.mjs';

const password = 'TestPassword123!';
const rejection = code => error => error.message === code;
const signup = (email, nickname) => ({email, nickname, password, agreed: true});

async function completeProfile(store, account) {
  return store.handle('write', {
    kind: 'profile',
    owner: account.profile.id,
    version: account.versions[account.profile.id],
    profile: {
      ...account.profile,
      onboarding: 'complete',
      sports: ['농구'],
      favorites: ['농구'],
      common: {region: '서울 동작구', times: '주말 오전'},
      answers: {농구: {skill: '중급', frequency: '주 2회', positions: '가드'}},
    },
  }, account.token);
}

test('two members exchange a mate request, accept a proposed schedule and share calendar events', async t => {
  const store = createSharedStore({path: ':memory:'});
  t.after(() => store.close());
  let a = await store.handle('signup', signup('mate-a@example.test', '메이트에이'));
  let b = await store.handle('signup', signup('mate-b@example.test', '메이트비'));
  const aToken = a.token, bToken = b.token;
  a = await completeProfile(store, a);
  b = await completeProfile(store, b);
  a = await store.handle('state', {}, aToken);

  const candidate = a.matchingProfiles.find(profile => profile.nickname === '메이트비');
  assert.ok(candidate);
  assert.equal(candidate.id, fingerprint(b.profile.id));

  a = await store.handle('mate-request', {
    recipientId: candidate.id,
    sport: '농구',
    message: '주말에 같이 농구해요!',
  }, aToken);
  const request = a.operations.mateRequests[0];
  assert.equal(request.status, 'pending');
  assert.equal(request.senderId, a.profile.id);
  assert.equal(request.recipientId, fingerprint(b.profile.id));

  let bView = await store.handle('state', {}, bToken);
  assert.equal(bView.operations.mateRequests.length, 1);
  assert.equal(bView.operations.mateRequests[0].senderId, fingerprint(a.profile.id));
  assert.equal(bView.operations.mateRequests[0].recipientId, b.profile.id);

  await assert.rejects(store.handle('mate-request', {
    recipientId: candidate.id, sport: '농구', message: '중복 요청',
  }, aToken), rejection('MATE_DUPLICATE'));

  bView = await store.handle('mate-respond', {
    requestId: request.id, action: 'accept',
  }, bToken);
  assert.equal(bView.operations.mateRequests[0].status, 'accepted');

  const scheduledAt = new Date(Date.now() + 2 * 86400000).toISOString();
  a = await store.handle('mate-respond', {
    requestId: request.id,
    action: 'propose',
    scheduledAt,
    place: '중앙대학교 체육관',
    minutes: 90,
  }, aToken);
  assert.equal(a.operations.mateRequests[0].status, 'schedule_proposed');

  bView = await store.handle('state', {}, bToken);
  assert.equal(bView.operations.mateRequests[0].status, 'schedule_proposed');
  assert.equal(bView.operations.mateRequests[0].proposedBy, fingerprint(a.profile.id));
  await store.handle('mate-respond', {
    requestId: request.id, action: 'confirm',
  }, bToken);

  const aFinal = await store.handle('state', {}, aToken);
  const bFinal = await store.handle('state', {}, bToken);
  assert.equal(aFinal.operations.mateRequests[0].status, 'confirmed');
  assert.equal(bFinal.operations.mateRequests[0].status, 'confirmed');
  assert.equal(aFinal.profile.events.some(event => event.id === `mate-${request.id}`), true);
  assert.equal(bFinal.profile.events.some(event => event.id === `mate-${request.id}`), true);
  assert.equal(aFinal.profile.events.find(event => event.id === `mate-${request.id}`).place, '중앙대학교 체육관');
});

test('only involved members see mate requests and only the invited member can accept or reject', async t => {
  const store = createSharedStore({path: ':memory:'});
  t.after(() => store.close());
  let a = await store.handle('signup', signup('mate-c@example.test', '초대자'));
  let b = await store.handle('signup', signup('mate-d@example.test', '초대받는이'));
  let outsider = await store.handle('signup', signup('mate-e@example.test', '외부회원'));
  const aToken = a.token, bToken = b.token, outsiderToken = outsider.token;
  a = await completeProfile(store, a);
  b = await completeProfile(store, b);
  outsider = await completeProfile(store, outsider);
  a = await store.handle('state', {}, aToken);

  const target = a.matchingProfiles.find(profile => profile.nickname === '초대받는이');
  a = await store.handle('mate-request', {
    recipientId: target.id, sport: '농구', message: '초대합니다.',
  }, aToken);
  const requestId = a.operations.mateRequests[0].id;
  assert.equal((await store.handle('state', {}, outsiderToken)).operations.mateRequests.length, 0);
  await assert.rejects(store.handle('mate-respond', {
    requestId, action: 'accept',
  }, outsiderToken), rejection('FORBIDDEN'));
  await assert.rejects(store.handle('mate-respond', {
    requestId, action: 'accept',
  }, aToken), rejection('MATE_STALE'));
  const rejected = await store.handle('mate-respond', {
    requestId, action: 'reject',
  }, bToken);
  assert.equal(rejected.operations.mateRequests[0].status, 'rejected');
});

test('DEMO workspace can exercise sample mate invitations and only saves the simulated event locally', async t => {
  const store = createSharedStore({path: ':memory:'});
  t.after(() => store.close());
  const demoProfile = {
    id: 'demo-basketball',
    email: 'basketball@demo.invalid',
    nickname: '코트메이트',
    isDemo: true,
    onboarding: 'complete',
    common: {region: '서울 동작구', times: '평일 저녁'},
    sports: ['농구'],
    answers: {농구: {skill: '중급', frequency: '주 2회'}},
    favorites: ['농구'],
    notifications: {},
    reminder: 60,
    quietEnabled: false,
    quietStart: 1320,
    quietEnd: 480,
    events: [],
    cancelledApplications: [],
    savedLocations: {},
    verifiedSessionIds: [],
    tierExperiencePoints: 340,
  };
  const demo = await store.handle('demo-start', {profile: demoProfile});
  assert.equal(demo.role, 'demo');

  let state = await store.handle('mate-request', {
    recipientId: 'demo-basketball-gwanak',
    sport: '농구',
    message: '주말에 같이 농구해요!',
  }, demo.token);
  const request = state.operations.mateRequests[0];
  assert.equal(request.status, 'pending');
  assert.equal(request.recipientNickname, '코트의 지휘자');

  state = await store.handle('mate-respond', {
    requestId: request.id,
    action: 'demo-accept',
  }, demo.token);
  assert.equal(state.operations.mateRequests[0].status, 'accepted');

  const scheduledAt = new Date(Date.now() + 2 * 86400000).toISOString();
  state = await store.handle('mate-respond', {
    requestId: request.id,
    action: 'propose',
    scheduledAt,
    place: '중앙대학교 체육관',
    minutes: 90,
  }, demo.token);
  assert.equal(state.operations.mateRequests[0].status, 'schedule_proposed');

  state = await store.handle('mate-respond', {
    requestId: request.id,
    action: 'demo-confirm',
  }, demo.token);
  assert.equal(state.operations.mateRequests[0].status, 'confirmed');
  assert.equal(state.profile.events.some(event => event.id === `mate-${request.id}`), true);
  assert.match(state.profile.events.find(event => event.id === `mate-${request.id}`).notes, /DEMO 시연/);

  const otherDemo = await store.handle('demo-start', {
    profile: {...demoProfile, id: 'demo-running', email: 'running@demo.invalid', nickname: '새벽러너', sports: ['런닝'], favorites: ['런닝']},
  });
  const otherState = await store.handle('state', {}, otherDemo.token);
  assert.equal(otherState.operations.mateRequests.length, 0);

  state = await store.handle('mate-request', {
    recipientId: 'demo-basketball-incheon',
    sport: '농구',
    message: '이번에는 거절 흐름도 확인해요.',
  }, demo.token);
  const rejectedRequest = state.operations.mateRequests[0];
  state = await store.handle('mate-respond', {
    requestId: rejectedRequest.id,
    action: 'demo-reject',
  }, demo.token);
  assert.equal(state.operations.mateRequests[0].status, 'rejected');
});

test('DEMO mate requests cannot target real accounts and real members cannot target sample personas', async t => {
  const store = createSharedStore({path: ':memory:'});
  t.after(() => store.close());
  const demoProfile = {
    id: 'demo-basketball', email: 'basketball@demo.invalid', nickname: '코트메이트',
    isDemo: true, onboarding: 'complete', common: {}, sports: ['농구'],
    answers: {농구: {skill: '중급'}}, favorites: ['농구'], notifications: {},
    reminder: 60, quietEnabled: false, quietStart: 1320, quietEnd: 480,
    events: [], cancelledApplications: [], savedLocations: {}, verifiedSessionIds: [],
    tierExperiencePoints: 340,
  };
  const demo = await store.handle('demo-start', {profile: demoProfile});
  const member = await store.handle('signup', signup('mate-real@example.test', '실제회원'));
  const memberToken = member.token;
  const complete = await completeProfile(store, member);
  await assert.rejects(store.handle('mate-request', {
    recipientId: fingerprint(complete.profile.id),
    sport: '농구', message: '실제 계정에 보내는 데모 요청',
  }, demo.token), rejection('MATE_RECIPIENT'));
  await assert.rejects(store.handle('mate-request', {
    recipientId: 'demo-basketball',
    sport: '농구', message: '자기 자신에게 보내는 요청',
  }, demo.token), rejection('MATE_RECIPIENT'));
  await assert.rejects(store.handle('mate-request', {
    recipientId: fingerprint('demo-basketball-gwanak'),
    sport: '농구', message: '샘플 계정에 보내는 실제 요청',
  }, memberToken), rejection('MATE_RECIPIENT'));
});
