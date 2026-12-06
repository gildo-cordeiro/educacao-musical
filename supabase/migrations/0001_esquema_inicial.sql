-- =====================================================================
-- App Escola de Música - esquema inicial (MVP)
-- Cole este arquivo inteiro no SQL Editor do Supabase e clique em "Run".
-- Ele cria as tabelas, as regras de quem vê o quê (RLS) e os dados
-- básicos (instrumentos e planos).
-- =====================================================================

create extension if not exists btree_gist;

-- ---------- Tipos (listas de valores permitidos) ----------
create type perfil_usuario   as enum ('dono', 'professor');
create type faixa_preco      as enum ('bateria', 'padrao');
create type resultado_exp    as enum ('agendado', 'fez_aula', 'matriculou', 'desistiu');
create type status_matricula as enum ('ativa', 'encerrada');
create type tipo_horario     as enum ('individual', 'grupo');
create type status_aula      as enum ('prevista', 'dada', 'cancelada', 'reposicao');
create type situacao_presenca as enum ('presente', 'falta', 'falta_com_reposicao');
create type status_mensalidade as enum ('aberta', 'paga');
create type forma_pagamento  as enum ('pix', 'dinheiro', 'cartao');
create type status_repasse   as enum ('a_pagar', 'pago');

-- ---------- Usuários do app (ligados ao login do Supabase) ----------
create table usuarios (
  id        uuid primary key references auth.users(id) on delete cascade,
  nome      text not null,
  telefone  text,
  perfil    perfil_usuario not null default 'professor',
  criado_em timestamptz not null default now()
);

-- Funções de apoio usadas nas regras de acesso
create or replace function eh_dono() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from usuarios where id = auth.uid() and perfil = 'dono');
$$;

-- ---------- Cadastros básicos ----------
create table instrumentos (
  id          bigint generated always as identity primary key,
  nome        text not null unique,
  faixa_preco faixa_preco not null default 'padrao'
);

create table salas (
  id   bigint generated always as identity primary key,
  nome text not null unique
);

create table planos (
  id               bigint generated always as identity primary key,
  nome             text not null unique,
  aulas_por_semana smallint not null check (aulas_por_semana between 1 and 7),
  valor_bateria    numeric(10,2) not null,
  valor_padrao     numeric(10,2) not null
);

create table professores (
  id                  bigint generated always as identity primary key,
  usuario_id          uuid unique references usuarios(id) on delete set null,
  nome                text not null,
  telefone            text,
  chave_pix           text,
  percentual_repasse  numeric(5,2) not null default 50,
  ativo               boolean not null default true
);

create table professor_instrumentos (
  professor_id   bigint references professores(id) on delete cascade,
  instrumento_id bigint references instrumentos(id) on delete cascade,
  primary key (professor_id, instrumento_id)
);

create or replace function meu_professor_id() returns bigint
language sql stable security definer set search_path = public as $$
  select id from professores where usuario_id = auth.uid();
$$;

create table responsaveis (
  id       bigint generated always as identity primary key,
  nome     text not null,
  telefone text,
  cpf      text
);

create table alunos (
  id                      bigint generated always as identity primary key,
  nome                    text not null,
  data_nascimento         date,
  telefone                text,
  instagram               text,
  necessidades_especificas text,  -- dado sensível (LGPD): só dono e professor do aluno
  responsavel_id          bigint references responsaveis(id) on delete set null,
  ativo                   boolean not null default true,
  criado_em               timestamptz not null default now()
);

create table interessados (
  id                     bigint generated always as identity primary key,
  nome                   text not null,
  telefone               text,
  instrumento_id         bigint references instrumentos(id),
  data_aula_experimental timestamptz,
  professor_id           bigint references professores(id),
  resultado              resultado_exp not null default 'agendado',
  aluno_id               bigint references alunos(id),  -- preenchido quando matricula
  criado_em              timestamptz not null default now()
);

-- ---------- Matrícula e horários ----------
create table matriculas (
  id             bigint generated always as identity primary key,
  aluno_id       bigint not null references alunos(id) on delete cascade,
  instrumento_id bigint not null references instrumentos(id),
  professor_id   bigint not null references professores(id),
  plano_id       bigint not null references planos(id),
  valor_mensal   numeric(10,2) not null,  -- gravado aqui para reajustes não mudarem o passado
  data_inicio    date not null default current_date,
  dia_vencimento smallint not null check (dia_vencimento between 1 and 31),
  status         status_matricula not null default 'ativa'
);

-- Faixa de minutos ocupada por uma aula (para checar conflito de horário)
create or replace function faixa_minutos(h time, dur int) returns int4range
language sql immutable as $$
  select int4range((extract(hour from h) * 60 + extract(minute from h))::int,
                   (extract(hour from h) * 60 + extract(minute from h))::int + dur);
$$;

