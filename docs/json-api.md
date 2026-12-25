# Projectile JSON API

Send `Accept: application/json` (or use the `.json` route suffix). Authenticate
with `Authorization: Bearer <access-code>`; create an access code from the
Access codes page in the web UI after signing in and completing onboarding.
Browser sessions also work on JSON endpoints. Browserless JSON write requests
without a session cookie do not need a CSRF token.

## Available operations

| Purpose | Routes | Response |
| --- | --- | --- |
| Access codes | `GET/POST /access_codes`, `DELETE /access_codes/:id`, `GET /access_codes/current` | List, one-time secret (`Cache-Control: no-store`), `204`, or current metadata |
| Webhooks | `GET/POST /webhooks`, `DELETE /webhooks/:id` | Webhook list, one-time `intake_url` (`Cache-Control: no-store`), or `204` |
| Project webhooks | `GET/POST /projects/:project_id/webhooks`, `GET/PATCH/DELETE /projects/:project_id/webhooks/:id` | Project-scoped webhook list (creators see all project webhooks, contributors see their own), one-time `intake_url` (`201` + `Location`, `Cache-Control: no-store`), rename/pause/resume (`200`), or `204` |
| Incoming webhooks | `POST /webhooks/:code` | Created task or note summary (`201` + `Location`), authenticated by webhook code |
| Profile | `GET/PATCH /profile` | Current user profile |
| Favorites | `GET /favorites` | Current user's favorited tasks, notes, and posts across joined projects, newest favorite first |
| Upcoming | `GET /upcoming` | Current user's incomplete tasks due within the next 5 days across joined projects, ordered by deadline |
| Incoming | `GET /incoming` | Reverse-chronological mentions of the current user across joined projects |
| Activities | `GET /activities` | Reverse-chronological activity feed across joined projects (`action`, `particulars`, `description`, `creator`, `activityable`) |
| Search | `GET /search?search_term=...`, `POST /search/selection` | Matching tasks, notes, and posts across joined projects (or recent selections when `search_term` is blank), and `204` when recording a selection |
| Projects | `GET /`, `GET/POST /projects`, `GET/PATCH/DELETE /projects/:id` | Project objects (`201` + `Location`) or `204` |
| Task lists | `GET/POST /projects/:project_id/tasks/lists`, `GET/PATCH/DELETE /projects/:project_id/tasks/lists/:id` | List objects with `task_number` (`201` + `Location`), list detail with paginated open `tasks`, or `204` |
| Tasks | `GET/POST /projects/:project_id/tasks`, `GET /projects/:project_id/tasks/{inbox,all,completed}`, `GET/PATCH/DELETE /projects/:project_id/tasks/:id` | Task objects (`201` + `Location`) or `204` |
| Subtasks | `GET/POST /projects/:project_id/tasks/:task_id/subtasks`, `GET/PATCH/DELETE /projects/:project_id/tasks/:task_id/subtasks/:id` | Subtask list, subtask objects (`201` + `Location` on create), or `204` |
| Notes | `GET/POST /projects/:project_id/notes`, `GET/PATCH/DELETE /projects/:project_id/notes/:id` | Note objects (`201` + `Location`) or `204` |
| Posts | `GET/POST /projects/:project_id/posts`, `GET/PATCH/DELETE /projects/:project_id/posts/:id` | Post objects (`201` + `Location`) or `204` |
| Quick add | `POST /tasks`, `POST /notes`, `POST /posts` | Task, note, or post object (`201` + `Location`) |
| Messages | `GET/POST /projects/:project_id/records/:record_id/messages`, `PATCH/DELETE .../messages/:id` | Message objects or `204` |
| Mentions | `GET /projects/:project_id/mentions` | Mentionable project members (`id`, `name`, `avatar_url`, `sgid`) |
| People & Memberships | `GET /projects/:project_id/people`, `PATCH/DELETE /projects/:project_id/memberships/:id` | Membership list, updated membership, or `204` |
| Invitations | `GET/POST /projects/:project_id/invitations`, `DELETE /projects/:project_id/invitations/:id` | Pending invitations list, created invitation, or `204` |
| Following | `POST/DELETE /projects/:project_id/following` | Membership (`201`) or `204` |
| Invitation acceptance | `GET /invitations/:code`, `POST /invitations/:code/acceptance` | Invitation summary or joined project |

## Conventions

- **Collections** return plain JSON arrays. Task, note, and post collections are
  paginated newest first and return 15 records on the first page, then up to 30,
  50, and 100 per subsequent page. Follow the `Link` response header with
  `rel="next"` until it is absent; keep sending `Accept: application/json` if
  the URL has no `.json` suffix. `X-Total-Count` is the number of records in the
  collection, not the current page size. These are offset-based pages, so items
  can shift between pages if the collection changes while you browse.
  Discussions return up to 40 messages in chronological order (the latest page
  by default) and support cursor pagination with `?before=<message_id>` and
  `?after=<message_id>`.
- **Rich text** fields expose plain text in `body` / `note` and HTML in
  `body_html` / `note_html`.
