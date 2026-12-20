FROM node:24-bookworm-slim
WORKDIR /app
COPY server.cjs ./
COPY skills ./skills
RUN mkdir /data && chown node:node /data
USER node
ENV BIND=0.0.0.0 PORT=8080 DATA_DIR=/data
EXPOSE 8080
CMD ["node","server.cjs"]
