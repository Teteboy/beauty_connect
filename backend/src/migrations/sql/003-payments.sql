-- Payments, LedgerEntries, Payouts and Disputes are created from the models before this file runs
ALTER TABLE "Bookings" ADD COLUMN IF NOT EXISTS "feeAmount" integer NOT NULL DEFAULT 0;
ALTER TABLE "Bookings" ADD COLUMN IF NOT EXISTS "feeStatus" varchar(20) NOT NULL DEFAULT 'none';
ALTER TABLE "Bookings" ADD COLUMN IF NOT EXISTS "expiresAt" timestamptz;
ALTER TABLE "Bookings" ADD COLUMN IF NOT EXISTS "endedBy" varchar(20);
ALTER TABLE "Bookings" ADD COLUMN IF NOT EXISTS "completedAt" timestamptz;
ALTER TABLE "Bookings" ADD COLUMN IF NOT EXISTS "reminderSentAt" timestamptz;
