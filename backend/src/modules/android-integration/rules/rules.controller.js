// Description: HTTP layer for the daily limits.

import * as service from "./rules.service.js";

export const get = async (req, res) => {
  res.json({ data: await service.getRules(req.user.sub, req.params.id) });
};

export const save = async (req, res) => {
  res.json({ data: await service.saveRules(req.user.sub, req.params.id, req.body) });
};
