import test from 'node:test';
import assert from 'node:assert/strict';
import {createSharedStore} from '../test/support/verified-store.mjs';
const now = Date.parse('2030-06-01T00:00:00Z');
const input = {sport:'농구', place:'학교 코트', start:'2030-06-02T09:00:00Z', end:'2030-06-02T11:00:00Z', minPeople:3, maxPeople:6, intensity:'보통', fields:{'경기 방식':'3대3'}, details:'', allowMerge:true, location:{name:'학교 코트',latitude:37.5,longitude:127}};
const rejects = code => e => e.message === code;
async function setup(t) {
  const s = createSharedStore({path:':memory:',operator:null,now:()=>now});
  t.after(()=>s.close());
  const [a,b,c] = await Promise.all(['alpha','bravo','charlie'].map(name=>s.handle('signup',{email:name+'@example.test',nickname:name,password:'TestPassword123!',agreed:true})));
  const publish = async user => (await s.handle('publish',{input,draft:{title:'농구 모집',body:'함께 운동해요',conditions:[]}},user.token)).operations.posts[0].id;
  const first = await publish(a), second = await publish(b);
  await s.handle('participate',{postId:first,join:true},c.token);
  const state = await s.handle('state',{},a.token);
  const postIds = [first,second];
  const request = (await s.handle('merge-request',{postIds,fingerprint:JSON.stringify(postIds.map(id=>state.operations.posts.find(p=>p.id===id).mergeFingerprint)),terms:''},a.token)).operations.mergeRequests[0];
  return {s,a,b,c,first,second,request};
}
test('only author can delete; deletion expires related requests and is visible to other accounts', async t=>{
  const {s,a,b,c,first,second,request} = await setup(t);
  await assert.rejects(s.handle('delete-own-post',{postId:first},b.token),rejects('FORBIDDEN'));
  await assert.rejects(s.handle('delete-own-post',{postId:first},c.token),rejects('FORBIDDEN'));
  const state = await s.handle('delete-own-post',{postId:first},a.token);
  assert.ok(!state.operations.posts.some(p=>p.id===first));
  assert.ok(state.operations.posts.some(p=>p.id===second));
  assert.equal(state.operations.mergeRequests[0].state,'expired');
  const other = await s.handle('state',{},c.token);
  assert.ok(!other.operations.posts.some(p=>p.id===first));
  assert.equal(other.operations.mergeRequests[0].state,'expired');
  await assert.rejects(s.handle('merge-respond',{requestId:request.id,revision:1,action:'accept'},b.token),rejects('MERGE_STALE'));
  await assert.rejects(s.handle('delete-own-post',{postId:first},a.token),rejects('POST_DELETE_UNAVAILABLE'));
});
test('confirmed merged post cannot be deleted by original author',async t=>{
  const {s,a,b,c,request} = await setup(t);
  for(const user of [b,c]) await s.handle('merge-respond',{requestId:request.id,revision:1,action:'accept'},user.token);
  const state = await s.handle('state',{},a.token);
  const merged = state.operations.posts.find(p=>p.merged);
  assert.ok(merged);
  await assert.rejects(s.handle('delete-own-post',{postId:merged.id},a.token),rejects('POST_DELETE_UNAVAILABLE'));
});
