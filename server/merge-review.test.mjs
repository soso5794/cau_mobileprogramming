import test from 'node:test';
import assert from 'node:assert/strict';
import {createAiServer} from './index.mjs';
import {validateMergeReview,parseMergeReview,directMergeReview} from './merge-review.mjs';
const reply={verdict:'conflict',summary:'휴식 여부가 달라요.',conflicts:['중간 휴식'],proposals:['양쪽이 수락한다면 2분 휴식']};
const completion={choices:[{message:{role:'assistant',content:JSON.stringify(reply)},finish_reason:'stop'}]};
async function fixture(t, opts={}) {
  const server=createAiServer(opts);
  await new Promise(resolve => server.listen(0,'127.0.0.1',resolve));
  t.after(()=>new Promise(resolve => server.close(resolve)));
  const url=`http://127.0.0.1:${server.address().port}/api/group-merge/review`;
  return {url,post:data=>fetch(url,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(data)})};
}
test('zero or one nonempty extra needs no key or provider call',async t=>{
  const {post}=await fixture(t,{apiKey:'',fetchImpl:()=>assert.fail('unnecessary LLM call')});
  for(const extras of [['',''],['','운동화 필수','']]){
    const r=await post({extras});assert.equal(r.status,200);const v=await r.json();assert.equal(v.usedAi,false);assert.equal(v.proposals.length,extras.filter(Boolean).length);
  }
});
test('two or three extras use OpenRouter structured output',async t=>{
  let calls=0;
  const {post}=await fixture(t,{apiKey:'fake',mergeModel:'deepseek/deepseek-v4.1-flash',fetchImpl:async (url,opts)=>{
    calls++; const b=JSON.parse(opts.body);assert.equal(b.model,'deepseek/deepseek-v4.1-flash');
    assert.equal(b.response_format.type,'json_schema'); assert.equal(b.response_format.json_schema.strict,true);
    assert.deepEqual(JSON.parse(b.messages[1].content),{extras:['휴식 없음','휴식 필요','물 지참'],proposal:''});
    return new Response(JSON.stringify(completion));
  }});
  const r=await post({extras:['휴식 없음','휴식 필요','물 지참'],memberIds:['private']});assert.equal(r.status,200);assert.equal(calls,1);assert.deepEqual(await r.json(),{...reply,usedAi:true,model:'deepseek/deepseek-v4.1-flash'});
});
test('a counterproposal needs a review even with one original extra',()=>{
  const p=validateMergeReview({extras:['','축구화 필수'],proposal:'운동화도 가능'});assert.equal(directMergeReview(p),null);
});

test('English merge reviews retain original requirements and request English output', async t => {
  let captured;
  const {post}=await fixture(t,{apiKey:'fake',fetchImpl:async(_,opts)=>{
    captured=JSON.parse(opts.body);return new Response(JSON.stringify(completion));
  }});
  const extras=['휴식 없음','휴식 필요'];
  assert.equal((await post({extras,language:'en'})).status,200);
  assert.match(captured.messages[0].content,/final response entirely in English/);
  assert.deepEqual(JSON.parse(captured.messages[1].content),{extras,proposal:''});
});
test('invalid request rejected before upstream; missing key explicit',async t=>{
  const {post}=await fixture(t,{apiKey:'',fetchImpl:()=>assert.fail()});
  assert.equal((await post({extras:['one']})).status,400);
  assert.equal((await post({extras:['x'.repeat(1001),'a']})).status,400);
  assert.equal((await post({extras:['a','b']})).status,503);
});
test('invalid output is rejected',()=>{
  assert.equal(parseMergeReview('not json'),null);assert.equal(parseMergeReview(JSON.stringify({...reply,proposals:['x'.repeat(1001)]})),null);
  assert.deepEqual(parseMergeReview(JSON.stringify(reply)),reply);
});
test('CORS preflight for local web client',async t=>{
  const {url}=await fixture(t);const r=await fetch(url,{method:'OPTIONS',headers:{Origin:'http://localhost:5555'}});assert.equal(r.status,204);
});
test('provider error does not produce fake result',async t=>{
  const {post}=await fixture(t,{apiKey:'fake',fetchImpl:async()=>new Response('private',{status:500})});
  const r=await post({extras:['a','b']});assert.equal(r.status,502);assert.equal(await r.text(),'{"error":"OPENROUTER_PROVIDER_ERROR"}');
});
