# Posts & Dashboard Timeline Design

## Goal

Introduce a `Post` recordable entity that appears in the project Dashboard timeline (`projects#show`), with an inline Action Text composer that prepends new posts via Turbo Streams, special author-avatar post cards, per-post discussions (`Discussable`), and per-user favorites (`Favoritable`).

## Data Model

- Table `posts` with timestamps only (body stored in Action Text).
- `Post` (`app/models/post.rb`): `include Recordable`, `has_rich_text :body`.
- `Record` (`app/models/record.rb`): `delegated_type :recordable, types: %w[ Task Note Post ], dependent: :destroy`.

## Routes & Controllers

- `config/routes.rb`: under `resources :projects` → `scope module: :projects`, add `resources :posts, only: %i[ show create edit update destroy ]`.
- `Projects::PostsController`:
  - Uses `ProjectScoped`, `require_project_member`, `allowed_create_record?` on `create`, `allowed_update_record?` on `edit`/`update`, `allowed_destroy_record?` on `destroy`.
  - `create`: rejects blank plain-text body with `422` for Turbo Streams; renders `create.turbo_stream.erb` (prepend to `#posts`, remove `#posts-empty`), HTML redirect to `project_path(@project)`, or JSON `201 Created`.
  - `destroy`: deletes `@record`; renders `destroy.turbo_stream.erb` (remove `dom_id(@record)`), HTML redirect to `project_path(@project)`, or JSON `204 No Content`.
- `ProjectsController#show`:
  - Loads `@posts` (with `:favorites`, `user: :avatar_attachment`, `recordable: :rich_text_body`) and `@post_message_counts` when `current_project_membership` is present.

## Dashboard & Post Cards

- `projects/show.html.erb`:
  - Sticky `data-page-header` with back link to `projects_path`, centered `<h1><%= @project.name %></h1>`, and `Leave` button for non-creator members.
  - `data-container-size="sm"` containing a compact project summary (avatar, description, `Members: N` or `Join project` button), inline Post composer (`projects/posts/_composer.html.erb`, shown when `allowed_create_record?`), and `<ul id="posts" data-list role="list">` + `#posts-empty`.
- `projects/posts/_post.html.erb`:
  - `<li id="<%= dom_id(record) %>" data-list-item class="post-card">` with author avatar + name + timestamp + live `projects/favorites/button`, full rich-text body, and footer with `Discussion` link (with count) and shared square trash delete button (`allowed_destroy_record?`).
- `app/javascript/controllers/post_composer_controller.js`:
  - Clears the Lexxy editor on successful `turbo:submit-end`, ignores blank submission on `submit`, and supports `Cmd+Enter` / `Ctrl+Enter` to post.
