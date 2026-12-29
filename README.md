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

## Set up Supabase

1. Create a project.
2. **Authentication > Sign In / Providers:** turn off "Allow new users to sign
   up". This is what makes the app invite-only.
3. **Authentication > URL Configuration:** set the Site URL to the app's
   address. Invite and password reset emails link there.
4. **Authentication > Users:** add yourself with a password, or invite people
   by email. Supabase's built-in email only reaches members of your Supabase
   team, so set up custom SMTP before inviting anyone else.

Supabase can also serve tables over its own Data API. We don't use it, and
`lib/data_api_lockdown.rb` closes it for our tables after every migration. You
can turn it off in the project's settings as well.

## Set up Railway

Create one project with three services:

| Service | Source | Config file |
|---|---|---|
| web | this repository | `/railway.json` |
| worker | this repository | `/railway.worker.json` |
| Redis | Railway's Redis template | |

Give web and worker the same variables:

| Variable | Value |
|---|---|
| `DATABASE_URL` | Supabase > Connect > **Session pooler** |
| `REDIS_URL` | `${{Redis.REDIS_URL}}` |
| `SECRET_KEY_BASE` | output of `bin/rails secret` |
| `SUPABASE_URL` | `https://<project>.supabase.co` |
| `SUPABASE_PUBLISHABLE_KEY` | Supabase > Project Settings > API keys |

Migrations run before each deploy of the web service.

Optional: `KEEP_ENTRIES_DAYS` on the worker sets how long stories are kept (90).

To keep the bill down, turn on the CDN for the web service with HTML caching
off, and put every service in the region closest to your Supabase project.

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
