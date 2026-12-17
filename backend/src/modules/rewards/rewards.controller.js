import { createRewardSchema, saveRewardsSchema, updateRewardSchema } from "./rewards.schema.js";
import {
  createReward,
  deleteRewardById,
  getAllRewards,
  getRewardById,
  saveRewards,
  updateRewardById,
} from "./rewards.service.js";

export async function listRewards(req, res, next) {
  try {
    const parentId = req.user.sub; // only the logged-in parent's rewards
    const includeHidden = req.query.includeHidden === "true";
    const rewards = await getAllRewards({ parentId, includeHidden });
    return res.status(200).json({ data: rewards });
  } catch (err) {
    return next(err);
  }
}

export async function saveShop(req, res) {
  const parsed = saveRewardsSchema.safeParse(req.body);
  if (!parsed.success) {
    return res.status(400).json({
      error: { code: "VALIDATION_ERROR", message: "Invalid rewards", details: parsed.error.flatten() },
    });
  }
  return res.json({ data: { ids: await saveRewards(req.user.sub, parsed.data) } });
}

export async function getReward(req, res, next) {
  try {
    const reward = await getRewardById(req.params.id);
    if (!reward || reward.parentId !== req.user.sub) {
      return res.status(404).json({
        error: { code: "NOT_FOUND", message: "Reward not found" },
      });
    }
    return res.status(200).json({ data: reward });
  } catch (err) {
    return next(err);
  }
}

export async function addReward(req, res, next) {
  try {
    const parsed = createRewardSchema.safeParse(req.body);
    if (!parsed.success) {
      return res.status(400).json({
        error: {
          code: "VALIDATION_ERROR",
          message: "Invalid reward payload",
          details: parsed.error.flatten(),
        },
      });
    }

    const reward = await createReward({ ...parsed.data, parentId: req.user.sub });
    return res.status(201).json({ data: reward });
  } catch (err) {
    return next(err);
  }
}

export async function editReward(req, res, next) {
  try {
    const parsed = updateRewardSchema.safeParse(req.body);
    if (!parsed.success) {
      return res.status(400).json({
        error: {
          code: "VALIDATION_ERROR",
          message: "Invalid reward update payload",
          details: parsed.error.flatten(),
        },
      });
    }

    const existing = await getRewardById(req.params.id);
    if (!existing || existing.parentId !== req.user.sub) {
      return res.status(404).json({
        error: { code: "NOT_FOUND", message: "Reward not found" },
      });
    }

    const updated = await updateRewardById(req.params.id, parsed.data);
    return res.status(200).json({ data: updated });
  } catch (err) {
    return next(err);
  }
}

export async function removeReward(req, res, next) {
  try {
    const existing = await getRewardById(req.params.id);
    if (!existing || existing.parentId !== req.user.sub) {
      return res.status(404).json({
        error: { code: "NOT_FOUND", message: "Reward not found" },
      });
    }

    await deleteRewardById(req.params.id);
    return res.status(204).send();
  } catch (err) {
    return next(err);
  }
}