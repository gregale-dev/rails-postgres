# Rails + PostgreSQL app that scales to zero

[![Deploy on Gregale](https://gregale.dev/deploy-badge.svg)](https://gregale.dev/deploy?repo=https://github.com/gregale-dev/rails-postgres)

A Rails 8.1 notes app on Ruby 4.0 and PostgreSQL, generated with
`rails new --database=postgresql` and a `Note` scaffold, then changed in a few
places to run on [Gregale](https://gregale.dev):

- **Rails' own production `Dockerfile`**, with Puma started directly:
  Gregale terminates HTTPS in front of the app, so there's no Thruster.
- **Migrations in a release command** (`bin/release`) that use a separate
  migration credential. The running app's credential can read and write rows
  but can't change the schema.
- **One database, no Solid adapters:** generated with `--skip-solid`, so
  production needs a single `DATABASE_URL`.
- **No credentials file:** the app reads `SECRET_KEY_BASE` from the
  environment, so a fresh clone deploys without a `master.key`.
- **A JSON API beside the pages:** the scaffold's `/notes.json`, usable from
  scripts without a CSRF token, while HTML forms keep Rails' token check.

Gregale parks the app when it's idle and restores it from a snapshot on the
next request, so idle time isn't billed.

## Routes

| Method | Path | What it does |
|---|---|---|
| `GET` | `/` | The 50 newest notes. |
| `GET` | `/notes/new` | A form to add a note (plus the scaffold's show, edit and delete pages). |
| `POST` | `/notes.json` | Add a note: `{"body": "hello"}`. Returns `201` with the note. |
| `GET` | `/notes.json` | The 50 newest notes as JSON. |
| `GET` | `/up` | Rails' health check. Never touches the database. |

## Run it locally

You need Ruby 4.0 and PostgreSQL:

```sh
docker run -d --name notes-db -e POSTGRES_PASSWORD=dev -p 5432:5432 postgres:17
export DATABASE_URL=postgresql://postgres:dev@localhost:5432/notes_development

bundle install
bin/rails db:prepare
bin/rails server
```

`bin/rails test` runs the tests; point `DATABASE_URL` at a scratch database
first, because the tests load the schema into it.

## Deploy to Gregale

Reserve the app, set its secret key base, then deploy:

```sh
gregale deploy --create-only --name rails-postgres
gregale env set --app rails-postgres SECRET_KEY_BASE="$(openssl rand -hex 64)"
gregale deploy --name rails-postgres
```

On the first deploy, `gregale.yaml`:

- builds the `Dockerfile` and starts `./bin/rails server`, with `/up` as the
  health check.
- creates a PostgreSQL 17 database, `rails-notes-db`, and binds it as
  `DATABASE_URL`. That URL goes through a connection pooler in transaction
  mode, so `config/database.yml` turns off prepared statements and advisory
  locks for it.
- gives only the release command the migration credential,
  `MIGRATION_DATABASE_URL`, which connects directly.
- runs `bin/release` (`bin/rails db:migrate` with the migration credential)
  before each new version takes traffic. If a migration fails, the deploy
  stops and the previous version keeps serving.

`access: public` lets visitors in without a Gregale API key. Managed
PostgreSQL needs the Hobby plan or higher. The article
[Deploy Rails with PostgreSQL](https://gregale.dev/articles/deploy-rails-postgres)
explains the changes in more detail.

## What it costs to keep running

We deployed this code on Gregale on 2026-11-29 with 512 MB of memory:

- **Build:** about two minutes the first time, one minute with the
  dependency cache.
- **Size:** 419 MB, which fits the Hobby plan's 512 MB app filesystem.
  Rails' default image installs `libvips` for Active Storage image variants,
  which put it at 517 MB; this app removes both.
- **Waking up:** the snapshot restore took 82 to 92 ms and Puma was running
  about 135 ms after the request arrived. The first byte of
  `GET /notes.json` came at about 1 s, most of it opening the first database
  connection and Rails' first request.

To see the breakdown for your app, read the `x-faas-wake-id` header of a
response, then run `gregale app wake-timeline rails-postgres <wake-id>`.

## Things that differ from a stock Rails app

- **`bin/release` sets `DATABASE_URL` to the migration credential.** Rails
  prefers the `DATABASE_URL` environment variable over `database.yml`, and
  the release command receives both URLs. Running `bin/rails db:migrate`
  directly would migrate with the serving credential and fail with
  `permission denied for schema public`.
- **`bin/docker-entrypoint` doesn't run `db:prepare`.** Migrations run only
  in the release command.
- **`.gregaleignore` uploads `vendor/`.** Gregale leaves `vendor` folders out
  of uploads by default, and the Rails `Dockerfile` copies it.
- **Active Storage is off.** Its disk service writes to the instance's
  ephemeral filesystem. Store uploads in
  [object storage](https://gregale.dev/docs/object-storage).
- **No background job runner.** Without Solid Queue there is no recurring
  job runner; a Gregale [cron](https://gregale.dev/docs/crons) can call a
  path on the app on a schedule.
- **`/up` is excluded from the HTTPS redirect.** Gregale's health checks
  reach the app over plain HTTP.

## Using a coding agent

`AGENTS.md` tells Codex, Cursor, Claude Code and other agents how to deploy
and check this app with the `gregale` CLI. To let an agent manage your
Gregale account through MCP, see
[Use Gregale from coding agents](https://gregale.dev/docs/agents).

## License

MIT
