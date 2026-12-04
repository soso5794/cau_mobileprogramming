import {randomBytes,createHash} from 'node:crypto';
export const fingerprint=id=>createHash('sha256').update(id).digest('hex');
const text=(v,n=1000,min=0)=>typeof v==='string'&&v.trim().length>=min&&v.length<=n;
const integer=(v,min,max)=>Number.isInteger(v)&&v>=min&&v<=max;
const date=v=>text(v,40,10)&&Number.isFinite(Date.parse(v));
export function normalizeSportRegistrationOrder(entries) {
  let next=entries.reduce((max,e)=>Math.max(max,e.registrationOrder??0),0);
  const used=new Set();
  return entries.map(e=>{
    if(e.registrationOrder!=null&&!used.has(e.registrationOrder)) {
      used.add(e.registrationOrder);return e;
    }
    return {...e,registrationOrder:++next};
  });
}
export function sportRankingValid(e,now=Date.now()) {
  if(e?.registrationOrder!=null&&(!Number.isSafeInteger(e.registrationOrder)||e.registrationOrder<1))return false;
  if(!e||!['basketball','soccer','running'].includes(e.sport)||!text(e.name,30,2)||!Array.isArray(e.memberIds)||e.memberIds.length>100||!e.memberIds.every(x=>text(x,254,1))||new Set(e.memberIds).size!==e.memberIds.length||e.ownerId!=null&&!text(e.ownerId,254,1))return false;
  if(e.sport==='running')return ['five','ten','half','full'].includes(e.distance)&&integer(e.seconds,1,86399)&&date(e.achievedAt)&&Date.parse(e.achievedAt)>=Date.UTC(2000,0,1)&&Date.parse(e.achievedAt)<now+86400000;
  return ['wins','draws','losses','goalsFor','goalsAgainst'].every(k=>integer(e[k],0,9999))&&(e.sport!=='basketball'||e.draws===0);
}
export function recruitmentValid(i,now=Date.now()) {
  if(!i||!['농구','런닝','축구','요트','등산','카약','자전거'].includes(i.sport)||!text(i.place,120,1)||!date(i.start)||!date(i.end)||!/[zZ]|[+-]\d\d:\d\d$/.test(i.start)||Date.parse(i.start)<=now||Date.parse(i.end)<=Date.parse(i.start)||Date.parse(i.end)-Date.parse(i.start)>86400000)return false;
  if(!integer(i.minPeople,1,100)||!integer(i.maxPeople,i.minPeople,100)||!['가볍게','보통','강하게'].includes(i.intensity)||!text(i.details)||typeof i.allowMerge!=='boolean'||!i.fields||Array.isArray(i.fields)||Object.entries(i.fields).length>8||!Object.entries(i.fields).every(([k,v])=>text(k,40,1)&&text(v,120,1)))return false;
  const l=i.location;
  return l==null || text(l.name,120,1)&&l.name===i.place.trim()&&text(l.address??'',300)&&Number.isFinite(l.latitude)&&Math.abs(l.latitude)<=85.05112878&&Number.isFinite(l.longitude)&&Math.abs(l.longitude)<=180;
}
export function makeRecruitment(input,draft,account) {
  if(!text(draft?.title,60,1)||!text(draft?.body,1000,1)||!Array.isArray(draft.conditions)||draft.conditions.length>12||!draft.conditions.every(x=>text(x,120,1)))return null;
  return {id:'member-'+randomBytes(12).toString('hex'),sport:input.sport,title:draft.title.trim(),description:draft.body.trim(),time:input.start,place:input.place.trim(),condition:[input.intensity,...Object.entries(input.fields).map(([k,v])=>`${k}: ${v}`)].join(' · '),people:`모집 ${input.minPeople}~${input.maxPeople}명`,equipment:'추가 조건 및 본문 참고',isDemo:false,authorId:account.id,recruitmentInput:input,extraConditions:draft.conditions};
}
export function qrValid(q,now=Date.now()) {
  if(!q||!text(q.id,80,1)||!['농구','축구','런닝'].includes(q.sport)||!text(q.teamName,30,2)||!text(q.opponentName,30,2)||q.teamName.trim().toLowerCase()===q.opponentName.trim().toLowerCase()||!text(q.place,100,1)||!date(q.matchAt)||!date(q.issuedAt))return false;
  if(Date.parse(q.matchAt)>now+300000||Date.parse(q.matchAt)<now-7*86400000||Date.parse(q.issuedAt)>now+300000||Date.parse(q.issuedAt)<now-48*3600000)return false;
  return q.sport==='런닝'?['five','ten','half','full'].includes(q.distance)&&integer(q.seconds,1,86399):integer(q.teamScore,0,999)&&integer(q.opponentScore,0,999)&&(q.sport!=='농구'||q.teamScore!==q.opponentScore);
}
export function qrXp(q) {return 20+(q.sport==='런닝'?{five:4,ten:7,half:10,full:13}[q.distance]:q.teamScore>q.opponentScore?5:q.teamScore===q.opponentScore?3:0);}
export function qrEvent(q) {return {id:'qr-event-'+q.id,title:q.sport==='런닝'?'QR 러닝 인증':`${q.teamName} vs ${q.opponentName}`.slice(0,60),sport:q.sport,start:q.matchAt,minutes:q.sport==='런닝'?Math.min(720,Math.max(10,Math.ceil(q.seconds/60))):60,place:q.place,notes:'참가자가 입력한 운동 결과 · QR 참가 확인',completed:true};}
export function publicProfile(p) {
  const pick=(o,keys)=>Object.fromEntries(keys.filter(k=>o?.[k]!=null).map(k=>[k,o[k]]));
  return {id:fingerprint(p.id),email:'',nickname:p.nickname,isDemo:false,onboarding:'complete',sports:p.sports,favorites:[],common:pick(p.common,['region','times','purposes','bio']),answers:Object.fromEntries(Object.entries(p.answers).map(([s,a])=>[s,pick(a,['skill','pace','distance','positions','frequency','duration','activityType','playerBackground'])])),tierExperiencePoints:p.tierExperiencePoints??0};
}
