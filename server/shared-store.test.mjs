import test from 'node:test';
import assert from 'node:assert/strict';
import {mkdtempSync,rmSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {createSharedStore} from '../test/support/verified-store.mjs';
import {hashOperatorPassword,operatorEmail} from './admin-auth.mjs';
import {createPasswordReset} from './password-reset.mjs';
import {createAiServer} from './index.mjs';
import {DatabaseSync} from 'node:sqlite';
const pass='TestPassword123!';
const signup=(email='one@example.test',nickname='회원하나')=>({email,nickname,password:pass,agreed:true});
const event={id:'event1',title:'농구 연습',sport:'농구',start:'2026-12-01T18:00:00',minutes:60,place:'학교 코트',notes:'',completed:false};
const setup=async t=>{
  const store=createSharedStore({path:':memory:',operator:await hashOperatorPassword(pass)});
  t.after(()=>store.close());return store;
};
const rejection=code=>e=>e.message===code;

const runningItem=id=>({id,sport:'running',name:`러너 ${id}`,memberIds:[],ownerId:null,
  distance:'five',seconds:1000,achievedAt:'2026-11-20T00:00:00',isDemo:false});

test('running registration order is server assigned, immutable on edit and atomic on retries',async t=>{
  const s=await setup(t),op=await s.handle('login',{email:operatorEmail,password:pass});
  let state=op;
  const write=async item=>state=await s.handle('write',{
    kind:'sportRankings',version:state.operationsVersion,item},op.token);
  await write({...runningItem('first'),registrationOrder:999});
  assert.equal(state.operations.sportRankings[0].registrationOrder,1);
  const stale=state.operationsVersion;
  await write({...runningItem('second'),registrationOrder:1});
  await assert.rejects(s.handle('write',{kind:'sportRankings',version:stale,item:runningItem('third')},op.token),rejection('CONFLICT'));
  await assert.rejects(write({...runningItem('third'),seconds:0}),rejection('INVALID_DATA'));
  assert.equal((await s.handle('state',{},op.token)).operations.sportRankings.length,2);
  await write({...runningItem('first'),registrationOrder:10000});
  await write(runningItem('third'));
  await write(runningItem('third')); // An acknowledged retry updates the same ID.
  const orders=Object.fromEntries(state.operations.sportRankings.map(e=>[e.id,e.registrationOrder]));
  assert.deepEqual(orders,{second:2,first:1,third:3});
  const another=await s.handle('login',{email:operatorEmail,password:pass});
  assert.deepEqual(another.operations.sportRankings,state.operations.sportRankings);
  const member=await s.handle('signup',signup());
  await assert.rejects(s.handle('write',{kind:'sportRankings',version:state.operationsVersion,item:runningItem('forbidden')},member.token),rejection('FORBIDDEN'));
});

test('import preserves valid orders and assigns unique orders to duplicate or missing metadata',async t=>{
  const s=await setup(t),op=await s.handle('login',{email:operatorEmail,password:pass});
  const result=await s.handle('write',{kind:'import-operations',version:op.operationsVersion,operations:{
    sportRankings:[{...runningItem('known'),registrationOrder:8},
      {...runningItem('duplicate'),registrationOrder:8},runningItem('missing')],
  }},op.token);
  assert.deepEqual(result.operations.sportRankings.map(e=>e.registrationOrder),[8,9,10]);
  const saved=await s.handle('write',{kind:'sportRankings',version:result.operationsVersion,item:runningItem('new')},op.token);
  assert.equal(saved.operations.sportRankings.at(-1).registrationOrder,11);
});

test('legacy stored list order remains fixed through edit and server restart',async t=>{
  const dir=mkdtempSync(join(tmpdir(),'assist-ranking-order-'));
  const path=join(dir,'team.sqlite'),operator=await hashOperatorPassword(pass);
  let s=createSharedStore({path,operator});
  t.after(()=>{s.close();rmSync(dir,{recursive:true,force:true});});
  const op=await s.handle('login',{email:operatorEmail,password:pass});
  const imported=await s.handle('write',{kind:'import-operations',version:op.operationsVersion,
    operations:{sportRankings:[runningItem('legacy-z'),runningItem('legacy-a')]}},op.token);
  s.close();
  const db=new DatabaseSync(path);
  const ops=JSON.parse(db.prepare('SELECT data FROM operations WHERE id=1').get().data);
  for(const e of ops.sportRankings)delete e.registrationOrder;
  db.prepare('UPDATE operations SET data=? WHERE id=1').run(JSON.stringify(ops));
  db.close();
  s=createSharedStore({path,operator});
  const before=await s.handle('state',{},op.token);
  assert.deepEqual(before.operations.sportRankings.map(e=>e.registrationOrder),[1,2]);
  await s.handle('write',{kind:'sportRankings',version:imported.operationsVersion,item:runningItem('legacy-z')},op.token);
  s.close();
  s=createSharedStore({path,operator});
  const after=await s.handle('state',{},op.token);
  assert.deepEqual(after.operations.sportRankings.map(e=>[e.id,e.registrationOrder]),[['legacy-a',2],['legacy-z',1]]);
});
test('separate clients share accounts, profiles, events and operator data; ordinary members see no other profiles',async t=>{
  const s=await setup(t);const one=await s.handle('signup',signup());
  const two=await s.handle('signup',signup('two@example.test','회원둘'));
  const admin=await s.handle('login',{email:operatorEmail,password:pass});
  await s.handle('write',{kind:'event',owner:one.profile.id,version:one.versions[one.profile.id],item:event},one.token);
  const otherDevice=await s.handle('login',{email:one.profile.email,password:pass});
  assert.equal(otherDevice.profile.events[0].title,event.title);
  assert.equal(otherDevice.profiles.length,1);
  assert.equal((await s.handle('state',{},admin.token)).profiles.length,3);
  await assert.rejects(s.handle('write',{kind:'profile',owner:one.profile.id,version:2,profile:one.profile},two.token),rejection('FORBIDDEN'));
  await assert.rejects(s.handle('write',{kind:'rankings',version:1,item:{id:'r',name:'회원하나',count:3,isDemo:false}},two.token),rejection('FORBIDDEN'));
  await s.handle('write',{kind:'rankings',version:1,item:{id:'r',name:'회원하나',count:3,isDemo:false}},admin.token);
  assert.equal((await s.handle('state',{},two.token)).operations.rankings[0].count,3);
  assert.equal((await s.handle('state',{},two.token)).operations.logs.length,0);
});
test('conflicting writes are rejected and original edits survive; invalid payload and role spoof fail',async t=>{
  const s=await setup(t);const a=await s.handle('signup',signup());
  await s.handle('write',{kind:'event',owner:a.profile.id,version:1,item:event},a.token);
  await assert.rejects(s.handle('write',{kind:'profile',owner:a.profile.id,version:1,profile:a.profile},a.token),rejection('CONFLICT'));
  await assert.rejects(s.handle('write',{kind:'profile',owner:a.profile.id,version:2,profile:{...a.profile,email:operatorEmail}},a.token),rejection('FORBIDDEN'));
  await assert.rejects(s.handle('write',{kind:'profile',owner:a.profile.id,version:2,profile:{...a.profile,events:[{...event,minutes:-1}]}},a.token),rejection('INVALID_DATA'));
  const latest=await s.handle('state',{},a.token);
  const result=await s.handle('write',{kind:'profile',owner:a.profile.id,version:2,profile:{...latest.profile,role:'operator'}},a.token);
  assert.equal(result.role,'member');assert.equal(result.profile.role,undefined);assert.equal(result.profile.events.length,1);
});
test('database and remembered sessions survive server recreation; hashes and secrets never enter snapshots',async t=>{
  const dir=mkdtempSync(join(tmpdir(),'assist-db-'));const path=join(dir,'team.sqlite');
  let s=createSharedStore({path,operator:null});const a=await s.handle('signup',signup());
  t.after(()=>{s.close();rmSync(dir,{recursive:true,force:true});});
  await s.handle('write',{kind:'event',owner:a.profile.id,version:1,item:event},a.token);s.close();
  s=createSharedStore({path,operator:null});
  const result=await s.handle('state',{},a.token);assert.equal(result.profile.events.length,1);
  const json=JSON.stringify(result);assert.ok(!json.includes('password'));assert.ok(!json.includes('hash'));assert.ok(!json.includes(pass));
  await s.handle('logout',{},a.token);await assert.rejects(s.handle('state',{},a.token),rejection('SESSION_EXPIRED'));
});
test('password reset consumes email code, changes server hash, revokes all sessions and preserves profile',async t=>{
  const s=await setup(t);const a=await s.handle('signup',signup());let code;
  const reset=createPasswordReset({sendMail:async(_,c)=>{code=c;}});
  const challenge=await s.handle('reset-request',{email:a.profile.email},null,reset);
  const body={email:a.profile.email,challengeId:challenge.challengeId,code:'invalid',password:'NewPassword456!'};
  await assert.rejects(s.handle('reset-complete',body,null,reset),rejection('RESET_INVALID_OR_EXPIRED'));
  await s.handle('reset-complete',{...body,code},null,reset);
  await assert.rejects(s.handle('state',{},a.token),rejection('SESSION_EXPIRED'));
  await assert.rejects(s.handle('login',{email:a.profile.email,password:pass}),rejection('INVALID_CREDENTIALS'));
  const login=await s.handle('login',{email:a.profile.email,password:body.password});assert.equal(login.profile.nickname,a.profile.nickname);
  await assert.rejects(s.handle('reset-complete',{...body,code},null,reset),rejection('RESET_INVALID_OR_EXPIRED'));
});
test('signup cannot overwrite existing accounts; migration accepts only regular identity; operator login persists across DB recreation',async t=>{
  const s=await setup(t);const a=await s.handle('signup',signup());
  await assert.rejects(s.handle('signup',signup()),rejection('ACCOUNT_EXISTS'));
  await assert.rejects(s.handle('signup',signup(operatorEmail,'다른운영자')),rejection('RESERVED_EMAIL'));
  const b=await s.handle('signup',{...signup('two@example.test','회원둘'),profile:{...a.profile,id:'__operator__',email:operatorEmail,nickname:'회원둘',role:'operator',isDemo:true}});
  assert.equal(b.role,'member');assert.equal(b.profile.id,'two@example.test');assert.equal(b.profile.isDemo,false);
});
test('shared HTTP routes authenticate requests and configured origin works; unrelated origins are rejected',async t=>{
  const s=await setup(t);const server=createAiServer({shared:s,publicUrl:'https://team.example.test',apiKey:''});
  await new Promise(r=>server.listen(0,'127.0.0.1',r));t.after(()=>new Promise(r=>server.close(r)));
  const url=`http://127.0.0.1:${server.address().port}`;
  const post=(action,body={},token,origin='https://team.example.test')=>fetch(`${url}/api/shared/${action}`,{method:'POST',headers:{'Content-Type':'application/json',Origin:origin,...(token?{Authorization:`Bearer ${token}`}:{})},body:JSON.stringify(body)});
  assert.equal((await post('state')).status,401);
  const response=await post('signup',signup());assert.equal(response.status,200);const a=await response.json();
  assert.equal((await post('state',{},a.token)).status,200);
  assert.equal((await post('state',{},a.token,'https://evil.example')).status,403);
  assert.equal((await fetch(url+'/api/chat',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({messages:[{role:'user',content:'안녕'}]})})).status,401);
  const options=await fetch(url+'/api/shared/login',{method:'OPTIONS',headers:{Origin:'https://team.example.test'}});assert.equal(options.status,204);
});
test('hidden home content is visible only to operator',async t=>{
  const s=await setup(t),a=await s.handle('signup',signup()),op=await s.handle('login',{email:operatorEmail,password:pass});
  const item={id:'news1',kind:'news',title:'팀 소식',body:'테스트 본문',start:'2026-01-01T00:00:00Z',end:'2099-01-01T00:00:00Z',sport:'농구',place:'',published:false,isDemo:false};
  await s.handle('write',{kind:'homeContent',version:1,item},op.token);
  assert.equal((await s.handle('state',{},a.token)).operations.homeContent.length,0);
  assert.equal((await s.handle('state',{},op.token)).operations.homeContent.length,1);
});
test('operator import is atomic, refuses populated lists and never imports member credentials',async t=>{
  const s=await setup(t),op=await s.handle('login',{email:operatorEmail,password:pass});
  const operations={rankings:[{id:'legacy',name:'이전순위',count:2,isDemo:true}],posts:[],homeContent:[],logs:[{password:'must-not-copy'}]};
  await assert.rejects(s.handle('write',{kind:'import-operations',version:1,operations:{...operations,posts:[{}]}},op.token),rejection('INVALID_DATA'));
  assert.equal((await s.handle('state',{},op.token)).operations.rankings.length,0);
  const done=await s.handle('write',{kind:'import-operations',version:1,operations},op.token);
  assert.equal(done.operations.rankings[0].id,'legacy');assert.ok(!JSON.stringify(done).includes('must-not-copy'));
  await assert.rejects(s.handle('write',{kind:'import-operations',version:2,operations},op.token),rejection('IMPORT_NOT_EMPTY'));
});
test('session expiry and existing operator password survive a changed bootstrap on restart',async t=>{
  const dir=mkdtempSync(join(tmpdir(),'assist-admin-'));const path=join(dir,'team.sqlite');let clock=100000;
  let s=createSharedStore({path,operator:await hashOperatorPassword(pass),now:()=>clock});
  t.after(()=>{s.close();rmSync(dir,{recursive:true,force:true});});
  const op=await s.handle('login',{email:operatorEmail,password:pass});s.close();
  s=createSharedStore({path,operator:await hashOperatorPassword('DifferentPassword123!'),now:()=>clock});
  assert.equal((await s.handle('state',{},op.token)).role,'operator');
  await assert.rejects(s.handle('login',{email:operatorEmail,password:'DifferentPassword123!'}),rejection('INVALID_CREDENTIALS'));
  clock+=8*3600000;await assert.rejects(s.handle('state',{},op.token),rejection('SESSION_EXPIRED'));
  assert.equal((await s.handle('login',{email:operatorEmail,password:pass})).role,'operator');
});

