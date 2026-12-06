# 0007. Portuguese names for the domain

- Status: Accepted
- Date: 2026-12-06

## Context

The school, its owner and the developer speak Portuguese. Business terms (matrícula, mensalidade,
repasse, responsável) have no exact English equivalent. The repository and documentation are in English.

## Decision

- Database tables, columns, functions, and Dart files/classes for the domain use Portuguese names.
- The app's screens are in Brazilian Portuguese.
- Documentation, ADRs and the repository name are in English.

## Consequences

- Code matches the words the owner uses, which makes requirements easy to map.
- The codebase mixes languages (Dart/Flutter APIs in English, domain in Portuguese); this is intentional.
