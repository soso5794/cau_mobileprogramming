import {createEmailVerification} from './email-verification.mjs';
import {applyGroupAction, expireMergeRequests, postFingerprint} from './group-merge.mjs';
import {sportRankingValid,recruitmentValid,makeRecruitment,qrValid,qrXp,qrEvent,publicProfile,fingerprint} from './team-data.mjs';
import {DatabaseSync} from 'node:sqlite';
import {mkdirSync, chmodSync} from 'node:fs';
import {dirname} from 'node:path';
import {createHash, randomBytes, scrypt, timingSafeEqual} from 'node:crypto';
import {promisify} from 'node:util';
import {loadOperator, operatorEmail} from './admin-auth.mjs';
const derive = promisify(scrypt);
export class SharedError extends Error {
  constructor(status, code) { super(code); this.status = status; }
}
const fail = (code = 'INVALID_DATA', status = 400) => {throw new SharedError(status, code);};
const obj = v => v !== null && typeof v === 'object' && !Array.isArray(v);
const str = (v, min = 0, max = 1000) => typeof v === 'string' && v.trim().length >= min && v.length <= max;
const int = (v, lo, hi) => Number.isInteger(v) && v >= lo && v <= hi;
const list = (v, check, max = 1000) => Array.isArray(v) && v.length <= max && v.every(check);
const dict = (v, check) => obj(v) && Object.keys(v).length <= 50 && Object.entries(v).every(([k,x]) => str(k,1,60) && check(x));
const date = v => str(v,10,40) && Number.isFinite(Date.parse(v)) && Date.parse(v) >= Date.UTC(2000,0,1) && Date.parse(v) < Date.UTC(2101,0,1);
const identifier = v => str(v,1,150) && /^[a-zA-Z0-9_-]+$/.test(v);
const emailOf = v => {
  if (!str(v,3,254)) fail('INVALID_EMAIL');
  const email = v.trim().toLowerCase();
  if (!/^[^\s@<>]+@[^\s@<>]+\.[^\s@<>]+$/.test(email)) fail('INVALID_EMAIL');
  return email;
};
const passwordOk = v => str(v,8,256) && /[a-zA-Z]/.test(v) && /[0-9]/.test(v);
const digest = v => createHash('sha256').update(v).digest('hex');
async function passwordHash(password) {
  const salt = randomBytes(16).toString('hex');
  return {salt, hash: (await derive(password,salt,64)).toString('hex')};
}
function eventOk(e) {
  return obj(e) && str(e.id,1,150) && str(e.title,1,60) && str(e.sport,1,30) && date(e.start) && int(e.minutes,10,720) && str(e.place,0,100) && str(e.notes,0,500) && typeof e.completed === 'boolean';
}
export function validateProfile(p) {
  p={...p,savedLocations:p?.savedLocations??{},verifiedSessionIds:p?.verifiedSessionIds??[],tierExperiencePoints:p?.tierExperiencePoints??0};
  if(!dict(p.savedLocations,v=>list(v,x=>str(x,1,120),100))||!list(p.verifiedSessionIds,v=>str(v,1,80),10000)||!int(p.tierExperiencePoints,0,10000000))fail();
  if (!obj(p) || !str(p.id,1,254) || !str(p.email,3,254) || !str(p.nickname,2,16) || typeof p.isDemo !== 'boolean' || !['pending','complete','deferred'].includes(p.onboarding)
    || !dict(p.common,v=>str(v,0,1000)) || !list(p.sports,v=>['농구','런닝','축구'].includes(v),3)
    || !dict(p.answers,v=>dict(v,x=>str(x,0,1000))) || !list(p.favorites,v=>p.sports.includes(v),3)
    || !dict(p.notifications,v=>typeof v==='boolean') || !int(p.reminder,0,10080) || typeof p.quietEnabled !== 'boolean'
    || !int(p.quietStart,0,1439) || !int(p.quietEnd,0,1439) || !list(p.events,eventOk)
    || new Set(p.events.map(e=>e.id)).size !== p.events.length || !list(p.cancelledApplications,v=>str(v,1,150))) fail();
  // Whitelist fields; never persist a client-provided role or password.
  return Object.fromEntries(['id','email','nickname','isDemo','onboarding','common','sports','answers','favorites','notifications','reminder','quietEnabled','quietStart','quietEnd','events','cancelledApplications','savedLocations','verifiedSessionIds','tierExperiencePoints'].map(k=>[k,p[k]]));
}
function emptyProfile(id,email,nickname) {
  return {id,email,nickname,isDemo:false,onboarding:'pending',common:{},sports:[],answers:{},favorites:[],notifications:{},reminder:60,quietEnabled:false,quietStart:1320,quietEnd:480,events:[],cancelledApplications:[]};
}
function validateItem(kind,e) {
  if (!obj(e) || !identifier(e.id) || typeof e.isDemo !== 'boolean') fail();
  if (kind==='rankings') {
    if (!str(e.name,2,16) || !int(e.count,0,9999)) fail();
  } else if(kind==='sportRankings') {
    if(!sportRankingValid(e))fail();
  } else if (kind==='posts') {
    if (!['sport','title','time','place','condition','people','description','equipment'].every(k=>str(e[k],1,1000)) || e.title.length>60) fail();
  } else if (kind==='homeContent') {
    if (!['tournament','festival','news'].includes(e.kind) || !str(e.title,1,e.isDemo?55:60) || !str(e.body,1,3000) || !date(e.start) || !date(e.end) || Date.parse(e.end)<=Date.parse(e.start) || typeof e.published!=='boolean' || !str(e.sport,1,30) || !str(e.place,0,100)) fail();
    const minutes=(Date.parse(e.end)-Date.parse(e.start))/60000;
    if(e.kind!=='news' && (!['농구','런닝','축구'].includes(e.sport) || !str(e.place,1,100) || minutes<10 || minutes>720)) fail();
  } else fail();
  return e;
}
export function createSharedStore({path = process.env.DATABASE_PATH || new URL('./data/team.sqlite',import.meta.url).pathname, operator = loadOperator(), now = Date.now, emailVerification = createEmailVerification({now})}={}) {
  if(path!==':memory:') mkdirSync(dirname(path),{recursive:true,mode:0o700});
  const db = new DatabaseSync(path);
  if(path!==':memory:') chmodSync(path,0o600);
  db.exec(`PRAGMA journal_mode=WAL; PRAGMA foreign_keys=ON; PRAGMA busy_timeout=5000;
    CREATE TABLE IF NOT EXISTS accounts(id TEXT PRIMARY KEY,email TEXT UNIQUE NOT NULL,nickname TEXT UNIQUE NOT NULL,password TEXT NOT NULL,profile TEXT NOT NULL,role TEXT NOT NULL,version INTEGER NOT NULL DEFAULT 1);
    CREATE TABLE IF NOT EXISTS sessions(hash TEXT PRIMARY KEY,account_id TEXT NOT NULL REFERENCES accounts(id),expires INTEGER NOT NULL);
    CREATE TABLE IF NOT EXISTS operations(id INTEGER PRIMARY KEY CHECK(id=1),data TEXT NOT NULL,version INTEGER NOT NULL);
    INSERT OR IGNORE INTO operations VALUES(1,'{"rankings":[],"posts":[],"homeContent":[],"logs":[]}',1);`);
  // Additive migration: existing accounts remain usable and unverified.
  if (!db.prepare('PRAGMA table_info(accounts)').all().some(c => c.name === 'email_verified_at')) {
    db.exec('ALTER TABLE accounts ADD COLUMN email_verified_at TEXT');
  }
  if(operator) {
    const profile = emptyProfile('__operator__',operatorEmail,'운영자'); profile.onboarding='deferred';
    db.prepare('INSERT OR IGNORE INTO accounts(id,email,nickname,password,profile,role) VALUES(?,?,?,?,?,?)').run(profile.id,profile.email,'운영자',JSON.stringify({salt:operator.salt,hash:operator.hash}),JSON.stringify(profile),'operator');
  }
  const rowFor=id=>db.prepare('SELECT * FROM accounts WHERE id=?').get(id);
  function transaction(fn) {
    db.exec('BEGIN IMMEDIATE');
    try {const result=fn();db.exec('COMMIT');return result;} catch(e) {db.exec('ROLLBACK');throw e;}
  }
  function authorize(token) {
    if(!str(token,64,64)) fail('SESSION_EXPIRED',401);
    const session=db.prepare('SELECT account_id FROM sessions WHERE hash=? AND expires>?').get(digest(token),now());
    if(!session) fail('SESSION_EXPIRED',401);
    const account=rowFor(session.account_id);
    if(!account) fail('SESSION_EXPIRED',401);
    return account;
  }
  function snapshot(account) {
    const ops=db.prepare('SELECT * FROM operations WHERE id=1').get();
    const rows=account.role==='operator'?db.prepare('SELECT id,profile,version FROM accounts').all():[account];
    const operations={sportRankings:[],workoutSessions:[],processedMatchIds:[],mergeRequests:[],...JSON.parse(ops.data)};
    expireMergeRequests(operations, now());
    operations.posts = operations.posts.map(p => ({...p, mergeFingerprint: postFingerprint(p)}));
    if(account.role!=='operator') {
      const visibleId = id => id === account.id ? id : fingerprint(id);
      operations.mergeRequests = operations.mergeRequests.filter(r => r.requiredIds.includes(account.id)).map(r => ({...r,
        initiator: visibleId(r.initiator), requiredIds: r.requiredIds.map(visibleId), approvedIds: r.approvedIds.map(visibleId)}));
      operations.logs=[];
      operations.posts=operations.posts.map(p=>({...p,authorId:p.authorId&&visibleId(p.authorId),participantIds:(p.participantIds??[]).map(visibleId)}));
      operations.sportRankings=operations.sportRankings.map(e=>({...e,ownerId:e.ownerId&&e.ownerId!==account.id?fingerprint(e.ownerId):e.ownerId,memberIds:(e.memberIds??[]).map(id=>id===account.id?id:fingerprint(id))}));
      operations.workoutSessions=operations.workoutSessions.filter(q=>q.hostId===account.id||q.attendeeIds.includes(account.id)).map(q=>({...q,hostId:q.hostId===account.id?q.hostId:fingerprint(q.hostId),attendeeIds:q.attendeeIds.map(id=>id===account.id?id:fingerprint(id))}));

      operations.homeContent=operations.homeContent.filter(e=>e.published && Date.parse(e.end)>now() && (e.kind!=='news'||Date.parse(e.start)<=now()));
    }
    return {emailVerified: Boolean(account.email_verified_at),matchingProfiles:db.prepare("SELECT profile FROM accounts WHERE role='member'").all().map(r=>JSON.parse(r.profile)).filter(p=>p.onboarding==='complete'&&p.id!==account.id).map(publicProfile),profile:JSON.parse(account.profile),role:account.role,profiles:rows.map(r=>JSON.parse(r.profile)),versions:Object.fromEntries(rows.map(r=>[r.id,r.version])),operations,operationsVersion:ops.version};
  }
  function issue(account,remember=false) {
    const token=randomBytes(32).toString('hex');
    db.prepare('DELETE FROM sessions WHERE expires<=?').run(now());
    const expiry=now()+(account.role==='operator'?8*3600000:remember?30*86400000:86400000);
    db.prepare('INSERT INTO sessions VALUES(?,?,?)').run(digest(token),account.id,expiry);
    // Keep up to ten sessions per account, including this one.
    db.prepare('DELETE FROM sessions WHERE account_id=? AND hash NOT IN (SELECT hash FROM sessions WHERE account_id=? ORDER BY expires DESC LIMIT 10)').run(account.id,account.id);
    return {token,...snapshot(account)};
  }
  let authWindow=now(),authCount=0;
  function limit() {if(now()-authWindow>=60000){authWindow=now();authCount=0;} if(++authCount>60)fail('RATE_LIMITED',429);}
  function saveProfile(old,p) {
    const original=JSON.parse(old.profile);
    const valid=validateProfile({...p,verifiedSessionIds:original.verifiedSessionIds??[],tierExperiencePoints:original.tierExperiencePoints??0});
    if(valid.id!==old.id||valid.email!==old.email||valid.isDemo)fail('FORBIDDEN',403);
    const duplicate=db.prepare('SELECT id FROM accounts WHERE nickname=? AND id<>?').get(valid.nickname.trim().toLowerCase(),old.id);
    if(duplicate)fail('NICKNAME_TAKEN',409);
    db.prepare('UPDATE accounts SET profile=?,nickname=?,version=version+1 WHERE id=?').run(JSON.stringify(valid),valid.nickname.trim().toLowerCase(),old.id);
  }
  return {
    get emailVerificationConfigured(){return emailVerification.configured;},
    get adminConfigured(){return Boolean(rowFor('__operator__'));},
    close:()=>db.close(),
    authorize,
    async handle(action,data,token,reset) {
      if(!obj(data))fail();
      if(action==='email-request') {
        limit(); const email=emailOf(data.email);
        if(email===operatorEmail||email.endsWith('@demo.invalid'))fail('RESERVED_EMAIL');
        return emailVerification.request({email});
      }
      if(action==='signup') {
        limit(); const email=emailOf(data.email);
        if(email===operatorEmail||email.endsWith('@demo.invalid'))fail('RESERVED_EMAIL');
        if(!passwordOk(data.password)||data.agreed!==true||!str(data.nickname,2,16))fail();
        const p=data.profile ? validateProfile({...data.profile,id:email,email,isDemo:false,verifiedSessionIds:[],tierExperiencePoints:0}) : emptyProfile(email,email,data.nickname.trim());
        const hashed=await passwordHash(data.password);
        return transaction(()=>{
          if(db.prepare('SELECT id FROM accounts WHERE email=?').get(email))fail('ACCOUNT_EXISTS',409);
          if(db.prepare('SELECT id FROM accounts WHERE nickname=?').get(p.nickname.trim().toLowerCase()))fail('NICKNAME_TAKEN',409);
          emailVerification.verify({email,challengeId:data.challengeId,code:data.code});
          db.prepare('INSERT INTO accounts(id,email,nickname,password,profile,role,email_verified_at) VALUES(?,?,?,?,?,?,?)').run(email,email,p.nickname.trim().toLowerCase(),JSON.stringify(hashed),JSON.stringify(p),'member',new Date(now()).toISOString());
          return issue(rowFor(email),true);
        });
      }
      if(action==='login') {
        limit(); const email=emailOf(data.email);
        if(!str(data.password,8,256))fail('INVALID_CREDENTIALS',401);
        const row=db.prepare('SELECT * FROM accounts WHERE email=?').get(email);
        const saved=row?JSON.parse(row.password):{salt:'00000000000000000000000000000000',hash:'0'.repeat(128)};
        const candidate=await derive(data.password,saved.salt,64);
        if(!row||!timingSafeEqual(candidate,Buffer.from(saved.hash,'hex')))fail('INVALID_CREDENTIALS',401);
        // Password may have been reset during the asynchronous hash operation.
        if(rowFor(row.id).password!==row.password)fail('INVALID_CREDENTIALS',401);
        return issue(row,data.remember===true);
      }
      if(action==='reset-request') {
        const email=emailOf(data.email); if(email===operatorEmail)fail('OPERATOR_RESET_DISABLED');
        return reset.request({email}); // Same response whether an account exists or not.
      }
      if(action==='reset-complete') {
        limit(); const email=emailOf(data.email);
        if(email===operatorEmail||!passwordOk(data.password))fail();
        const hashed=await passwordHash(data.password);
        reset.verify({email,challengeId:data.challengeId,code:data.code});
        return transaction(()=>{
          const row=db.prepare('SELECT id FROM accounts WHERE email=? AND role=?').get(email,'member');
          if(row) {
            db.prepare('UPDATE accounts SET password=? WHERE id=?').run(JSON.stringify(hashed),row.id);
            db.prepare('DELETE FROM sessions WHERE account_id=?').run(row.id);
          }
          return {ok:true};
        });
      }
      const account=authorize(token);
      if(action==='email-confirm') {
        limit(); if(account.role!=='member')fail('FORBIDDEN',403);
        return transaction(()=>{
          emailVerification.verify({email:account.email,challengeId:data.challengeId,code:data.code});
          db.prepare('UPDATE accounts SET email_verified_at=? WHERE id=?').run(new Date(now()).toISOString(),account.id);
          return snapshot(rowFor(account.id));
        });
      }
      if(action==='logout') {db.prepare('DELETE FROM sessions WHERE hash=?').run(digest(token));return {ok:true};}
      if(action==='state')return snapshot(account);
      if(['publish','qr-issue','qr-confirm','participate','merge-request','merge-respond'].includes(action)) {
        if(account.role!=='member')fail('FORBIDDEN',403);
        return transaction(()=>{
          const latest=rowFor(account.id),profile=JSON.parse(latest.profile);
          const row=db.prepare('SELECT * FROM operations WHERE id=1').get();
          const ops={sportRankings:[],workoutSessions:[],processedMatchIds:[],mergeRequests:[],...JSON.parse(row.data)};
          if(['participate','merge-request','merge-respond'].includes(action)) {
            applyGroupAction(ops, action, data, account, now(), fail);
          } else if(action==='publish') {
            if(!recruitmentValid(data.input,now()))fail('INVALID_RECRUITMENT');
            const post=makeRecruitment(data.input,data.draft,account);
            if(!post||ops.posts.length>=1000)fail();
            ops.posts=[post,...ops.posts];
          } else {
            let q=data.session;
            if(!qrValid(q,now()))fail('INVALID_QR');
            const verified=profile.verifiedSessionIds??[];
            if(verified.includes(q.id))fail('QR_ALREADY_CONFIRMED',409);
            if(action==='qr-issue') {
              if(q.hostId!==account.id||ops.workoutSessions.some(e=>e.id===q.id))fail('INVALID_QR');
              q={id:q.id,sport:q.sport,teamName:q.teamName,opponentName:q.opponentName,place:q.place,matchAt:q.matchAt,issuedAt:new Date(now()).toISOString(),teamScore:q.teamScore??null,opponentScore:q.opponentScore??null,distance:q.distance??null,seconds:q.seconds??null,hostId:account.id,attendeeIds:[account.id]};
              if(ops.workoutSessions.length>=10000)fail('LIMIT_REACHED');
              ops.workoutSessions=[q,...ops.workoutSessions];
            } else {
              const original=ops.workoutSessions.find(e=>e.id===q.id);
              if(!original||!qrValid(original,now())||original.hostId===account.id||q.hostId!==fingerprint(original.hostId))fail('INVALID_QR');
              for(const k of ['sport','teamName','opponentName','place','teamScore','opponentScore','distance','seconds'])if((q[k]??null)!==(original[k]??null))fail('INVALID_QR');
              for(const k of ['issuedAt','matchAt'])if(Date.parse(q[k])!==Date.parse(original[k]))fail('INVALID_QR');
              if(original.attendeeIds.includes(account.id))fail('QR_ALREADY_CONFIRMED',409);
              q={...original,attendeeIds:[...original.attendeeIds,account.id]};
              ops.workoutSessions=ops.workoutSessions.map(e=>e.id===q.id?q:e);
            }
            const event=qrEvent(q);
            const updated=validateProfile({...profile,events:[...profile.events.filter(e=>e.id!==event.id),event],verifiedSessionIds:[...verified,q.id],tierExperiencePoints:(profile.tierExperiencePoints??0)+qrXp(q)});
            db.prepare('UPDATE accounts SET profile=?,version=version+1 WHERE id=?').run(JSON.stringify(updated),account.id);
          }
          ops.logs=[{action,target:account.id,at:new Date(now()).toISOString()},...ops.logs].slice(0,100);
          db.prepare('UPDATE operations SET data=?,version=version+1 WHERE id=1').run(JSON.stringify(ops));
          return snapshot(rowFor(account.id));
        });
      }
      if(action!=='write')fail('NOT_FOUND',404);
      return transaction(()=>{
        if(data.kind==='profile'||data.kind==='event'||data.kind==='delete-event') {
          const old=rowFor(data.owner);
          if(!old||(account.id!==old.id && account.role!=='operator'))fail('FORBIDDEN',403);
          if(data.version!==old.version)fail('CONFLICT',409);
          let p=JSON.parse(old.profile);
          if(data.kind==='profile') {
            p={...data.profile};
            if(data.preserveEvents===true)p.events=JSON.parse(old.profile).events;
          } else if(data.kind==='event') {
            if(!eventOk(data.item))fail();
            p.events=[...p.events.filter(e=>e.id!==data.item.id),data.item];
          } else {if(!str(data.id,1,150))fail();p.events=p.events.filter(e=>e.id!==data.id);}
          saveProfile(old,p);
        } else {
          if(account.role!=='operator')fail('FORBIDDEN',403);
          const old=db.prepare('SELECT * FROM operations WHERE id=1').get();
          if(data.version!==old.version)fail('CONFLICT',409);
          const ops={sportRankings:[],workoutSessions:[],processedMatchIds:[],mergeRequests:[],...JSON.parse(old.data)};
          if(data.kind==='import-operations') {
            if(['rankings','posts','homeContent','sportRankings'].some(k=>ops[k].length))fail('IMPORT_NOT_EMPTY',409);
            if(!obj(data.operations))fail();
            for(const k of ['rankings','posts','homeContent','sportRankings']) {
              const items=data.operations[k]??[];
              if(!Array.isArray(items)||items.length>1000)fail();
              ops[k]=items.map(e=>validateItem(k,e));
              if(new Set(items.map(e=>e.id)).size!==items.length)fail();
            }
            ops.logs=[{action:'기존 운영 데이터 가져오기',target:account.id,at:new Date(now()).toISOString()}];
            db.prepare('UPDATE operations SET data=?,version=version+1 WHERE id=1').run(JSON.stringify(ops));
            return snapshot(rowFor(account.id));
          }
          if(!['rankings','posts','homeContent','sportRankings'].includes(data.kind))fail();
          if(data.remove===true) {
            if(!identifier(data.id))fail(); ops[data.kind]=ops[data.kind].filter(e=>e.id!==data.id);
          } else {
            const item=validateItem(data.kind,data.item);
            if(data.kind==='posts'&&(item.authorId||ops.posts.find(e=>e.id===item.id)?.authorId))fail('FORBIDDEN',403);
            if(data.kind==='sportRankings'&&[...(item.memberIds??[]),...(item.ownerId?[item.ownerId]:[])].some(id=>!rowFor(id)||id==='__operator__'))fail();
            ops[data.kind]=[...ops[data.kind].filter(e=>e.id!==item.id),item];
            if(ops[data.kind].length>1000)fail('LIMIT_REACHED');
          }
          ops.logs=[{action:`${data.kind} ${data.remove?'삭제':'저장'}`,target:data.id||data.item.id,at:new Date(now()).toISOString()},...ops.logs].slice(0,100);
          db.prepare('UPDATE operations SET data=?,version=version+1 WHERE id=1').run(JSON.stringify(ops));
        }
        return snapshot(rowFor(account.id));
      });
    },
  };
}
