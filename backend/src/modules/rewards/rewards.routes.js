import { Router } from "express";
import { auth } from "../../middleware/auth.js";
import {
  addReward,
  editReward,
  getReward,
  listRewards,
  removeReward,
  saveShop,
} from "./rewards.controller.js";

export const rewardsRouter = Router();

// Every route needs the parent token; the parent always comes from the token (never from the body or query).
rewardsRouter.use(auth("parent"));

/**
 * @openapi
 * /api/v1/rewards:
 *   get:
 *     summary: Get all rewards
 *     tags: [Rewards]
 *     security: [{ bearerAuth: [] }]
 *     parameters:
 *       - in: query
 *         name: includeHidden
 *         schema:
 *           type: boolean
 *     responses:
 *       200:
 *         description: List of rewards
 *   post:
 *     summary: Create a new reward
 *     tags: [Rewards]
 *     security: [{ bearerAuth: [] }]
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             required: [title, points]
 *             properties:
 *               title:
 *                 type: string
 *                 example: "Ice cream trip"
 *               emoji:
 *                 type: string
 *                 example: "🍨"
 *               imagePath:
 *                 type: string
 *                 nullable: true
 *               points:
 *                 type: integer
 *                 example: 100
 *               hidden:
 *                 type: boolean
 *                 example: false
 *     responses:
 *       201:
 *         description: Reward created
 *   put:
 *     summary: Save the whole Reward Shop in one request
 *     description: "save: with an id = change it, without = a new reward. remove: ids to delete. Answers the ids in the same order as save."
 *     tags: [Rewards]
 *     security: [{ bearerAuth: [] }]
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             required: [save]
 *             properties:
 *               save:
 *                 type: array
 *                 items:
 *                   type: object
 *                   required: [title, points]
 *                   properties:
 *                     id: { type: string }
 *                     title: { type: string, example: "Ice cream trip" }
 *                     emoji: { type: string, example: "🍨" }
 *                     points: { type: integer, example: 100 }
 *               remove: { type: array, items: { type: string } }
 *     responses:
 *       200: { description: "{ data: { ids } }" }
 */
rewardsRouter.get("/", listRewards);
rewardsRouter.post("/", addReward);
rewardsRouter.put("/", saveShop);

/**
 * @openapi
 * /api/v1/rewards/{id}:
 *   get:
 *     summary: Get a reward by id
 *     tags: [Rewards]
 *     security: [{ bearerAuth: [] }]
 *     parameters:
 *       - in: path
 *         name: id
 *         required: true
 *         schema:
 *           type: string
 *     responses:
 *       200:
 *         description: Reward details
 *       404:
 *         description: Reward not found
 *   patch:
 *     summary: Update a reward by id
 *     tags: [Rewards]
 *     security: [{ bearerAuth: [] }]
 *     parameters:
 *       - in: path
 *         name: id
 *         required: true
 *         schema:
 *           type: string
 *     requestBody:
 *       required: true
 *       content:
 *         application/json:
 *           schema:
 *             type: object
 *             properties:
 *               title:
 *                 type: string
 *               emoji:
 *                 type: string
 *               imagePath:
 *                 type: string
 *                 nullable: true
 *               points:
 *                 type: integer
 *               hidden:
 *                 type: boolean
 *     responses:
 *       200:
 *         description: Reward updated
 *       404:
 *         description: Reward not found
 *   delete:
 *     summary: Delete a reward by id
 *     tags: [Rewards]
 *     security: [{ bearerAuth: [] }]
 *     parameters:
 *       - in: path
 *         name: id
 *         required: true
 *         schema:
 *           type: string
 *     responses:
 *       204:
 *         description: Reward deleted
 *       404:
 *         description: Reward not found
 */
rewardsRouter.get("/:id", getReward);
rewardsRouter.patch("/:id", editReward);
rewardsRouter.delete("/:id", removeReward);