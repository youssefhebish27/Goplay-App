// Description: HTTP layer for pairing.

import * as service from "./pairing.service.js";

export const createCode = async (req, res) => {
  res.status(201).json({ data: await service.createCode(req.user.sub, req.params.id) });
};

export const connect = async (req, res) => {
  res.status(201).json({ data: await service.connect(req.body) });
};