create table horarios (
  id           bigint generated always as identity primary key,
  professor_id bigint not null references professores(id),
  sala_id      bigint not null references salas(id),
  dia_semana   smallint not null check (dia_semana between 0 and 6), -- 0 = domingo
  hora_inicio  time not null,
  duracao_min  smallint not null default 60,
  tipo         tipo_horario not null default 'individual',
  vagas        smallint not null default 1 check (vagas >= 1),
  ativo        boolean not null default true,
  -- mesma sala não pode ter duas aulas ao mesmo tempo
  exclude using gist (sala_id with =, dia_semana with =,
                      faixa_minutos(hora_inicio, duracao_min) with &&) where (ativo),
  -- mesmo professor não pode dar duas aulas ao mesmo tempo
  exclude using gist (professor_id with =, dia_semana with =,
                      faixa_minutos(hora_inicio, duracao_min) with &&) where (ativo)
);

create table matricula_horarios (
  matricula_id bigint references matriculas(id) on delete cascade,
  horario_id   bigint references horarios(id) on delete cascade,
  primary key (matricula_id, horario_id)
);

-- ---------- Aulas, presença e relatório ----------
create table aulas (
  id                 bigint generated always as identity primary key,
  horario_id         bigint not null references horarios(id),
  data               date not null,
  status             status_aula not null default 'prevista',
  relatorio          text,
  aula_reposta_id    bigint references aulas(id),  -- se for reposição, qual aula repõe
  unique (horario_id, data)
);

create table presencas (
  id         bigint generated always as identity primary key,
  aula_id    bigint not null references aulas(id) on delete cascade,
  aluno_id   bigint not null references alunos(id) on delete cascade,
  situacao   situacao_presenca not null default 'presente',
  observacao text,
  unique (aula_id, aluno_id)
);

-- ---------- Financeiro (só o dono vê) ----------
create table mensalidades (
  id              bigint generated always as identity primary key,
  matricula_id    bigint not null references matriculas(id) on delete cascade,
  mes_referencia  date not null,  -- sempre dia 1 do mês
  vencimento      date not null,
  valor           numeric(10,2) not null,
  status          status_mensalidade not null default 'aberta',
  data_pagamento  date,
  forma_pagamento forma_pagamento,
  taxa_cartao     numeric(10,2) not null default 0,
  unique (matricula_id, mes_referencia)
);

-- "Atrasada" não é gravada: é calculada (aberta e vencimento já passou)
create view mensalidades_situacao with (security_invoker = true) as
select m.*,
       case when m.status = 'paga' then 'paga'
            when m.vencimento < current_date then 'atrasada'
            when m.vencimento <= current_date + 5 then 'a_vencer'
            else 'aberta' end as situacao
from mensalidades m;

create table repasses (
  id              bigint generated always as identity primary key,
  professor_id    bigint not null references professores(id),
  mensalidade_id  bigint not null unique references mensalidades(id) on delete cascade,
  valor           numeric(10,2) not null,
  status          status_repasse not null default 'a_pagar',
  data_pagamento  date
);

-- Quando uma mensalidade é marcada como paga, cria o repasse do professor.
-- Se voltar para aberta, o repasse (ainda não pago) é removido.
create or replace function gerar_repasse() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  v_prof bigint; v_pct numeric;
begin
  if new.status = 'paga' and (old is null or old.status <> 'paga') then
    select p.id, p.percentual_repasse into v_prof, v_pct
      from matriculas ma join professores p on p.id = ma.professor_id
     where ma.id = new.matricula_id;
    insert into repasses (professor_id, mensalidade_id, valor)
    values (v_prof, new.id, round(new.valor * v_pct / 100, 2))
    on conflict (mensalidade_id) do nothing;
  elsif new.status <> 'paga' and old is not null and old.status = 'paga' then
    delete from repasses where mensalidade_id = new.id and status = 'a_pagar';
  end if;
  return new;
end $$;

create trigger trg_gerar_repasse
after insert or update of status on mensalidades
for each row execute function gerar_repasse();

-- Gera as mensalidades de um mês para todas as matrículas ativas.
-- Ex.: select gerar_mensalidades('2027-01-01');
create or replace function gerar_mensalidades(p_mes date) returns int
language plpgsql security definer set search_path = public as $$
declare
  v_mes date := date_trunc('month', p_mes)::date;
  v_qtd int;
begin
  if not eh_dono() and auth.uid() is not null then
    raise exception 'Só o dono pode gerar mensalidades';
  end if;
  insert into mensalidades (matricula_id, mes_referencia, vencimento, valor)
  select ma.id, v_mes,
         -- vencimento no dia escolhido; se o mês for menor (ex.: dia 31 em fevereiro), usa o último dia
         least(v_mes + (ma.dia_vencimento - 1),
               (v_mes + interval '1 month - 1 day')::date),
         ma.valor_mensal
    from matriculas ma
   where ma.status = 'ativa' and ma.data_inicio < v_mes + interval '1 month'
  on conflict (matricula_id, mes_referencia) do nothing;
  get diagnostics v_qtd = row_count;
  return v_qtd;
end $$;

