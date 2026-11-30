# Tasks Page Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Redesign the project tasks index page to match the People page layout and add a Wunderlist-style Action Text (Lexxy) quick-add bar that creates tasks on `Enter` and updates the list via Turbo Streams.

**Architecture:** The tasks index mirrors `projects/people/index.html.erb` (`data-page-header`, `data-container-size="sm"`, `data-list`, `data-list-item`, `data-list-empty`). A single-line Lexxy Action Text composer at the top of the list uses a small Stimulus controller (`task-composer`) to submit on `Enter` and reset/refocus after successful Turbo submission, while `Projects::TasksController#create` responds to `format.turbo_stream` by prepending the new task row to `#tasks` and removing `#tasks-empty`.

**Tech Stack:** Rails 8.1, Action Text + Lexxy (`lexxy` 1.0.4), Hotwire Turbo Streams (`turbo-rails`), Stimulus (`stimulus-rails`), Propshaft CSS with `@layer` tokens (`variables.css`, `lists.css`), Minitest + Capybara/Selenium system tests.

## Global Constraints

- Follow `docs/superpowers/specs/2026-11-30-tasks-page-design.md`.
- Keep existing `format.html` and `format.json` behavior and authorization rules intact.
- Do not add a model presence validation on `Task#body` (existing `RecordTest` tests create `Task.new` without a body); guard blank bodies in the Turbo Stream flow on both client and server.
- Hide the quick-add composer for roles without `allowed_create_record?` (followers, viewers).
- Use logical CSS properties (`inline`/`block`), `oklch()` / `color-mix(in oklch, ...)`, `@media (hover: hover) and (pointer: fine)` for `:hover`, and `:focus-visible` / `:focus-within` with `outline` (never `outline: none`).
- Do not add comments unless explaining a non-obvious invariant or workaround.

---

### Task 1: Tasks page layout, partials, and Turbo Stream create endpoint

**Files:**
- Modify: `web/app/controllers/projects/tasks_controller.rb:24-42`
- Create: `web/app/views/projects/tasks/_header.html.erb`
- Create: `web/app/views/projects/tasks/_task.html.erb`
- Create: `web/app/views/projects/tasks/_composer.html.erb`
- Create: `web/app/views/projects/tasks/create.turbo_stream.erb`
- Modify: `web/app/views/projects/tasks/index.html.erb`
- Test: `web/test/controllers/projects/tasks_controller_test.rb`

**Interfaces:**
- Consumes: `data-page-header`, `data-container-size="sm"`, `data-list`, `data-list-item`, `data-list-empty`, `icon` helper, `current_project_membership.allowed_create_record?`.
- Produces:
  - `#tasks` (`<ul id="tasks" data-list role="list">`) and `#tasks-empty` (`<p id="tasks-empty" data-list-empty>`).
  - `projects/tasks/_task.html.erb` expecting locals `project:` and `record:`, rendering `<li id="<%= dom_id(record) %>" data-list-item>` with `<a class="task-row">`.
  - `projects/tasks/_composer.html.erb` expecting local `project:`, rendering `<form class="task-composer" data-controller="task-composer" data-action="turbo:submit-end->task-composer#reset">` containing `<lexxy-editor>` with `data-task-composer-target="editor"` and `data-action="keydown->task-composer#submitOnEnter"`.
  - `POST /projects/:project_id/tasks` responding to `Accept: text/vnd.turbo-stream.html` with `200 OK` (prepend to `tasks`, remove `tasks-empty`) or `422 Unprocessable Entity` when body plain text is blank.

- [ ] **Step 1: Update integration tests in `web/test/controllers/projects/tasks_controller_test.rb`**

Update the existing index assertion (replacing the old `new_project_task_path` link check with the inline composer check) and add a Turbo Stream workflow test covering creation, empty-state removal, blank-body rejection, and read-only role composer visibility.

