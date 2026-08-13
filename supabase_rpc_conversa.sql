-- ============================================================
-- Conversa Viewer — Upper Iluminação
-- Rodar no SQL Editor do Supabase (chave de API não cria função):
-- https://supabase.com/dashboard/project/hnhxbsidvubavionalep/sql
-- ============================================================
--
-- Objetivo: o viewer é uma página estática e a anon key fica visível no HTML.
-- Sem isto, quem pegar o link consegue chamar
--   /rest/v1/leads?select=*
-- e baixar a base INTEIRA de leads da Upper — não só o lead do link.
-- A RPC abaixo obriga o lead_id e não tem como listar tudo.
--
-- ORDEM: rodar o passo 0 e ler o resultado ANTES de rodar o passo 3.
-- ============================================================


-- ── 0) SITUAÇÃO ATUAL (testado em 13/08/2026) ───────────────
-- A RLS da tabela `leads` JÁ ESTÁ LIGADA e o role anon não lê nada:
--   GET /rest/v1/leads?select=*&limit=3  com a anon key  ->  HTTP 200  []
-- Ou seja: o n8n já usa a service_role e o passo 3 NÃO é necessário.
-- Rodar só os passos 1 e 2. O passo 3 fica documentado para outro ambiente.
--
-- Para reconferir o estado da RLS:
select relname                as tabela,
       relrowsecurity         as rls_ligada,
       relforcerowsecurity    as rls_forcada
  from pg_class
 where oid = 'public.leads'::regclass;

-- Policies que já existem hoje (se houver):
select policyname, roles, cmd, qual
  from pg_policies
 where schemaname = 'public' and tablename = 'leads';


-- ── 1) A função ─────────────────────────────────────────────
-- SECURITY DEFINER: roda com o dono da função, então enxerga a tabela mesmo
-- com RLS ligada e o anon sem policy nenhuma.
-- STABLE + search_path fixo: obrigatório em SECURITY DEFINER (evita que um
-- schema plantado no search_path sequestre a resolução de nomes).

create or replace function public.get_conversa_lead(p_lead_id uuid)
returns setof public.leads
language sql
security definer
stable
set search_path = public, pg_temp
as $$
  select *
    from public.leads
   where lead_id = p_lead_id
   limit 1;
$$;

comment on function public.get_conversa_lead(uuid) is
  'Conversa Viewer: devolve UM lead pelo lead_id. Única porta do role anon para a tabela leads.';


-- ── 2) Permissões da função ─────────────────────────────────
revoke all on function public.get_conversa_lead(uuid) from public;
grant execute on function public.get_conversa_lead(uuid) to anon, authenticated;


-- ── 3) Fechar a porta direta ────────────────────────────────
-- ⚠️ NÃO É NECESSÁRIO NESTE BANCO — a RLS já está ligada (ver passo 0).
-- Deixado documentado caso o viewer seja replicado para outro projeto.
-- Antes de rodar em outro lugar: confirme que a automação usa service_role,
-- senão ela para de ler a base e falha em silêncio (retorna [] sem erro).

-- alter table public.leads enable row level security;
-- revoke all on table public.leads from anon;


-- ── 4) Verificação ──────────────────────────────────────────
-- 4.1 — deve devolver 1 linha (troque pelo lead_id de um lead real):
-- select lead_id, name, whatsapp, etapa_conversa, left(conversa, 120)
--   from public.get_conversa_lead('00000000-0000-0000-0000-000000000000');

-- 4.2 — no terminal, com a ANON KEY: a 1ª tem que voltar [] e a 2ª, o lead.
--   curl "https://hnhxbsidvubavionalep.supabase.co/rest/v1/leads?select=*&limit=5" \
--        -H "apikey: <ANON_KEY>"
--   curl -X POST "https://hnhxbsidvubavionalep.supabase.co/rest/v1/rpc/get_conversa_lead" \
--        -H "apikey: <ANON_KEY>" -H "Content-Type: application/json" \
--        -d '{"p_lead_id":"<UUID_DO_LEAD>"}'

-- 4.3 — depois de rodar o passo 3, mandar UMA mensagem de teste no WhatsApp
--       e confirmar no n8n que o agente respondeu e gravou na `conversa`.
--       É a prova de que a RLS não quebrou a automação.


-- ── ROLLBACK, se o passo 3 quebrar a automação ──────────────
-- alter table public.leads disable row level security;
