-- Links publicos de propuesta. El token es el secreto.
-- Quien publica debe estar autenticado. Quien abre el link solo usa el token.

create table public.proposal_shares (
  id uuid primary key default gen_random_uuid(),
  token text not null unique default gen_random_uuid()::text,
  owner_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  payload jsonb not null,
  created_at timestamptz not null default now(),
  constraint proposal_shares_payload_object check (jsonb_typeof(payload) = 'object')
);

alter table public.proposal_shares enable row level security;
alter table public.proposal_shares force row level security;

revoke all on table public.proposal_shares from public, anon, authenticated;
grant select, insert on table public.proposal_shares to authenticated;
-- La edge function lee con service role. Anon no lista filas.

create policy proposal_shares_insert_own
  on public.proposal_shares
  for insert
  to authenticated
  with check ((select auth.uid()) = owner_id);

create policy proposal_shares_select_own
  on public.proposal_shares
  for select
  to authenticated
  using ((select auth.uid()) = owner_id);
