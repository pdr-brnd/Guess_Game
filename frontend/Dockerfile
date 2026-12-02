# Frontend React + NGINX (serve estáticos e atua como proxy reverso/load balancer)

ARG NODE_VERSION=18
ARG NGINX_VERSION=1.27

# ---- Etapa 1: build do React ----
FROM node:${NODE_VERSION}-alpine AS build

WORKDIR /app
COPY package.json package-lock.json ./
# Não baixar o binário do Cypress (testes e2e não fazem parte da imagem)
RUN CYPRESS_INSTALL_BINARY=0 npm ci

COPY public ./public
COPY src ./src
COPY tsconfig.json ./

# URL vazia => o React usa caminhos relativos (/create, /guess/<id>),
# que o NGINX encaminha ao backend. Mesma origem, sem CORS.
ARG REACT_APP_BACKEND_URL=""
ENV REACT_APP_BACKEND_URL=${REACT_APP_BACKEND_URL}
RUN npm run build

# ---- Etapa 2: NGINX ----
FROM nginx:${NGINX_VERSION}-alpine

COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=build /app/build /usr/share/nginx/html

EXPOSE 80