test('shared sport rankings, mapped posts, saved places and public matching profiles survive cross-device reads',async t=>{
  const s=await setup(t),a=await s.handle('signup',signup()),b=await s.handle('signup',signup('two@example.test','회원둘'));
  const profile={...a.profile,onboarding:'complete',sports:['농구'],common:{region:'동작구',bio:'함께 농구해요',age:'30',height:'180'},answers:{농구:{skill:'중급',positions:'가드'}},savedLocations:{농구:['학교 코트']}};
  const updated=await s.handle('write',{kind:'profile',owner:a.profile.id,version:1,profile},a.token);
  assert.equal(updated.matchingProfiles.length,0,'self must not be recommended');
  const publicData=await s.handle('state',{},b.token);
  assert.equal(publicData.matchingProfiles[0].nickname,a.profile.nickname);
  assert.equal(publicData.matchingProfiles[0].common.age,undefined);
  assert.equal(publicData.matchingProfiles[0].common.height,undefined);
  assert.ok(!JSON.stringify(publicData).includes(a.profile.email));
  const input={sport:'농구',place:'학교 코트',start:new Date(Date.now()+3600000).toISOString(),end:new Date(Date.now()+7200000).toISOString(),minPeople:2,maxPeople:6,intensity:'보통',fields:{'경기 방식':'3대3'},details:'',allowMerge:true,location:{name:'학교 코트',latitude:37.5,longitude:127,address:'서울'}};
  const draft={title:'같이 농구해요',body:'농구화 준비',conditions:[]};
  await assert.rejects(s.handle('publish',{input:{...input,location:{...input.location,latitude:99}},draft},a.token),rejection('INVALID_RECRUITMENT'));
  await s.handle('publish',{input,draft,authorId:b.profile.id},a.token);
  const op=await s.handle('login',{email:operatorEmail,password:pass});
  const item={id:'sport-1',sport:'basketball',name:'동작농구',memberIds:[a.profile.id],ownerId:null,wins:2,draws:0,losses:1,goalsFor:50,goalsAgainst:40,isDemo:false};
  await s.handle('write',{kind:'sportRankings',version:op.operationsVersion,item},op.token);
  const otherDevice=await s.handle('login',{email:a.profile.email,password:pass});
  assert.deepEqual(otherDevice.profile.savedLocations,{농구:['학교 코트']});
  assert.equal(otherDevice.operations.posts[0].authorId,a.profile.id);
  assert.equal(otherDevice.operations.posts[0].recruitmentInput.location.latitude,37.5);
  assert.deepEqual(otherDevice.operations.sportRankings[0].memberIds,[a.profile.id]);
  assert.ok(!JSON.stringify(await s.handle('state',{},b.token)).includes(a.profile.email));
});

