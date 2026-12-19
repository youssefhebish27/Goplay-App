-- The parent can open the phone during Bedtime (or another schedule) until this time.
ALTER TABLE "ScreenRule" ADD COLUMN     "openUntil" TIMESTAMP(3);