In `web/test/controllers/projects/tasks_controller_test.rb`:
1. In `test "creates reads updates completes reopens and deletes a task"`, replace:
```ruby
    get project_tasks_path(@project)
    assert_response :success
    assert_select "a[href=?]", new_project_task_path(@project)
```
with:
```ruby
    get project_tasks_path(@project)
    assert_response :success
    assert_select "form.task-composer[action=?]", project_tasks_path(@project)
    assert_select "#tasks-empty", text: "No tasks yet."
```
2. In `test "tasks remain read-only after a follower becomes a viewer"`, replace:
```ruby
    get project_tasks_path(@project)
    assert_response :success
    assert_select "a[href=?]", new_project_task_path(@project), count: 0
```
with:
```ruby
    get project_tasks_path(@project)
    assert_response :success
    assert_select "form.task-composer", count: 0
```
3. Add a new test inside `Projects::TasksControllerTest`:
```ruby
  test "creates a task via turbo stream and ignores blank bodies" do
    assert_no_difference [ "Record.count", "Task.count" ] do
      post project_tasks_path(@project),
           params: { task: { body: "<p>   </p>" } },
           as: :turbo_stream
      assert_response :unprocessable_entity
    end

    assert_difference [ "Record.count", "Task.count" ], 1 do
      post project_tasks_path(@project),
           params: { task: { body: "<p>Buy milk</p>" } },
           as: :turbo_stream
    end

    record = @project.records.tasks.sole
    assert_response :success
    assert_equal Mime[:turbo_stream].to_s, response.media_type
    assert_select "turbo-stream[action='prepend'][target='tasks']" do
      assert_select "li##{dom_id(record)}[data-list-item] a.task-row[href=?]", project_task_path(@project, record), text: "Buy milk"
    end
    assert_select "turbo-stream[action='remove'][target='tasks-empty']"
  end
```

- [ ] **Step 2: Run the controller test to verify it fails**

Run from `web/`:
```bash
bin/rails test test/controllers/projects/tasks_controller_test.rb
```
Expected: FAIL (`form.task-composer` not found and `as: :turbo_stream` fails with `ActionController::UnknownFormat` or missing assertions).

- [ ] **Step 3: Update `Projects::TasksController#create` for Turbo Streams**

Update `web/app/controllers/projects/tasks_controller.rb`:

```ruby
  def create
    @task = Task.new(task_params)
    @record = @project.records.new(user: Current.user, recordable: @task)

    if request.format.turbo_stream? && @task.body.to_plain_text.blank?
      head :unprocessable_entity
      return
    end

    if @record.save
      respond_to do |format|
        format.turbo_stream
        format.html { redirect_to project_task_path(@project, @record), notice: "Task created.", status: :see_other }
        format.json do
          response.set_header("Location", project_task_url(@project, @record))
          render :show, status: :created
        end
      end
    else
      respond_to do |format|
        format.turbo_stream { head :unprocessable_entity }
        format.html { render :new, status: :unprocessable_entity }
        format.json { render json: @record.errors, status: :unprocessable_entity }
      end
    end
  end
```

- [ ] **Step 4: Create the tasks header, task row, composer, and turbo stream views**

Create `web/app/views/projects/tasks/_header.html.erb`:
```erb
<header data-page-header>
  <%= link_to project_path(project), data: { intent: "secondary", size: "sm" }, aria: { label: "Back to #{project.name}" } do %>
    <%= icon "arrow-left" %>
  <% end %>
  <h1>Tasks</h1>
</header>
```

Create `web/app/views/projects/tasks/_task.html.erb`:
```erb
<li id="<%= dom_id(record) %>" data-list-item>
  <%= link_to project_task_path(project, record), class: "task-row" do %>
    <span class="task-body"><%= record.task.body.to_plain_text.presence || "Untitled task" %></span>
  <% end %>
</li>
```

Create `web/app/views/projects/tasks/_composer.html.erb`:
```erb
<%= form_with model: Task.new,
              url: project_tasks_path(project),
              class: "task-composer",
              data: {
                controller: "task-composer",
                action: "turbo:submit-end->task-composer#reset"
              } do |form| %>
  <span class="task-composer-icon" aria-hidden="true"><%= icon "plus" %></span>
  <%= form.rich_text_area :body,
        toolbar: false,
        attachments: false,
        "single-line": true,
        placeholder: "Add a task...",
        aria: { label: "Add a task" },
        data: {
          task_composer_target: "editor",
          action: "keydown->task-composer#submitOnEnter"
        } %>
<% end %>
```

Create `web/app/views/projects/tasks/create.turbo_stream.erb`:
```erb
<%= turbo_stream.prepend "tasks", partial: "projects/tasks/task", locals: { project: @project, record: @record } %>
<%= turbo_stream.remove "tasks-empty" %>
```

