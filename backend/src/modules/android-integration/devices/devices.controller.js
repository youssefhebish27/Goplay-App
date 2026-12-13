// Description: HTTP layer for the devices endpoints.

import * as service from "./devices.service.js";

export const list = async (req, res) => {
  res.json({ data: await service.listDevices(req.user.sub, req.params.id) });
};

export const remove = async (req, res) => {
  await service.unpair(req.user.sub, req.params.id);
  res.status(204).end();
};

export const protection = async (req, res) => {
  res.json({ data: await service.reportProtection(req.device, req.body) });
};

// -> the child's parent, then the same check (and the same wrong-try lock) as the parent app
export const verifyPin = async (req, res) => {
  res.json({ data: await service.verifyChildPin(req.user.childId, req.body.pin) });
};

export const disconnect = async (req, res) => {
  await service.disconnectFromPhone(req.device, req.body.pin);
  res.status(204).end();
};

export const character = async (req, res) => {
  res.json({ data: await service.setCharacter(req.user.childId, req.body.character) });
};
