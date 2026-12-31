# Workflow

1. **One branch per task**, created from `main` (e.g. `enrollments-and-invoices`).
2. Claude writes the code in the cloud, runs the review agents (`code-reviewer` and `docs-reviewer`
   in `.claude/agents/`), fixes what they find, and **pushes the branch and opens the PR**.
3. You can review locally while the checks run:

   ```
   cd ~/projetos/educacao-musical
   git fetch
   git switch <branch>
   git pull
   code .
   ```

   In VS Code, the **Source Control** panel (Ctrl+Shift+G) and **GitLens/Timeline** show what changed.
   To compare with `main` in the terminal: `git diff main...<branch>`.
   Run the app (see [apps/mobile/docs/how-to-run.md](../apps/mobile/docs/how-to-run.md)) to try it, or install the branch's APK on your phone
   (**Actions > Android APK > Run workflow** on that branch, then that run's **Artifacts**; see [apps/mobile/docs/android-apk.md](../apps/mobile/docs/android-apk.md)).
4. Ask for changes in the chat. A screen that changes how it looks is shown to you as a design first, and you approve it before it is built.
5. Claude merges the **pull request** when its checks are green (you allowed it on 2026-12-31), after waiting for any deploy that is running. When it changes code or migrations,
   the **Checks** workflow runs analysis and tests on it ([ADR 0025](adr/0025-checks-on-pull-requests.md)), and **API checks** builds and tests the API, and builds and starts its native image, when it changes `apps/api/` or migrations ([apps/api/README.md](../apps/api/README.md#tests)): merge when they are green.
   If it has a new migration, merging applies it to Supabase ([migrations.md](migrations.md)).
6. Decisions that shape the project get an **ADR** in `docs/adr/`.

## Git cheat sheet

| Command | What it does |
|---------|--------------|
| `git status` | Shows the current branch and changed files. |
| `git fetch` | Downloads news from GitHub without changing your files. |
| `git switch <branch>` | Moves to a branch. |
| `git pull` | Updates the current branch with GitHub. |
| `git log --oneline -10` | Last 10 commits. |
| `git diff main...<branch>` | Everything the branch changes compared to `main`. |
| `git stash` | Puts your uncommitted changes aside (bring back with `git stash pop`). |
| `git restore <file>` | Discards your uncommitted changes in a file. |
