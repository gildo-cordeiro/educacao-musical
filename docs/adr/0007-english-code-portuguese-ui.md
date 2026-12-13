# 0007. English code, Portuguese UI

- Status: Accepted
- Date: 2026-12-06

## Context

The school, its owner and the developer speak Portuguese, and the app's users only read Portuguese.
The repository is named in English, and the developer wants the codebase to follow common practice.

## Decision

- Code, database (tables, columns, functions, enums), file names, comments, docs and ADRs are in English.
- Everything the user sees is in Brazilian Portuguese: screen texts, error messages raised by the
  database, and seed data such as instrument and plan names.
- Business terms map as: aluno → student, responsável → guardian, interessado → lead,
  matrícula → enrollment, horário → slot, aula → lesson, presença → attendance,
  mensalidade → invoice, repasse → payout, administrador (formerly dono) → owner, professor → teacher.

## Consequences

- One language in the code, consistent with Dart/Flutter and Supabase APIs.
- The mapping above must be used consistently; new terms get added here or in the README glossary.
- Translating the UI later (if ever) would need extracting strings; not planned.
