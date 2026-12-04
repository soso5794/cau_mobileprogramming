FROM node:24-bookworm-slim
WORKDIR /app
COPY server/package*.json ./server/
RUN cd server && npm ci --omit=dev
COPY server/*.mjs ./server/
COPY build/web ./web/
RUN mkdir /data && chown node:node /data
ENV NODE_ENV=production BIND_HOST=0.0.0.0 PORT=8787 DATABASE_PATH=/data/team.sqlite WEB_ROOT=/app/web
USER node
WORKDIR /app/server
EXPOSE 8787
CMD ["node", "index.mjs"]
