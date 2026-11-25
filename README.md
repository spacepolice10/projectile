# Projectile

The Rails application lives in `web/`. It uses Ruby 4.0.10, Rails 8.1.4.1, SQLite, and Lexxy for Action Text rich-text fields. Hotwire runs through import maps, and styles use plain CSS.

## Run locally

Install Ruby 4.0.10 using your Ruby version manager, then run:

```sh
cd web
bin/setup
```

Open http://localhost:3000. To prepare the database without starting the server, run `bin/setup --skip-server`.

## Release and install with ONCE

Push a stable version tag such as `v1.0.0` to GitHub. The release workflow publishes `:1.0.0` and `:latest` to `ghcr.io/<owner>/<repository>` for Linux AMD64 and ARM64. Make the GHCR package public if it should be installable without registry credentials.

On the destination host, install [ONCE](https://github.com/basecamp/once) and point your domain at that host. Set `IMAGE` to the published image and `APP_HOST` to your domain, then run the following command.

```sh
once deploy "$IMAGE:latest" --host "$APP_HOST"
```

ONCE supplies `BASE_URL` and a persistent `SECRET_KEY_BASE`, manages TLS, and mounts the volume at `/rails/storage`. The volume holds SQLite databases and uploads. Projectile’s ONCE backup and restore hooks use SQLite snapshots to back up running databases.

Configure outgoing mail in ONCE’s Email Settings when needed. Projectile reads `SMTP_ADDRESS`, `SMTP_PORT` (default `587`), `SMTP_USERNAME`, `SMTP_PASSWORD`, `SMTP_DOMAIN`, and `MAILER_FROM_ADDRESS`. Mail delivery is disabled when `SMTP_ADDRESS` is unset. For direct HTTP runs, set `DISABLE_SSL=true` and use an HTTP `BASE_URL`.

## Deploy with Kamal

From `web/`, run the following commands to create your local deployment configuration.

```sh
cp config/deploy.yml.example config/deploy.yml
cp .kamal/secrets.example .kamal/secrets
```

Export the deployment settings before running `bundle exec kamal setup`. Run subsequent deployments with `bundle exec kamal deploy`.

| Variable | Value |
| --- | --- |
| `KAMAL_HOST` | Server address for SSH |
| `APP_HOST` | Public hostname for HTTPS |
| `KAMAL_IMAGE` | Repository path in the registry, such as `owner/projectile` |
| `KAMAL_REGISTRY` | Registry hostname, default `ghcr.io` |
| `KAMAL_REGISTRY_USERNAME`, `KAMAL_REGISTRY_PASSWORD` | Registry account and token with permission to push |
| `SECRET_KEY_BASE` | Generate once with `bin/rails secret` and keep the same value across deployments |
| `KAMAL_ARCH`, `KAMAL_SSH_USER` | Target architecture and SSH user, default `amd64` and `root` |

The Kamal config passes the same mail settings listed above to the container and mounts a named volume at `/rails/storage`. Back up that volume as part of operating your Kamal host.

## Rich text

Declare a field with `has_rich_text :body` on a model and use `form.rich_text_area :body` in its form. Lexxy supplies the editor, and Active Storage handles attachments.
