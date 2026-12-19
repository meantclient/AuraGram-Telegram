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

    // The test service is entirely in memory. Use the existing three authenticated roles.
    const petA = (body, status) => run("streak/12",admin.token,body,status)
    const petB = (body, status) => run("streak/11",owner,body,status)
    const state = (streak, checked_in_today, outfit="ember", unlocked_outfits=["ember"]) =>
        ({state:"active",streak,checked_in_today,outfit,unlocked_outfits})
    await run("streak/12","",undefined,401)
    await run("streak/11",admin.token,undefined,400)
    await run("streak/9007199254740992",admin.token,undefined,400)
    assert.deepEqual(await petA(),{state:"inactive"})
    await petA({action:"check_in"},409)
    await petA({action:"consent",message_id:123},400)
    assert.deepEqual(await petA({action:"consent"}),{state:"pending"})
    assert.deepEqual(await petA({action:"consent"}),{state:"pending"})
    assert.deepEqual(await petB(),{state:"inactive"})
    assert.deepEqual(await petB({action:"revoke"}),{state:"inactive"})
    assert.deepEqual(await petA(),{state:"pending"})
    await petB({action:"check_in"},409)
    assert.deepEqual(await petB({action:"consent"}),state(0,false))
    assert.deepEqual(await petA(),state(0,false))
    for (const id of [11,12]) {
        assert.deepEqual(await run("streak/"+id,visitor.token),{state:"inactive"})
        await run("streak/"+id,visitor.token,{action:"check_in"},409)
        await run("streak/"+id,visitor.token,{action:"outfit",outfit:"ember"},409)
    }
    await petA({action:"outfit",outfit:"unrecognized"},400)
    await petA({action:"outfit",outfit:"cap"},409)
    await petA({action:"outfit",outfit:"cosmic"},409)
    assert.deepEqual(await petA({action:"check_in"}),state(0,true))
    assert.deepEqual(await petB(),state(0,false))
    assert.deepEqual(await petB({action:"check_in"}),state(1,true))
    assert.deepEqual(await petA({action:"check_in"}),state(1,true))
    assert.deepEqual(await petB({action:"check_in"}),state(1,true))
    // Seed earlier UTC dates rather than passing a client-controlled clock to the API.
    const shiftPet = async (offset, streak) => {
        await db.exec("reset role")
        try {
            await db.query("update auragram.streak_pets set completed_day=(now() at time zone 'UTC')::date-$1::integer, low_check_in=null, high_check_in=null, streak=$2 where uid_low=11 and uid_high=12",[offset,streak])
        } finally {
            await db.exec("set role service_role")
        }
    }
    await shiftPet(1,6)
    assert.deepEqual(await petA({action:"check_in"}),state(6,true))
    assert.deepEqual(await petB({action:"check_in"}),state(7,true,"ember",["ember","cap"]))
    assert.deepEqual(await petA({action:"outfit",outfit:"cap"}),state(7,true,"cap",["ember","cap"]))
    assert.deepEqual(await petB(),state(7,true,"cap",["ember","cap"]))
    await shiftPet(1,29)
    await petA({action:"check_in"})
    assert.deepEqual(await petB({action:"check_in"}),state(30,true,"cap",["ember","cap","cosmic"]))
    await shiftPet(2,30)
    assert.deepEqual(await petB({action:"outfit",outfit:"cosmic"}),state(0,false,"cosmic",["ember","cap","cosmic"]))
    await petA({action:"check_in"})
    assert.deepEqual(await petB({action:"check_in"}),state(1,true,"cosmic",["ember","cap","cosmic"]))
    assert.deepEqual(await petA({action:"revoke"}),{state:"inactive"})
    assert.deepEqual(await petB(),{state:"inactive"})
    await petB({action:"check_in"},409)
    await petB({action:"consent"})
    assert.deepEqual(await petA({action:"consent"}),state(0,false))
    const grant={recipient_id:12,display_number:321,template_slug:"PlushPepe-234",request_key:randomUUID()}
    await run("creator/grants",owner,grant,403)
    const gift = await run("creator/grants",admin.token,grant)
    assert.equal(gift.id,1)
    const history = "creator/grants"
    await run(history,owner,null,403)
    const second = await login(proof(14,"aurasnowy"))
    assert.deepEqual((await run(history,second.token)).items,[])
    const expected = [{id:1,recipient_id:12,display_number:321,template_slug:"PlushPepe-234",variants:null,collection_name:null}]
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
    await run("me/style",owner,{style},403)
    const code = "AURA-" + randomUUID().replaceAll("-","").slice(0,24).toUpperCase()
    const issue = {action:"issueCode",value:"bughunter",code}
    await run("dashboard",owner,issue,403)
    await run("dashboard",admin.token,{...issue,value:"owner"},400)
    await run("dashboard",admin.token,issue)
    await run("dashboard",admin.token,issue,409)
    await run("dashboard",owner,{action:"redeemCode",code})
    await run("dashboard",visitor.token,{action:"redeemCode",code},404)
    await run("me/style",owner,{style},403)
    await run("me/style",owner,{style:{gradient:"sky",premium:false}})
    await run("dashboard",admin.token,{...issue,value:"frame.invalid"},400)
    for (const reward of ["gradient.gold","frame.neon"]) {
        const valueCode = "AURA-" + randomUUID().replaceAll("-","").slice(0,24).toUpperCase()
        await run("dashboard",admin.token,{...issue,value:reward,code:valueCode})
        await run("dashboard",owner,{action:"redeemCode",code:valueCode})
        await run("dashboard",visitor.token,{action:"redeemCode",code:valueCode},404)
    }
    await run("me/style",owner,{style:{...style,frame:"gold"}},403)
    await run("me/style",owner,{style:{...style,frame:"neon"}})
    assert.equal((await profile(visitor.token)).style.frame,"neon")
    await run("me/style",owner,{style})
    assert.deepEqual((await profile(visitor.token)).style,style)
    await run("dashboard",admin.token,{action:"badge",uid:12,value:"bughunter",enabled:false})
    assert.equal((await profile(visitor.token)).style.badge,undefined)
    assert.equal((await profile(visitor.token)).style.gradient,"gold")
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
    const manage = (body,status=200,token=admin.token)=>run("dashboard", token,body,status)
    const board = (token=owner)=>run("dashboard",token)
    const initial = await board()
    assert.equal(initial.stats,null)
    assert.equal(initial.shelf.length,21)
    assert.ok(initial.number>=1000)
    assert.equal((await board(admin.token)).stats.members,4)
    for (const body of [{action:"flag",value:"recommendations",enabled:false},{action:"news",value:"Hello"},{action:"number",uid:12,id:7},{action:"recommend",uid:12,value:"ok"},{action:"badge",uid:12,value:"manager",enabled:true},{action:"collection",value:"Snow"}]) await manage(body,403,owner)
    await manage({action:"flag",value:"admin",enabled:true},400)
    await manage({action:"number",uid:12,id:7})
    await manage({action:"number",uid:13,id:7},409)
    await manage({action:"number",uid:13,id:1000},400)
    await manage({action:"recommend",uid:12,value:"Спасибо"})
    await manage({action:"badge",uid:12,value:"media",enabled:true})
    await manage({action:"mood",value:"✨ В пути"},200,owner)
    const member = (await profile(visitor.token)).member
    assert.deepEqual(member.badges,["media"])
    assert.equal(member.number,7)
    assert.equal(member.mood,"✨ В пути")
    assert.equal(member.recommendation.by,"yuanqisup")
    await manage({action:"flag",value:"recommendations",enabled:false})
    assert.equal((await profile(visitor.token)).member.recommendation,null)
    await manage({action:"news",value:"Новость"})
    assert.equal((await board()).news[0].title,"Новость")
    await manage({action:"unnews",id:1})
    assert.equal((await board()).news.length,0)
    const pin = i=>({action:"featureGift",id:initial.shelf[i].id,enabled:true})
    await manage(pin(0),404,visitor.token)
    for(let i=0;i<6;i++) await manage(pin(i),200,owner)
    await manage(pin(6),409,owner)
    assert.equal((await profile(visitor.token)).gifts.filter(x=>x.featured).length,6)
    await manage({action:"collection",value:"Snow"})
    const collectible = {...grant,request_key:randomUUID(),collection:"Snow"}
    assert.equal((await run(history,admin.token,collectible)).collection_name,"Snow")
    await run(history,admin.token,{...collectible,collection:"Other"},404)
    await run("logout",owner,{})
    await run("me",owner,null,401)
})
