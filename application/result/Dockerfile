FROM node:20-slim

WORKDIR /result

RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential \
    && rm -rf /var/lib/apt/lists/*

COPY package.json package-lock.json ./
RUN npm ci --production

COPY . .

RUN useradd -m appuser
USER appuser

EXPOSE 4000

CMD [ "npm", "start" ]