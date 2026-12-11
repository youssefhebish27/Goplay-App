# The GoPlay server as a container (Hugging Face Spaces, Docker SDK: the app listens on port 7860).
FROM node:22-slim

# Hugging Face runs the container as user 1000: the "node" user of this image
WORKDIR /home/node/app
RUN chown node:node /home/node/app
USER node

# Packages first, so a code change doesn't reinstall them. The install also builds the Prisma client
# (postinstall: prisma generate); the config only needs some database address to load at build time.
COPY --chown=node:node package.json package-lock.json prisma.config.ts ./
COPY --chown=node:node prisma ./prisma
RUN DIRECT_URL=postgresql://build@localhost/build npm ci --omit=dev && npm cache clean --force

COPY --chown=node:node src ./src

# Hugging Face blocks the normal database port (5432): talk to Neon over a WebSocket on 443 instead.
ENV NODE_ENV=production PORT=7860 DB_DRIVER=neon-ws
EXPOSE 7860
CMD ["npm", "start"]