-- =====================================================================
-- Regras de acesso (Row Level Security)
-- Dono: vê e altera tudo.
-- Professor: vê cadastros básicos, os próprios horários, os alunos dele,
--            e marca presença/relatório das próprias aulas.
--            Não vê nada do financeiro.
-- =====================================================================
alter table usuarios               enable row level security;
alter table instrumentos           enable row level security;
alter table salas                  enable row level security;
alter table planos                 enable row level security;
alter table professores            enable row level security;
alter table professor_instrumentos enable row level security;
alter table responsaveis           enable row level security;
alter table alunos                 enable row level security;
alter table interessados           enable row level security;
alter table matriculas             enable row level security;
alter table horarios               enable row level security;
alter table matricula_horarios     enable row level security;
alter table aulas                  enable row level security;
alter table presencas              enable row level security;
alter table mensalidades           enable row level security;
alter table repasses               enable row level security;

-- Dono pode tudo em todas as tabelas
do $$
declare t text;
begin
  foreach t in array array['usuarios','instrumentos','salas','planos','professores',
    'professor_instrumentos','responsaveis','alunos','interessados','matriculas',
    'horarios','matricula_horarios','aulas','presencas','mensalidades','repasses']
  loop
    execute format('create policy dono_tudo on %I for all to authenticated using (eh_dono()) with check (eh_dono())', t);
  end loop;
end $$;

-- Alunos que têm matrícula ativa com o professor logado
create or replace function aluno_eh_meu(p_aluno bigint) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from matriculas
                  where aluno_id = p_aluno and professor_id = meu_professor_id()
                    and status = 'ativa');
$$;

create policy ver_proprio_usuario on usuarios for select to authenticated using (id = auth.uid());
create policy prof_ve_instrumentos on instrumentos for select to authenticated using (true);
create policy prof_ve_salas on salas for select to authenticated using (true);
create policy prof_ve_planos on planos for select to authenticated using (true);
create policy prof_ve_professores on professores for select to authenticated using (true);
create policy prof_ve_prof_instr on professor_instrumentos for select to authenticated using (true);
create policy prof_ve_seus_alunos on alunos for select to authenticated using (aluno_eh_meu(id));
create policy prof_ve_resp on responsaveis for select to authenticated
  using (exists (select 1 from alunos a where a.responsavel_id = responsaveis.id and aluno_eh_meu(a.id)));
create policy prof_ve_interessados on interessados for select to authenticated using (professor_id = meu_professor_id());
create policy prof_atualiza_interessados on interessados for update to authenticated
  using (professor_id = meu_professor_id()) with check (professor_id = meu_professor_id());
create policy prof_ve_matriculas on matriculas for select to authenticated using (professor_id = meu_professor_id());
create policy prof_ve_horarios on horarios for select to authenticated using (professor_id = meu_professor_id());
create policy prof_ve_mat_hor on matricula_horarios for select to authenticated
  using (exists (select 1 from horarios h where h.id = horario_id and h.professor_id = meu_professor_id()));

-- Aulas e presenças: professor vê, cria e atualiza as das próprias turmas
create or replace function horario_eh_meu(p_horario bigint) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from horarios where id = p_horario and professor_id = meu_professor_id());
$$;

create policy prof_aulas on aulas for all to authenticated
  using (horario_eh_meu(horario_id)) with check (horario_eh_meu(horario_id));
create policy prof_presencas on presencas for all to authenticated
  using (exists (select 1 from aulas a where a.id = aula_id and horario_eh_meu(a.horario_id)))
  with check (exists (select 1 from aulas a where a.id = aula_id and horario_eh_meu(a.horario_id)));

-- (mensalidades e repasses: sem regra para professor = professor não vê)

-- =====================================================================
-- Dados iniciais
-- =====================================================================
insert into instrumentos (nome, faixa_preco) values
  ('Teclado','padrao'), ('Bateria','bateria'), ('Violão','padrao'),
  ('Guitarra','padrao'), ('Contrabaixo','padrao'), ('Ukulele','padrao');

insert into planos (nome, aulas_por_semana, valor_bateria, valor_padrao) values
  ('Start', 1, 70, 60), ('Comfort', 2, 140, 120), ('Intensivo', 3, 210, 180);

insert into salas (nome) values ('Sala 1'), ('Sala 2'), ('Sala 3'), ('Sala 4');

-- =====================================================================
-- Ao criar um login no Supabase, cria o usuário do app.
-- O PRIMEIRO login criado vira "dono"; os seguintes viram "professor".
-- =====================================================================
create or replace function criar_usuario_app() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into usuarios (id, nome, perfil)
  values (new.id,
          coalesce(new.raw_user_meta_data->>'nome', split_part(new.email, '@', 1)),
          case when exists (select 1 from usuarios where perfil = 'dono')
               then 'professor'::perfil_usuario else 'dono'::perfil_usuario end);
  return new;
end $$;

create trigger trg_criar_usuario_app
after insert on auth.users
for each row execute function criar_usuario_app();
