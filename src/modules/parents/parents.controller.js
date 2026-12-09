// Description: HTTP layer for the parent's own account (/me).

import * as service from "./parents.service.js";

export const getMe = async (req, res) => {
  res.json({ data: await service.getMe(req.user.sub) });
};

export const updateMe = async (req, res) => {
  res.json({ data: await service.updateMe(req.user.sub, req.body) });
};

export const setPin = async (req, res) => {
  res.json({ data: await service.setPin(req.user.sub, req.body) });
};

export const verifyPin = async (req, res) => {
  res.json({ data: await service.verifyPin(req.user.sub, req.body) });
};
