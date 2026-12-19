// Description: HTTP layer for lock / unlock, the screen-time page and the phone's policy.

import * as service from "./screen-time.service.js";

export const lock = async (req, res) => {
  res.status(201).json({ data: await service.lockNow(req.user.sub, req.params.id, req.body.minutes) });
};

export const open = async (req, res) => {
  res.status(201).json({ data: await service.openNow(req.user.sub, req.params.id, req.body.minutes) });
};

export const addTime = async (req, res) => {
  res.status(201).json({ data: await service.addTime(req.user.sub, req.params.id, req.body.minutes) });
};

export const unlock = async (req, res) => {
  res.json({ data: await service.unlock(req.user.sub, req.params.id) });
};

export const screenTime = async (req, res) => {
  res.json({ data: await service.screenTime(req.user.sub, req.params.id) });
};

export const usage = async (req, res) => {
  res.json({ data: await service.saveUsage(req.device, req.body.date, req.body.usedMin, req.body.inUse, req.body.apps) });
};

export const usageReport = async (req, res) => {
  res.json({ data: await service.saveUsageReport(req.device, req.body.days, req.body.icons) });
};

export const usageWeek = async (req, res) => {
  res.json({ data: await service.usageWeek(req.user.sub, req.params.id) });
};

export const rewards = async (req, res) => {
  res.json({ data: await service.rewardsForDevice(req.device) });
};

export const policy = async (req, res) => {
  res.json({ data: await service.policyForDevice(req.device) });
};
