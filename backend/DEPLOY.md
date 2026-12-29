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
| `VIDEO_BASE_URL` (a Jitsi server) | no video calls |
| `AUTO_APPROVE_BOOKINGS=false` | bookings are confirmed at once |

## Payments (Campay)

Without `CAMPAY_*` settings there is no booking fee and paid plans stay closed. With them, a booking needs its 500 CFA fee
within 15 minutes, following `BUSINESS_MODEL.md`: the fee is part of the displayed price.

1. Create an application on campay.net, first in demo mode, and fill `CAMPAY_USERNAME`, `CAMPAY_PASSWORD`, `CAMPAY_ENV=demo`.
2. Give Campay the webhook address `https://<API>/api/payments/campay`.
3. Refunds and provider payouts use withdrawals: ask Campay to allow them. They only leave when an administrator presses the
   button in the dashboard.
4. Try a payment, a refund and a payout in demo mode, then switch to `CAMPAY_ENV=live`.

If Campay's answer to a refund or payout is lost, the dashboard asks you to look in Campay before doing anything else; it
never sends the money again by itself.

Holding customers' money may need a licence or an agreement with the payment company in the CEMAC zone: check this with
Campay before going live.

## Times

Booking times are Cameroon wall-clock times: 10:00 chosen in the app is stored and returned as `10:00Z`, whatever the server's
time zone. If the server ran in another time zone than UTC before, bookings made then may show an hour off.

## Making someone an administrator

There is no public way. In the database: `UPDATE "Users" SET role = 'admin' WHERE email = '…';`

## Identity documents

Providers' identity pictures are saved in `PRIVATE_DIR/identity`, never in `uploads/`. Keep that folder out of any nginx
`root` or `alias`, readable only by the API's user, and include it in the backups. Older versions of the app sent these
pictures to `uploads/images`, which is public: after deploying, ask providers with an open file to send it again
(`UPDATE "Verifications" SET status = 'rejected', documents = '[]' WHERE status = 'pending'`) and delete the old pictures.
