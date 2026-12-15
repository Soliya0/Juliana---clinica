-- ============================================================
-- TAKEICHI AGENDA  |  Atualização: desconto, tradução e unidade única
-- Cole no SQL Editor do Supabase e clique em RUN. Pode rodar de novo sem problema.
-- ============================================================

-- novos campos nos serviços
alter table servicos add column if not exists desconto_percent int not null default 0;
alter table servicos add column if not exists nome_en text;
alter table servicos add column if not exists nome_ja text;

-- flag de unidade ativa (pra deixar só uma, sem apagar nada)
alter table unidades add column if not exists ativo boolean not null default true;

-- normaliza a categoria de fotodepilação (tira a diferença de acento)
update servicos set categoria='Fotodepilação' where categoria in ('Fotodepilacao','fotodepilacao');

-- deixa só a unidade de Hekinan ativa
update unidades set nome='Takeichi', cidade='Hekinan-shi'
  where nome='Aichi' or cidade='Hekinan-shi';
update unidades set ativo=false
  where nome='Shizuoka' or cidade='Kosai-shi';

-- traduções dos serviços atuais (EN e JA). A dona pode editar depois.
update servicos set nome_en='Massage 60 min', nome_ja='マッサージ 60分' where nome='Massagem 60 min';
update servicos set nome_en='Massage 90 min', nome_ja='マッサージ 90分' where nome='Massagem 90 min';
update servicos set nome_en='Massage 120 min', nome_ja='マッサージ 120分' where nome='Massagem 120 min';
update servicos set nome_en='Glute harmonization (1 session)', nome_ja='ヒップアップ（1回）' where nome='Harmonizacao de gluteo (1 sessao)';
update servicos set nome_en='Localized fat (1 session)', nome_ja='部分痩せ（1回）' where nome='Gordura localizada (1 sessao)';
update servicos set nome_en='Facial phototherapy', nome_ja='フォトフェイシャル' where nome='Fototerapia facial';
update servicos set nome_en='Deep skin cleansing', nome_ja='毛穴洗浄' where nome='Limpeza de pele';
update servicos set nome_en='Micro laser cleansing', nome_ja='マイクロレーザー洗浄' where nome='Limpeza com micro laser';
update servicos set nome_en='Collagen biostimulators (small areas)', nome_ja='コラーゲン再生（部分）' where nome='Bioestimuladores (areas pequenas)';
update servicos set nome_en='Collagen biostimulators (full face)', nome_ja='コラーゲン再生（顔全体）' where nome='Bioestimuladores (rosto inteiro)';
update servicos set nome_en='Microneedling (full face)', nome_ja='ダーマペン（顔全体）' where nome='Microagulhamento (rosto inteiro)';
update servicos set nome_en='Plasma jet (from)', nome_ja='プラズマ（〜から）' where nome='Jato de plasma (a partir de)';
update servicos set nome_en='Upper lip', nome_ja='上唇' where nome='Buco';
update servicos set nome_en='Underarms', nome_ja='わき' where nome='Axilas';
update servicos set nome_en='Full face', nome_ja='顔全体' where nome='Rosto inteiro';
update servicos set nome_en='Basic bikini', nome_ja='Vライン' where nome='Virilha simples';
update servicos set nome_en='Full bikini (VIO)', nome_ja='VIOライン' where nome='Virilha completa';
update servicos set nome_en='Full leg', nome_ja='脚全体' where nome='Perna inteira';
update servicos set nome_en='Full body', nome_ja='全身' where nome='Corpo inteiro';