Replace `web/app/views/projects/tasks/index.html.erb`:
```erb
<% content_for(:title, "Tasks · #{@project.name} · Projectile") %>

<main>
  <%= render "projects/tasks/header", project: @project %>

  <div data-container-size="sm" data-layout="column" data-gapped="md">
    <% if current_project_membership.allowed_create_record? %>
      <%= render "projects/tasks/composer", project: @project %>
    <% end %>

    <ul id="tasks" data-list role="list">
      <%= render partial: "projects/tasks/task", collection: @records, as: :record, locals: { project: @project } %>
    </ul>

    <% if @records.empty? %>
      <p id="tasks-empty" data-list-empty>No tasks yet.</p>
    <% end %>
  </div>
</main>
```

- [ ] **Step 5: Run the controller and full test suite to verify Task 1 passes**

Run from `web/`:
```bash
bin/rails test test/controllers/projects/tasks_controller_test.rb
```
Expected: PASS (0 failures, 0 errors).

- [ ] **Step 6: Commit Task 1**

```bash
git add web/app/controllers/projects/tasks_controller.rb \
        web/app/views/projects/tasks/index.html.erb \
        web/app/views/projects/tasks/_header.html.erb \
        web/app/views/projects/tasks/_task.html.erb \
        web/app/views/projects/tasks/_composer.html.erb \
        web/app/views/projects/tasks/create.turbo_stream.erb \
        web/test/controllers/projects/tasks_controller_test.rb
git commit -m "Redesign tasks index page with Turbo Stream task creation"
```

---

### Task 2: Wunderlist-style Action Text composer styling, Stimulus controller, and browser system test

**Files:**
- Create: `web/app/assets/stylesheets/tasks.css`
- Create: `web/app/javascript/controllers/task_composer_controller.js`
- Create: `web/test/system/tasks_test.rb`

**Interfaces:**
- Consumes: `.task-composer`, `.task-composer-icon`, `.task-row`, `.task-body`, `data-controller="task-composer"`, `data-task-composer-target="editor"`, `data-action="keydown->task-composer#submitOnEnter"`, `data-action="turbo:submit-end->task-composer#reset"` from Task 1.
- Produces: Styled Wunderlist-style input bar and task rows, keyboard Enter-to-submit + auto-reset/refocus behavior, and end-to-end browser verification.

- [ ] **Step 1: Write the failing browser system test in `web/test/system/tasks_test.rb`**

Create `web/test/system/tasks_test.rb`:
```ruby
require "test_helper"
require "action_dispatch/system_test_case"

module CapybaraChromeStorageReset
  def reset!
    super
  rescue Selenium::WebDriver::Error::InvalidArgumentError => error
    raise unless error.message.include?("not a valid URL")
  end
end
Capybara::Selenium::Driver::ChromeDriver.prepend(CapybaraChromeStorageReset)

class TasksTest < ActionDispatch::SystemTestCase
  driven_by :selenium, using: :headless_chrome, screen_size: [ 1200, 900 ]

  test "adding tasks with enter updates the list via turbo without reloading" do
    owner = users(:one)
    project = owner.projects.create!(name: "Workspace")

    visit new_authentication_path
    cookie_jar = ActionDispatch::TestRequest.create.cookie_jar
    cookie_jar.signed[:session_id] = owner.sessions.create!.id
    page.driver.browser.manage.add_cookie(name: "session_id", value: cookie_jar[:session_id])

    visit project_tasks_path(project)
    assert_selector "#tasks-empty", text: "No tasks yet."

    page.execute_script("window.__tasksPageMarker = 'same-document'")

    editor = find("form.task-composer .lexxy-editor__content")
    editor.click
    editor.send_keys("   ", :enter)
    assert_selector "#tasks-empty", text: "No tasks yet."
    assert_no_selector "#tasks li"

    editor.send_keys("Buy groceries", :enter)
    assert_selector "#tasks li[data-list-item] a.task-row", text: "Buy groceries"
    assert_no_selector "#tasks-empty"
    assert_equal "same-document", page.evaluate_script("window.__tasksPageMarker")

    editor = find("form.task-composer .lexxy-editor__content")
    assert_equal "", editor.text.strip

    editor.send_keys("Call dentist", :enter)
    assert_selector "#tasks li[data-list-item]", count: 2
    assert_selector "#tasks li[data-list-item]:first-child a.task-row", text: "Call dentist"
    assert_equal "same-document", page.evaluate_script("window.__tasksPageMarker")
  end
end
```

- [ ] **Step 2: Run the system test to verify it fails**

Run from `web/`:
```bash
bin/rails test:system test/system/tasks_test.rb
```
Expected: FAIL (pressing Enter does not submit the form because `task_composer_controller.js` does not exist yet).

- [ ] **Step 3: Create `web/app/javascript/controllers/task_composer_controller.js`**

