import { handle } from "./handler.mjs"

const base = Deno.env.get("SUPABASE_URL")
const service = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!
const bot = Deno.env.get("AURA_TELEGRAM_BOT_TOKEN")
Deno.serve(req => handle(req, bot, async (p_action: string, p_input: object, p_session: string) => {
    const res = await fetch(base + "/rest/v1/rpc/auragram_api", {
        method: "POST",
        headers: { apikey: service, Authorization: "Bearer " + service, "Content-Type": "application/json" },
        body: JSON.stringify({p_action, p_input, p_session}),
        redirect: "error"
    })
    if (!res.ok) throw 503
    return res.json()
}))
