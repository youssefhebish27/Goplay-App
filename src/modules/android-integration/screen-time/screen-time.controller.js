// Description: HTTP layer for lock / unlock, the screen-time page and the phone's policy.

import * as service from "./screen-time.service.js";

export const lock = async (req, res) => {
  res.status(201).json({ data: await service.lockNow(req.user.sub, req.params.id, req.body.minutes) });
};

export const addTime = async (req, res) => {
  res.status(201).json({ data: await service.addTime(req.user.sub, req.params.id, req.body.minutes) });
};

export const unlock = async (req, res) => {
  await service.unlock(req.user.sub, req.params.id);
  res.status(204).end();
};

export const screenTime = async (req, res) => {
  res.json({ data: await service.screenTime(req.user.sub, req.params.id) });
};

export const policy = async (req, res) => {
  res.json({ data: await service.policyForDevice(req.device) });
};