test('QR server record rejects unknown/altered/replayed results and awards XP atomically with calendar persistence',async t=>{
  const s=await setup(t),a=await s.handle('signup',signup()),b=await s.handle('signup',signup('two@example.test','회원둘'));
  const now=new Date().toISOString();
  const q={id:'qr-shared',sport:'농구',teamName:'가'.repeat(30),opponentName:'나'.repeat(30),place:'학교 코트',hostId:a.profile.id,matchAt:now,issuedAt:now,teamScore:15,opponentScore:10};
  const host=await s.handle('qr-issue',{session:q},a.token);
  // QR issuance is not attendance: no XP, calendar event or verification yet.
  assert.equal(host.profile.tierExperiencePoints ?? 0,0);
  assert.equal(host.profile.events.length,0);
  assert.deepEqual(host.profile.verifiedSessionIds,[]);
  assert.equal(host.operations.workoutSessions[0].attendeeIds.length,0);
  const {fingerprint}=await import('./team-data.mjs');
  const payload={...host.operations.workoutSessions[0],hostId:fingerprint(a.profile.id)};
  await assert.rejects(s.handle('qr-confirm',{session:{...payload,id:'unknown'}},b.token),rejection('INVALID_QR'));
  await assert.rejects(s.handle('qr-confirm',{session:{...payload,teamScore:999}},b.token),rejection('INVALID_QR'));
  const results=await Promise.allSettled([s.handle('qr-confirm',{session:payload},b.token),s.handle('qr-confirm',{session:payload},b.token)]);
  assert.equal(results.filter(r=>r.status==='fulfilled').length,1);
  assert.equal(results.find(r=>r.status==='rejected').reason.message,'QR_ALREADY_CONFIRMED');
  const guest=await s.handle('login',{email:b.profile.email,password:pass});
  assert.equal(guest.profile.tierExperiencePoints,25);assert.equal(guest.profile.events.length,1);
  const hostAfter=await s.handle('state',{},a.token);
  assert.equal(hostAfter.profile.tierExperiencePoints,25);
  assert.equal(hostAfter.profile.events.length,1);
  const forged=await s.handle('write',{kind:'profile',owner:b.profile.id,version:guest.versions[b.profile.id],profile:{...guest.profile,tierExperiencePoints:999999,verifiedSessionIds:[]}},b.token);
  assert.equal(forged.profile.tierExperiencePoints,25);assert.deepEqual(forged.profile.verifiedSessionIds,['qr-shared']);
  assert.ok(!JSON.stringify(guest).includes(a.profile.email));
});


