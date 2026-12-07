import test from 'node:test';
import assert from 'node:assert/strict';
import {createAiServer, validateRecruitment, extractRecruitment} from './index.mjs';
const input={sport:'런닝',start:'2026-12-20T19:00:00.000',end:'2026-12-20T20:00:00.000',place:'중앙공원',minPeople:2,maxPeople:6,intensity:'보통',fields:{'목표 거리':'5km'},details:'러닝화 필수',allowMerge:true};
const draft={title:'5km 러닝 모집',body:'중앙공원에서 함께 달려요.',conditions:['러닝화 필수']};
const completion={choices:[{message:{role:'assistant',content:JSON.stringify(draft)},finish_reason:'stop'}]};
async function fixture(t,opts={}){
 const server=createAiServer(opts); await new Promise(r=>server.listen(0,'127.0.0.1',r)); t.after(()=>new Promise(r=>server.close(r)));
 const url=`http://127.0.0.1:${server.address().port}/api/recruitment/generate`;
 return {url,post:(data=input)=>fetch(url,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(data)})};
}
test('recruitment uses OpenRouter structured JSON output and a separate configured model',async t=>{
 let captured; const {post}=await fixture(t,{apiKey:'test',recruitmentModel:'deepseek/deepseek-v4.1-flash',openRouterBaseUrl:'https://openrouter.example/api/v1',fetchImpl:async(url,opts)=>{captured={url,...opts};return new Response(JSON.stringify(completion));}});
 const r=await post(); assert.equal(r.status,200); assert.deepEqual(await r.json(),{...draft,model:'deepseek/deepseek-v4.1-flash'});
 assert.equal(captured.url,'https://openrouter.example/api/v1/chat/completions');
 const b=JSON.parse(captured.body); assert.equal(b.model,'deepseek/deepseek-v4.1-flash'); assert.equal(b.messages[0].role,'system');
 assert.deepEqual(JSON.parse(b.messages[1].content),input);
 assert.equal(b.response_format.type,'json_schema'); assert.equal(b.response_format.json_schema.strict,true);
 assert.deepEqual(b.response_format.json_schema.schema.required,['title','body','conditions']);
});
test('missing OpenRouter key is explicit; no fake AI output',async t=>{const {post}=await fixture(t,{apiKey:'',fetchImpl:()=>assert.fail()});assert.equal((await post()).status,503);});

test('English recruitment keeps canonical conditions and changes the output language', async t => {
 let captured;
 const {post}=await fixture(t,{apiKey:'test',fetchImpl:async(_,opts)=>{
  captured=JSON.parse(opts.body);return new Response(JSON.stringify(completion));
 }});
 assert.equal((await post({...input,language:'en'})).status,200);
 assert.match(captured.messages[0].content,/final response entirely in English/);
 assert.deepEqual(JSON.parse(captured.messages[1].content),input);
});
test('invalid recruitment input is rejected before provider',async t=>{const {post}=await fixture(t,{apiKey:'test',fetchImpl:()=>assert.fail()});for(const change of [{minPeople:7},{end:input.start},{place:''},{allowMerge:'true'},{fields:[]},{start:'2026-02-30T19:00:00.000'}])assert.equal((await post({...input,...change})).status,400);});
test('malformed provider draft rejected',async t=>{const {post}=await fixture(t,{apiKey:'test',fetchImpl:async()=>new Response(JSON.stringify({choices:[{message:{content:'not json'}}]}))});assert.equal((await post()).status,502);});
test('recruitment supports browser preflight',async t=>{const {url}=await fixture(t);const r=await fetch(url,{method:'OPTIONS',headers:{Origin:'http://localhost:1234'}});assert.equal(r.status,204);assert.equal(r.headers.get('access-control-allow-origin'),'http://localhost:1234');});
test('unknown fields discarded; conditions validated',()=>{assert.equal(validateRecruitment({...input,tier:'gold'}).tier,undefined);assert.deepEqual(extractRecruitment(completion),draft);assert.throws(()=>extractRecruitment({choices:[]}));});
