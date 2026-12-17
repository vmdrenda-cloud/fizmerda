-- Quadro do projeto: configuração do Supabase
-- Cole este arquivo inteiro no SQL Editor do Supabase e clique em Run.
-- ANTES de rodar, troque os dois e-mails da linha "insert into public.membros".

-- 1) Quem pode usar o quadro (só estes dois e-mails leem e gravam)
create table if not exists public.membros (
  email text primary key
);
insert into public.membros (email) values
  ('SEU-EMAIL@exemplo.com'),
  ('EMAIL-DO-AMIGO@exemplo.com')
on conflict do nothing;
alter table public.membros enable row level security;  -- sem regras: ninguém lê pela internet

create or replace function public.eh_membro()
returns boolean
language sql
security definer
set search_path = public
stable
as $$
  select exists (
    select 1 from public.membros
    where lower(email) = lower(coalesce(auth.jwt() ->> 'email', ''))
  );
$$;
revoke all on function public.eh_membro() from public;
grant execute on function public.eh_membro() to authenticated;

-- 2) Cartões
create table if not exists public.cards (
  id uuid primary key default gen_random_uuid(),
  title text not null default '',
  link text not null default '',
  caption text not null default '',
  col text not null default 'fazer' check (col in ('fazer','fazendo','feito')),
  cover_model text not null default '',
  cover_mine text not null default '',
  video text not null default '',
  video_ext text not null default '',
  ord double precision not null default 0,
  created_at timestamptz not null default now()
);
alter table public.cards enable row level security;

drop policy if exists "membros leem cartoes" on public.cards;
drop policy if exists "membros criam cartoes" on public.cards;
drop policy if exists "membros editam cartoes" on public.cards;
drop policy if exists "membros apagam cartoes" on public.cards;
create policy "membros leem cartoes"   on public.cards for select to authenticated using (public.eh_membro());
create policy "membros criam cartoes"  on public.cards for insert to authenticated with check (public.eh_membro());
create policy "membros editam cartoes" on public.cards for update to authenticated using (public.eh_membro()) with check (public.eh_membro());
create policy "membros apagam cartoes" on public.cards for delete to authenticated using (public.eh_membro());

-- 3) Atualização em tempo real (o que um faz aparece para o outro)
do $$
begin
  alter publication supabase_realtime add table public.cards;
exception when duplicate_object then null;
end $$;

-- 4) Pasta privada para capas e vídeos (limite de 50 MB por arquivo)
insert into storage.buckets (id, name, public, file_size_limit)
values ('midia', 'midia', false, 52428800)
on conflict (id) do update set public = false, file_size_limit = 52428800;

drop policy if exists "membros leem midia" on storage.objects;
drop policy if exists "membros enviam midia" on storage.objects;
drop policy if exists "membros trocam midia" on storage.objects;
drop policy if exists "membros apagam midia" on storage.objects;
create policy "membros leem midia"   on storage.objects for select to authenticated using (bucket_id = 'midia' and public.eh_membro());
create policy "membros enviam midia" on storage.objects for insert to authenticated with check (bucket_id = 'midia' and public.eh_membro());
create policy "membros trocam midia" on storage.objects for update to authenticated using (bucket_id = 'midia' and public.eh_membro());
create policy "membros apagam midia" on storage.objects for delete to authenticated using (bucket_id = 'midia' and public.eh_membro());
