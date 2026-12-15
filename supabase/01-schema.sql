-- ============================================================
-- TAKEICHI BEAUTY ESTHETIC  |  Agenda - Banco de dados (Supabase)
-- Cole TUDO isso no SQL Editor do Supabase e clique em RUN.
-- Pode rodar de novo sem problema (ele não duplica as tabelas).
-- ============================================================

create extension if not exists "pgcrypto";

-- ---------- TABELAS ----------
create table if not exists unidades (
  id uuid primary key default gen_random_uuid(),
  nome text not null,
  cidade text,
  ordem int default 0
);

create table if not exists servicos (
  id uuid primary key default gen_random_uuid(),
  categoria text not null,
  nome text not null,
  duracao_min int not null default 60,
  preco_yen int not null default 0,
  ativo boolean not null default true,
  ordem int default 0
);

create table if not exists horarios (
  id uuid primary key default gen_random_uuid(),
  unidade_id uuid references unidades(id) on delete cascade,
  dia_semana int not null,              -- 0=domingo, 1=segunda ... 6=sabado
  hora_abre time not null default '09:00',
  hora_fecha time not null default '19:00',
  fechado boolean not null default false,
  unique (unidade_id, dia_semana)
);

create table if not exists bloqueios (
  id uuid primary key default gen_random_uuid(),
  unidade_id uuid references unidades(id) on delete cascade,
  data date not null,
  hora_inicio time not null default '00:00',
  hora_fim time not null default '23:59',
  motivo text
);

create table if not exists agendamentos (
  id uuid primary key default gen_random_uuid(),
  unidade_id uuid references unidades(id),
  servico_id uuid references servicos(id),
  data date not null,
  hora time not null,
  cliente_nome text not null,
  cliente_contato text not null,
  observacao text,
  status text not null default 'pendente',   -- pendente / confirmado / concluido / cancelado
  criado_em timestamptz not null default now()
);

-- ---------- SEGURANCA (RLS) ----------
alter table unidades enable row level security;
alter table servicos enable row level security;
alter table horarios enable row level security;
alter table bloqueios enable row level security;
alter table agendamentos enable row level security;

-- leitura publica das infos que o cliente precisa pra montar o agendamento
drop policy if exists "ler unidades" on unidades;
create policy "ler unidades" on unidades for select using (true);
drop policy if exists "ler servicos" on servicos;
create policy "ler servicos" on servicos for select using (true);
drop policy if exists "ler horarios" on horarios;
create policy "ler horarios" on horarios for select using (true);
drop policy if exists "ler bloqueios" on bloqueios;
create policy "ler bloqueios" on bloqueios for select using (true);

-- admin logado gerencia essas tabelas
drop policy if exists "admin unidades" on unidades;
create policy "admin unidades" on unidades for all to authenticated using (true) with check (true);
drop policy if exists "admin servicos" on servicos;
create policy "admin servicos" on servicos for all to authenticated using (true) with check (true);
drop policy if exists "admin horarios" on horarios;
create policy "admin horarios" on horarios for all to authenticated using (true) with check (true);
drop policy if exists "admin bloqueios" on bloqueios;
create policy "admin bloqueios" on bloqueios for all to authenticated using (true) with check (true);

-- agendamentos: cliente so CRIA (status pendente); ler/editar/apagar so admin logado
drop policy if exists "cliente cria agendamento" on agendamentos;
create policy "cliente cria agendamento" on agendamentos for insert with check (status = 'pendente');
drop policy if exists "admin le agendamentos" on agendamentos;
create policy "admin le agendamentos" on agendamentos for select to authenticated using (true);
drop policy if exists "admin edita agendamentos" on agendamentos;
create policy "admin edita agendamentos" on agendamentos for update to authenticated using (true) with check (true);
drop policy if exists "admin apaga agendamentos" on agendamentos;
create policy "admin apaga agendamentos" on agendamentos for delete to authenticated using (true);

-- funcao publica que devolve SO os horarios ocupados (sem expor dados do cliente)
create or replace function horarios_ocupados(uid uuid, dia date)
returns table(hora time, duracao_min int)
language sql security definer set search_path = public as $$
  select a.hora, s.duracao_min
  from agendamentos a
  join servicos s on s.id = a.servico_id
  where a.unidade_id = uid and a.data = dia and a.status <> 'cancelado';
$$;
grant execute on function horarios_ocupados(uuid, date) to anon, authenticated;

-- ---------- DADOS INICIAIS ----------
-- so insere se ainda nao existir nenhuma unidade
insert into unidades (nome, cidade, ordem)
select * from (values ('Aichi','Hekinan-shi',1), ('Shizuoka','Kosai-shi',2)) as v(nome,cidade,ordem)
where not exists (select 1 from unidades);

-- horario padrao 9h-19h todos os dias nas duas unidades
insert into horarios (unidade_id, dia_semana, hora_abre, hora_fecha, fechado)
select u.id, d.dia, '09:00', '19:00', false
from unidades u cross join generate_series(0,6) as d(dia)
where not exists (select 1 from horarios)
;

insert into servicos (categoria, nome, duracao_min, preco_yen, ordem)
select * from (values
  ('Corporais','Massagem 60 min',60,8000,1),
  ('Corporais','Massagem 90 min',90,10000,2),
  ('Corporais','Massagem 120 min',120,12000,3),
  ('Corporais','Harmonizacao de gluteo (1 sessao)',60,20000,4),
  ('Corporais','Gordura localizada (1 sessao)',60,20000,5),
  ('Faciais','Fototerapia facial',60,6000,6),
  ('Faciais','Limpeza de pele',60,8000,7),
  ('Faciais','Limpeza com micro laser',60,10000,8),
  ('Faciais','Bioestimuladores (areas pequenas)',60,15000,9),
  ('Faciais','Bioestimuladores (rosto inteiro)',60,35000,10),
  ('Faciais','Microagulhamento (rosto inteiro)',60,15000,11),
  ('Faciais','Jato de plasma (a partir de)',60,10000,12),
  ('Fotodepilacao','Buco',30,2000,13),
  ('Fotodepilacao','Axilas',30,3000,14),
  ('Fotodepilacao','Rosto inteiro',30,8000,15),
  ('Fotodepilacao','Virilha simples',30,8000,16),
  ('Fotodepilacao','Virilha completa',30,12000,17),
  ('Fotodepilacao','Perna inteira',45,12000,18),
  ('Fotodepilacao','Corpo inteiro',60,30000,19)
) as v(categoria,nome,duracao_min,preco_yen,ordem)
where not exists (select 1 from servicos);