const demoPersona = (nickname='코트메이트') => ({
  id:'demo-basketball', email:'basketball@demo.invalid', nickname, isDemo:true,
  onboarding:'complete', common:{region:'서울 동작구',times:'평일 저녁',purposes:'친목·경기'},
  sports:['농구','런닝'], answers:{농구:{skill:'중급',positions:'슈팅가드',frequency:'주 2회',duration:'90분'},런닝:{pace:'6:00',distance:'5km',frequency:'주 2회',duration:'40분'}},
  favorites:['농구'], notifications:{}, reminder:60, quietEnabled:false, quietStart:1320,
  quietEnd:480, events:[], cancelledApplications:[], savedLocations:{},
  verifiedSessionIds:[], tierExperiencePoints:340,
});

test('DEMO QR simulation awards host XP only after explicit simulated confirmation and cannot be used by regular members',async t=>{
  const s=await setup(t);
  const demo=await s.handle('demo-start',{profile:demoPersona()});
  const now=new Date().toISOString();
  const session={id:'demo-qr-simulation',sport:'농구',teamName:'코트메이트 팀',opponentName:'상대 팀',place:'중앙대학교 코트',hostId:demo.profile.id,matchAt:now,issuedAt:now,teamScore:12,opponentScore:8};
  const issued=await s.handle('qr-issue',{session},demo.token);
  assert.equal(issued.profile.tierExperiencePoints,340);
  assert.equal(issued.operations.workoutSessions[0].attendeeIds.length,0);
  const simulated=await s.handle('qr-demo-confirm',{session:issued.operations.workoutSessions[0]},demo.token);
  assert.equal(simulated.profile.tierExperiencePoints,365);
  assert.deepEqual(simulated.profile.verifiedSessionIds,['demo-qr-simulation']);
  assert.equal(simulated.operations.workoutSessions[0].attendeeIds.length,1);
  assert.equal(simulated.operations.workoutSessions[0].hostRewarded,true);
  await assert.rejects(s.handle('qr-demo-confirm',{session:issued.operations.workoutSessions[0]},demo.token),rejection('QR_ALREADY_CONFIRMED'));

  const regular=await s.handle('signup',signup());
  const own={...session,id:'regular-qr-simulation',hostId:regular.profile.id};
  const regularIssued=await s.handle('qr-issue',{session:own},regular.token);
  await assert.rejects(s.handle('qr-demo-confirm',{session:regularIssued.operations.workoutSessions[0]},regular.token),rejection('FORBIDDEN'));
  assert.equal((await s.handle('state',{},regular.token)).profile.tierExperiencePoints,0);
});

