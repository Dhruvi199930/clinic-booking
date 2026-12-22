# clinic-booking

Rails app for booking appointments at a clinic. Front desk staff log in, add patients, book them in with a practitioner, and cancel. It won't let you double-book a practitioner or book them outside their working hours, and patients get an email reminder the day before.

I mostly work in React and wanted to actually learn Rails, so I picked something close to a real problem: clinic scheduling.

## Screenshots

Upcoming appointments, grouped by day:

![Upcoming appointments](docs/appointments.png)

Trying to book Dr. Reyes at 9:00 when she already has someone then:

![Double-booking error](docs/double-booking.png)

Booking form:

![Booking form](docs/booking-form.png)

Every page needs a login:

![Login](docs/login.png)

## Running it locally

You need Ruby 3.4 and Postgres running locally (`brew install postgresql@17 && brew services start postgresql@17` on a Mac).

```
bundle install
bin/rails db:setup
bin/rails server
```

Then go to localhost:3000 and log in with `desk@clinic.test` / `password`. `db:setup` adds a few fake practitioners and patients with appointments on the next weekday.

To run the tests: `bin/rails test`

Reminder emails don't actually get sent in development. They're written to `tmp/mails` so you can read them.

## Secrets management

Secrets are kept in [Infisical](https://infisical.com) and injected as environment variables when the app starts. Nothing secret is committed, and `.env` files are gitignored.

```
infisical run --env=dev -- bin/rails server
infisical run --env=dev -- bin/rails test
```

Development and tests don't actually need any secrets (emails go to `tmp/mails`, and Rails generates its own dev secret), so plain `bin/rails server` works too. The `prod` environment in Infisical holds what production needs:

| Secret | What it's for |
|---|---|
| `SECRET_KEY_BASE` | Signs sessions and cookies. Rails reads it from the environment. |
| `SMTP_ADDRESS`, `SMTP_PORT`, `SMTP_USERNAME`, `SMTP_PASSWORD` | Sending reminder emails. `production.rb` only switches to SMTP when these are set. |
| `MAILER_FROM` | The reminder emails' from address |

`.infisical.json` links the repo to the Infisical project. It only holds the project ID, so it's safe to commit.

Tests run on every push with GitHub Actions (`.github/workflows/ci.yml`).

## Double-booking

Two appointments overlap if one starts before the other ends and ends after the other starts:

```ruby
.where("starts_at < ? AND ends_at > ?", ends_at, starts_at)
```

I store `ends_at` on the appointment instead of calculating it from `duration_minutes` inside the query. Date math is written differently in SQLite and Postgres, so this keeps the query simple, and it can use the index on `(practitioner_id, starts_at)`.

Since it's `<` and `>` and not `<=`, back-to-back bookings are allowed (one ends at 10:30, the next starts at 10:30).

The model validation alone isn't enough though. Two requests can both check, both see the slot is free, and both insert. So the database enforces it too, with a Postgres exclusion constraint:

```ruby
add_exclusion_constraint :appointments,
  "practitioner_id WITH =, tsrange(starts_at, ends_at) WITH &&",
  using: :gist, name: "appointments_no_overlap"
```

It rejects any row whose practitioner matches and whose time range overlaps (`&&`) an existing one, however many requests arrive at once. The `btree_gist` extension is what lets one index combine the `=` and the range check. Ranges default to `[start, end)`, so back-to-back bookings still pass. `Appointment#save` catches the violation and turns it into the same "already booked" message the form shows normally.

The first version ran on SQLite and used a trigger for this. Moving to Postgres for deployment meant replacing it; the old migration is kept but skips itself on Postgres, so the history stays honest.

## Working hours and time zones

Each practitioner has a start hour, an end hour, whether they work weekends, and their own time zone. Hours are checked in the practitioner's zone, so if someone in Toronto works 9 to 5, a booking made from Vancouver at 7am still lands at 10am for them and is allowed.

Times are stored in UTC. Each staff member picks the zone they want to see times in (click your name in the top bar), and every page is rendered in that zone.

## Login

Plain `has_secure_password` with the user id in the session. The session is reset on login and logout, and login attempts are rate limited to 10 every 3 minutes. Every page except the login page needs you to be logged in.

## Reminders

When an appointment is booked, a job is scheduled for 24 hours before it starts (or right away if it's sooner than that). The job takes the appointment id instead of the record, so if the appointment gets cancelled in the meantime the job just finds nothing and skips it.

## What's missing

- Jobs use Rails' default in-process adapter, so scheduled reminders are lost if the server restarts. In production this should be Solid Queue or Sidekiq.
- Every staff login can do everything. No roles.
- Working hours are one block per day, so no lunch breaks or days off.
- No recurring appointments.
