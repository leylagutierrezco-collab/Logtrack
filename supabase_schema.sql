-- Logtrack: ejecutar UNA vez en Supabase > SQL Editor > New query > Run

create table if not exists public.ws_items (
  k           text not null check (k in ('metricas','modulos','sistemas','pasos','reqs','pendientes','fases','notas','docs','factura')),
  id          text not null,
  data        jsonb not null,
  ord         bigint generated always as identity,
  updated_at  timestamptz not null default now(),
  updated_by  uuid default auth.uid(),
  primary key (k, id)
);

create or replace function public.ws_items_touch() returns trigger
language plpgsql as $$
begin
  new.updated_at := now();
  new.updated_by := auth.uid();
  return new;
end $$;

drop trigger if exists ws_items_touch on public.ws_items;
create trigger ws_items_touch before update on public.ws_items
for each row execute function public.ws_items_touch();

-- Solo usuarios con sesión iniciada leen y editan.
alter table public.ws_items enable row level security;

drop policy if exists "ws_leer" on public.ws_items;
drop policy if exists "ws_insertar" on public.ws_items;
drop policy if exists "ws_actualizar" on public.ws_items;
drop policy if exists "ws_borrar" on public.ws_items;
create policy "ws_leer"       on public.ws_items for select to authenticated using (true);
create policy "ws_insertar"   on public.ws_items for insert to authenticated with check (true);
create policy "ws_actualizar" on public.ws_items for update to authenticated using (true) with check (true);
create policy "ws_borrar"     on public.ws_items for delete to authenticated using (true);

-- Tiempo real
do $$ begin
  alter publication supabase_realtime add table public.ws_items;
exception when duplicate_object then null; end $$;

-- Documentos (archivos subidos), en un bucket privado
insert into storage.buckets (id, name, public) values ('documentos', 'documentos', false)
on conflict (id) do nothing;

drop policy if exists "doc_todo" on storage.objects;
create policy "doc_todo" on storage.objects for all to authenticated
  using (bucket_id = 'documentos') with check (bucket_id = 'documentos');
