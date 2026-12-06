# App Escola de Música

App Android (Flutter) + banco na nuvem (Supabase) para a escola de música.

## Passo 1: preparar o banco no Supabase

1. Crie uma conta em https://supabase.com e clique em **New project**.
   - Nome: `escola-musica` · Região: **South America (São Paulo)** · anote a senha do banco.
2. No menu lateral, abra **SQL Editor**, clique em **New query**, cole todo o arquivo
   `supabase/migrations/0001_esquema_inicial.sql` e clique em **Run**.
3. Em **Authentication > Users > Add user > Create new user**, crie primeiro o login do dono
   (o primeiro login criado vira "dono"; os seguintes viram "professor").
4. Em **Project Settings > API Keys**, copie a **Publishable key** (começa com `sb_publishable_`),
   e em **Project Settings > Data API** copie a **Project URL**. Elas vão no app no Passo 2.
   Nunca coloque no app a **Secret key**.

## Passo 2: rodar o app

1. Instale o Flutter e o Android Studio: https://docs.flutter.dev/get-started/install (escolha "Android").
   Rode `flutter doctor` até não aparecer nenhum X vermelho.
2. Baixe este repositório e, dentro da pasta, copie `config.example.json` para `config.json`
   e preencha com a URL e a Publishable key do Passo 1. (O `config.json` não vai para o GitHub.)
3. Ligue o celular no cabo USB com a "Depuração USB" ativada (ou abra um emulador no Android Studio) e rode:

   ```
   flutter pub get
   flutter run --dart-define-from-file=config.json
   ```

   Para testar no navegador: `flutter run -d chrome --dart-define-from-file=config.json`.
4. Entre com o login do dono que você criou no Supabase.

## Organização do código

- `lib/main.dart`: liga o app ao Supabase e decide se mostra o login ou a tela inicial.
- `lib/telas/`: uma tela por arquivo (login, tela inicial…).
- `supabase/migrations/`: o banco de dados, em SQL.

## O que o banco já faz

- Tabelas: alunos, responsáveis, interessados (aula experimental), professores, instrumentos,
  salas, planos, matrículas, horários, aulas, presenças, mensalidades e repasses.
- Impede duas aulas na mesma sala, ou com o mesmo professor, no mesmo horário.
- `select gerar_mensalidades('2027-01-01');` cria as mensalidades do mês para as matrículas ativas.
- Ao marcar uma mensalidade como paga, cria o repasse do professor (50%).
- Regras de acesso: o dono vê tudo; o professor vê só os alunos e aulas dele, e nada do financeiro.
