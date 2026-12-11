#!/usr/bin/env bash
# Puts the committed server (HEAD) on the Hugging Face Space. Only what the server needs is sent
# (no Android apps, no .env). Usage, from the project folder:
#   HF_USER=<name> HF_TOKEN=<write token> bash scripts/deploy-hf.sh
# Database migrations are not run there (port 5432 is blocked): run `npm run db:deploy` with the
# production DIRECT_URL from the laptop before deploying a change that has a new migration.
set -euo pipefail
: "${HF_USER:?set HF_USER}" "${HF_TOKEN:?set HF_TOKEN}"
SPACE="${HF_SPACE:-goplay-api}"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
git archive HEAD Dockerfile .dockerignore package.json package-lock.json prisma.config.ts prisma src | tar -x -C "$tmp"
cp huggingface/README.md "$tmp/README.md"
cd "$tmp"
git init -q -b main
git add -A
git -c user.name="GoPlay deploy" -c user.email="deploy@goplay.local" commit -q -m "Deploy $(date -u +%Y-%m-%dT%H:%MZ)"
git push -q --force "https://$HF_USER:$HF_TOKEN@huggingface.co/spaces/$HF_USER/$SPACE" main
echo "Pushed. The Space builds now: https://huggingface.co/spaces/$HF_USER/$SPACE"
