# Save The Reader

A minimalistic RSS reader for you and the people you invite.

## Backstory

I started this app in 2013, after Google announced it was retiring Google
Reader. As a big fan of RSS, I saw it as an opportunity to code my own reader
and learn some Ruby along the way.

Many years later I'm revamping it, this time using AI coding.

## Stack

Rails 8.1, Supabase (Postgres and logins), Sidekiq on Redis, Hotwire and
Tailwind. Hosted on Railway. The original 2013 app is at commit `a6dae7e`.

## Run it locally

You need the Ruby in `.ruby-version`, Postgres, Redis and a Supabase project.

1. `cp .env.example .env` and fill in the Supabase values.
2. `bin/setup` installs everything and starts the app on http://localhost:3000.

`bin/rails test` runs the tests, and `bin/ci` runs everything GitHub checks.
Tests need a local Postgres superuser, not Supabase.

## Go live

### 1. Supabase

1. Create a project. Use a database password with only letters and numbers, so
   that it can go in an address as it is.
2. **Authentication > Sign In / Providers:** turn off "Allow new users to sign
   up". This is what makes the app invite-only.
3. **Authentication > Users:** add yourself, with a password.

Supabase can also serve tables over its own Data API. We don't use it, and
`lib/data_api_lockdown.rb` closes it for our tables after every migration. You
can turn it off in the project's settings as well.

### 2. Railway

Create one project, in the region closest to your Supabase project, with:

| Service | Source |
|---|---|
| web | this repository |
| worker | this repository, with the variable `ROLE` set to `worker` |
| Redis | Railway's Redis template |
| Bucket | Railway's storage bucket |

Railway builds the `Dockerfile`, which runs `bin/start`, so no build or start
commands need to be set. Apart from `ROLE`, give web and worker the same variables:

| Variable | Value |
|---|---|
| `DATABASE_URL` | Supabase > Connect > **Session pooler**, with `[YOUR-PASSWORD]` replaced, brackets included |
| `REDIS_URL` | `${{Redis.REDIS_URL}}` |
| `SECRET_KEY_BASE` | 128 random characters: `openssl rand -hex 64` |
| `SUPABASE_URL` | `https://<project>.supabase.co` |
| `SUPABASE_PUBLISHABLE_KEY` | Supabase > Project Settings > API keys |
| `BUCKET`, `ENDPOINT`, `REGION`, `ACCESS_KEY_ID`, `SECRET_ACCESS_KEY` | the bucket's Credentials tab |

Optional: `KEEP_ENTRIES_DAYS` on the worker sets how long stories are kept (90).

When web starts, it runs `deploy:check`. If a setting is wrong, it stops and its
log says which one. Then migrations run. Deploy web first, so that the tables
exist before the worker starts.

If you find it in web's settings, set the healthcheck path to `/up`: Railway then
keeps the old version running until the new one answers.

To keep the bill down, turn on the CDN for the web service with HTML caching
off.

### 3. Address

1. In the web service's **Settings > Networking**, generate a Railway domain or
   add your own. For your own, create both DNS records Railway shows (CNAME and
   TXT). HTTPS certificates are automatic.
2. In Supabase, **Authentication > URL Configuration**, set the Site URL to that
   address. Invite and password reset emails link there.

### 4. Inviting people

Supabase's built-in email only reaches members of your Supabase team. Set up
custom SMTP first, then invite people from **Authentication > Users**.

## Backups

Supabase's free plan doesn't back up the database. Every night the worker saves
who follows which feeds, in which groups, to the bucket. There's one file per day
of the month, so about a month of them. Stories and what's been read aren't
included: stories are fetched again from their feeds.

`bin/rails backup:create` makes one right away. To restore the one from the 27th:

1. If it's a new Supabase project, add the people under **Authentication >
   Users** first, with the same email addresses.
2. Run `bin/rails 'backup:restore[27]'` in the worker service.

People who already have feeds or groups are left as they are. If you skipped
someone, add them and run it again.

If the bucket refuses requests, set `BUCKET_URL_STYLE` to `path`.

## How feeds work

Feeds are shared: each is fetched once however many people subscribe. Every five
minutes the worker queues the feeds that are due (`config/schedule.yml`). A feed
is due every 30 minutes, or less often while it's failing, down to once a day.

Stories older than 90 days are deleted daily, read or not, unless the feed still
lists them. Supabase's free plan allows 500 MB.

Feeds are untrusted. `FeedFetcher` refuses private network addresses and limits
time and size, and `FeedDocument` strips anything unsafe before it's stored.

## How reading works

A story is read once it's scrolled off the top of the screen or opened. Single
stories are marked in `entry_reads`; "Mark all read" moves the subscription's
`caught_up_at` instead, and covers only what had arrived when the page loaded.
Following a feed the app already has starts with its last week.

## Groups, import and export

"Organize feeds" is where groups are made, renamed and put in order, and where
feeds move between them. It also imports and exports OPML, the format most
readers use to exchange feeds. An import takes up to 1,000 feeds, and the worker
fetches their stories afterwards. Nested groups are flattened to the closest one.

## How login works

The server signs people in through Supabase's Auth API and keeps the tokens in
an encrypted, HttpOnly cookie. Tokens are renewed when they expire (hourly by
default), which is also when someone removed in Supabase loses access.
