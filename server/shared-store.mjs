import {isRecruitmentEvent, recruitmentCalendar, preserveRecruitmentEvents} from './recruitment-calendar.mjs';
import {createEmailVerification} from './email-verification.mjs';
import {applyGroupAction, expireMergeRequests, postFingerprint} from './group-merge.mjs';
import {sportRankingValid,normalizeSportRegistrationOrder,recruitmentValid,makeRecruitment,qrValid,qrXp,qrEvent,publicProfile,fingerprint} from './team-data.mjs';
import {DatabaseSync} from 'node:sqlite';
import {mkdirSync, chmodSync} from 'node:fs';
import {dirname} from 'node:path';
import {fileURLToPath} from 'node:url';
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
// Public, built-in demo personas. A DEMO workspace may create local test
// requests to these personas only; these IDs never resolve to real accounts.
const demoMateProfiles = new Map([
  ['demo-basketball', {nickname:'코트메이트', sports:['농구','런닝']}],
  ['demo-running', {nickname:'새벽러너', sports:['런닝']}],
  ['demo-soccer', {nickname:'주말풋살', sports:['축구']}],
  ['demo-basketball-gwanak', {nickname:'코트의 지휘자', sports:['농구']}],
  ['demo-basketball-incheon', {nickname:'리바운드왕', sports:['농구']}],
  ['demo-basketball-suwon', {nickname:'스텝백', sports:['농구']}],
  ['demo-basketball-yongsan', {nickname:'미드레인지', sports:['농구']}],
  ['demo-basketball-seongnam', {nickname:'코트 러너', sports:['농구']}],
  ['demo-running-seoul', {nickname:'한강 페이스메이커', sports:['런닝']}],
  ['demo-running-easy', {nickname:'천천히 오래', sports:['런닝']}],
  ['demo-running-fast', {nickname:'페이스 체이서', sports:['런닝']}],
  ['demo-running-incheon', {nickname:'바다 러너', sports:['런닝']}],
  ['demo-running-suwon', {nickname:'롱런 메이커', sports:['런닝']}],
  ['demo-soccer-goalkeeper', {nickname:'최후방 수호자', sports:['축구']}],
  ['demo-soccer-forward', {nickname:'침투하는 공격수', sports:['축구']}],
  ['demo-soccer-defender', {nickname:'빌드업 수비수', sports:['축구']}],
  ['demo-soccer-midfield', {nickname:'중원의 엔진', sports:['축구']}],
]);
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
  return obj(e) && str(e.id,1,150) && str(e.title,1,60) && str(e.sport,1,30) && date(e.start) && int(e.minutes,e.recruitmentId?1:10,e.recruitmentId?1440:720) && str(e.place,0,e.recruitmentId?120:100) && (e.recruitmentId==null || (identifier(e.recruitmentId) && e.id===`recruitment-${e.recruitmentId}`)) && str(e.notes,0,500) && typeof e.completed === 'boolean';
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
  return {id,email,nickname,isDemo:false,onboarding:'pending',common:{},sports:[],answers:{},favorites:[],notifications:{},reminder:60,quietEnabled:false,quietStart:1320,quietEnd:480,events:[],cancelledApplications:[],savedLocations:{},verifiedSessionIds:[],tierExperiencePoints:0};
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
export function createSharedStore({path = process.env.DATABASE_PATH || fileURLToPath(new URL('./data/team.sqlite',import.meta.url)), operator = loadOperator(), now = Date.now, emailVerification = createEmailVerification({now})}={}) {
  if(path!==':memory:') mkdirSync(dirname(path),{recursive:true,mode:0o700});
  const db = new DatabaseSync(path);
  if(path!==':memory:') chmodSync(path,0o600);
  db.exec(`PRAGMA journal_mode=WAL; PRAGMA foreign_keys=ON; PRAGMA busy_timeout=5000;
    CREATE TABLE IF NOT EXISTS accounts(id TEXT PRIMARY KEY,email TEXT UNIQUE NOT NULL,nickname TEXT UNIQUE NOT NULL,password TEXT NOT NULL,profile TEXT NOT NULL,role TEXT NOT NULL,version INTEGER NOT NULL DEFAULT 1);
    CREATE TABLE IF NOT EXISTS sessions(hash TEXT PRIMARY KEY,account_id TEXT NOT NULL REFERENCES accounts(id),expires INTEGER NOT NULL);
    CREATE TABLE IF NOT EXISTS operations(id INTEGER PRIMARY KEY CHECK(id=1),data TEXT NOT NULL,version INTEGER NOT NULL);
    CREATE TABLE IF NOT EXISTS demo_workspaces(account_id TEXT PRIMARY KEY REFERENCES accounts(id) ON DELETE CASCADE,data TEXT NOT NULL,version INTEGER NOT NULL DEFAULT 1);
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
    const opsRow = account.role === 'demo'
      ? db.prepare('SELECT data,version FROM demo_workspaces WHERE account_id=?').get(account.id)
      : db.prepare('SELECT * FROM operations WHERE id=1').get();
    if (!opsRow) fail('DEMO_WORKSPACE_MISSING', 500);
    const rows=account.role==='operator'?db.prepare('SELECT id,profile,version FROM accounts').all():[account];
    const operations={sportRankings:[],workoutSessions:[],processedMatchIds:[],mergeRequests:[],mateRequests:[],...JSON.parse(opsRow.data)};
    operations.sportRankings=normalizeSportRegistrationOrder(operations.sportRankings);
    expireMergeRequests(operations, now());
    operations.posts = operations.posts.map(p => ({...p, mergeFingerprint: postFingerprint(p)}));
    if(account.role!=='operator') {
      const visibleId = id => id === account.id ? id : fingerprint(id);
      operations.mergeRequests = operations.mergeRequests.filter(r => r.requiredIds.includes(account.id)).map(r => ({...r,
        initiator: visibleId(r.initiator), requiredIds: r.requiredIds.map(visibleId), approvedIds: r.approvedIds.map(visibleId)}));
      operations.mateRequests = operations.mateRequests
        .filter(r => r.senderId === account.id || r.recipientId === account.id)
        .map(r => ({...r, senderId: visibleId(r.senderId), recipientId: visibleId(r.recipientId),
          proposedBy: r.proposedBy ? visibleId(r.proposedBy) : null}));
      operations.logs=[];
      operations.posts=operations.posts.map(p=>({...p,authorId:p.authorId&&visibleId(p.authorId),participantIds:(p.participantIds??[]).map(visibleId)}));
      operations.sportRankings=operations.sportRankings.map(e=>({...e,ownerId:e.ownerId&&e.ownerId!==account.id?fingerprint(e.ownerId):e.ownerId,memberIds:(e.memberIds??[]).map(id=>id===account.id?id:fingerprint(id))}));
      operations.workoutSessions=operations.workoutSessions.filter(q=>q.hostId===account.id||q.attendeeIds.includes(account.id)).map(q=>({...q,hostId:q.hostId===account.id?q.hostId:fingerprint(q.hostId),attendeeIds:q.attendeeIds.map(id=>id===account.id?id:fingerprint(id))}));

      operations.homeContent=operations.homeContent.filter(e=>e.published && Date.parse(e.end)>now() && (e.kind!=='news'||Date.parse(e.start)<=now()));
    }
    return {emailVerified: Boolean(account.email_verified_at),matchingProfiles:db.prepare("SELECT profile FROM accounts WHERE role='member'").all().map(r=>JSON.parse(r.profile)).filter(p=>p.onboarding==='complete'&&p.id!==account.id).map(publicProfile),profile:JSON.parse(account.profile),role:account.role,profiles:rows.map(r=>JSON.parse(r.profile)),versions:Object.fromEntries(rows.map(r=>[r.id,r.version])),operations,operationsVersion:opsRow.version};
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
    const valid=validateProfile({...p,events:preserveRecruitmentEvents(original.events, p.events ?? []),verifiedSessionIds:original.verifiedSessionIds??[],tierExperiencePoints:original.tierExperiencePoints??0});
    if(valid.id!==old.id||valid.email!==old.email||valid.isDemo!==(old.role==='demo'))fail('FORBIDDEN',403);
    const duplicate=db.prepare('SELECT id FROM accounts WHERE nickname=? AND id<>?').get(valid.nickname.trim().toLowerCase(),old.id);
    if(duplicate)fail('NICKNAME_TAKEN',409);
    if (old.role === 'demo') {
      // The database nickname remains the generated unique DEMO handle. The
      // visible persona nickname lives in profile JSON and may be shared.
      db.prepare('UPDATE accounts SET profile=?,version=version+1 WHERE id=?').run(JSON.stringify(valid),old.id);
    } else {
      db.prepare('UPDATE accounts SET profile=?,nickname=?,version=version+1 WHERE id=?').run(JSON.stringify(valid),valid.nickname.trim().toLowerCase(),old.id);
    }
  }
  function createDemoOperations(accountId, profile) {
    const nowDate = new Date(now());
    const start = new Date(nowDate.getTime());
    start.setUTCDate(start.getUTCDate() + 2);
    start.setUTCHours(10, 0, 0, 0);
    const end = new Date(start.getTime() + 90 * 60000);
    const startIso = start.toISOString(), endIso = end.toISOString();
    const place = '중앙대학교 서울캠퍼스';
    const location = {name: place, address: '서울 동작구 흑석로 84', latitude: 37.5045, longitude: 126.9572};
    const definitions = [
      {sport:'농구', key:'basketball', field:{'경기 방식':'3대3','모집 포지션':'무관'}, details:'DEMO 병합 체험 모집입니다. 초보도 환영해요.'},
      {sport:'런닝', key:'running', field:{'목표 거리':'5km','목표 페이스':'6~7분/km'}, details:'DEMO 병합 체험 러닝입니다. 편안한 페이스로 달려요.'},
      {sport:'축구', key:'soccer', field:{'경기 방식':'풋살','모집 포지션':'무관'}, details:'DEMO 병합 체험 풋살입니다. 즐겁게 참여해요.'},
    ];
    const posts = [];
    for (const d of definitions) {
      const input = {sport:d.sport,start:startIso,end:endIso,place,minPeople:2,maxPeople:4,intensity:'보통',fields:d.field,details:d.details,allowMerge:true,location};
      const base = {sport:d.sport,time:startIso,place,condition:['보통',...Object.entries(d.field).map(([k,v])=>`${k}: ${v}`)].join(' · '),people:'모집 2~4명',equipment:'운동화 · 물',isDemo:false,recruitmentInput:input,extraConditions:[]};
      posts.push({...base,id:`demo-own-${d.key}-${accountId.slice(-8)}`,title:`내 ${d.sport} DEMO 병합 체험 모집`,description:`${d.sport} 병합 기능을 체험하기 위한 내 시연 모집글입니다.`,authorId:accountId,participantIds:[]});
      posts.push({...base,id:`sample-member-demo-peer-${d.key}-${accountId.slice(-8)}`,title:`${d.sport} 함께할 예시 메이트 모집`,description:`다른 예시 회원이 등록한 ${d.sport} 시연 모집글입니다. 내 DEMO 모집과 병합을 시험할 수 있어요.`,authorId:`demo-seed-${d.key}`,participantIds:[]});
    }

    // Nine additional joinable example posts (three per sport). They are
    // deliberately non-mergeable so the three dedicated merge pairs remain
    // easy to discover in a live demo.
    const additional = [
      {sport:'농구',key:'bb-open-run',title:'보라매 저녁 오픈런',place:'보라매공원',location:{name:'보라매공원',address:'서울 동작구 여의대방로20길 33',latitude:37.4958,longitude:126.9194},fields:{'경기 방식':'5대5','모집 포지션':'무관'},details:'초보와 중급이 함께하는 편한 오픈런입니다.'},
      {sport:'농구',key:'bb-shoot',title:'캠퍼스 슈팅 연습',place:'중앙대학교 체육관',location:{name:'중앙대학교 체육관',address:'서울 동작구 흑석로 84',latitude:37.5051,longitude:126.9564},fields:{'경기 방식':'개인 연습','모집 포지션':'무관'},details:'슛 폼과 자유투를 함께 연습해요.'},
      {sport:'농구',key:'bb-beginner',title:'농구 입문자 3대3',place:'노량진 근린공원',location:{name:'노량진 근린공원',address:'서울 동작구 노량진로 10',latitude:37.5122,longitude:126.9411},fields:{'경기 방식':'3대3','모집 포지션':'무관'},details:'처음 시작하는 분도 환영합니다.'},
      {sport:'런닝',key:'run-lake',title:'올림픽공원 5km 러닝',place:'올림픽공원',location:{name:'올림픽공원',address:'서울 송파구 올림픽로 424',latitude:37.5208,longitude:127.1214},fields:{'목표 거리':'5km','목표 페이스':'6~7분/km'},details:'대화 가능한 페이스로 5km 달립니다.'},
      {sport:'런닝',key:'run-tempo',title:'한강 템포런',place:'반포한강공원',location:{name:'반포한강공원',address:'서울 서초구 신반포로 11길 40',latitude:37.5101,longitude:126.9952},fields:{'목표 거리':'7km','목표 페이스':'5~6분/km'},details:'페이스 조절 연습을 함께해요.'},
      {sport:'런닝',key:'run-beginner',title:'초보 러닝 모임',place:'보라매공원',location:{name:'보라매공원',address:'서울 동작구 여의대방로20길 33',latitude:37.4958,longitude:126.9194},fields:{'목표 거리':'3km','목표 페이스':'7~8분/km'},details:'걷기와 달리기를 섞어 천천히 진행합니다.'},
      {sport:'축구',key:'soccer-futsal',title:'주말 풋살 친선전',place:'월드컵공원 풋살장',location:{name:'월드컵공원 풋살장',address:'서울 마포구 하늘공원로 84',latitude:37.5681,longitude:126.8947},fields:{'경기 방식':'풋살','모집 포지션':'무관'},details:'실력보다 매너를 우선하는 친선 경기입니다.'},
      {sport:'축구',key:'soccer-mid',title:'중급자 풋살 게임',place:'상암 월드컵 보조경기장',location:{name:'상암 월드컵 보조경기장',address:'서울 마포구 월드컵로 240',latitude:37.5682,longitude:126.8972},fields:{'경기 방식':'풋살','모집 포지션':'미드필더'},details:'패스와 압박 전술을 연습합니다.'},
      {sport:'축구',key:'soccer-beginner',title:'축구 입문자 패스 연습',place:'노들나루공원',location:{name:'노들나루공원',address:'서울 동작구 노량진로 247',latitude:37.5127,longitude:126.9558},fields:{'경기 방식':'연습','모집 포지션':'무관'},details:'기본 패스와 볼 컨트롤을 연습합니다.'},
    ];
    for (let index=0; index<additional.length; index++) {
      const d=additional[index];
      const future=new Date(nowDate.getTime());
      future.setUTCDate(future.getUTCDate()+3+(index%3));
      future.setUTCHours(9+(index%3)*3,0,0,0);
      const finish=new Date(future.getTime()+90*60000);
      const input={sport:d.sport,start:future.toISOString(),end:finish.toISOString(),place:d.place,minPeople:2,maxPeople:6,intensity:'보통',fields:d.fields,details:d.details,allowMerge:false,location:d.location};
      const post=makeRecruitment(input,{title:d.title,body:d.details,conditions:[]},{id:`demo-seed-${d.key}`});
      if(post){post.id=`demo-sample-${d.key}-${accountId.slice(-8)}`;post.isDemo=false;posts.push(post);}
    }

    const sports = new Set(profile?.sports ?? []);
    const teamMember = sport => sports.has(sport) ? [accountId,`demo-team-member-${sport}-1`,`demo-team-member-${sport}-2`] : [`demo-team-member-${sport}-1`,`demo-team-member-${sport}-2`];
    const sportRankings = [
      ...[
        ['중앙 위너스',8,2],['블루 코트',7,3],['서울 덩커스',6,4],['레드 훕스',5,5],['캠퍼스 볼',4,6],
      ].map(([name,wins,losses],i)=>({id:`demo-basketball-team-${i}-${accountId.slice(-8)}`,sport:'basketball',name,ownerId:null,memberIds:i===0?teamMember('농구'):[`demo-basketball-member-${i}`],wins,draws:0,losses,goalsFor:0,goalsAgainst:0,isDemo:true})),
      ...[
        ['중앙 FC',5,1,1,18,5],['그린 유나이티드',4,2,1,15,7],['서울 킥스',4,0,3,12,8],['캠퍼스 FC',3,2,2,11,10],
      ].map(([name,wins,draws,losses,goalsFor,goalsAgainst],i)=>({id:`demo-soccer-team-${i}-${accountId.slice(-8)}`,sport:'soccer',name,ownerId:null,memberIds:i===0?teamMember('축구'):[`demo-soccer-member-${i}`],wins,draws,losses,goalsFor,goalsAgainst,isDemo:true})),
      ...[
        ['민트러너',1112],['런투게더',1145],['새벽러너',1188],['초록발걸음',1216],['한강러너',1260],
      ].map(([name,seconds],i)=>({id:`demo-running-five-${i}-${accountId.slice(-8)}`,sport:'running',name,ownerId:i===0&&sports.has('런닝')?accountId:`demo-running-owner-${i}`,memberIds:[],distance:'five',seconds,achievedAt:new Date(now()-i*86400000).toISOString(),isDemo:true})),
    ];
    return {
      rankings:[
        {id:'demo-rank-1',name:'민트러너',count:12,isDemo:true},
        {id:'demo-rank-2',name:'코트메이트',count:10,isDemo:true},
        {id:'demo-rank-3',name:'주말풋살',count:8,isDemo:true},
        {id:'demo-rank-4',name:'새벽러너',count:6,isDemo:true},
      ],
      sportRankings,posts,homeContent:[],logs:[],workoutSessions:[],processedMatchIds:[],mergeRequests:[],mateRequests:[],
    };
  }
  function syncRecruitmentCalendars(account, ops) {
    const rows = account.role === 'demo'
      ? [rowFor(account.id)] : db.prepare("SELECT * FROM accounts WHERE role='member'").all();
    for (const row of rows) {
      if (!row) continue;
      const profile = JSON.parse(row.profile);
      const events = recruitmentCalendar(profile, ops.posts ?? []);
      if (JSON.stringify(profile.events) === JSON.stringify(events)) continue;
      const updated = validateProfile({...profile, events});
      db.prepare('UPDATE accounts SET profile=?,version=version+1 WHERE id=?').run(JSON.stringify(updated), row.id);
    }
  }
  function persistOperations(account, ops) {
    const encoded = JSON.stringify(ops);
    if (account.role === 'demo') {
      db.prepare('UPDATE demo_workspaces SET data=?,version=version+1 WHERE account_id=?').run(encoded,account.id);
    } else {
      db.prepare('UPDATE operations SET data=?,version=version+1 WHERE id=1').run(encoded);
    }
    syncRecruitmentCalendars(account, ops);
  }
  // Backfill existing memberships once at startup, including isolated DEMO workspaces.
  transaction(()=>{
    syncRecruitmentCalendars({role:'member'}, JSON.parse(db.prepare('SELECT data FROM operations WHERE id=1').get().data));
    for (const row of db.prepare('SELECT account_id,data FROM demo_workspaces').all()) {
      syncRecruitmentCalendars({role:'demo',id:row.account_id}, JSON.parse(row.data));
    }
  });

  return {
    get emailVerificationConfigured(){return emailVerification.configured;},
    get adminConfigured(){return Boolean(rowFor('__operator__'));},
    close:()=>db.close(),
    authorize,
    async handle(action,data,token,reset) {
      if(!obj(data))fail();
      if(action==='demo-start') {
        limit();
        const incoming = obj(data.profile) ? data.profile : {};
        const suffix = randomBytes(10).toString('hex');
        const id = `demo-${suffix}`;
        const email = `${id}@demo.invalid`;
        const accountNickname = `DEMO-${suffix.slice(0,8)}`;
        const nickname = str(incoming.nickname,2,16) ? incoming.nickname.trim() : 'DEMO 체험자';
        const profile = validateProfile({
          ...incoming, id, email, nickname, isDemo:true, onboarding:'complete',
          verifiedSessionIds:[], tierExperiencePoints:incoming.tierExperiencePoints??0,
          events:Array.isArray(incoming.events)?incoming.events.filter(e=>!isRecruitmentEvent(e)):[],
        });
        return transaction(()=>{
          db.prepare('INSERT INTO accounts(id,email,nickname,password,profile,role) VALUES(?,?,?,?,?,?)')
            .run(id,email,accountNickname,JSON.stringify({salt:'',hash:''}),JSON.stringify(profile),'demo');
          const operations = createDemoOperations(id,profile);
          db.prepare('INSERT INTO demo_workspaces(account_id,data,version) VALUES(?,?,1)')
            .run(id,JSON.stringify(operations));
          syncRecruitmentCalendars(rowFor(id), operations);
          return issue(rowFor(id),true);
        });
      }
      if(action==='signup-check') {
        limit(); const email=emailOf(data.email);
        if(email===operatorEmail||email.endsWith('@demo.invalid'))fail('RESERVED_EMAIL');
        if(!str(data.nickname,2,16))fail();
        if(db.prepare('SELECT id FROM accounts WHERE email=?').get(email))fail('ACCOUNT_EXISTS',409);
        if(db.prepare('SELECT id FROM accounts WHERE nickname=?').get(data.nickname.trim().toLowerCase()))fail('NICKNAME_TAKEN',409);
        return {available:true}; // Advisory only; signup rechecks within its transaction.
      }
      if(action==='email-request') {
        limit(); const email=emailOf(data.email);
        if(email===operatorEmail||email.endsWith('@demo.invalid'))fail('RESERVED_EMAIL');
        if(data.purpose==='signup' && db.prepare('SELECT id FROM accounts WHERE email=?').get(email))fail('ACCOUNT_EXISTS',409);
        return emailVerification.request({email});
      }
      if(action==='signup') {
        limit(); const email=emailOf(data.email);
        if(email===operatorEmail||email.endsWith('@demo.invalid'))fail('RESERVED_EMAIL');
        if(!passwordOk(data.password)||data.agreed!==true||!str(data.nickname,2,16))fail();
        const p=data.profile ? validateProfile({...data.profile,events:Array.isArray(data.profile.events)?data.profile.events.filter(e=>!isRecruitmentEvent(e)):[],id:email,email,isDemo:false,verifiedSessionIds:[],tierExperiencePoints:0}) : emptyProfile(email,email,data.nickname.trim());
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
      if(['publish','qr-issue','qr-confirm','qr-demo-confirm','delete-own-post','participate','merge-request','merge-respond','mate-request','mate-respond'].includes(action)) {
        if(!['member','demo'].includes(account.role))fail('FORBIDDEN',403);
        return transaction(()=>{
          const latest=rowFor(account.id),profile=JSON.parse(latest.profile);
          const row = account.role==='demo'
            ? db.prepare('SELECT data,version FROM demo_workspaces WHERE account_id=?').get(account.id)
            : db.prepare('SELECT * FROM operations WHERE id=1').get();
          if(!row)fail('DEMO_WORKSPACE_MISSING',500);
          const ops={sportRankings:[],workoutSessions:[],processedMatchIds:[],mergeRequests:[],mateRequests:[],...JSON.parse(row.data)};
          if(['delete-own-post','participate','merge-request','merge-respond'].includes(action)) {
            applyGroupAction(ops, action, data, account, now(), fail);
          } else if(action==='mate-request') {
            const sport=data.sport, message=data.message;
            if(!['농구','런닝','축구'].includes(sport)||!str(message,1,300)||!str(data.recipientId,1,64))fail();
            const senderProfile=JSON.parse(latest.profile);
            let recipientId,recipientNickname;
            if(account.role==='demo') {
              const demoTarget=demoMateProfiles.get(data.recipientId);
              if(!demoTarget||demoTarget.nickname===senderProfile.nickname||!demoTarget.sports.includes(sport)||
                senderProfile.onboarding!=='complete'||!senderProfile.sports.includes(sport)) {
                fail('MATE_RECIPIENT',404);
              }
              recipientId=data.recipientId;
              recipientNickname=demoTarget.nickname;
            } else {
              const target=db.prepare("SELECT id,profile FROM accounts WHERE role='member'").all()
                .find(row=>fingerprint(row.id)===data.recipientId);
              if(!target||target.id===account.id)fail('MATE_RECIPIENT',404);
              const recipientProfile=JSON.parse(target.profile);
              if(senderProfile.onboarding!=='complete'||recipientProfile.onboarding!=='complete'||
                !senderProfile.sports.includes(sport)||!recipientProfile.sports.includes(sport))fail('MATE_RECIPIENT',404);
              recipientId=target.id;
              recipientNickname=recipientProfile.nickname;
            }
            const duplicate=ops.mateRequests.some(r=>r.sport===sport&&
              [r.senderId,r.recipientId].includes(account.id)&&
              [r.senderId,r.recipientId].includes(recipientId)&&
              ['pending','accepted','schedule_proposed'].includes(r.status));
            if(duplicate)fail('MATE_DUPLICATE',409);
            const timestamp=new Date(now()).toISOString();
            const request={id:`mate-${randomBytes(12).toString('hex')}`,senderId:account.id,recipientId,
              senderNickname:senderProfile.nickname,recipientNickname,sport,
              message:message.trim(),status:'pending',createdAt:timestamp,updatedAt:timestamp,
              scheduledAt:null,place:'',minutes:60,proposedBy:null};
            if(ops.mateRequests.length>=5000)fail('LIMIT_REACHED',409);
            ops.mateRequests=[request,...ops.mateRequests];
          } else if(action==='mate-respond') {
            const demoActions=['demo-accept','demo-reject','demo-confirm'];
            if(!str(data.requestId,1,100)||!['accept','reject','propose','confirm',...demoActions].includes(data.action))fail();
            if(account.role!=='member'&&account.role!=='demo')fail('FORBIDDEN',403);
            if(account.role==='member'&&demoActions.includes(data.action))fail('FORBIDDEN',403);
            const index=ops.mateRequests.findIndex(r=>r.id===data.requestId);
            const request=ops.mateRequests[index];
            if(!request||(request.senderId!==account.id&&request.recipientId!==account.id))fail('FORBIDDEN',403);
            const timestamp=new Date(now()).toISOString();
            let next={...request,updatedAt:timestamp};
            if(data.action==='demo-accept'||data.action==='demo-reject') {
              if(account.role!=='demo'||request.senderId!==account.id||
                !demoMateProfiles.has(request.recipientId)||request.status!=='pending')fail('MATE_STALE',409);
              next.status=data.action==='demo-accept'?'accepted':'rejected';
            } else if(data.action==='demo-confirm') {
              if(account.role!=='demo'||request.senderId!==account.id||
                !demoMateProfiles.has(request.recipientId)||request.status!=='schedule_proposed'||
                request.proposedBy!==account.id||!request.scheduledAt||Date.parse(request.scheduledAt)<=now()) {
                fail('MATE_STALE',409);
              }
              next.status='confirmed';
              const event={id:`mate-${request.id}`,title:`${request.sport} 메이트 운동`,sport:request.sport,
                start:new Date(Date.parse(request.scheduledAt)).toISOString(),minutes:request.minutes,
                place:request.place,notes:`${request.senderNickname} · ${request.recipientNickname} DEMO 시연 합의 일정`,completed:false};
              const updated=validateProfile({...profile,events:[...profile.events.filter(e=>e.id!==event.id),event]});
              db.prepare('UPDATE accounts SET profile=?,version=version+1 WHERE id=?').run(JSON.stringify(updated),account.id);
            } else if(data.action==='accept'||data.action==='reject') {
              if(account.role!=='member'||request.recipientId!==account.id||request.status!=='pending')fail('MATE_STALE',409);
              next.status=data.action==='accept'?'accepted':'rejected';
            } else if(data.action==='propose') {
              if(account.role==='demo'&&(request.senderId!==account.id||!demoMateProfiles.has(request.recipientId)))fail('FORBIDDEN',403);
              const at=Date.parse(data.scheduledAt),place=data.place,minutes=data.minutes;
              if(!['accepted','schedule_proposed'].includes(request.status)||!Number.isFinite(at)||
                at<now()+5*60000||at>now()+365*86400000||!str(place,1,120)||
                !int(minutes,10,720))fail('MATE_SCHEDULE_INVALID');
              next={...next,status:'schedule_proposed',scheduledAt:new Date(at).toISOString(),
                place:place.trim(),minutes,proposedBy:account.id};
            } else {
              if(account.role!=='member')fail('FORBIDDEN',403);
              if(request.status!=='schedule_proposed'||!request.proposedBy||
                request.proposedBy===account.id||!request.scheduledAt||
                Date.parse(request.scheduledAt)<=now())fail('MATE_STALE',409);
              next.status='confirmed';
              for(const memberId of [request.senderId,request.recipientId]) {
                const memberRow=rowFor(memberId);
                if(!memberRow||memberRow.role!=='member')fail('MATE_STALE',409);
                const memberProfile=JSON.parse(memberRow.profile);
                const event={id:`mate-${request.id}`,title:`${request.sport} 메이트 운동`,sport:request.sport,
                  start:new Date(Date.parse(request.scheduledAt)).toISOString(),minutes:request.minutes,
                  place:request.place,notes:`${request.senderNickname} · ${request.recipientNickname} 상호 합의 일정`,completed:false};
                const updated=validateProfile({...memberProfile,events:[...memberProfile.events.filter(e=>e.id!==event.id),event]});
                db.prepare('UPDATE accounts SET profile=?,version=version+1 WHERE id=?').run(JSON.stringify(updated),memberId);
              }
            }
            ops.mateRequests=ops.mateRequests.map((r,i)=>i===index?next:r);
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
              // Issuing a QR only creates a session. It is not proof of attendance
              // and must never grant XP or add a completed calendar event.
              q={id:q.id,sport:q.sport,teamName:q.teamName,opponentName:q.opponentName,place:q.place,matchAt:q.matchAt,issuedAt:new Date(now()).toISOString(),teamScore:q.teamScore??null,opponentScore:q.opponentScore??null,distance:q.distance??null,seconds:q.seconds??null,hostId:account.id,attendeeIds:[],hostRewarded:false};
              if(ops.workoutSessions.length>=10000)fail('LIMIT_REACHED');
              ops.workoutSessions=[q,...ops.workoutSessions];
            } else if(action==='qr-demo-confirm') {
              // A DEMO owner may simulate one virtual attendee for presentation.
              // This is only allowed in that visitor's isolated workspace and is
              // visibly labeled as a simulation in the client UI.
              if(account.role!=='demo')fail('FORBIDDEN',403);
              const original=ops.workoutSessions.find(e=>e.id===q.id);
              if(!original||original.hostId!==account.id||!qrValid(original,now())
                || original.attendeeIds.length!==0 || original.hostRewarded===true)fail('INVALID_QR');
              if(verified.includes(q.id))fail('QR_ALREADY_CONFIRMED',409);
              q={...original,attendeeIds:[`demo-guest-${account.id}-${q.id}`],hostRewarded:true};
              ops.workoutSessions=ops.workoutSessions.map(e=>e.id===q.id?q:e);
              const event={...qrEvent(q),id:`qr-demo-host-event-${q.id}`,
                title:`DEMO 운동 인증 · ${q.sport}`,
                notes:'시연용 가상 참가자 인증입니다. 실제 출석 증명은 아닙니다.'};
              const updated=validateProfile({...profile,
                events:[...profile.events.filter(e=>e.id!==event.id),event],
                verifiedSessionIds:[...verified,q.id],
                tierExperiencePoints:(profile.tierExperiencePoints??0)+qrXp(q)});
              db.prepare('UPDATE accounts SET profile=?,version=version+1 WHERE id=?').run(JSON.stringify(updated),account.id);
            } else {
              if(account.role==='demo')fail('INVALID_QR');
              const original=ops.workoutSessions.find(e=>e.id===q.id);
              if(!original||!qrValid(original,now())||original.hostId===account.id||q.hostId!==fingerprint(original.hostId))fail('INVALID_QR');
              for(const k of ['sport','teamName','opponentName','place','teamScore','opponentScore','distance','seconds'])if((q[k]??null)!==(original[k]??null))fail('INVALID_QR');
              for(const k of ['issuedAt','matchAt'])if(Date.parse(q[k])!==Date.parse(original[k]))fail('INVALID_QR');
              if(original.attendeeIds.includes(account.id))fail('QR_ALREADY_CONFIRMED',409);
              q={...original,attendeeIds:[...original.attendeeIds,account.id]};
              ops.workoutSessions=ops.workoutSessions.map(e=>e.id===q.id?q:e);

              // Only a successful attendee scan awards XP. The attendee is
              // rewarded once; the host is rewarded once after the first scan.
              const event=qrEvent(q);
              const updated=validateProfile({...profile,events:[...profile.events.filter(e=>e.id!==event.id),event],verifiedSessionIds:[...verified,q.id],tierExperiencePoints:(profile.tierExperiencePoints??0)+qrXp(q)});
              db.prepare('UPDATE accounts SET profile=?,version=version+1 WHERE id=?').run(JSON.stringify(updated),account.id);
              if(!original.hostRewarded) {
                const hostRow=rowFor(original.hostId);
                if(hostRow) {
                  const hostProfile=JSON.parse(hostRow.profile);
                  const hostVerified=hostProfile.verifiedSessionIds??[];
                  if(!hostVerified.includes(q.id)) {
                    const hostEvent={...qrEvent(q),id:`qr-host-event-${q.id}`,title:`주최 운동 인증 · ${q.sport}`,notes:'참가자가 QR 인증을 완료해 주최자 경험치가 지급됐습니다.'};
                    const hostUpdated=validateProfile({...hostProfile,events:[...hostProfile.events.filter(e=>e.id!==hostEvent.id),hostEvent],verifiedSessionIds:[...hostVerified,q.id],tierExperiencePoints:(hostProfile.tierExperiencePoints??0)+qrXp(q)});
                    db.prepare('UPDATE accounts SET profile=?,version=version+1 WHERE id=?').run(JSON.stringify(hostUpdated),hostRow.id);
                    q={...q,hostRewarded:true};
                    ops.workoutSessions=ops.workoutSessions.map(e=>e.id===q.id?q:e);
                  }
                }
              }
            }
          }
          ops.logs=[{action,target:account.id,at:new Date(now()).toISOString()},...ops.logs].slice(0,100);
          persistOperations(account,ops);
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
            if(isRecruitmentEvent(data.item)||p.events.some(e=>e.id===data.item.id&&isRecruitmentEvent(e)))fail('LINKED_EVENT_READ_ONLY',409);
            p.events=[...p.events.filter(e=>e.id!==data.item.id),data.item];
          } else {if(!str(data.id,1,150))fail();if(p.events.some(e=>e.id===data.id&&isRecruitmentEvent(e)))fail('LINKED_EVENT_READ_ONLY',409);p.events=p.events.filter(e=>e.id!==data.id);}
          saveProfile(old,p);
        } else {
          if(account.role!=='operator')fail('FORBIDDEN',403);
          const old=db.prepare('SELECT * FROM operations WHERE id=1').get();
          if(data.version!==old.version)fail('CONFLICT',409);
          const ops={sportRankings:[],workoutSessions:[],processedMatchIds:[],mergeRequests:[],...JSON.parse(old.data)};
          ops.sportRankings=normalizeSportRegistrationOrder(ops.sportRankings);
          if(data.kind==='import-operations') {
            if(['rankings','posts','homeContent','sportRankings'].some(k=>ops[k].length))fail('IMPORT_NOT_EMPTY',409);
            if(!obj(data.operations))fail();
            for(const k of ['rankings','posts','homeContent','sportRankings']) {
              const items=data.operations[k]??[];
              if(!Array.isArray(items)||items.length>1000)fail();
              ops[k]=items.map(e=>validateItem(k,e));
              if(new Set(items.map(e=>e.id)).size!==items.length)fail();
            }
            ops.sportRankings=normalizeSportRegistrationOrder(ops.sportRankings);
            ops.logs=[{action:'기존 운영 데이터 가져오기',target:account.id,at:new Date(now()).toISOString()}];
            persistOperations(account,ops);
            return snapshot(rowFor(account.id));
          }
          if(!['rankings','posts','homeContent','sportRankings'].includes(data.kind))fail();
          if(data.remove===true) {
            if(!identifier(data.id))fail(); ops[data.kind]=ops[data.kind].filter(e=>e.id!==data.id);
          } else {
            let input=data.item;
            if(data.kind==='sportRankings'&&obj(input)) {
              const existing=ops.sportRankings.find(e=>e.id===input.id);
              const next=ops.sportRankings.reduce((max,e)=>Math.max(max,e.registrationOrder),0)+1;
              input={...input,registrationOrder:existing?.registrationOrder??next};
            }
            const item=validateItem(data.kind,input);
            if(data.kind==='posts'&&(item.authorId||ops.posts.find(e=>e.id===item.id)?.authorId))fail('FORBIDDEN',403);
            if(data.kind==='sportRankings'&&[...(item.memberIds??[]),...(item.ownerId?[item.ownerId]:[])].some(id=>!rowFor(id)||id==='__operator__'))fail();
            ops[data.kind]=[...ops[data.kind].filter(e=>e.id!==item.id),item];
            if(ops[data.kind].length>1000)fail('LIMIT_REACHED');
          }
          ops.logs=[{action:`${data.kind} ${data.remove?'삭제':'저장'}`,target:data.id||data.item.id,at:new Date(now()).toISOString()},...ops.logs].slice(0,100);
          persistOperations(account,ops);
        }
        return snapshot(rowFor(account.id));
      });
    },
  };
}
