FROM node:22-alpine3.22 AS builder

WORKDIR /techradar

COPY package.json package-lock.json ./

RUN set -ex; \
    npm ci

COPY . .

RUN set -ex; \
    npm run build;

FROM nginx:1.29-alpine3.22

COPY --from=builder /techradar/build /usr/share/nginx/html

COPY --from=builder /techradar/about.md /techradar/config.json /techradar/radar /techradar/public /usr/share/nginx/html/

COPY nginx/default.conf /etc/nginx/conf.d/default.conf

EXPOSE 80

CMD ["nginx", "-g", "daemon off;"]