test('DEMO start creates an authenticated isolated workspace with seeded matching and merge-ready sample posts',async t=>{
  const s=await setup(t);
  const a=await s.handle('demo-start',{profile:demoPersona()});
  const b=await s.handle('demo-start',{profile:demoPersona('새벽러너')});
  assert.equal(a.role,'demo'); assert.equal(a.profile.isDemo,true);
  assert.ok(a.token && a.token.length===64);
  assert.equal(a.operations.posts.length,15);
  assert.ok(Array.isArray(a.matchingProfiles));
  assert.equal(a.operations.sportRankings.length,14);
  assert.ok(a.operations.sportRankings.some(e=>e.sport==='basketball'&&e.memberIds.includes(a.profile.id)));
  assert.ok(a.operations.sportRankings.some(e=>e.sport==='running'&&e.ownerId===a.profile.id));
  const source=a.operations.posts.find(p=>p.sport==='농구'&&p.authorId===a.profile.id);
  const peer=a.operations.posts.find(p=>p.sport==='농구'&&p.authorId!==a.profile.id);
  assert.ok(source && peer);
  assert.ok(source.mergeFingerprint && peer.mergeFingerprint);
  assert.equal(b.role,'demo');
  assert.notEqual(a.profile.id,b.profile.id);
  assert.notDeepEqual(a.operations.posts.map(p=>p.id),b.operations.posts.map(p=>p.id));
  // Each DEMO account can reuse a persona nickname without colliding with the
  // unique internal account handle stored in accounts.nickname.
  const saved=await s.handle('write',{kind:'profile',owner:a.profile.id,version:a.versions[a.profile.id],profile:{...a.profile,nickname:'코트메이트'}},a.token);
  assert.equal(saved.profile.nickname,'코트메이트');
  assert.equal((await s.handle('state',{},b.token)).profile.nickname,'새벽러너');
});

