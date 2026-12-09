import { prisma } from "../../lib/prisma.js";
import { AppError } from "../../utils/AppError.js";

export async function getAllCategories() {
  return prisma.category.findMany({
    orderBy: { key: "asc" },
  });
}

export async function getCategoryByKey(key) {
  const category = await prisma.category.findUnique({
    where: { key },
  });

  if (!category) {
    throw new AppError(404, "CATEGORY_NOT_FOUND", "Category not found");
  }

  return category;
}

export async function createCategory(data) {
  return prisma.category.create({
    data,
  });
}

export async function updateCategory(key, data) {
  await getCategoryByKey(key);

  return prisma.category.update({
    where: { key },
    data,
  });
}

export async function deleteCategory(key) {
  await getCategoryByKey(key);

  return prisma.category.delete({
    where: { key },
  });
}