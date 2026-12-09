# Production Deployment & Code Protection Guide
*A continuous, step-by-step checklist to containerize, obfuscate, and deploy your application without exposing raw source code.*

---

### Step 1: Install System Prerequisites
Before you begin, install the required software on the respective machines:
* **On Development PC**: Download and install [Docker Desktop](https://www.docker.com/products/docker-desktop/) (ensure WSL 2 backend is enabled).
* **On Target PC**: Install [Docker Desktop](https://www.docker.com/products/docker-desktop/) or Docker Engine. No Node.js or Flutter SDK is needed on the target PC.

---

### Step 2: Configure Backend Obfuscation (`backend/obfuscate.js`)
On your Development PC, create a new file named `obfuscate.js` inside the `backend/` folder and copy the code from **Appendix 1** into it. 
> *This script will scan your source directories and compile them into secure, scrambled JavaScript inside a `dist/` directory.*

---

### Step 3: Configure Backend Container (`backend/Dockerfile`)
On your Development PC, create a file named `Dockerfile` (no extension) inside the `backend/` folder and copy the code from **Appendix 2** into it.
> *This uses a multi-stage process that runs the obfuscator inside a builder container and copies only the protected files to the final runner image.*

---

### Step 4: Configure Frontend Container (`techno_cart/Dockerfile`)
On your Development PC, create a file named `Dockerfile` (no extension) inside the `techno_cart/` folder and copy the code from **Appendix 3** into it.
> *This compiles the Flutter Web code and serves the output static files securely using Nginx.*

---

### Step 5: Configure Development Orchestration (`docker-compose.yml`)
On your Development PC, create a file named `docker-compose.yml` in the root project folder (inside `techno_craft/techno_craft/`) and copy the code from **Appendix 4** into it.

---

### Step 6: Build the Secure Images (Development PC)
Open PowerShell or Command Prompt on your Development PC, navigate to the project directory, and build the Docker images:
```powershell
cd "c:\Users\DF Team\Downloads\techno_craft\techno_craft"
docker compose build --no-cache
```

---

### Step 7: Export Images to `.tar` Files (Development PC)
Save the newly compiled secure images to archive files:
```powershell
docker save -o backend-image.tar techno_craft-backend:latest
docker save -o frontend-image.tar techno_craft-frontend:latest
```
*Verify that `backend-image.tar` and `frontend-image.tar` have been generated inside the `techno_craft/` folder.*

---

### Step 8: Transfer files to the Target Machine
Copy **only** these three files to the other computer:
1. 📦 `backend-image.tar`
2. 📦 `frontend-image.tar`
3. 📄 `docker-compose.yml` *(Create a new compose file on the target machine and copy the code from **Appendix 5** into it)*

---

### Step 9: Load and Launch on the Target Machine
1. Create a folder on the target machine (e.g., `C:\production-app`) and paste the three copied files inside it.
2. Open a terminal inside that folder.
3. Load the images into the target machine's Docker:
   ```bash
   docker load -i backend-image.tar
   docker load -i frontend-image.tar
   ```
4. Stop any old containers and launch the new environment:
   ```bash
   docker compose down
   docker compose up -d --force-recreate
   ```
5. Test access:
   * **Local Access**: Open your browser and navigate to `http://localhost`
   * **Network Access**: Find the target machine's IP address (run `ipconfig` to get your IPv4, e.g. `192.168.1.14`) and navigate to `http://192.168.1.14` from other devices.

---

### Step 10: How to Update an Existing Deployment
If you have already deployed the app and now need to apply changes:

#### Case 1: You only modified `docker-compose.yml` on the Target Machine
Run this command in the project folder on the Target Machine:
```bash
docker compose up -d
```
> *Docker will intelligently detect that `backend` configuration changed, recreate **only** the `backend` container with the new uploads volume, and leave your database untouched.*

#### Case 2: You made code changes and rebuilt new `.tar` files on Dev PC
1. Re-build and re-export `.tar` files on Dev PC:
   ```powershell
   docker compose build --no-cache
   docker save -o backend-image.tar techno_craft-backend:latest
   docker save -o frontend-image.tar techno_craft-frontend:latest
   ```
2. Copy `backend-image.tar`, `frontend-image.tar`, and `docker-compose.yml` to the Target Machine.
3. Run on Target Machine:
   ```bash
   docker load -i backend-image.tar
   docker load -i frontend-image.tar
   docker compose up -d --force-recreate
   ```
> *All database records (`mongo_data`) and user uploads (`backend_uploads`) will remain **100% safe and intact**.*

---

## Appendices: Configuration Code Reference

### Appendix 1: `backend/obfuscate.js` (Obfuscation Script)
```javascript
const fs = require('fs');
const path = require('path');
const JavaScriptObfuscator = require('javascript-obfuscator');

const srcDir = __dirname;
const outDir = path.join(__dirname, 'dist');

const dirsToObfuscate = ['config', 'controllers', 'middleware', 'models', 'routes', 'services', 'utils'];
const filesToObfuscate = ['server.js'];
const assetsToCopy = ['package.json', 'package-lock.json', 'eng.traineddata'];

function ensureDirectoryExistence(filePath) {
    const dirname = path.dirname(filePath);
    if (fs.existsSync(dirname)) return true;
    ensureDirectoryExistence(dirname);
    fs.mkdirSync(dirname);
}

function obfuscateFile(srcPath, destPath) {
    console.log(`Obfuscating: ${path.relative(srcDir, srcPath)}`);
    const code = fs.readFileSync(srcPath, 'utf8');
    const obfuscationResult = JavaScriptObfuscator.obfuscate(code, {
        compact: true,
        controlFlowFlattening: true,
        controlFlowFlatteningThreshold: 0.75,
        numbersToExpressions: true,
        simplify: true,
        stringArray: true,
        stringArrayCallsTransform: true,
        stringArrayThreshold: 0.75
    });
    ensureDirectoryExistence(destPath);
    fs.writeFileSync(destPath, obfuscationResult.getObfuscatedCode(), 'utf8');
}

function copyFile(srcPath, destPath) {
    console.log(`Copying Asset: ${path.relative(srcDir, srcPath)}`);
    ensureDirectoryExistence(destPath);
    fs.copyFileSync(srcPath, destPath);
}

function processDirectory(dirName) {
    const dirPath = path.join(srcDir, dirName);
    if (!fs.existsSync(dirPath)) return;

    const files = fs.readdirSync(dirPath);
    files.forEach(file => {
        const fullPath = path.join(dirPath, file);
        const destPath = path.join(outDir, dirName, file);
        const stat = fs.statSync(fullPath);

        if (stat.isDirectory()) {
            processDirectory(path.join(dirName, file));
        } else if (file.endsWith('.js')) {
            obfuscateFile(fullPath, destPath);
        } else {
            copyFile(fullPath, destPath);
        }
    });
}

function main() {
    console.log('Starting obfuscation...');
    if (fs.existsSync(outDir)) {
        fs.rmSync(outDir, { recursive: true, force: true });
    }
    fs.mkdirSync(outDir);

    filesToObfuscate.forEach(file => {
        const srcPath = path.join(srcDir, file);
        const destPath = path.join(outDir, file);
        if (fs.existsSync(srcPath)) obfuscateFile(srcPath, destPath);
    });

    dirsToObfuscate.forEach(dir => processDirectory(dir));

    assetsToCopy.forEach(asset => {
        const srcPath = path.join(srcDir, asset);
        const destPath = path.join(outDir, asset);
        if (fs.existsSync(srcPath)) copyFile(srcPath, destPath);
    });

    console.log('Obfuscation complete! Output: ./dist');
}

main();
```

---

### Appendix 2: `backend/Dockerfile` (Secure Multi-Stage Build)
```dockerfile
# --- Stage 1: Build & Obfuscate ---
FROM node:18-bullseye-slim AS builder
WORKDIR /usr/src/app
COPY package*.json ./
RUN npm install
COPY . .
RUN node obfuscate.js

# --- Stage 2: Final Runner Image ---
FROM node:18-bullseye-slim
RUN apt-get update && apt-get install -y \
    graphicsmagick \
    ghostscript \
    imagemagick \
    && (sed -i 's/rights="none" pattern="PDF"/rights="read|write" pattern="PDF"/' /etc/ImageMagick-6/policy.xml || true) \
    && rm -rf /var/lib/apt/lists/*
WORKDIR /usr/src/app
COPY package*.json ./
RUN npm install --production
COPY --from=builder /usr/src/app/dist /usr/src/app
EXPOSE 5001
CMD ["node", "server.js"]
```

---

### Appendix 3: `techno_cart/Dockerfile` (Flutter Web Build)
```dockerfile
# --- Stage 1: Build the Flutter Web Application ---
FROM debian:bullseye-slim AS build-env
RUN apt-get update && apt-get install -y \
    curl git unzip xz-utils zip libglu1-mesa wget \
    && rm -rf /var/lib/apt/lists/*
RUN git clone https://github.com/flutter/flutter.git -b stable /usr/local/flutter
ENV PATH="/usr/local/flutter/bin:/usr/local/flutter/bin/cache/dart-sdk/bin:${PATH}"
RUN flutter doctor
WORKDIR /app
COPY . .
RUN flutter pub get
RUN flutter build web

# --- Stage 2: Serve using Nginx ---
FROM nginx:alpine
COPY --from=build-env /app/build/web /usr/share/nginx/html
EXPOSE 80
CMD ["nginx", "-g", "daemon off;"]
```

---

### Appendix 4: `docker-compose.yml` (Development Machine - Build version)
```yaml
services:
  db:
    image: mongo:latest
    container_name: mongodb_container
    restart: always
    ports:
      - "27017:27017"
    volumes:
      - mongo_data:/data/db

  backend:
    build: ./backend
    container_name: backend_container
    restart: always
    ports:
      - "5001:5001"
    environment:
      - PORT=5001
      - MONGO_URI=mongodb://db:27017/technohandapp
      - JWT_SECRET=supersecretjwtsecretkey12345
      - GEMINI_API_KEY=YOUR_GEMINI_API_KEY
    volumes:
      - backend_uploads:/usr/src/app/uploads
    depends_on:
      - db

  frontend:
    build: ./techno_cart
    container_name: frontend_container
    restart: always
    ports:
      - "80:80"
    depends_on:
      - backend

volumes:
  mongo_data:
  backend_uploads:
```

---

### Appendix 5: `docker-compose.yml` (Target/Production Machine - Image version)
```yaml
services:
  db:
    image: mongo:latest
    container_name: mongodb_container
    restart: always
    ports:
      - "27017:27017"
    volumes:
      - mongo_data:/data/db

  backend:
    image: techno_craft-backend:latest
    container_name: backend_container
    restart: always
    ports:
      - "5001:5001"
    environment:
      - PORT=5001
      - MONGO_URI=mongodb://db:27017/technohandapp
      - JWT_SECRET=supersecretjwtsecretkey12345
      - GEMINI_API_KEY=YOUR_GEMINI_API_KEY
    volumes:
      - backend_uploads:/usr/src/app/uploads
    depends_on:
      - db

  frontend:
    image: techno_craft-frontend:latest
    container_name: frontend_container
    restart: always
    ports:
      - "80:80"
    depends_on:
      - backend

volumes:
  mongo_data:
  backend_uploads:
```
