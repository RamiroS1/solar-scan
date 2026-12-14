-- Saldo del plano por cuenta. Lo cambia un administrador.
-- No hay precio ni pasarela. El cliente no puede subirse el saldo.
-- El administrador es quien tiene app_metadata.role = admin.
-- Eso se asigna en el dashboard de Auth, no desde la app:
-- user_metadata lo puede editar la persona y no sirve para autorizar.

create schema if not exists private;

create or replace function private.is_drawing_admin()
returns boolean
language sql
stable
security invoker
set search_path = ''
as $$
  select coalesce(
    (select auth.jwt() -> 'app_metadata' ->> 'role') = 'admin',
    false
  );
$$;

revoke all on function private.is_drawing_admin() from public;
grant usage on schema private to authenticated;
grant execute on function private.is_drawing_admin() to authenticated;

create table public.drawing_accounts (
  user_id uuid primary key references auth.users (id) on delete cascade,
  email text not null,
  balance integer not null default 0 check (balance >= 0),
  updated_at timestamptz not null default now()
);

create or replace function private.drawing_accounts_freeze()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
begin
  if new.user_id is distinct from old.user_id
     or new.email is distinct from old.email then
    raise exception 'user_id and email are fixed';
  end if;
  new.updated_at = now();
  return new;
end;
$$;

revoke all on function private.drawing_accounts_freeze() from public;
grant execute on function private.drawing_accounts_freeze() to authenticated;

create trigger drawing_accounts_freeze
  before update on public.drawing_accounts
  for each row execute function private.drawing_accounts_freeze();

alter table public.drawing_accounts enable row level security;
alter table public.drawing_accounts force row level security;

revoke all on table public.drawing_accounts from public, anon, authenticated;
grant select, insert, update on table public.drawing_accounts to authenticated;

create policy drawing_accounts_select_own
  on public.drawing_accounts
  for select
  to authenticated
  using ((select auth.uid()) = user_id);

create policy drawing_accounts_select_admin
  on public.drawing_accounts
  for select
  to authenticated
  using ((select private.is_drawing_admin()));

create policy drawing_accounts_insert_own
  on public.drawing_accounts
  for insert
  to authenticated
  with check (
    (select auth.uid()) = user_id
    and balance = 0
    and email = (select auth.jwt() ->> 'email')
  );

create policy drawing_accounts_update_admin
  on public.drawing_accounts
  for update
  to authenticated
  using ((select private.is_drawing_admin()))
  with check ((select private.is_drawing_admin()));
