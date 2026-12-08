FROM node:22-alpine

WORKDIR /app
ENV NODE_ENV=production
COPY --chown=node:node relay.js ./
USER node
EXPOSE 8000
CMD ["node", "relay.js"]
