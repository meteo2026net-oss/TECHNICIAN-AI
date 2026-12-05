# Supabase setup

No Supabase project has been provisioned specifically for TECHNICIAN AI yet.
The only project visible in the connected account belongs to another product and
is inactive, so it must not be reused for this application.

The SQL under `schema/` is a design draft, not an applied migration.
When a dedicated project is ready:

1. Install and inspect the current Supabase CLI.
2. Run `supabase migration new workshop_core`.
3. Review the draft SQL and move the approved statements into the generated migration.
4. Link the dedicated project and apply migrations through the normal deployment flow.
5. Test RLS with two different authenticated users and the anon role.
6. Run Supabase Security Advisor and fix all relevant findings.

Never put the database password, secret key, or service-role key in this repository
or in a mobile build.
