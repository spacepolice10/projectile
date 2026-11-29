# Sign-in pages design

## Goal

Update both steps of the email sign-in flow (`authentication/new` and `authentications/confirmations/new`) to use Projectile's `[data-form]` card pattern, matching the invitation form (`projects/invitations/_form.html.erb`), project form (`projects/_form.html.erb`), and invitation acceptance page (`invitation_acceptances/show.html.erb`), with proper viewport centering and padding for standalone form pages.

## Scope

- `web/app/views/authentication/new.html.erb` — email address entry
- `web/app/views/authentications/confirmations/new.html.erb` — one-time code verification
- `web/app/assets/stylesheets/form.css` — `[data-form]` sizing and standalone `<main>` framing

No controller, model, route, mailer, or copy changes are in scope.

## Views

### 1. Email entry (`web/app/views/authentication/new.html.erb`)

- Keep `<% content_for(:title, "Sign in · Projectile") %>`.
- Wrap the form in `<main>` with `<%= form_with url: authentication_path, data: { form: true, layout: "column", gapped: "md" } do |form| %>`.
- Card header: `<header><h1>Sign in to Projectile</h1></header>` (no close link, matching `invitation_acceptances/show.html.erb`).
- Validation errors: when `@auth_code&.errors&.any?`, render `<ul role="alert">` with one `<li>` per full message, matching `projects/_form.html.erb` and `projects/invitations/_form.html.erb` while preserving `[role=alert]` semantics.
- Field group: `<div data-layout="column" data-gapped="sm">` containing:
  - `<%= form.label :email_address, "Email address" %>`
  - `<%= form.email_field :email_address, required: true, autofocus: true, autocomplete: "username", maxlength: 254, placeholder: "name@example.com", value: params[:email_address] %>`
- Primary action: `<%= form.submit "Send sign-in code", data: { intent: "accent", width: "full" } %>`.

### 2. Code verification (`web/app/views/authentications/confirmations/new.html.erb`)

- Keep `<% content_for(:title, "Enter code · Projectile") %>`.
- Wrap the form in `<main>` with `<%= form_with url: authentication_confirmation_path, data: { form: true, layout: "column", gapped: "md" } do |form| %>`.
- Card header: `<header><h1>Check your email</h1></header>`.
- Helper copy: `<p>If you have a Projectile account, you’ll receive a one-time sign-in code.</p>`.
- Field group: `<div data-layout="column" data-gapped="sm">` containing:
  - `<%= form.label :code, "Sign-in code" %>`
  - `<%= form.text_field :code, required: true, autofocus: true, autocomplete: "one-time-code", maxlength: AuthCode::CODE_LENGTH %>` (alphanumeric `A-Z0-9`, so no `inputmode="numeric"`).
- Actions group: `<div data-layout="column" data-gapped="sm">` containing:
  - `<%= form.submit "Verify code", data: { intent: "accent", width: "full" } %>`
  - `<%= link_to "Request a new code", new_authentication_path, data: { intent: "secondary", width: "full" } %>`

## Styles (`web/app/assets/stylesheets/form.css`)

1. Ensure `[data-form]` fills up to `--container-sm` inside flex column containers:
   - Replace `max-inline-size: var(--container-sm);` with `inline-size: min(100%, var(--container-sm));` so single-field cards maintain consistent width instead of shrinking to intrinsic content width when `margin-inline: auto` is applied inside a flex column.
2. Add standalone form page framing inside `@layer components`:
   ```css
   :where(body > main:has(> [data-form])) {
     display: flex;
     flex-direction: column;
     justify-content: safe center;
     min-block-size: 100dvh;
     padding-block: var(--space-v-4);
     padding-inline: var(--space-h);
   }
   ```
   - Mirrors `.project-content > main:has(> [data-form])` for pages rendered directly under `<body>` (both sign-in pages and `invitation_acceptances/show.html.erb`).
   - Uses `100dvh` and `safe center` so tall viewports center cleanly while short viewports remain scrollable from the top without clipping.
   - Does not affect `.project-content > main` inside authenticated project views.

## Verification

- Run `bin/rails test` in `web/` (specifically verifying `AuthenticationControllerTest` and the full test suite).
- Visually inspect both sign-in pages and validation error states in the local app across desktop and mobile viewports.
