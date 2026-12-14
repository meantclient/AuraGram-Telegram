import test from "node:test"
import assert from "node:assert/strict"
import {createHmac,randomUUID} from "node:crypto"
import {createRequire} from "node:module"
import {readFileSync} from "node:fs"
import {handle} from "./functions/auragram/handler.mjs"
const {PGlite} = createRequire(import.meta.url)("@electric-sql/pglite")
const bot = "test-only"
function proof(id, username, age=0) {
    const fields = new URLSearchParams({auth_date:String(Math.floor(Date.now()/1000)-age), query_id:randomUUID(), signature:"test", user:JSON.stringify({id,username})})
    const key = createHmac("sha256","WebAppData").update(bot).digest()
    const lines = Array.from(fields, ([k,v])=> k+"="+v).join("\n")
    fields.set("hash",createHmac("sha256",key).update(lines).digest("hex"))
    return {init_data:fields.toString(),expected_user_id:id}
}
test("Telegram login, private RPC, profile and grant lifecycle", async t => {
    const db = new PGlite()
    t.after(()=>db.close())
    await db.exec("create role anon;create role authenticated;create role service_role;")
    const sql = readFileSync(new URL("./auragram.sql",import.meta.url),"utf8")
    await db.exec(sql)
    await db.exec(sql)
    const rpc = async (action,data,session) => (await db.query("select public.auragram_api($1,$2,$3) as result",[action,JSON.stringify(data),session])).rows[0].result
    await db.exec("set role anon")
    await assert.rejects(rpc("health",{},""),/permission denied/)
    await db.exec("reset role;set role service_role")
    const run = async (path, token, body, expected=200) => {
        const req = new Request("https://example.test/auragram/v1/"+path,{method:body?"POST":"GET",headers:{authorization:"Bearer "+token},body:body ? JSON.stringify(body) : undefined})
        const res = await handle(req,bot,rpc)
        assert.equal(res.status,expected,path)
        return res.json()
    }
    const login = (data,status)=>run("auth/telegram",null,data,status)
    const menu = await handle(new Request("https://example.test/auragram"),bot,rpc)
    assert.match(await menu.text(),/Синхронизация/)
    const sample = proof(11,"yuanqisup")
    await login({...sample,expected_user_id:12},401)
    await login({...sample,init_data:sample.init_data.replace("yuanqisup","other")},401)
    await login(proof(11,"yuanqisup",360),401)
    const admin = await login(sample)
    assert.equal(admin.is_creator,true)
    await login(sample,401)
    const owner = (await login(proof(12,"ordinary"))).token
    const visitor = await login(proof(13,"yuanqisup"))
    assert.equal(visitor.is_creator,false)
    const grant={recipient_id:12,display_number:321,template_slug:"PlushPepe-234",request_key:randomUUID()}
    await run("creator/grants",owner,grant,403)
    const gift = await run("creator/grants",admin.token,grant)
    assert.equal(gift.id,1)
    const history = "creator/grants"
    await run(history,owner,null,403)
    const second = await login(proof(14,"aurasnowy"))
    assert.deepEqual((await run(history,second.token)).items,[])
    const expected = [{id:1,recipient_id:12,display_number:321,template_slug:"PlushPepe-234",variants:null}]
    assert.deepEqual((await run(history,admin.token)).items,expected)
    assert.deepEqual((await run(history+"?before=1",admin.token)).items,[])
    await run(history+"?before=x",admin.token,null,400)
    assert.deepEqual(await run("creator/grants",admin.token,grant),gift)
    await run("creator/grants",admin.token,{...grant,display_number:2},409)
    const profile = token=>run("profiles/12/gifts",token)
    assert.deepEqual((await profile(visitor.token)).gifts,[gift])
    await run("gifts/1/visibility",visitor.token,{visible:false},404)
    await run("gifts/1/visibility",owner,{visible:false})
    assert.equal((await profile(owner)).gifts[0].visible,false)
    assert.deepEqual((await profile(visitor.token)).gifts,[])
    const style={badge:"bughunter",title:"snow",premium:true,stars:1000000,nft:"Aura Crown #321",gradient:"gold"}
    await run("me/style",owner,{style:{...style,badge:"developer"}},403)
    await run("me/style",owner,{style:{...style,title:"bad\nname"}},400)
    await run("me/style",owner,{style})
    assert.deepEqual((await profile(visitor.token)).style,style)
    await run("me/style",owner,{style:null})
    assert.equal((await profile(visitor.token)).style,null)
    await run("gifts/1/revoke",owner,{},403)
    await run("gifts/1/revoke",admin.token,{})
    assert.deepEqual((await profile(owner)).gifts,[])
    assert.deepEqual((await run(history,admin.token)).items,[])
    const variants = ["m:9007199254740993","b:-12","p:9223372036854775807"]
    const designed = {...grant,variants,request_key:randomUUID()}
    for (const invalid of [null, [], [1,2,3], variants.slice().reverse(), ["m:0","b:1","p:2"], ["m:1","b:2147483648","p:3"], ["m:1","b:2","p:9223372036854775808"]]) {
        await run(history,admin.token,{...designed,variants:invalid},400)
    }
    await run(history,owner,designed,403)
    const custom = await run(history,admin.token,designed)
    assert.deepEqual(custom.variants,variants)
    assert.deepEqual((await profile(visitor.token)).gifts[0].variants,variants)
    assert.deepEqual((await run(history,admin.token)).items[0].variants,variants)
    assert.deepEqual(await run(history,admin.token,designed),custom)
    await run(history,admin.token,{...designed,variants:["m:3","b:2","p:1"]},409)
    await run("gifts/"+custom.id+"/revoke",admin.token,{})
    for (let i=0;i<21;i++) {
        await run(history,admin.token,{...grant,display_number:i+1,request_key:randomUUID()})
    }
    const first = (await run(history,admin.token)).items
    assert.equal(first.length,20)
    const last = (await run(history+"?before="+first.at(-1).id,admin.token)).items
    assert.deepEqual(last.map(item=>item.display_number),[1])
    assert.equal(new Set([...first,...last].map(item=>item.id)).size,21)
    await run("logout",owner,{})
    await run("me",owner,null,401)
})
