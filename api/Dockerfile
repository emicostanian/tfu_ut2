FROM node:18-alpine
WORKDIR /app

# Toolchain para módulos nativos (bcrypt, sqlite3)
RUN apk add --no-cache python3 make g++ sqlite sqlite-dev

COPY package.json ./
RUN npm install --production

COPY . .
RUN mkdir -p /data
ENV PORT=3000

CMD ["node","index.js"]
