// Description: HTTP layer for the parent's own account. The routes already checked that :id is the logged-in parent.

import * as parentsService from "./parents.service.js";

export async function getParentHandler(req, res) {
  res.json({ data: await parentsService.getParentById(req.params.id) });
}

export async function updateParentHandler(req, res) {
  res.json({ data: await parentsService.updateParent(req.params.id, req.body) });
}

export async function updatePinHandler(req, res) {
  res.json({ data: await parentsService.updateParentPin(req.params.id, req.body) });
}

export async function resetPinHandler(req, res) {
  res.json({ data: await parentsService.resetParentPin(req.params.id, req.body) });
}

export async function verifyPinHandler(req, res) {
  res.json({ data: await parentsService.verifyParentPin(req.params.id, req.body) });
}

export async function deleteParentHandler(req, res) {
  res.json({ data: await parentsService.deleteParent(req.params.id, req.body) });
}

export async function setPasswordHandler(req, res) {
  res.json({ data: await parentsService.setPassword(req.params.id, req.body) });
}

export async function changePasswordHandler(req, res) {
  res.json({ data: await parentsService.changePassword(req.params.id, req.body) });
}
