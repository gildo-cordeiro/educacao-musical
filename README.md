# App Escola de Música

App Android (Flutter) + banco na nuvem (Supabase) para a escola de música.

## Passo 1: preparar o banco no Supabase

1. Crie uma conta em https://supabase.com e clique em **New project**.
   - Nome: `escola-musica` · Região: **South America (São Paulo)** · anote a senha do banco.
2. No menu lateral, abra **SQL Editor**, clique em **New query**, cole todo o arquivo
   `supabase/migrations/0001_esquema_inicial.sql` e clique em **Run**.
3. Em **Authentication > Users > Add user > Create new user**, crie primeiro o login do dono
   (o primeiro login criado vira "dono"; os seguintes viram "professor").
4. Em **Project Settings > API**, copie a **Project URL** e a chave **anon public**.
   Elas vão no app no próximo passo (não são secretas, mas não publique a chave `service_role`).

## O que o banco já faz

- Tabelas: alunos, responsáveis, interessados (aula experimental), professores, instrumentos,
  salas, planos, matrículas, horários, aulas, presenças, mensalidades e repasses.
- Impede duas aulas na mesma sala, ou com o mesmo professor, no mesmo horário.
- `select gerar_mensalidades('2027-01-01');` cria as mensalidades do mês para as matrículas ativas.
- Ao marcar uma mensalidade como paga, cria o repasse do professor (50%).
- Regras de acesso: o dono vê tudo; o professor vê só os alunos e aulas dele, e nada do financeiro.
