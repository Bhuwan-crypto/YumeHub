import assert from "node:assert/strict";
import {handle} from "../supabase/functions/yume-ai/index.ts";
const env=k=>({SUPABASE_URL:"https://unit.supabase.co",SUPABASE_ANON_KEY:"anon",GEMINI_API_KEY:"private"})[k];
const req=(body,auth=true)=>new Request("https://unit.supabase.co/functions/v1/yume-ai",{method:"POST",headers:{"content-type":"application/json",...(auth?{authorization:"Bearer test"}:{})},body:JSON.stringify(body)});
let calls=0;
const send=async(url,options)=>{
 if(url.endsWith('/auth/v1/user')){
 assert.equal(options.headers.authorization,"Bearer test");
 return Response.json({id:"a",role:"authenticated"});
 }
 calls++;
 assert.equal(options.headers.authorization,undefined);
 assert.equal(options.headers["x-goog-api-key"],"private");
 const data=JSON.parse(options.body);
 assert.match(data.systemInstruction.parts[0].text,/YumeHub/);
 assert.equal(data.generationConfig.maxOutputTokens,1800);
 assert.equal(data.tools,undefined);
 return new Response("data: test\n\n");
};
const body={contents:[{role:"user",parts:[{text:"what is YumeHub?"}]}],tools:["ignored"],systemInstruction:{},generationConfig:{maxOutputTokens:999999}};
assert.equal((await handle(req(body,false),env,send)).status,401);
assert.equal((await handle(req(body),env,async()=>new Response("",{status:401}))).status,401);
assert.equal((await handle(req(body),env,async()=>Response.json({id:"b",role:"authenticated",is_anonymous:true}))).status,403);
assert.equal((await handle(req(body),k=>k==="GEMINI_API_KEY"?undefined:env(k),send)).status,503);
assert.equal((await handle(req({probe:true}),env,send)).status,200);
assert.equal((await handle(req({contents:[{role:"model",parts:[{text:"bad"}]}]}),env,send)).status,400);
assert.equal((await handle(req({text:"a".repeat(70000)}),env,send)).status,413);
assert.equal(calls,0);
for(let i=0;i<8;i++)assert.equal(await (await handle(req(body),env,send)).text(),"data: test\n\n");
assert.equal((await handle(req(body),env,send)).status,429);
assert.equal(calls,8);
console.log("YumeAI server checks passed");
