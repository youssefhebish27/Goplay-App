import { AppError } from "../../utils/AppError.js";
import {
  createParentSchema,
  updateParentSchema,
  updatePinSchema,
  parentIdParamSchema,
} from "./parents.schema.js";
import * as parentsService from "./parents.service.js";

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

export async function createParentHandler(req, res, next) {
  try {
    const data = validate(createParentSchema, req.body);
    const parent = await parentsService.createParent(data);
    res.status(201).json({ data: parent });
  } catch (err) {
    next(err);
  }
}

export async function listParentsHandler(_req, res, next) {
  try {
    const parents = await parentsService.listParents();
    res.json({ data: parents });
  } catch (err) {
    next(err);
  }
}

export async function getParentHandler(req, res, next) {
  try {
    const { id } = validate(parentIdParamSchema, req.params);
    const parent = await parentsService.getParentById(id);
    res.json({ data: parent });
  } catch (err) {
    next(err);
  }
}

export async function updateParentHandler(req, res, next) {
  try {
    const { id } = validate(parentIdParamSchema, req.params);
    const data = validate(updateParentSchema, req.body);
    const parent = await parentsService.updateParent(id, data);
    res.json({ data: parent });
  } catch (err) {
    next(err);
  }
}

export async function updatePinHandler(req, res, next) {
  try {
    const { id } = validate(parentIdParamSchema, req.params);
    const { pin } = validate(updatePinSchema, req.body);
    const result = await parentsService.updateParentPin(id, pin);
    res.json({ data: result });
  } catch (err) {
    next(err);
  }
}

export async function deleteParentHandler(req, res, next) {
  try {
    const { id } = validate(parentIdParamSchema, req.params);
    const result = await parentsService.deleteParent(id);
    res.json({ data: result });
  } catch (err) {
    next(err);
  }
}