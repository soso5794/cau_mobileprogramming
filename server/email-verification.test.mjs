import test from 'node:test';
import assert from 'node:assert/strict';
import {DatabaseSync} from 'node:sqlite';
import {mkdtempSync, rmSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {createSharedStore} from './shared-store.mjs';
import {createEmailVerification} from './email-verification.mjs';
import {createPasswordReset} from './password-reset.mjs';
import {createAiServer} from './index.mjs';
const email = 'member@example.test', pass = 'TestPassword123!';
const signup = (extra = {}) => ({email, nickname:'인증회원', password:pass, agreed:true, ...extra});
const rejects = code => e => e.message === code;
function fixture(t, options = {}) {
  let time = 1000000;
  const inbox = new Map();
  let sent = 0;
  const verification = createEmailVerification({now:()=>time, sendMail:async (to, code)=>{sent++;inbox.set(to,code);}});
  const store = createSharedStore({path:':memory:', operator:null, now:()=>time, emailVerification:verification, ...options});
  t.after(()=>store.close());
  return {store, verification, inbox, get sent(){return sent;}, advance: ms=>{time+=ms;}, async proof(address=email) {
    const challenge = await store.handle('email-request',{email:address});
    assert.equal(challenge.code, undefined);
    return {challengeId:challenge.challengeId,code:inbox.get(address.trim().toLowerCase())};
  }};
}

test('signup rejects missing, forged, other-email and reset proofs; mailbox proof creates verified account',async t=>{
  const f=fixture(t);
  await assert.rejects(f.store.handle('signup',signup({emailVerified:true})),rejects('EMAIL_INVALID_OR_EXPIRED'));
  await assert.rejects(f.store.handle('login',{email,password:pass}),rejects('INVALID_CREDENTIALS'));
  const proof=await f.proof(' MEMBER@example.test ');
  await assert.rejects(f.store.handle('signup',signup({...proof,email:'other@example.test'})),rejects('EMAIL_INVALID_OR_EXPIRED'));
  await assert.rejects(f.store.handle('signup',signup({...proof,challengeId:'fake'})),rejects('EMAIL_INVALID_OR_EXPIRED'));
  let resetCode;
  const reset=createPasswordReset({sendMail:async(_,c)=>{resetCode=c;}});
  const resetProof=await reset.request({email});
  await assert.rejects(f.store.handle('signup',signup({challengeId:resetProof.challengeId,code:resetCode})),rejects('EMAIL_INVALID_OR_EXPIRED'));
  const a=await f.store.handle('signup',signup({...proof,email:' MEMBER@example.test '}));
  assert.equal(a.emailVerified,true); assert.equal(a.profile.email,email);
  assert.equal((await f.store.handle('login',{email,password:pass})).emailVerified,true);
  assert.throws(()=>reset.verify({email,...proof}),rejects('RESET_INVALID_OR_EXPIRED'));
  await assert.rejects(f.store.handle('email-confirm',proof,a.token),rejects('EMAIL_INVALID_OR_EXPIRED'));
});

test('mail missing/failure prevents signup; no partial account is created',async t=>{
  for(const sendMail of [null,async()=>{throw new Error('private SMTP detail');}]) {
    const s=createSharedStore({path:':memory:',operator:null,emailVerification:createEmailVerification({sendMail})});
    t.after(()=>s.close());
    await assert.rejects(s.handle('email-request',{email}),rejects(sendMail?'MAIL_DELIVERY_FAILED':'MAIL_NOT_CONFIGURED'));
    await assert.rejects(s.handle('signup',signup()),rejects('EMAIL_INVALID_OR_EXPIRED'));
    await assert.rejects(s.handle('login',{email,password:pass}),rejects('INVALID_CREDENTIALS'));
  }
});

test('expiration, five wrong attempts, resend invalidation and cooldown are enforced',async t=>{
  const f=fixture(t); let proof=await f.proof();
  await assert.rejects(f.proof(),rejects('EMAIL_RATE_LIMITED'));
  f.advance(600000);
  await assert.rejects(f.store.handle('signup',signup(proof)),rejects('EMAIL_INVALID_OR_EXPIRED'));
  proof=await f.proof();
  for(let i=0;i<5;i++) await assert.rejects(f.store.handle('signup',signup({...proof,code:'invalid'})),rejects('EMAIL_INVALID_OR_EXPIRED'));
  await assert.rejects(f.store.handle('signup',signup(proof)),rejects('EMAIL_INVALID_OR_EXPIRED'));
  f.advance(60000); const old=await f.proof();
  f.advance(60000); const current=await f.proof();
  await assert.rejects(f.store.handle('signup',signup(old)),rejects('EMAIL_INVALID_OR_EXPIRED'));
  assert.equal((await f.store.handle('signup',signup(current))).emailVerified,true);
});

test('email challenge limits sends across concurrent and different mailbox requests',async()=>{
  let time=0, release;
  const pending=createEmailVerification({sendMail:()=>new Promise(r=>{release=r;})});
  const first=pending.request({email});
  await assert.rejects(pending.request({email}),rejects('EMAIL_RATE_LIMITED'));
  release(); await first;
  const service=createEmailVerification({now:()=>time,sendMail:async()=>{}});
  for(let i=0;i<5;i++) {await service.request({email});time+=60000;}
  await assert.rejects(service.request({email}),rejects('EMAIL_RATE_LIMITED'));
  time+=3600000;
  for(let i=0;i<30;i++) await service.request({email:`user${i}@example.test`});
  await assert.rejects(service.request({email}),rejects('EMAIL_RATE_LIMITED'));
});

test('simultaneous signup consumes proof once; nickname conflict does not burn proof',async t=>{
  const f=fixture(t), proof=await f.proof();
  for(let i=0;i<2;i++)assert.deepEqual(await f.store.handle('signup-check',{email,nickname:'인증회원'}),{available:true});
  const results=await Promise.allSettled([1,2].map(()=>f.store.handle('signup',signup(proof))));
  assert.equal(results.filter(x=>x.status==='fulfilled').length,1);
  assert.equal(results.find(x=>x.status==='rejected').reason.message,'ACCOUNT_EXISTS');
  const second=await f.proof('second@example.test');
  await assert.rejects(f.store.handle('signup',signup({...second,email:'second@example.test'})),rejects('NICKNAME_TAKEN'));
  assert.equal((await f.store.handle('signup',signup({...second,email:'second@example.test',nickname:'다른회원'}))).emailVerified,true);
});

test('migration requires email proof and cannot forge verification via profile writes',async t=>{
  const f=fixture(t), a=await f.store.handle('signup',signup(await f.proof()));
  const second='legacy@example.test';
  const data=signup({email:second,nickname:'이전회원',profile:{...a.profile,email:second,id:second,nickname:'이전회원',common:{bio:'보존할 소개'},emailVerified:true}});
  await assert.rejects(f.store.handle('signup',data),rejects('EMAIL_INVALID_OR_EXPIRED'));
  const b=await f.store.handle('signup',{...data,...await f.proof(second)});
  assert.equal(b.profile.common.bio,'보존할 소개');assert.equal(b.emailVerified,true);
  assert.equal(b.profile.emailVerified,undefined);
});

test('old database schema migrates without losing accounts, sessions or profile; existing users can verify their own email',async t=>{
  const dir=mkdtempSync(join(tmpdir(),'assist-email-'));t.after(()=>rmSync(dir,{recursive:true,force:true}));
  const path=join(dir,'team.sqlite'), f=fixture(t,{path});
  const first=await f.store.handle('signup',signup(await f.proof()));
  await f.store.handle('write',{kind:'profile',owner:email,version:1,profile:{...first.profile,common:{bio:'기존 회원 소개'}}},first.token);
  // Simulate the schema before this release, while retaining real credentials/sessions.
  const db=new DatabaseSync(path);db.exec('ALTER TABLE accounts DROP COLUMN email_verified_at');db.close();
  const inbox=new Map();
  const s=createSharedStore({path,operator:null,emailVerification:createEmailVerification({sendMail:async(e,c)=>inbox.set(e,c)}),now:()=>1000000});
  t.after(()=>s.close());
  const login=await s.handle('login',{email,password:pass});assert.equal(login.emailVerified,false);
  assert.equal((await s.handle('state',{},first.token)).profile.common.bio,'기존 회원 소개');
  const changed=await s.handle('write',{kind:'profile',owner:email,version:2,profile:{...login.profile,emailVerified:true}},login.token);
  assert.equal(changed.emailVerified,false);
  const proof=await s.handle('email-request',{email});
  await assert.rejects(s.handle('email-confirm',{challengeId:proof.challengeId,code:inbox.get(email)}),rejects('SESSION_EXPIRED'));
  const other=await s.handle('email-request',{email:'other@example.test'});
  await assert.rejects(s.handle('email-confirm',{email:'other@example.test',challengeId:other.challengeId,code:inbox.get('other@example.test')},login.token),rejects('EMAIL_INVALID_OR_EXPIRED'));
  const verified=await s.handle('email-confirm',{challengeId:proof.challengeId,code:inbox.get(email)},login.token);
  assert.equal(verified.emailVerified,true);assert.equal(verified.profile.common.bio,'기존 회원 소개');
  const restarted=createSharedStore({path,operator:null,now:()=>1000000});t.after(()=>restarted.close());
  assert.equal((await restarted.handle('state',{},first.token)).emailVerified,true);
});

test('restart discards pending codes safely without creating accounts',async t=>{
  const f=fixture(t), proof=await f.proof();
  const s=createSharedStore({path:':memory:',operator:null});t.after(()=>s.close());
  await assert.rejects(s.handle('signup',signup(proof)),rejects('EMAIL_INVALID_OR_EXPIRED'));
});

test('HTTP signup enforces verification, hides codes and survives authentication without OpenAI',async t=>{
  const f=fixture(t),server=createAiServer({shared:f.store,apiKey:''});
  await new Promise(r=>server.listen(0,'127.0.0.1',r));t.after(()=>new Promise(r=>server.close(r)));
  const base=`http://127.0.0.1:${server.address().port}`;
  const post=async(action,data,origin='http://localhost:7363')=>{
    const r=await fetch(`${base}/api/shared/${action}`,{method:'POST',headers:{'Content-Type':'application/json',Origin:origin},body:JSON.stringify(data)});
    return {status:r.status,body:await r.json()};
  };
  assert.deepEqual((await post('signup-check',{email,nickname:'인증회원'})).body,{available:true});
  assert.equal((await post('signup',signup())).status,400);
  assert.equal((await post('email-request',{email},'https://attacker.test')).status,403);
  const request=await post('email-request',{email});assert.equal(request.status,200);
  assert.equal(request.body.code,undefined);
  assert.equal((await post('signup',signup({challengeId:request.body.challengeId,code:f.inbox.get(email)}))).body.emailVerified,true);
  assert.equal((await post('signup-check',{email,nickname:'다른회원'})).body.error,'ACCOUNT_EXISTS');
  assert.equal((await post('email-request',{email,purpose:'signup'})).body.error,'ACCOUNT_EXISTS');
  assert.equal((await fetch(base+'/test-mail?email='+email)).status,404);
  assert.equal((await (await fetch(base+'/health')).json()).emailVerificationConfigured,true);
});


test('signup availability checks email/nickname without sending mail or creating accounts', async t=>{
  const f=fixture(t);
  assert.deepEqual(await f.store.handle('signup-check',{email:' MEMBER@example.test ',nickname:'인증회원'}),{available:true});
  assert.equal(f.sent,0);
  await assert.rejects(f.store.handle('login',{email,password:pass}),rejects('INVALID_CREDENTIALS'));
  await f.store.handle('signup',signup(await f.proof()));
  await assert.rejects(f.store.handle('signup-check',{email:' MEMBER@example.test ',nickname:'새닉네임'}),rejects('ACCOUNT_EXISTS'));
  await assert.rejects(f.store.handle('signup-check',{email:'new@example.test',nickname:' 인증회원 '}),rejects('NICKNAME_TAKEN'));
  await assert.rejects(f.store.handle('signup-check',{email:'operator@exercise-assist.local',nickname:'운영자'}),rejects('RESERVED_EMAIL'));
  await assert.rejects(f.store.handle('signup-check',{email:'invalid',nickname:'새닉네임'}));
  assert.equal(f.sent,1);
});

test('signup mail rejects existing email before SMTP, existing member verification still works', async t=>{
  const f=fixture(t);
  const account=await f.store.handle('signup',signup(await f.proof()));
  f.advance(60000);
  await assert.rejects(f.store.handle('email-request',{email:' MEMBER@example.test ',purpose:'signup'}),rejects('ACCOUNT_EXISTS'));
  assert.equal(f.sent,1);
  const proof=await f.proof();
  assert.equal(f.sent,2);
  assert.equal((await f.store.handle('email-confirm',proof,account.token)).emailVerified,true);
});
