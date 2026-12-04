import test from 'node:test';
import assert from 'node:assert/strict';
import {DatabaseSync} from 'node:sqlite';
import {mkdtempSync,rmSync} from 'node:fs';
import {join} from 'node:path';
import {tmpdir} from 'node:os';
import {createSharedStore} from '../test/support/verified-store.mjs';
import {hashOperatorPassword,operatorEmail} from './admin-auth.mjs';
import {recruitmentCalendar} from './recruitment-calendar.mjs';
const now=Date.parse('2030-06-01T00:00:00Z'), password='FixturePass123!';
const input=extra=>({sport:'농구',place:'학교 코트',start:'2030-06-02T09:00:00Z',end:'2030-06-02T11:00:00Z',minPeople:3,maxPeople:6,intensity:'보통',fields:{},details:'',allowMerge:true,location:{name:'학교 코트',latitude:37.5,longitude:127},...extra});
const manual={id:'personal',title:'개인 일정 보존',sport:'농구',start:'2030-06-02T09:00:00Z',minutes:60,place:'학교',notes:'내 메모',completed:false};
const linked=s=>s.profile.events.filter(e=>e.recruitmentId);
const error=c=>e=>e.message===c;
async function fixture(t) {
  const dir=mkdtempSync(join(tmpdir(),'recruitment-calendar-'));t.after(()=>rmSync(dir,{force:true,recursive:true}));
  const path=join(dir,'team.sqlite');
  const s=createSharedStore({path,now:()=>now,operator:await hashOperatorPassword(password)});t.after(()=>s.close());
  const users=[];
  for(const name of ['alpha','bravo','guest','outsider']) users.push(await s.handle('signup',{email:`${name}@example.test`,nickname:name,password,agreed:true}));
  const state=u=>s.handle('state',{},u.token);
  const publish=async(u,extra={})=>{
    const result=await s.handle('publish',{input:input(extra),draft:{title:'함께 운동',body:'준비물 확인',conditions:[]}},u.token);
    return result.operations.posts[0].id;
  };
  return {s,path,users,state,publish};
}

test('author and participants get exactly one persisted event; cancel/delete preserve personal and QR records',async t=>{
  const {s,users:[a,b,c],state,publish}=await fixture(t);
  await s.handle('write',{kind:'event',owner:a.profile.id,version:1,item:manual},a.token);
  const id=await publish(a);
  assert.equal(linked(await state(a)).length,1);
  assert.equal(linked(await state(b)).length,0);
  await s.handle('participate',{postId:id,join:true},b.token);
  await s.handle('participate',{postId:id,join:true},b.token);
  assert.equal(linked(await state(b)).length,1);
  await assert.rejects(s.handle('delete-own-post',{postId:id},c.token),error('FORBIDDEN'));
  await s.handle('participate',{postId:id,join:false},b.token);
  assert.equal(linked(await state(b)).length,0);
  assert.equal(linked(await state(a)).length,1);
  await s.handle('participate',{postId:id,join:true},b.token);
  const previous=await state(a);
  await s.handle('write',{kind:'event',owner:a.profile.id,version:previous.versions[a.profile.id],item:{...manual,id:'qr-event-existing',completed:true}},a.token);
  await s.handle('delete-own-post',{postId:id},a.token);
  assert.equal(linked(await state(b)).length,0);
  assert.deepEqual((await state(a)).profile.events.map(e=>e.id),['personal','qr-event-existing']);
});

test('pending/counter requests do not add merged schedules; all approvals atomically replace original calendars',async t=>{
  const {s,users:[a,b,c,outsider],state,publish}=await fixture(t);
  const first=await publish(a), second=await publish(b,{start:'2030-06-02T10:00:00Z',end:'2030-06-02T12:00:00Z'});
  await s.handle('participate',{postId:first,join:true},c.token);
  await s.handle('participate',{postId:second,join:true},c.token);
  let view=await state(a);
  await s.handle('merge-request',{postIds:[first,second],fingerprint:JSON.stringify([first,second].map(id=>view.operations.posts.find(p=>p.id===id).mergeFingerprint)),terms:'함께 운동'},a.token);
  let request=(await state(a)).operations.mergeRequests[0];
  assert.equal(linked(await state(c)).length,2);
  assert.ok(linked(await state(a)).every(e=>!e.recruitmentId.startsWith('merged-')));
  await s.handle('merge-respond',{requestId:request.id,revision:1,action:'counter',terms:'10시부터 한 시간'},b.token);
  request=(await state(a)).operations.mergeRequests[0];
  await s.handle('merge-respond',{requestId:request.id,revision:request.revision,action:'accept'},a.token);
  assert.equal(linked(await state(c)).length,2);
  const results=await Promise.allSettled([1,2].map(()=>s.handle('merge-respond',{requestId:request.id,revision:request.revision,action:'accept'},c.token)));
  assert.equal(results.filter(r=>r.status==='fulfilled').length,1);
  for(const user of [a,b,c]) {
    const events=linked(await state(user));assert.equal(events.length,1);
    assert.equal(events[0].start,'2030-06-02T10:00:00.000Z');assert.equal(events[0].minutes,60);
    assert.equal(events[0].recruitmentId,'merged-'+request.id);
  }
  assert.equal(linked(await state(outsider)).length,0);
  const op=await s.handle('login',{email:operatorEmail,password});
  await s.handle('write',{kind:'posts',remove:true,id:'merged-'+request.id,version:op.operationsVersion},op.token);
  for(const user of [a,b,c])assert.equal(linked(await state(user)).length,0);
});

