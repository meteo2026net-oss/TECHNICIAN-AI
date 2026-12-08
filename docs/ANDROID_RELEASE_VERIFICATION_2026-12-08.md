# Android release verification — 2026-12-08

## Verified GitHub Actions run

- Repository: `meteo2026net-oss/TECHNICIAN-AI`
- Source commit: `cd50297118a675c39d511bbd9e8db04b6c787905`
- Workflow run: [47960371836](https://github.com/meteo2026net-oss/TECHNICIAN-AI/actions/runs/47960371836)
- Final result: **success** for both `mobile` and `postgres-drafts`.
- Flutter Analyze: `No issues found`.
- Flutter tests: **376 passed**.
- PostgreSQL 16 ephemeral draft integration: success.
- SQL guard: success.
- Android Debug APK, Release test APK, and Release test AAB build/upload steps: success.

## Downloaded and locally verified release outputs

| Artifact | GitHub artifact ID | Extracted file size | SHA-256 |
|---|---:|---:|---|
| Release test APK | `16123755813` | 53,642,128 bytes | `2850b23d35978696d0b95f1ba1f4c4e1a9262ccbd06b6c236a4f50d5300d46a6` |
| Release test AAB | `16122807700` | 43,755,256 bytes | `db3e55d551a2f643fabadd7e6e78ab71129d6b99dbbe46a53b5a7bfa276f8af1` |

Both files were downloaded from the workflow artifacts, extracted, and checked locally. The APK is recognized as an Android package; the AAB is a ZIP-format Android App Bundle.

## Scope and remaining release gates

- These artifacts use **CI test signing**, not the application owner's production signing key.
- No dedicated Supabase project has been provisioned for TECHNICIAN-AI.
- Files under `supabase/schema/` remain design drafts, not timestamped deployable migrations.
- PostgreSQL CI is an ephemeral test database; it is not a hosted Supabase staging or production deployment.
- No hosted cross-tenant end-to-end test or production backup/restore rehearsal has been completed.
- No AI provider or Edge Function integration is present in the source tree; do not represent AI functionality as implemented.

Production release requires a dedicated approved backend, reviewed migrations applied to staging, hosted authorization/concurrency verification, backup/restore rehearsal, and signing with the owner's production key. Do not reuse another product's Supabase project or place service-role credentials in Flutter.
