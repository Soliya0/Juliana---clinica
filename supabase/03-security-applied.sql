-- Historical production migrations. Do not rerun on the existing database.
-- 20261222051100 takeichi_admin_authorization
create schema if not exists takeichi_private;
revoke all on schema takeichi_private from public, anon, authenticated;
grant usage on schema takeichi_private to authenticated;
create table takeichi_private.admins (user_id uuid primary key references auth.users(id) on delete cascade);
alter table takeichi_private.admins enable row level security;
revoke all on takeichi_private.admins from public, anon, authenticated;
grant select on takeichi_private.admins to authenticated;
create policy own_admin_membership on takeichi_private.admins for select to authenticated using (user_id = (select auth.uid()));
do $$ begin if (select count(*) from auth.users) <> 1 then raise exception 'Expected exactly one existing account'; end if; end $$;
insert into takeichi_private.admins select id from auth.users;
do $$ declare p record; begin for p in select tablename,policyname,cmd from pg_policies where schemaname='public' and policyname like 'admin %' loop
execute format('alter policy %I on public.%I using (exists (select 1 from takeichi_private.admins where user_id = (select auth.uid())))%s',p.policyname,p.tablename,case when p.cmd in ('ALL','UPDATE') then ' with check (exists (select 1 from takeichi_private.admins where user_id = (select auth.uid())))' else '' end);
end loop; end $$;
alter function public.horarios_ocupados(uuid,date) set search_path = '';
create or replace function public.horarios_ocupados(uid uuid,dia date) returns table(hora time,duracao_min int) language sql security definer set search_path = '' as $$ select a.hora,s.duracao_min from public.agendamentos a join public.servicos s on s.id=a.servico_id where a.unidade_id=uid and a.data=dia and a.status<>'cancelado' $$;
revoke execute on function public.horarios_ocupados(uuid,date) from public;
grant execute on function public.horarios_ocupados(uuid,date) to anon, authenticated;

-- 20261222051109 takeichi_booking_integrity
alter table public.agendamentos alter column unidade_id set not null, alter column servico_id set not null;
alter table public.agendamentos add constraint valid_booking_status check (status in ('pendente','confirmado','concluido','cancelado')), add constraint valid_booking_text check (length(btrim(cliente_nome)) between 1 and 150 and length(btrim(cliente_contato)) between 1 and 200 and length(coalesce(observacao,'')) <= 2000);
alter table public.servicos add constraint valid_service_values check (duracao_min between 1 and 1440 and preco_yen >= 0 and desconto_percent between 0 and 100);
create extension if not exists btree_gist;
alter table public.agendamentos add column duracao_reservada_min integer;
update public.agendamentos a set duracao_reservada_min=s.duracao_min from public.servicos s where s.id=a.servico_id;
alter table public.agendamentos alter column duracao_reservada_min set not null;
create function takeichi_private.booking_duration() returns trigger language plpgsql security invoker set search_path='' as $$ begin
if TG_OP='INSERT' then select duracao_min into new.duracao_reservada_min from public.servicos where id=new.servico_id and ativo; 
elsif new.servico_id is distinct from old.servico_id then select duracao_min into new.duracao_reservada_min from public.servicos where id=new.servico_id and ativo;
else new.duracao_reservada_min:=old.duracao_reservada_min; end if;
if new.duracao_reservada_min is null then raise exception 'Invalid service'; end if;
if TG_OP='INSERT' then
if new.data < (now() at time zone 'Asia/Tokyo')::date then raise exception 'Invalid booking date'; end if;
if not exists(select 1 from public.unidades where id=new.unidade_id and ativo) then raise exception 'Invalid unit'; end if;
end if;
return new; end $$;
create trigger booking_duration before insert or update on public.agendamentos for each row execute function takeichi_private.booking_duration();
alter table public.agendamentos add constraint no_overlapping_bookings exclude using gist (unidade_id with =, tsrange(data+hora,data+hora+duracao_reservada_min*interval '1 minute','[)') with &&) where (status <> 'cancelado');
create or replace function public.horarios_ocupados(uid uuid,dia date) returns table(hora time,duracao_min int) language sql security definer set search_path='' as $$ select a.hora,a.duracao_reservada_min from public.agendamentos a where a.unidade_id=uid and a.data=dia and a.status<>'cancelado' $$;

-- 20261222054959 takeichi_extension_schema
create schema if not exists extensions; alter extension btree_gist set schema extensions;

-- 20261222073926 takeichi_booking_hours_validation
create function takeichi_private.validate_booking_hours() returns trigger language plpgsql security invoker set search_path='' as $$
declare duration integer; starts timestamp; ends timestamp;
begin
if TG_OP='UPDATE' then if new.data=old.data and new.hora=old.hora and new.unidade_id=old.unidade_id and new.servico_id=old.servico_id and (old.status<>'cancelado' or new.status='cancelado') then return new; end if; end if;
if new.status='cancelado' then return new; end if;
duration:=new.duracao_reservada_min;
starts:=new.data+new.hora; ends:=starts+duration*interval '1 minute';
if starts < (now() at time zone 'Asia/Tokyo') then raise exception 'Horário passado'; end if;
if not exists(select 1 from public.horarios h where h.unidade_id=new.unidade_id and h.dia_semana=extract(dow from new.data) and not h.fechado and starts>=new.data+h.hora_abre and ends<=new.data+h.hora_fecha) then raise exception 'Fora do horário de atendimento'; end if;
if exists(select 1 from public.bloqueios b where b.unidade_id=new.unidade_id and b.data=new.data and starts<b.data+b.hora_fim and ends>b.data+b.hora_inicio) then raise exception 'Horário bloqueado'; end if;
return new; end $$;
create trigger validate_booking_hours before insert or update on public.agendamentos for each row execute function takeichi_private.validate_booking_hours();

-- 20261222074930 takeichi_public_availability_projection
create table public.disponibilidade_ocupada (booking_id uuid primary key, unidade_id uuid not null, data date not null, hora time not null, duracao_min integer not null);
alter table public.disponibilidade_ocupada enable row level security;
revoke all on public.disponibilidade_ocupada from public, anon, authenticated;
grant select (unidade_id,data,hora,duracao_min) on public.disponibilidade_ocupada to anon, authenticated;
create policy public_availability_read on public.disponibilidade_ocupada for select to anon,authenticated using (true);
insert into public.disponibilidade_ocupada select id,unidade_id,data,hora,duracao_reservada_min from public.agendamentos where status<>'cancelado';
create function takeichi_private.sync_availability() returns trigger language plpgsql security definer set search_path='' as $$ begin
if TG_OP='DELETE' then delete from public.disponibilidade_ocupada where booking_id=old.id; return old; end if;
if TG_OP='UPDATE' then delete from public.disponibilidade_ocupada where booking_id=old.id; end if;
if new.status<>'cancelado' then insert into public.disponibilidade_ocupada values(new.id,new.unidade_id,new.data,new.hora,new.duracao_reservada_min); end if; return new; end $$;
revoke all on function takeichi_private.sync_availability() from public,anon,authenticated;
create trigger sync_availability after insert or update or delete on public.agendamentos for each row execute function takeichi_private.sync_availability();
create or replace function public.horarios_ocupados(uid uuid,dia date) returns table(hora time,duracao_min int) language sql security invoker set search_path='' as $$ select a.hora,a.duracao_min from public.disponibilidade_ocupada a where a.unidade_id=uid and a.data=dia $$;