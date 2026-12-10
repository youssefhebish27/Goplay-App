-- The child now picks their own hero on their phone, so a new child has no character until then.
ALTER TABLE "Child" ALTER COLUMN "character" DROP NOT NULL;
ALTER TABLE "Child" ALTER COLUMN "character" DROP DEFAULT;
