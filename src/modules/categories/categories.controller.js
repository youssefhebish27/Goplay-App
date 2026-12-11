import {
  categoryKeyParamSchema,
  createCategorySchema,
  updateCategorySchema,
} from "./categories.schema.js";
import * as categoriesService from "./categories.service.js";
import { AppError } from "../../utils/AppError.js";

// -> zod errors become 400 VALIDATION_ERROR (not 500)
function parse(schema, payload) {
  const result = schema.safeParse(payload);
  if (!result.success) {
    throw new AppError(400, "VALIDATION_ERROR", "Invalid request data", result.error.flatten().fieldErrors);
  }
  return result.data;
}

export async function listCategories(_req, res, next) {
  try {
    const categories = await categoriesService.getAllCategories();
    res.json({ data: categories });
  } catch (err) {
    next(err);
  }
}

export async function getCategory(req, res, next) {
  try {
    const { key } = parse(categoryKeyParamSchema, req.params);
    const category = await categoriesService.getCategoryByKey(key);
    res.json({ data: category });
  } catch (err) {
    next(err);
  }
}

export async function createCategory(req, res, next) {
  try {
    const payload = parse(createCategorySchema, req.body);
    const category = await categoriesService.createCategory(payload);
    res.status(201).json({ data: category });
  } catch (err) {
    next(err);
  }
}

export async function updateCategory(req, res, next) {
  try {
    const { key } = parse(categoryKeyParamSchema, req.params);
    const payload = parse(updateCategorySchema, req.body);
    const category = await categoriesService.updateCategory(key, payload);
    res.json({ data: category });
  } catch (err) {
    next(err);
  }
}

export async function deleteCategory(req, res, next) {
  try {
    const { key } = parse(categoryKeyParamSchema, req.params);
    await categoriesService.deleteCategory(key);
    res.status(204).send();
  } catch (err) {
    next(err);
  }
}