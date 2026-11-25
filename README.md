# Projectile

Projectile is a Rails application for managing projects.

## Local development

Install Ruby 4.0.10 and Bundler, then run:

```sh
bin/setup --skip-server
bin/rails server
```

Open <http://localhost:3000>. SQLite database files live under `storage/`.

## Rich text

Action Text stores rich-text content and Active Storage handles attachments.
Declare a field with `has_rich_text :body` and use `form.rich_text_area :body`
in the corresponding Rails form. Lexxy supplies the editor. Propshaft serves
application CSS and Importmap loads JavaScript.
