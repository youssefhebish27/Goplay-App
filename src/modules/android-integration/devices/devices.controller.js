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

export const character = async (req, res) => {
  res.json({ data: await service.setCharacter(req.user.childId, req.body.character) });
};
