const encoder = new TextEncoder()
const hex = data => Array.from(new Uint8Array(data), b => b.toString(16).padStart(2, "0")).join("")
const digest = async text => hex(await crypto.subtle.digest("SHA-256", encoder.encode(text)))
const positive = value => Number.isSafeInteger(value) && value > 0
function check(value, code = 400) {
    if (!value) throw code
}
async function key(bytes) {
    return crypto.subtle.importKey("raw", bytes, { name: "HMAC", hash: "SHA-256" }, false, ["sign", "verify"])
}
async function verify(body, bot) {
    check(typeof body.init_data === "string" && positive(body.expected_user_id))
    const fields = new URLSearchParams(body.init_data)
    const proof = fields.get("hash")
    check(/^[0-9a-f]{64}$/.test(proof) && new Set(fields.keys()).size === fields.size, 401)
    fields.delete("hash")
    fields.sort()
    const lines = Array.from(fields, ([name, value]) => {
        check(/^[a-z_]+$/.test(name) && !/[\r\n]/.test(value), 401)
        return name + "=" + value
    })
    const secret = await crypto.subtle.sign("HMAC", await key(encoder.encode("WebAppData")), encoder.encode(bot))
    const mac = Uint8Array.from(proof.match(/../g), byte => parseInt(byte, 16))
    check(await crypto.subtle.verify("HMAC", await key(secret), mac, encoder.encode(lines.join("\n"))), 401)
    const age = Date.now() / 1000 - Number(fields.get("auth_date"))
    check(age >= -30 && age <= 300, 401)
    const user = JSON.parse(fields.get("user"))
    check(user?.id === body.expected_user_id && !user.is_bot, 401)
    return { uid: user.id, username: user.username || "", proof: await digest(proof) }
}
function style(input) {
    if (input === null) return null
    check(typeof input === "object" && !Array.isArray(input) && typeof input.premium === "boolean")
    const data = { premium: input.premium }
    for (const [field, values] of Object.entries({
        badge: ["developer","manager","bughunter","supporter","feature","media","helper"],
        frame: ["none","angel","neon","gold","crimson","cyber","flame"],
        gradient: ["sky","white","solid","aurora","sunset","gold","nothing","ice","matrix"],
        particles: ["none","sparkles","snow","matrix","hearts"]
    })) {
        if (input[field] != null) {
            check(values.includes(input[field]))
            data[field] = input[field]
        }
    }
    for (const field of ["title","nft"]) {
        const value = input[field]
        if (value != null) {
            check(typeof value === "string" && value.length <= 96 && !/[\p{Cc}\u2028-\u202e\u2066-\u2069]/u.test(value))
            data[field] = value.trim()
        }
    }
    if (input.stars != null) {
        check(Number.isSafeInteger(input.stars) && input.stars >= 0 && input.stars <= 2147483647)
        data.stars = input.stars
    }
    return data
}
const headers = { "cache-control": "no-store" }
const errors = {400:"Проверь данные профиля или подарка.",401:"Подключись заново через @auraloginbot.",403:"Только для создателей AuraGram.",404:"Запись не найдена.",409:"Номер занят, запрос повторён или достигнут лимит.",413:"Слишком большой запрос.",503:"Сервер временно недоступен."}
async function readBody(req) {
    const reader = req.body?.getReader()
    if (!reader) return {}
    const decoder = new TextDecoder()
    let bytes = 0, text = ""
    for (;;) {
        const { done, value } = await reader.read()
        if (done) break
        bytes += value.length
        check(bytes <= 16384, 413)
        text += decoder.decode(value, {stream:true})
    }
    try {
        const body = JSON.parse(text + decoder.decode())
        check(body && typeof body === "object" && !Array.isArray(body))
        return body
    } catch { throw 400 }
}
export async function handle(req, bot, rpc) {
    try {
        check(bot, 503)
        const path = new URL(req.url).pathname.replace(/^\/(?:functions\/v1\/)?auragram(?=\/|$)/, "")
        const route = req.method + " " + path
        if (route === "GET " || route === "GET /") {
            return new Response("AuraGram\n\nВ AuraGram откройте «Настройки мода» → «Синхронизация» → «Подключить через @auraloginbot».\nВ предыдущих версиях эта кнопка находится в разделе «Профиль Telegram».", {headers: {...headers,"content-type":"text/plain; charset=utf-8"}})
        }
        const call = async (action, data, session) => {
            const result = await rpc(action, data, session)
            check(result && !result.status, result?.status || 503)
            return result
        }
        if (route === "GET /health") return Response.json(await call("health", {}, ""), {headers})
        if (route === "POST /v1/auth/telegram") {
            const identity = await verify(await readBody(req), bot)
            const token = hex(crypto.getRandomValues(new Uint8Array(32)))
            const me = await call("login", identity, await digest(token))
            return Response.json({token,user_id:me.id,is_creator:me.is_creator}, {headers})
        }
        const match = /^Bearer ([0-9a-f]{64})$/.exec(req.headers.get("authorization"))
        check(match, 401)
        const session = await digest(match[1])
        const profile = /^GET \/v1\/profiles\/([1-9]\d*)\/gifts$/.exec(route)
        const streak = /^(GET|POST) \/v1\/streak\/([1-9]\d*)$/.exec(route)
        const gift = /^POST \/v1\/gifts\/([1-9]\d*)\/(visibility|revoke)$/.exec(route)
        let action, data = {}
        if (streak) {
            action = "streak"
            data.peer = Number(streak[2])
            check(positive(data.peer))
            if (streak[1] === "GET") data.operation = "state"
            else {
                const input = await readBody(req)
                check(["consent","revoke","check_in","restore","outfit"].includes(input.action))
                check(Object.keys(input).every(key => key === "action" || (key === "outfit" && input.action === "outfit")))
                data.operation = input.action
                if (input.action === "outfit") {
                    check(["ember","cap","cosmic"].includes(input.outfit))
                    data.outfit = input.outfit
                }
            }
        } else if (route === "GET /v1/dashboard") action = "dashboard"
        else if (route === "POST /v1/dashboard") {
            const input = await readBody(req)
            action = input.action
            check(["issueCode","redeemCode","featureGift","mood","number","recommend","badge","news","unnews","flag","collection"].includes(action))
            if (action === "issueCode" || action === "redeemCode") {
                check(typeof input.code === "string" && /^AURA-[A-F0-9]{24}$/.test(input.code))
                data.digest = await digest("badge:" + input.code)
            }
            if (["number","recommend","badge"].includes(action)) {
                check(positive(input.uid))
                data.uid = input.uid
            }
            if (["number","featureGift","unnews"].includes(action)) {
                check(positive(input.id) && (action !== "number" || input.id < 1000))
                data.id = input.id
            }
            if (["featureGift","flag","badge"].includes(action)) {
                check(typeof input.enabled === "boolean")
                data.enabled = input.enabled
            }
            if (["issueCode","recommend","badge","news","flag","collection","mood"].includes(action)) {
                const value = input.value
                check(typeof value === "string" && !/[\p{Cc}\u2028-\u202e\u2066-\u2069]/u.test(value))
                data.value = value.trim()
                check(data.value.length <= ({news:450,recommend:150,collection:36,mood:40}[action] ?? 24))
                check(data.value || action === "recommend" || action === "mood")
                if (action === "flag") check(["mood","recommendations","showcase"].includes(value))
                if (action === "badge" || action === "issueCode") {
                    const badge = ["developer","manager","bughunter","supporter","feature","media","helper"].includes(value)
                    const decoration = /^(frame\.(angel|neon|gold|crimson|cyber|flame)|gradient\.(aurora|sunset|gold|nothing|ice|matrix))$/.test(value)
                    check(badge || (action === "issueCode" && decoration))
                }
            }
        }
        else if (route === "GET /v1/me") action = "me"
        else if (route === "POST /v1/logout") action = "logout"
        else if (route === "POST /v1/me/style") {
            action = "style"
            data.style = style((await readBody(req)).style)
        } else if (profile) {
            action = "profile"
            data.uid = Number(profile[1])
            check(positive(data.uid))
        } else if (route === "GET /v1/creator/grants") {
            action = "history"
            const before = new URL(req.url).searchParams.get("before")
            if (before !== null) {
                data.before = Number(before)
                check(positive(data.before))
            }
        } else if (route === "POST /v1/creator/grants") {
            action = "grant"
            const {recipient_id,display_number,request_key,template_slug,variants,collection} = await readBody(req)
            check(positive(recipient_id) && positive(display_number) && display_number <= 2147483647)
            check(typeof template_slug === "string" && /^[a-zA-Z0-9_]{1,80}-[1-9]\d{0,9}$/.test(template_slug))
            check(typeof request_key === "string" && /^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i.test(request_key))
            data = {recipient_id,display_number,request_key,template_slug}
            if (collection !== undefined) {
                check(typeof collection === "string" && collection.length <= 36)
                data.collection = collection
            }
            // Document IDs must stay strings end-to-end to retain all 64 bits.
            if (variants !== undefined) {
                check(Array.isArray(variants) && variants.length === 3)
                for (const [i, prefix] of ["m","b","p"].entries()) {
                    const value = variants[i]
                    check(typeof value === "string" && value.startsWith(prefix + ":") && /^[mbp]:-?(?:0|[1-9]\d{0,18})$/.test(value))
                    const id = BigInt(value.slice(2))
                    check(prefix === "b" ? id >= -2147483648n && id <= 2147483647n : id > 0n && id <= 9223372036854775807n)
                }
                data.variants = variants
            }
        } else if (gift) {
            action = gift[2]
            data.id = Number(gift[1])
            check(positive(data.id))
            if (action === "visibility") {
                data.visible = (await readBody(req)).visible
                check(typeof data.visible === "boolean")
            }
        } else throw 404
        return Response.json(await call(action, data, session), {headers})
    } catch (e) {
        const status = typeof e === "number" && errors[e] ? e : 503
        return Response.json({error:errors[status]}, {status,headers})
    }
}
