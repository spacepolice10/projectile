# Sign-in Pages Design Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Restyle both steps of the email sign-in flow (`authentication/new` and `authentications/confirmations/new`) using Projectile's `[data-form]` card pattern and add shared standalone viewport centering in `form.css`.

**Architecture:** Reuse the existing `[data-form]` component and `data-layout`/`data-gapped`/`data-intent`/`data-width` primitives from `projects/_form.html.erb`, `projects/invitations/_form.html.erb`, and `invitation_acceptances/show.html.erb`. Extend `form.css` with `inline-size: min(100%, var(--container-sm))` and a `:where(body > main:has(> [data-form]))` rule so standalone form pages center vertically with comfortable viewport padding.

**Tech Stack:** Ruby on Rails (ERB views), modern CSS (`@layer components`, `:where()`, `:has()`, `100dvh`, `safe center`), Minitest (`bin/rails test`).

## Global Constraints

- Scope is strictly `web/app/assets/stylesheets/form.css`, `web/app/views/authentication/new.html.erb`, and `web/app/views/authentications/confirmations/new.html.erb`.
- No controller, model, route, mailer, or copy changes.
- Preserve `[role="alert"]` for validation errors and `autocomplete="one-time-code"` / alphanumeric code input on confirmation (do not add `inputmode="numeric"`).
- Run Rails commands from `web/`.

---

### Task 1: Update `form.css` for consistent card width and standalone viewport centering

**Files:**
- Modify: `web/app/assets/stylesheets/form.css:1-15`

- [ ] **Step 1: Update `[data-form]` inline-size and add `:where(body > main:has(> [data-form]))` rule**

In `web/app/assets/stylesheets/form.css`:
- Replace `max-inline-size: var(--container-sm);` with `inline-size: min(100%, var(--container-sm));` inside `:where([data-form])`.
- Add `:where(body > main:has(> [data-form]))` inside `@layer components`:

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

- [ ] **Step 2: Commit**

```bash
git add web/app/assets/stylesheets/form.css
git commit -m "Center standalone form pages and stabilize form card width"
```

---

### Task 2: Update sign-in and code confirmation views

**Files:**
- Modify: `web/app/views/authentication/new.html.erb`
- Modify: `web/app/views/authentications/confirmations/new.html.erb`
- Test: `web/test/controllers/authentication_controller_test.rb`

- [ ] **Step 1: Update `web/app/views/authentication/new.html.erb`**

```erb
<% content_for(:title, "Sign in · Projectile") %>

<main>
  <%= form_with url: authentication_path, data: { form: true, layout: "column", gapped: "md" } do |form| %>
    <header>
      <h1>Sign in to Projectile</h1>
    </header>

    <% if @auth_code&.errors&.any? %>
      <ul role="alert">
        <% @auth_code.errors.full_messages.each do |message| %>
          <li><%= message %></li>
        <% end %>
      </ul>
    <% end %>

    <div data-layout="column" data-gapped="sm">
      <%= form.label :email_address, "Email address" %>
      <%= form.email_field :email_address, required: true, autofocus: true, autocomplete: "username", maxlength: 254, placeholder: "name@example.com", value: params[:email_address] %>
    </div>

    <%= form.submit "Send sign-in code", data: { intent: "accent", width: "full" } %>
  <% end %>
</main>
```

- [ ] **Step 2: Update `web/app/views/authentications/confirmations/new.html.erb`**

```erb
<% content_for(:title, "Enter code · Projectile") %>

<main>
  <%= form_with url: authentication_confirmation_path, data: { form: true, layout: "column", gapped: "md" } do |form| %>
    <header>
      <h1>Check your email</h1>
    </header>

    <p>If you have a Projectile account, you’ll receive a one-time sign-in code.</p>

    <div data-layout="column" data-gapped="sm">
      <%= form.label :code, "Sign-in code" %>
      <%= form.text_field :code, required: true, autofocus: true, autocomplete: "one-time-code", maxlength: AuthCode::CODE_LENGTH %>
    </div>

    <div data-layout="column" data-gapped="sm">
      <%= form.submit "Verify code", data: { intent: "accent", width: "full" } %>
      <%= link_to "Request a new code", new_authentication_path, data: { intent: "secondary", width: "full" } %>
    </div>
  <% end %>
</main>
```

- [ ] **Step 3: Run tests from `web/`**

Run: `bin/rails test`
Expected: All tests pass, including `AuthenticationControllerTest`.

- [ ] **Step 4: Commit**

```bash
git add web/app/views/authentication/new.html.erb web/app/views/authentications/confirmations/new.html.erb
git commit -m "Style sign-in and code confirmation pages with form card"
```
