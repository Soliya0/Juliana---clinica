# Takeichi Beauty Esthetic

Site e sistema de agendamento da Takeichi Beauty Esthetic (atendimento particular em Hekinan-shi, Aichi, Japão).

## Estrutura

- `index.html` — site principal (PT / 日本語 / EN)
- `agenda/` — sistema de agendamento (cliente marca, painel da equipe em `/agenda#admin`)
- `img/` — fotos
- `favicon.svg` — ícone
- `supabase/` — banco de dados
  - `01-schema.sql` — criação das tabelas (rodar uma vez)
  - `02-migracao.sql` — desconto, tradução e unidade única (rodar depois do schema)

## Deploy

Site estático. Pode subir direto no Vercel (import do GitHub) ou Netlify. Não precisa de build.

## Banco (Supabase)

As chaves pública (anon/publishable) e a URL já estão no código do agendamento. No Supabase, rodar os SQL da pasta `supabase/` na ordem (01 e depois 02) e criar o usuário de login em Authentication > Users com "Auto Confirm".

## Idiomas

Português, japonês e inglês, com seletor no topo.
