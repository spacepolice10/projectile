# Projectile

The Rails application lives in `web/`. It uses Ruby 4.0.10, Rails 8.1.4.1, SQLite, and Lexxy for Action Text rich-text fields. Hotwire runs through import maps, and styles use plain CSS.

## Run locally

Install Ruby 4.0.10 using your Ruby version manager, then run:

```sh
cd web
bin/setup
```

Open http://localhost:3000. To prepare the database without starting the server, run `bin/setup --skip-server`.

## Rich text

Declare a field with `has_rich_text :body` on a model and use `form.rich_text_area :body` in its form. Lexxy supplies the editor, and Active Storage handles attachments.