test('DEMO workspace, profile changes and authenticated session survive SQLite restart',async t=>{
  const dir=mkdtempSync(join(tmpdir(),'assist-demo-db-'));
  t.after(()=>rmSync(dir,{recursive:true,force:true}));
  const path=join(dir,'team.sqlite');
  let s=createSharedStore({path,operator:null});
  const demo=await s.handle('demo-start',{profile:demoPersona()});
  const profile={...demo.profile,nickname:'시연 러너'};
  await s.handle('write',{kind:'profile',owner:profile.id,version:demo.versions[profile.id],profile},demo.token);
  s.close();
  s=createSharedStore({path,operator:null});
  t.after(()=>s.close());
  const restored=await s.handle('state',{},demo.token);
  assert.equal(restored.role,'demo');
  assert.equal(restored.profile.nickname,'시연 러너');
  assert.equal(restored.operations.posts.length,15);
  assert.equal(restored.operations.sportRankings.length,14);
});

test('DEMO can complete a merge in its own sandbox and does not change another visitor workspace or global posts',async t=>{
  const s=await setup(t);
  const a=await s.handle('demo-start',{profile:demoPersona()});
  const b=await s.handle('demo-start',{profile:demoPersona('새벽러너')});
  const posts=a.operations.posts;
  const source=posts.find(p=>p.sport==='농구'&&p.authorId===a.profile.id);
  const peer=posts.find(p=>p.sport==='농구'&&p.authorId!==a.profile.id);
  const fingerprint=JSON.stringify([source.mergeFingerprint,peer.mergeFingerprint]);
  const result=await s.handle('merge-request',{postIds:[source.id,peer.id],fingerprint,terms:'주말 농구 DEMO 병합 시연 조건입니다.'},a.token);
  assert.equal(result.operations.mergeRequests[0].state,'completed');
  const merged=result.operations.posts.find(p=>p.merged);
  assert.ok(merged); assert.equal(merged.authorId,a.profile.id);
  assert.equal(result.operations.posts.length,14);
  const bAfter=await s.handle('state',{},b.token);
  assert.equal(bAfter.operations.posts.length,15);
  assert.equal(bAfter.operations.posts.some(p=>p.merged),false);
  const member=await s.handle('signup',signup('real@example.test','실제회원'));
  assert.equal((await s.handle('state',{},member.token)).operations.posts.length,0);
});