- **Embedded users** expose only `{ id, name, avatar_url }`. `email_address` is
  only included on `GET /profile` and invitation endpoints.
- **Errors**:
  - `401 Unauthorized` with `WWW-Authenticate: Bearer` when unauthenticated.
  - `403 Forbidden` when lacking project permission or when onboarding is incomplete.
  - `404 Not Found` when a record is missing or not visible to the caller.
  - `422 Unprocessable Entity` with attribute-keyed arrays of messages on validation errors.

## Task details and subtasks

- Set or clear a task's optional `task.deadline` with a `YYYY-MM-DD` string or
  `null`, and optional `task.repeat_rule` (`daily`, `weekdays`, `every:N:days`,
  `weekly[:wday]`, `every:N:weeks[:wday]`, `monthly[:day|last]`,
  `every:N:months[:day|last]`, `yearly[:MM-DD]`, or `null`). Task payloads
  expose `repeat_rule` and `repeat_label`; completing a repeating task spawns
  the next open occurrence anchored to its deadline. Task details accept an
  optional rich-text `task.note`, separate from `task.body`, and return `note`,
  `note_html`, and a `subtasks` array. Send `Prefer: return=minimal` on task
  and note updates to receive an empty `200` response instead of a new copy of
  the record; validation errors still return JSON.
- Move a task or note to another project where the caller can create records by
  sending top-level `project_id` on `PATCH /projects/:project_id/tasks/:id` or
  `PATCH /projects/:project_id/notes/:id` (moving a task clears its `list_id`
  unless a list ID in the target project is supplied). The response returns the
  updated record with canonical URLs under the destination project.
- Subtask writes accept `subtask.name` (plain text) and `subtask.completed`
  (boolean, default `false`). The first subtask creates the task's checklist.
  Anyone who can view the task can read its subtasks; editing the checklist
  requires permission to update the parent task. Completing a subtask does not
  change the parent task's completion status.

## Task lists

Lists belong to a project's Tasks tool only. Project members can read lists; only
the project creator can create, rename, or remove them. Create or rename with
`{ "list": { "name": "Launch" } }`. Each list object includes `task_number`
(count of open tasks in that list). Deleting a list permanently deletes its tasks.

Built-in task views return paginated plain JSON arrays:
- `GET /projects/:project_id/tasks/inbox` — open unlisted tasks (`list_id: null`).
- `GET /projects/:project_id/tasks/all` — all open tasks across the project.
- `GET /projects/:project_id/tasks/completed` — all completed tasks across the project.

Project-wide `GET /projects/:project_id/tasks` returns all tasks. Task objects
include `list_id`, which is `null` for Inbox (unlisted) tasks. Omit `list_id`
when creating an Inbox task, supply a list ID from the same project to file it
in a list, or set it to `null` to move it back to Inbox. Moves preserve the
task's URL and discussion.

List and task validation errors return `422` with
`{ "errors": { "attribute": ["message"] } }`.

## Quick add

`POST /tasks`, `POST /notes`, and `POST /posts` accept `project_id` alongside the existing
`task`, `note`, or `post` object. The caller must be allowed to create records in that
project. The response has the same shape and canonical item URL as a create
request to the project-scoped task, note, or post route.

## Incoming webhooks

Create a project-scoped webhook with `POST /webhooks` (`{ "webhook": { "name": "...", "project_id": 1 } }`)
or `POST /projects/:project_id/webhooks` (`{ "webhook": { "name": "..." } }`)
to receive a one-time `intake_url` (`Cache-Control: no-store`). Project-scoped webhooks
also support `GET /projects/:project_id/webhooks` (creators see all webhooks in the project;
contributors see their own), `GET /projects/:project_id/webhooks/:id`, `PATCH /projects/:project_id/webhooks/:id`
(`{ "webhook": { "name": "...", "active": false } }`), and `DELETE /projects/:project_id/webhooks/:id`.
External senders can `POST` JSON (`{ "type": "task" | "note", "body": "Plain text" }`) directly
to `POST /webhooks/:code` without a session or bearer token. The webhook
inherits its creator's current project permission and returns `403` if their
permission to create records is revoked. Paused webhooks (`active: false`) return `404`.

## Routes that remain HTML or asset-only

| Routes | Reason |
| --- | --- |
| `/authentication`, `/authentication/confirmation`, `/onboarding` | Registration and onboarding are web-only; generate an access code in the web UI for CLI/TUI/agent use. |
| `/composer/task`, `/composer/note`, `/composer/post` | HTML quick-add forms. Submit to `POST /tasks`, `POST /notes`, or `POST /posts` from JSON clients instead. |
| `*/new`, `*/edit` | HTML form screens. Use the corresponding JSON read or write route. |
| `PATCH /profile/wallpaper` | Browser wallpaper picker. |
| `/users/:id/avatar`, `/projects/:id/avatar` | Image/SVG assets referenced by `avatar_url` in JSON payloads. |
| `/up` | Health check endpoint. |
