import { prisma } from "../../lib/prisma.js";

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
    const error = new Error("Category not found");
    error.statusCode = 404;
    throw error;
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