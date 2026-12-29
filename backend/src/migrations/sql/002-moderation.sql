-- the AdminActions and ContactRequests tables are created from the models before this file runs
ALTER TABLE "Users" ADD COLUMN IF NOT EXISTS "isSuspended" boolean NOT NULL DEFAULT false;
ALTER TABLE "Services" ADD COLUMN IF NOT EXISTS "moderation" varchar(20) NOT NULL DEFAULT 'published';
