// Description: HTTP layer for the child's schedules.

import * as service from "./schedules.service.js";

export const list = async (req, res) => {
  res.json({ data: await service.list(req.user.sub, req.params.id) });
};

export const create = async (req, res) => {
  res.status(201).json({ data: await service.create(req.user.sub, req.params.id, req.body) });
};

export const update = async (req, res) => {
  res.json({ data: await service.update(req.user.sub, req.params.id, req.params.scheduleId, req.body) });
};

export const remove = async (req, res) => {
  await service.remove(req.user.sub, req.params.id, req.params.scheduleId);
  res.status(204).end();
};
