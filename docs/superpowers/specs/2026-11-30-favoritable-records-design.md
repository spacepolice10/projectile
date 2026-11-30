# Favoritable Records Design

## Goal

Introduce a polymorphic `Favoritable` concern for `Record` allowing any project member to favorite or unfavorite records for themselves via singular resource verb routes (`POST` / `DELETE`), updating only the isolated favorite heart `<turbo-frame>` rather than re-rendering the entire task row.

## Data Model & Concern

- **Table `favorites`:**
  - `user_id` (foreign key to `users`, `null: false`)
  - `favoritable` polymorphic (`favoritable_type`, `favoritable_id`, `null: false`)
  - `timestamps`
  - Unique composite index on `[:user_id, :favoritable_type, :favoritable_id]`
- **`Favorite` (`app/models/favorite.rb`):**
  - `belongs_to :user`
  - `belongs_to :favoritable, polymorphic: true`
- **`Favoritable` (`app/models/concerns/favoritable.rb`):**
  - `has_many :favorites, as: :favoritable, dependent: :destroy`
  - `favorited_by?(user)` — checks in-memory when `favorites.loaded?` to avoid N+1 queries on preloaded lists, otherwise `favorites.exists?(user: user)`.
- **`Record` & `User`:**
  - `Record` includes `Favoritable`.
  - `User` has `has_many :favorites, dependent: :destroy`.
  - `Projects::TasksController#index` includes `:favorites` on `@records`.

## Routes & Controller

- Under `resources :projects` → `scope module: :projects` → `resources :records, only: []`:
  - `resource :favorite, only: %i[ create destroy ]`
- `Projects::FavoritesController`:
  - `include ProjectScoped`, `before_action :require_project_member`, `before_action :set_record` (`@project.records.find(params[:record_id])`).
  - `create`: `@record.favorites.find_or_create_by!(user: Current.user)` → `format.turbo_stream`, `format.html` (redirect back or tasks), `format.json` (`201 Created`).
  - `destroy`: `@record.favorites.where(user: Current.user).destroy_all` → `format.turbo_stream`, `format.html` (redirect back or tasks), `format.json` (`204 No Content`).

## Isolated Turbo Frame & Visuals

- `app/views/projects/favorites/_button.html.erb` wraps only the favorite button in `<turbo-frame id="<%= dom_id(record, :favorite) %>">`.
  - Favorited: `DELETE project_record_favorite_path(project, record)` with `icon "heart-filled"` in warm coral-red (`--color-negative`).
  - Not favorited: `POST project_record_favorite_path(project, record)` with `icon "heart"` in muted ink.
- `app/views/projects/favorites/create.turbo_stream.erb` and `destroy.turbo_stream.erb` replace `dom_id(@record, :favorite)` with `projects/favorites/button`.
- `app/views/projects/tasks/_task_row.html.erb` renders `projects/favorites/button` in place of the disabled placeholder heart button.

## Testing

- `test/controllers/projects/favorites_controller_test.rb`: Turbo Stream create/destroy targeting `dom_id(record, :favorite)`, per-user isolation, idempotency, follower/viewer access, non-member `403`, cross-project `404`, and JSON API responses.
- `test/system/tasks_test.rb`: browser toggle of the favorite heart button without page reload and without replacing the surrounding task row DOM node.
