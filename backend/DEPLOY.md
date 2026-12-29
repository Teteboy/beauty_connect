# Running and deploying the API

Needs Node 22 or newer and PostgreSQL.

## On a computer

    npm ci
    cp .env.example .env      # then fill it in
    npm run migrate
    npm run dev
    npm test                  # needs an empty database called beautyconnect_test

`npm run seed` and `npm run reset-db` delete all data; they refuse to run in production.

## On the server

1. Back up the database and the `.env` file.
2. Get the new code, then `npm ci --omit=dev`. `node_modules` is no longer in git, so this step is required.
3. Set `JWT_SECRET` to at least 32 random characters (`openssl rand -base64 48`). The API refuses to start in production
   with a short or example value. Changing it signs everybody out once.
4. **Before restarting**, run `NODE_ENV=production npm run migrate`. The new code reads columns that this adds.
5. Restart. Behind nginx, set `TRUST_PROXY=1`.

## Settings that switch features on

| Setting | Without it |
| --- | --- |
| `SMTP_URL`, `MAIL_FROM` | password reset e-mails are not sent |
| `RESET_URL` | the e-mail contains a code to type in the app instead of a link |
| `CONTACT_EMAIL` | website messages are only visible in the dashboard |
| `config/firebase-service-account.json` or `FIREBASE_SERVICE_ACCOUNT` | no push notifications on phones |
| `AUTO_APPROVE_BOOKINGS=false` | bookings are confirmed at once |

Paid subscriptions answer 402 until a payment provider is connected. `ALLOW_UNPAID_SUBSCRIPTIONS=true` is for demonstrations.

## Times

Booking times are Cameroon wall-clock times: 10:00 chosen in the app is stored and returned as `10:00Z`, whatever the server's
time zone. If the server ran in another time zone than UTC before, bookings made then may show an hour off.

## Making someone an administrator

There is no public way. In the database: `UPDATE "Users" SET role = 'admin' WHERE email = '…';`