test('DEMO-issued session can call the authenticated AI endpoint',async t=>{
  const s=await setup(t);
  const demo=await s.handle('demo-start',{profile:demoPersona()});
  let called=0;
  const server=createAiServer({shared:s,apiKey:'test-openrouter-key',fetchImpl:async(_url,options)=>{
    called++;
    const body=JSON.parse(options.body);
    assert.equal(body.model,'baidu/ernie-5.5-flash-preview:free');
    return new Response(JSON.stringify({choices:[{message:{content:'DEMO AI 응답'}}]}),{status:200,headers:{'Content-Type':'application/json'}});
  }});
  await new Promise(r=>server.listen(0,'127.0.0.1',r)); t.after(()=>new Promise(r=>server.close(r)));
  const response=await fetch(`http://127.0.0.1:${server.address().port}/api/chat`,{
    method:'POST',headers:{'Content-Type':'application/json',Authorization:`Bearer ${demo.token}`},
    body:JSON.stringify({messages:[{role:'user',content:'농구 초보 훈련을 추천해줘'}]}),
  });
  assert.equal(response.status,200);
  assert.equal((await response.json()).reply,'DEMO AI 응답');
  assert.equal(called,1);
});

test('HTTP shared password reset completes without an OpenRouter key and revokes both device sessions',async t=>{
  const s=await setup(t);let code;
  const server=createAiServer({shared:s,apiKey:'',passwordReset:createPasswordReset({sendMail:async(_,value)=>{code=value;}})});
  await new Promise(r=>server.listen(0,'127.0.0.1',r));t.after(()=>new Promise(r=>server.close(r)));
  const post=async(action,body,token)=>{
    const response=await fetch(`http://127.0.0.1:${server.address().port}/api/shared/${action}`,{method:'POST',headers:{'Content-Type':'application/json',...(token?{Authorization:`Bearer ${token}`}:{})},body:JSON.stringify(body)});
    return {status:response.status,data:await response.json()};
  };
  const a=(await post('signup',signup())).data,b=(await post('login',{email:a.profile.email,password:pass})).data;
  const challenge=await post('reset-request',{email:a.profile.email});
  assert.equal(challenge.status,200);assert.equal(challenge.data.code,undefined);
  const completed=await post('reset-complete',{email:a.profile.email,challengeId:challenge.data.challengeId,code,password:'ChangedPass456!'});
  assert.equal(completed.status,200);
  assert.equal((await post('state',{},a.token)).status,401);assert.equal((await post('state',{},b.token)).status,401);
  assert.equal((await post('login',{email:a.profile.email,password:'ChangedPass456!'})).status,200);
  assert.equal((await post('login',{email:a.profile.email,password:pass})).status,401);
});