Create `web/app/javascript/controllers/task_composer_controller.js`:
```javascript
import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = [ "editor" ]

  submitOnEnter(event) {
    if (event.key !== "Enter") return
    if (event.isComposing || event.shiftKey || event.ctrlKey || event.altKey || event.metaKey) return

    event.preventDefault()

    const text = this.editorTarget.editorContentElement?.textContent ?? ""
    if (text.trim().length === 0) return

    this.element.requestSubmit()
  }

  reset(event) {
    if (!event.detail.success) return

    this.editorTarget.value = ""
    this.editorTarget.focus()
  }
}
```

- [ ] **Step 4: Create `web/app/assets/stylesheets/tasks.css`**

Create `web/app/assets/stylesheets/tasks.css`:
```css
@layer components {
  .task-composer {
    --_composer-padding: var(--space-v-half);
    --_composer-radius: calc(var(--radius-sm) + var(--_composer-padding));
    --_composer-surface: light-dark(
      oklch(0.99 0.002 80 / 0.88),
      oklch(0.22 0.007 82 / 0.92)
    );

    display: flex;
    align-items: center;
    gap: var(--space-h-half);
    min-block-size: calc(var(--control-height) + var(--space-v));
    padding-block: var(--_composer-padding);
    padding-inline: var(--space-h);
    border: 1px solid light-dark(
      oklch(0.18 0.012 80 / 0.2),
      oklch(0 0 none / 0.6)
    );
    border-radius: var(--_composer-radius);
    background-color: var(--_composer-surface);
    box-shadow:
      inset 0 1px 2px light-dark(oklch(0.18 0.012 80 / 0.1), oklch(0 0 none / 0.45)),
      0 1px 0 light-dark(oklch(1 0 none / 0.85), oklch(1 0 none / 0.08));

    &:focus-within {
      outline: var(--ring);
      outline-offset: var(--ring-offset);
      border-color: var(--color-accent-1);
      background-color: var(--color-1);
    }
  }

  .task-composer-icon {
    display: inline-grid;
    place-items: center;
    flex: none;
    color: var(--color-invert-3);
  }

  .task-composer:focus-within .task-composer-icon {
    color: var(--color-accent-1);
  }

  .task-row {
    display: flex;
    align-items: center;
    gap: var(--space-h);
    min-block-size: calc(var(--control-height) + var(--space-v-half));
    padding-block: var(--space-v);
    padding-inline: var(--space-h);
    color: var(--color-invert-1);
    text-decoration: none;

    &:focus-visible {
      outline: var(--ring);
      outline-offset: -2px;
      border-radius: inherit;
    }

    &:active {
      background-color: light-dark(oklch(0 0 none / 0.04), oklch(1 0 none / 0.06));
    }
  }

  .task-body {
    flex: 1;
    min-inline-size: 0;
    font-size: var(--font-size-base-reading);
    line-height: var(--line-height-body);
    overflow-wrap: anywhere;
  }

  @media (hover: hover) and (pointer: fine) {
    .task-row:hover {
      background-color: light-dark(oklch(1 0 none / 0.35), oklch(1 0 none / 0.04));
    }
  }

  @media (pointer: coarse) {
    .task-composer,
    .task-row {
      min-block-size: var(--coarse-target);
    }
  }
}

/* Unlayered override matching inputable.css: Lexxy ships unlayered borders and row height. */
.task-composer lexxy-editor {
  --lexxy-editor-rows: 1lh;
  --lexxy-editor-padding: 0;
  --lexxy-content-margin: 0;
  --lexxy-color-canvas: transparent;

  flex: 1;
  min-inline-size: 0;
  min-block-size: 0;
  border: 0;
  border-radius: 0;
  background-color: transparent;
  box-shadow: none;

  &:focus-within {
    outline: 0;
    border-color: transparent;
  }
}

.task-composer lexxy-editor .lexxy-editor__content {
  font-size: var(--font-size-base-typing);
  line-height: var(--line-height-body);

  & > p {
    margin: 0;
  }
}
```

- [ ] **Step 5: Run the system test and full test suite**

Run from `web/`:
```bash
bin/rails test:system test/system/tasks_test.rb
bin/rails test
```
Expected: Both PASS with 0 failures and 0 errors.

- [ ] **Step 6: Commit Task 2**

```bash
git add web/app/assets/stylesheets/tasks.css \
        web/app/javascript/controllers/task_composer_controller.js \
        web/test/system/tasks_test.rb
git commit -m "Add Wunderlist-style Action Text task composer and system test"
```
