# Tasks Page Design

## Goal

Redesign the project tasks index page (`/projects/:project_id/tasks`) to match the visual language of the People page and introduce Projectile's first Turbo-powered workflow: a Wunderlist-style Action Text quick-add bar at the top of the list that creates a task on `Enter` and prepends it to the list via Turbo Streams without a full page reload.

## Scope

In scope:
- People-page layout (`data-page-header`, `data-container-size="sm"`, `data-list`, `data-list-item`, `data-list-empty`) on `projects/tasks/index.html.erb`.
- Wunderlist-style single-line Action Text (Lexxy) input bar at the top of the task list for members with `allowed_create_record?`.
- Pressing `Enter` submits the task via Turbo Stream, prepends the new task row to `#tasks`, removes the empty-state message if present, and resets + refocuses the input.
- Each task list item displays the task body linked to `project_task_path(project, record)`.
- Preserving existing HTML and JSON endpoints and authorization rules.

Out of scope (for later iterations):
- Inline completion toggling, due dates, starring, reordering, inline editing, or deletion from the list.
- Real-time Action Cable (`turbo_stream_from`) broadcasts to other sessions/members.

## Architecture & Components

### 1. Page Layout (`app/views/projects/tasks/index.html.erb`)

Mirrors `app/views/projects/people/index.html.erb`:
- `<% content_for(:title, "Tasks · #{@project.name} · Projectile") %>`
- Sticky `<header data-page-header>` with a back link to `project_path(@project)` (using `icon "arrow-left"`) and centered `<h1>Tasks</h1>`.
- `<div data-container-size="sm" data-layout="column" data-gapped="md">` containing:
  1. The quick-add composer partial (`projects/tasks/composer`) when `current_project_membership.allowed_create_record?` is true. Hidden for followers and viewers.
  2. `<ul id="tasks" data-list role="list">` rendering `projects/tasks/task` for each `@records` entry. The `<ul>` is always rendered so Turbo Streams always have a `#tasks` target.
  3. `<p id="tasks-empty" data-list-empty>No tasks yet.</p>` rendered when `@records.empty?`.

### 2. Task List Item (`app/views/projects/tasks/_task.html.erb`)

- Renders `<li id="<%= dom_id(record) %>" data-list-item>`.
- Contains a full-row link (`class="task-row"`) to `project_task_path(project, record)` displaying `record.task.body.to_plain_text.presence || "Untitled task"`.
- Hover and focus-visible states align with `data-list-item` styling in `lists.css`.

### 3. Wunderlist-Style Action Text Composer (`app/views/projects/tasks/_composer.html.erb`, `app/assets/stylesheets/tasks.css`, `app/javascript/controllers/task_composer_controller.js`)

- Form posts to `project_tasks_path(project)` with `model: Task.new`.
- Wrapped in a tactile Wunderlist-style bar (`.task-composer`) with:
  - A leading `+` icon (`icon "plus"`, `aria-hidden="true"`).
  - `form.rich_text_area :body, toolbar: false, attachments: false, "single-line": true, placeholder: "Add a task..."`.
- Styling in `app/assets/stylesheets/tasks.css` (using existing tokens from `variables.css` and `lists.css`):
  - Matches the border radius and elevation language of `data-list-item`, using a distinct recessed/input-like surface so it reads clearly as an input bar above the list.
  - Strips `<lexxy-editor>`'s outer border, shadow, and multi-line min-height inside `.task-composer` so the whole bar acts as a single unified control with `:focus-within` showing the accent focus ring.
- Stimulus controller `task_composer_controller.js`:
  - Listens for `keydown` (capture or direct on the editor) for `Enter` without modifiers (`shiftKey`, `ctrlKey`, `altKey`, `metaKey`) and not during IME composition (`isComposing`).
  - Checks whether the editor has non-whitespace text; if blank, prevents submission and does nothing.
  - Otherwise calls `this.element.requestSubmit()` so Turbo handles the submission with `Accept: text/vnd.turbo-stream.html`.
  - Listens for `turbo:submit-end`: when `event.detail.success` is true, clears the Lexxy editor (`editor.value = ""`) and restores focus to it for rapid-fire task entry.

### 4. Controller & Turbo Stream (`app/controllers/projects/tasks_controller.rb`, `app/views/projects/tasks/create.turbo_stream.erb`)

- `Projects::TasksController#create`:
  - For `format.turbo_stream`: if `@task.body.to_plain_text.blank?`, responds with `head :unprocessable_entity` without saving (avoiding empty tasks from the quick-add bar while keeping existing model behavior and tests intact).
  - Otherwise saves `@record` and renders `projects/tasks/create.turbo_stream.erb`:
    - `turbo_stream.prepend "tasks", partial: "projects/tasks/task", locals: { project: @project, record: @record }`
    - `turbo_stream.remove "tasks-empty"`
  - Existing `format.html` (redirect to `project_task_path`) and `format.json` (201 Created + Location header) remain unchanged.

## Error Handling & Edge Cases

- **Blank input:** Guarded on both client (Stimulus skips submit if trimmed text is empty) and server (`format.turbo_stream` returns `422 Unprocessable Entity` without creating a record).
- **Read-only members (followers/viewers):** Composer is not rendered; server-side `require_project_permission :allowed_create_record?` continues returning `403 Forbidden`.
- **Empty list → first task:** `#tasks` exists from initial render, so `prepend "tasks"` inserts the first `<li>` and `remove "tasks-empty"` removes the empty-state paragraph cleanly.
- **IME composition:** Pressing `Enter` to confirm an IME candidate (`event.isComposing`) does not submit the form.

## Testing

- **Integration tests (`test/controllers/projects/tasks_controller_test.rb`):**
  - Update index assertions for the inline composer (present for creators/contributors, absent for followers/viewers).
  - Verify Turbo Stream `POST /projects/:id/tasks` creates the task, returns `turbo-stream` with `prepend` to `tasks` and `remove` of `tasks-empty`, and rejects blank bodies with `422`.
- **System test (`test/system/tasks_test.rb`):**
  - Sign in, visit a project's tasks page with no tasks, type a task in the Lexxy composer, press `Enter`, and verify the task appears in `#tasks`, `#tasks-empty` disappears, the composer clears for immediate entry of a second task, and no full page reload occurs.
