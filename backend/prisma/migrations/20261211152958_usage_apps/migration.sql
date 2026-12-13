-- AlterTable
ALTER TABLE "UsageDay" ADD COLUMN     "apps" JSONB;

-- CreateTable
CREATE TABLE "AppInfo" (
    "pkg" TEXT NOT NULL,
    "name" TEXT NOT NULL,
    "icon" TEXT,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "AppInfo_pkey" PRIMARY KEY ("pkg")
);
