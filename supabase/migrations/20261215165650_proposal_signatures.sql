-- Firma del cliente sobre el link publico.
-- Un token solo se puede firmar una vez.

alter table public.proposal_shares
  add column if not exists status text not null default 'sent',
  add column if not exists signer_name text,
  add column if not exists signed_at timestamptz,
  add column if not exists signature_png text;

alter table public.proposal_shares
  drop constraint if exists proposal_shares_status_check;

alter table public.proposal_shares
  add constraint proposal_shares_status_check
  check (status in ('sent', 'approved'));

alter table public.proposal_shares
  drop constraint if exists proposal_shares_signature_shape;

alter table public.proposal_shares
  add constraint proposal_shares_signature_shape
  check (
    (status = 'sent'
      and signer_name is null
      and signed_at is null
      and signature_png is null)
    or
    (status = 'approved'
      and signer_name is not null
      and signed_at is not null
      and signature_png is not null)
  );
