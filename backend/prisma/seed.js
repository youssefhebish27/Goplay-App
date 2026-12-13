// Description: Test data for the pairing + lock test apps (GoPlay_Pairing_Module_Parent / _Child).
// Test account only — never a real password. Run: npm run db:seed
//   parent: parent.test@goplay.local / GoPlayTest2026   ("Mum")
//   child:  Adam, 8–9, k1_boy_yellow

import "dotenv/config";
import bcrypt from "bcryptjs";
import { prisma } from "../src/lib/prisma.js";

const email = "parent.test@goplay.local";

const parent = await prisma.parent.upsert({
  where: { email },
  update: {},
  create: {
    name: "Test Parent",
    email,
    passwordHash: await bcrypt.hash("GoPlayTest2026", 12),
    kidsCallMe: "Mum",
    language: "EN",
  },
});

const adam = await prisma.child.findFirst({ where: { parentId: parent.id, name: "Adam" } });
if (!adam) {
  await prisma.child.create({
    data: { parentId: parent.id, name: "Adam", ageGroup: "A8_9", character: "k1_boy_yellow", interests: [], rule: { create: {} } },
  });
}

console.log(`Seeded ${email} with child Adam`);
await prisma.$disconnect();