test('linked event cannot be forged or detached through profile editing and stale profile saves conflict',async t=>{
  const {s,users:[a,b],state,publish}=await fixture(t);
  const id=await publish(a), stale=await state(b);
  await s.handle('participate',{postId:id,join:true},b.token);
  await assert.rejects(s.handle('write',{kind:'profile',owner:b.profile.id,version:stale.versions[b.profile.id],profile:stale.profile},b.token),error('CONFLICT'));
  let current=await state(b),event=linked(current)[0];
  await s.handle('write',{kind:'profile',owner:b.profile.id,version:current.versions[b.profile.id],profile:{...current.profile,events:[{...event,title:'변조',start:'2031-01-01T00:00:00Z',completed:true},{...event,id:'recruitment-fake',recruitmentId:'fake'}]}},b.token);
  current=await state(b);assert.equal(linked(current).length,1);assert.equal(linked(current)[0].title,'함께 운동');assert.equal(linked(current)[0].completed,true);
  await assert.rejects(s.handle('write',{kind:'delete-event',owner:b.profile.id,version:current.versions[b.profile.id],id:event.id},b.token),error('LINKED_EVENT_READ_ONLY'));
  await s.handle('write',{kind:'profile',owner:b.profile.id,version:current.versions[b.profile.id],profile:{...current.profile,events:[]}},b.token);
  assert.equal(linked(await state(b)).length,1);
});

test('failed calendar persistence rolls participation and operations back as one transaction',async t=>{
  const {s,path,users:[a,b],state,publish}=await fixture(t),id=await publish(a);
  const db=new DatabaseSync(path);t.after(()=>db.close());
  db.exec("CREATE TRIGGER fail_calendar BEFORE UPDATE OF profile ON accounts WHEN NEW.id='bravo@example.test' BEGIN SELECT RAISE(ABORT,'calendar-storage-failure'); END;");
  const before=await state(b);
  await assert.rejects(s.handle('participate',{postId:id,join:true},b.token));
  const after=await state(b);assert.equal(after.operationsVersion,before.operationsVersion);assert.equal(linked(after).length,0);
  assert.ok(!after.operations.posts.find(p=>p.id===id).participantIds.includes(b.profile.id));
});

test('startup backfills old memberships, preserves manual events and remains idempotent',async t=>{
  const {s,path,users:[a],state,publish}=await fixture(t);await publish(a);
  const db=new DatabaseSync(path);let p=(await state(a)).profile;p.events=[manual];
  db.prepare('UPDATE accounts SET profile=? WHERE id=?').run(JSON.stringify(p),a.profile.id);db.close();
  const restarted=createSharedStore({path,operator:null,now:()=>now});t.after(()=>restarted.close());
  const after=await restarted.handle('state',{},a.token);assert.equal(linked(after).length,1);assert.equal(after.profile.events[0].id,'personal');
  const again=createSharedStore({path,operator:null,now:()=>now});t.after(()=>again.close());
  const second=await again.handle('state',{},a.token);assert.deepEqual(second.profile.events,after.profile.events);assert.deepEqual(second.versions,after.versions);
});

test('shared DEMO calendars stay isolated from other DEMO visitors and real members',async t=>{
  const {s,users:[a],state,publish}=await fixture(t);
  const demo=await s.handle('demo-start',{profile:{...a.profile,isDemo:true}}),other=await s.handle('demo-start',{profile:{...a.profile,isDemo:true}});
  const baseline=linked(demo).length, otherBaseline=linked(other);
  assert.ok(baseline>0);
  const post=demo.operations.posts.find(p=>p.authorId!==demo.profile.id&&!p.merged);
  await s.handle('participate',{postId:post.id,join:true},demo.token);
  assert.equal(linked(await state(demo)).length,baseline+1);assert.deepEqual(linked(await state(other)),otherBaseline);assert.equal(linked(await state(a)).length,0);
  const own=await publish(demo);await s.handle('delete-own-post',{postId:own},demo.token);
  assert.equal(linked(await state(demo)).length,baseline+1);
});

test('calendar mapper keeps a full overnight duration and updates canonical time/place without duplicating',()=>{
  const profile={id:'a',events:[manual]};
  let post={id:'p',authorId:'a',isDemo:false,title:'밤 운동',participantIds:['a'],recruitmentInput:input({start:'2030-06-02T14:30:00Z',end:'2030-06-03T03:30:00Z',place:'가'.repeat(120)})};
  const first=recruitmentCalendar(profile,[post]);assert.equal(first.length,2);assert.equal(first[1].minutes,780);assert.equal(first[1].place.length,120);
  post={...post,recruitmentInput:{...post.recruitmentInput,start:'2030-06-02T15:00:00Z',place:'변경 장소'}};
  const next=recruitmentCalendar({...profile,events:first},[post]);assert.equal(next.length,2);assert.equal(next[1].minutes,750);assert.equal(next[1].place,'변경 장소');
});
