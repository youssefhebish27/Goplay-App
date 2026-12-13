// Description: Fills the Category table with the 10 interests a parent can pick for a child.
// Safe to run again: it only adds or updates these 10. Run with: npm run db:categories
import "dotenv/config";
import { prisma } from "../src/lib/prisma.js";

const categories = [
  { key: "drawing", nameEn: "Drawing", nameAr: "رسم", emoji: "🎨" },
  { key: "building", nameEn: "Building", nameAr: "بناء", emoji: "🧱" },
  { key: "cleaning", nameEn: "Cleaning", nameAr: "تنضيف", emoji: "🧹" },
  { key: "crafts", nameEn: "Crafts", nameAr: "أشغال", emoji: "✂️" },
  { key: "reading", nameEn: "Reading", nameAr: "قراءة", emoji: "📚" },
  { key: "writing", nameEn: "Writing", nameAr: "كتابة", emoji: "✏️" },
  { key: "kitchen", nameEn: "Kitchen", nameAr: "مطبخ", emoji: "🍳" },
  { key: "plants", nameEn: "Plants", nameAr: "نباتات", emoji: "🌱" },
  { key: "puzzles", nameEn: "Puzzles", nameAr: "ألغاز", emoji: "🧩" },
  { key: "study", nameEn: "Study", nameAr: "مذاكرة", emoji: "🎒" },
];

for (const c of categories) {
  await prisma.category.upsert({ where: { key: c.key }, update: c, create: { ...c, aiChecked: true } });
}
console.log(`Categories ready: ${categories.length}`);
await prisma.$disconnect();
