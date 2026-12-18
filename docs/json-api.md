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
| Incoming webhooks | `POST /webhooks/:code` | Created task or note summary (`201` + `Location`), authenticated by webhook code |
| Profile | `GET/PATCH /profile` | Current user profile |
| Favorites | `GET /favorites` | Current user's favorited tasks, notes, and posts across joined projects, newest favorite first |
| Activities | `GET /activities` | Reverse-chronological activity feed across joined projects (`action`, `particulars`, `description`, `creator`, `activityable`) |
| Search | `GET /search?search_term=...`, `POST /search/selection` | Matching tasks, notes, and posts across joined projects (or recent selections when `search_term` is blank), and `204` when recording a selection |
| Projects | `GET /`, `GET/POST /projects`, `GET/PATCH/DELETE /projects/:id` | Project objects (`201` + `Location`) or `204` |
| Task lists | `GET/POST /projects/:project_id/tasks/lists`, `GET/PATCH/DELETE /projects/:project_id/tasks/lists/:id` | List objects (`201` + `Location`), list detail with `tasks`, or `204` |
| Note lists | `GET/POST /projects/:project_id/notes/lists`, `GET/PATCH/DELETE /projects/:project_id/notes/lists/:id` | List objects (`201` + `Location`), list detail with `notes`, or `204` |
| Tasks | `GET/POST /projects/:project_id/tasks`, `GET/PATCH/DELETE /projects/:project_id/tasks/:id` | Task objects (`201` + `Location`) or `204` |
| Subtasks | `GET/POST /projects/:project_id/tasks/:task_id/subtasks`, `GET/PATCH/DELETE /projects/:project_id/tasks/:task_id/subtasks/:id` | Subtask list, subtask objects (`201` + `Location` on create), or `204` |
| Notes | `GET/POST /projects/:project_id/notes`, `GET/PATCH/DELETE /projects/:project_id/notes/:id` | Note objects (`201` + `Location`) or `204` |
| Posts | `GET/POST /projects/:project_id/posts`, `GET/PATCH/DELETE /projects/:project_id/posts/:id` | Post objects (`201` + `Location`) or `204` |
| Quick add | `POST /tasks`, `POST /notes` | Task or note object (`201` + `Location`) |
| Messages | `GET/POST /projects/:project_id/records/:record_id/messages`, `PATCH/DELETE .../messages/:id` | Message objects or `204` |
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
  Discussions are not paginated.
- **Rich text** fields expose plain text in `body` / `description` and HTML in
  `body_html` / `description_html`.
- **Embedded users** expose only `{ id, name, avatar_url }`. `email_address` is
  only included on `GET /profile` and invitation endpoints.
- **Errors**:
  - `401 Unauthorized` with `WWW-Authenticate: Bearer` when unauthenticated.
  - `403 Forbidden` when lacking project permission or when onboarding is incomplete.
  - `404 Not Found` when a record is missing or not visible to the caller.
  - `422 Unprocessable Entity` with attribute-keyed arrays of messages on validation errors.

## Task details and subtasks

- Set or clear a task's optional `task.deadline` with a `YYYY-MM-DD` string or
  `null`. Task details accept an optional rich-text `task.note`, separate from
  `task.body`, and return `note`, `note_html`, and a `subtasks` array. Send
  `Prefer: return=minimal` on task updates to receive an empty `200` response
  instead of a new copy of the task; validation errors still return JSON.
- Subtask writes accept `subtask.name` (plain text) and `subtask.completed`
  (boolean, default `false`). The first subtask creates the task's checklist.
  Anyone who can view the task can read its subtasks; editing the checklist
  requires permission to update the parent task. Completing a subtask does not
  change the parent task's completion status.

## Task and note lists

Lists belong to a project's Tasks or Notes tool, never both. The route sets the
list's `content_type` (`task` or `note`). Project members can read lists; only
the project creator can create, rename, or remove them. Create or rename with
`{ "list": { "name": "Launch" } }`. Deleting a list permanently deletes its items.

Project-wide JSON task and note collections still return flat arrays. Item
objects include `list_id`, which is `null` for unlisted items. Omit `list_id`
when creating an unlisted task or note, supply a list ID from the same project
and tool to file it in a list, or set it to `null` to remove it from a list.
Moves preserve the item's URL and discussion.

List, task, and note validation errors return `422` with
`{ "errors": { "attribute": ["message"] } }`.

## Quick add

`POST /tasks` and `POST /notes` accept `project_id` alongside the existing
`task` or `note` object. The caller must be allowed to create records in that
project. The response has the same shape and canonical item URL as a create
request to the project-scoped task or note route.

## Incoming webhooks

Create a project-scoped webhook with `POST /webhooks` (`{ "webhook": { "name": "...", "project_id": 1 } }`)
to receive a one-time `intake_url` (`Cache-Control: no-store`). External senders
can `POST` JSON (`{ "type": "task" | "note", "body": "Plain text" }`) directly
to `POST /webhooks/:code` without a session or bearer token. The webhook
inherits its creator's current project permission and returns `403` if their
permission to create records is revoked.

## Routes that remain HTML or asset-only

| Routes | Reason |
| --- | --- |
| `/authentication`, `/authentication/confirmation`, `/onboarding` | Registration and onboarding are web-only; generate an access code in the web UI for CLI/TUI/agent use. |
| `/composer/task`, `/composer/note` | HTML quick-add forms. Submit to `POST /tasks` or `POST /notes` from JSON clients instead. |
| `*/new`, `*/edit` | HTML form screens. Use the corresponding JSON read or write route. |
| `/users/:id/avatar`, `/projects/:id/avatar` | Image/SVG assets referenced by `avatar_url` in JSON payloads. |
| `/up` | Health check endpoint. |
