# --- Stage 1: Build & Obfuscate ---
FROM node:20-bullseye-slim AS builder

WORKDIR /usr/src/app

# Copy dependency manifests and install all dependencies (including devDependencies for obfuscator)
COPY package*.json ./
RUN npm install

# Copy raw source code
COPY . .

# Run the obfuscation script to generate dist/
RUN node obfuscate.js

# --- Stage 2: Final Runner Image ---
FROM node:20-bullseye-slim

# Install system dependencies needed for pdf2pic and document processing
RUN apt-get update && apt-get install -y --no-install-recommends \
    graphicsmagick \
    ghostscript \
    imagemagick \
    && (sed -i 's/rights="none" pattern="PDF"/rights="read|write" pattern="PDF"/' /etc/ImageMagick-6/policy.xml || true)

WORKDIR /usr/src/app

# Copy dependency manifests and install ONLY production dependencies
COPY package*.json ./
RUN npm install --production

# Copy ONLY the obfuscated output from the builder stage
COPY --from=builder /usr/src/app/dist /usr/src/app

# Expose the backend port
EXPOSE 5001

# Start the obfuscated server
CMD ["node", "server.js"]
