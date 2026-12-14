-- Only the AuraGram Edge Function calls this RPC. No client receives the service key.
begin;
create schema if not exists auragram;
revoke all on schema auragram from public, anon, authenticated;
create table if not exists auragram.creators (
    handle text primary key, uid bigint unique not null
);
create table if not exists auragram.sessions (
    digest text primary key, uid bigint not null, expires timestamptz not null
);
create table if not exists auragram.proofs (
    digest text primary key, expires timestamptz not null
);
create table if not exists auragram.styles (
    uid bigint primary key, data jsonb not null check (octet_length(data::text) <= 2048)
);
create table if not exists auragram.gifts (
    id bigint generated always as identity primary key,
    actor bigint not null, request_key uuid not null, recipient_id bigint not null,
    template_slug text not null, display_number integer not null check (display_number > 0),
    created_at integer not null default floor(extract(epoch from now()))::integer,
    visible boolean not null default true, revoked boolean not null default false,
    unique(actor,request_key)
);
alter table auragram.gifts add column if not exists variants jsonb;
create index if not exists gifts_by_actor on auragram.gifts(actor,id desc) where not revoked;
create index if not exists gifts_by_recipient on auragram.gifts(recipient_id,id desc) where not revoked;
revoke all on all tables in schema auragram from public, anon, authenticated;

create or replace function public.auragram_api(p_action text, p_input jsonb, p_session text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
    caller bigint;
    target bigint;
    admin boolean;
    gift auragram.gifts;
    handle_name text;
begin
    if p_action = 'health' then
        return '{"ready":true}';
    end if;
    if p_session is null or p_session !~ '^[a-f0-9]{64}$' then return '{"status":401}'; end if;
    if p_action = 'login' then
        caller := (p_input->>'uid')::bigint;
        handle_name := lower(p_input->>'username');
        delete from auragram.sessions where expires <= now();
        delete from auragram.proofs where expires <= now();
        insert into auragram.proofs values(p_input->>'proof',now()+interval '6 minutes') on conflict do nothing;
        if not found then return '{"status":401}'; end if;
        if handle_name in ('yuanqisup','itz_yuanqi','aurasnowy') then
            insert into auragram.creators values(handle_name,caller) on conflict do nothing;
        end if;
        insert into auragram.sessions values(p_session,caller,now()+interval '30 days');
    else
        select uid into caller from auragram.sessions where digest=p_session and expires>now();
        if not found then return '{"status":401}'; end if;
    end if;
    admin := exists(select 1 from auragram.creators where uid=caller);
    if p_action in ('me','login') then
        return jsonb_build_object('id',caller,'is_creator',admin);
    elsif p_action='logout' then
        delete from auragram.sessions where digest=p_session;
    elsif p_action='style' then
        if not admin and p_input->'style'->>'badge' in ('developer','manager') then
            return '{"status":403}';
        end if;
        if p_input->'style'='null'::jsonb then
            delete from auragram.styles where uid=caller;
        else
            insert into auragram.styles values(caller,p_input->'style')
                on conflict(uid) do update set data=excluded.data;
        end if;
    elsif p_action='profile' then
        target := (p_input->>'uid')::bigint;
        return jsonb_build_object('style',(select data from auragram.styles where uid=target),
            'gifts',coalesce((select jsonb_agg(to_jsonb(g)-'actor'-'request_key'-'revoked' order by g.id desc)
                from auragram.gifts g where recipient_id=target and not revoked and (visible or caller=target)), '[]'));
    elsif p_action='history' then
        if not admin then return '{"status":403}'; end if;
        -- A creator can see their own active grants, never the owner's visibility choice.
        return jsonb_build_object('items',coalesce((
            select jsonb_agg(to_jsonb(recent) order by recent.id desc) from (
                select id,recipient_id,template_slug,display_number,variants from auragram.gifts
                where actor=caller and not revoked and id<coalesce((p_input->>'before')::bigint,9223372036854775807)
                order by id desc limit 20
            ) recent
        ),'[]'));
    elsif p_action='grant' then
        if not admin then return '{"status":403}'; end if;
        target := (p_input->>'recipient_id')::bigint;
        perform pg_advisory_xact_lock(hashtextextended('auragram:grant',0));
        select * into gift from auragram.gifts where actor=caller and request_key=(p_input->>'request_key')::uuid;
        if found then
            if gift.recipient_id<>target or gift.template_slug<>p_input->>'template_slug' or gift.revoked
               or gift.variants is distinct from (p_input->'variants')
               or gift.display_number<>(p_input->>'display_number')::integer then return '{"status":409}'; end if;
        else
            if (select count(*) from auragram.gifts where recipient_id=target and not revoked)>=100 then
                return '{"status":409}';
            end if;
            insert into auragram.gifts(actor,request_key,recipient_id,template_slug,display_number,variants)
                values(caller,(p_input->>'request_key')::uuid,target,p_input->>'template_slug',(p_input->>'display_number')::integer,p_input->'variants')
                returning * into gift;
        end if;
        return to_jsonb(gift)-'actor'-'request_key'-'revoked';
    elsif p_action='visibility' then
        update auragram.gifts set visible=(p_input->>'visible')::boolean
            where id=(p_input->>'id')::bigint and recipient_id=caller and not revoked;
        if not found then return '{"status":404}'; end if;
    elsif p_action='revoke' then
        if not admin then return '{"status":403}'; end if;
        update auragram.gifts set revoked=true where id=(p_input->>'id')::bigint and not revoked;
        if not found then return '{"status":404}'; end if;
    else
        return '{"status":404}';
    end if;
    return '{"ok":true}';
end;
$$;
revoke all on function public.auragram_api(text,jsonb,text) from public,anon,authenticated;
grant execute on function public.auragram_api(text,jsonb,text) to service_role;
notify pgrst, 'reload schema';
commit;
