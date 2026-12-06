import { AppError } from "../../utils/AppError.js";
import {
  createChildSchema,
  updateChildSchema,
  childIdParamSchema,
  parentChildrenQuerySchema,
} from "./children.schema.js";
import * as childrenService from "./children.service.js";

function validate(schema, payload) {
  const result = schema.safeParse(payload);
  if (!result.success) {
    throw new AppError(
      400,
      "VALIDATION_ERROR",
      "Invalid request data",
      result.error.flatten().fieldErrors
    );
  }
  return result.data;
}

export async function createChildHandler(req, res, next) {
  try {
    const data = validate(createChildSchema, req.body);
    const child = await childrenService.createChild(data);
    res.status(201).json({ data: child });
  } catch (err) {
    next(err);
  }
}

export async function listChildrenHandler(req, res, next) {
  try {
    const query = validate(parentChildrenQuerySchema, req.query);
    const children = await childrenService.listChildren(query);
    res.json({ data: children });
  } catch (err) {
    next(err);
  }
}

export async function getChildHandler(req, res, next) {
  try {
    const { id } = validate(childIdParamSchema, req.params);
    const child = await childrenService.getChildById(id);
    res.json({ data: child });
  } catch (err) {
    next(err);
  }
}

export async function updateChildHandler(req, res, next) {
  try {
    const { id } = validate(childIdParamSchema, req.params);
    const data = validate(updateChildSchema, req.body);
    const child = await childrenService.updateChild(id, data);
    res.json({ data: child });
  } catch (err) {
    next(err);
  }
}

export async function deleteChildHandler(req, res, next) {
  try {
    const { id } = validate(childIdParamSchema, req.params);
    const result = await childrenService.deleteChild(id);
    res.json({ data: result });
  } catch (err) {
    next(err);
  }
}