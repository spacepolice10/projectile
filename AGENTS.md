# Projectile — agent instructions

## Comments

- Do not add comments unless the case is highly specific (non-obvious invariants, workarounds, or constraints the code cannot express on its own).

## Testing

Test product behavior, not the framework.

- Do not write tests unless covering a complex user-behavior scenario—never for isolated methods alone.
- Write tests for meaningful, complete business workflows that exercise multiple steps, state transitions, user roles, or interactions between application components.
- Prefer Rails integration tests (`web/test/integration/`) for these workflows. Use system tests when browser interaction or client-side behavior is essential. Use focused lower-level tests only for complex application-specific logic that cannot be adequately covered by a workflow.
- Do not write standalone tests for basic CRUD, attribute presence, default values, standard validations, associations, generated routes, or other behavior already guaranteed by Rails and its dependencies.
- Cover authorization, privacy, ownership boundaries, and data integrity as part of realistic workflows. Do not omit a meaningful security or business-rule regression just because it involves a basic operation.
- Combine related checks into coherent scenarios. Avoid duplicated coverage across model, controller, integration, and system tests. Remove redundant scaffold tests when introducing workflow coverage.
- Examples: a contributor is invited to a private project and loses access when removed; a public project becomes private and existing members keep access until they leave or are removed; a contributor attempts unauthorized changes and the creator deletes the project without affecting unrelated projects.
- Run the relevant tests before considering a change verified. Report failures or an unavailable test environment explicitly; do not claim passing tests without execution evidence.

Run Rails commands from `web/`. For the full test suite, use `bin/rails test`; for browser-dependent scenarios, use `bin/rails test:system`.

## Completing changes

- When asked to implement behavior like Dotted, inspect the complete relevant workflow in `../dotted/web/`, including controllers, models, mailers, jobs, configuration, and account setup. Match the requested user behavior through Projectile's normal entry points.
- For email sign-in, confirming a valid code for a new address must create the account and its personal project atomically; requesting a code alone must not create either. Verify first-time registration, repeat sign-in, and invalid input.
- Diagnose reported failures using the actual request logs and local database before changing code. Fix missing application behavior at its source. Manually creating one user's account does not fulfill automatic registration.
- Verify development tooling against the running local app and the terminal the user is using. For console email codes, request a code through the app and confirm it appears in the server terminal.
- Before declaring completion, check the user's exact scenario, including fresh accounts and existing local state. State explicitly when verification covers only an isolated test environment.
