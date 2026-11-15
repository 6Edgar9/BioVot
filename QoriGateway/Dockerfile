FROM node:18-alpine

# Directorio de trabajo en el contenedor
WORKDIR /usr/src/app

# Copiar manifiesto de dependencias e instalar
COPY package*.json ./
RUN npm install --production

# Copiar código fuente
COPY server.js ./

# Exponer el puerto del Gateway
EXPOSE 3000

# Ejecutar el Gateway
CMD ["node", "server.js"]
