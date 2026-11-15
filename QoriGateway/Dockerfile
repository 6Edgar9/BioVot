FROM node:18-slim

WORKDIR /usr/src/app

# Copiar manifiesto de dependencias e instalar
COPY package*.json ./
RUN npm install --production

# Copiar código fuente y connection profiles
COPY . .

# Exponer el puerto del Gateway
EXPOSE 3000

# Ejecutar el Gateway
CMD ["node", "server.js"]
