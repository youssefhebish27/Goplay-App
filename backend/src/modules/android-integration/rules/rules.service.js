// Description: The child's daily limits. Saving them changes the policy (+1 version),
// so the child's phone picks up the new limit on its next sync.

import { prisma } from "../../../lib/prisma.js";
import { getOwnChild } from "../../children/children.service.js";

const ruleFields = {
  schoolDayLimitMin: true,
  weekendLimitMin: true,
  missionsEarnTime: true,
  unlockMinutes: true,
  maxEarnedPerDayMin: true,
  policyVersion: true,
};

export const getRules = async (parentId, childId) => {
  await getOwnChild(parentId, childId);
  return prisma.screenRule.upsert({ where: { childId }, update: {}, create: { childId }, select: ruleFields });
};

export const saveRules = async (parentId, childId, { schoolDayLimitMin, weekendLimitMin }) => {
  await getOwnChild(parentId, childId);
  return prisma.screenRule.upsert({
    where: { childId },
    update: { schoolDayLimitMin, weekendLimitMin, policyVersion: { increment: 1 } },
    create: { childId, schoolDayLimitMin, weekendLimitMin, policyVersion: 2 },
    select: ruleFields,
  });
};
