// Description: HTTP layer for the children endpoints.

import * as service from "./children.service.js";

export const list = async (req, res) => {
  res.json({ data: await service.listChildren(req.user.sub) });
};

export const create = async (req, res) => {
  res.status(201).json({ data: await service.createChild(req.user.sub, req.body) });
};

export const getOne = async (req, res) => {
  res.json({ data: await service.getOwnChild(req.user.sub, req.params.id) });
};

export const remove = async (req, res) => {
  res.json({ data: await service.deleteChild(req.user.sub, req.params.id) });
};

export const update = async (req, res) => {
  res.json({ data: await service.updateChild(req.user.sub, req.params.id, req.body) });
};
