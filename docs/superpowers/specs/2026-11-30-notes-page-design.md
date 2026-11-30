# Notes Page Design

## Goal

Redesign the project notes index, show, new, and edit pages so notes behave like body-first documents (removing the separate `name` field), displaying larger preview cards on the index (first line as heading + 2 subtle preview lines) and opening the full note in a cohesive `data-form` document card.

## Data Model & API

- Remove `notes.name` via migration.
- `Note` derives `title` (first non-blank line of `body.to_plain_text`, falling back to `"Untitled note"`) and `excerpt` (remaining non-blank lines joined with `" "`, or `nil`).
- `Projects::NotesController` permits `note: [ :body ]` and preloads `:favorites` on `index`.
- `_note.json.jbuilder` exposes `title` instead of `name`, alongside `body` and `body_html`.

## Views & Styling

- **Notes index (`projects/notes/index.html.erb`, `_header.html.erb`, `notes.css`):**
  - Sticky `data-page-header` with back arrow to `project_path(@project)`, centered `<h1>Notes</h1>`, and `New` button (`new_project_note_path(@project)`) when `allowed_create_record?`.
  - `data-container-size="sm"` single-column `<ul data-list>` of larger `[data-list-item]` note cards (`.note-card`) linking to `project_note_path(@project, record)`:
    - Bold 1-line clamped heading (`record.note.title`).
    - Subtle muted 2-line clamped preview (`record.note.excerpt`, when present).
    - Live `projects/favorites/button` in the card header.
- **Note show (`projects/notes/show.html.erb`):**
  - `article[data-form].note-detail` with beveled header (`<h1><%= @note.title %></h1>` + `×` close link to `project_notes_path(@project)`).
  - Full rich-text body (`<%= @note.body %>`) inside `.note-detail-body`.
  - Stacked `.note-detail-rows` with `Discussion` and `Edit note` (when `allowed_update_record?`).
  - `<hr>` + footer with created date/author, live `projects/favorites/button`, and shared square `data-intent="secondary" data-size="sm"` trash delete button (when `allowed_destroy_record?`).
- **Note new/edit (`projects/notes/_form.html.erb`, `new.html.erb`, `edit.html.erb`):**
  - `[data-form]` card with beveled header + `×` close link, single `form.rich_text_area :body` field, and full-width accent submit button.
