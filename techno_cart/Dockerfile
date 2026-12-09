# --- Stage 1: Build the Flutter Web Application ---
FROM debian:bullseye-slim AS build-env

# Install dependencies needed by Flutter
RUN apt-get update && apt-get install -y \
    curl git unzip xz-utils zip libglu1-mesa wget \
    && rm -rf /var/lib/apt/lists/*

# Download and install Flutter SDK
RUN git clone https://github.com/flutter/flutter.git -b stable /usr/local/flutter
ENV PATH="/usr/local/flutter/bin:/usr/local/flutter/bin/cache/dart-sdk/bin:${PATH}"

# Enable web support and run doctor
RUN flutter doctor

# Set work directory and copy Flutter files
WORKDIR /app
COPY . .

# Fetch dependencies and build the web files
RUN flutter pub get
RUN flutter build web

# --- Stage 2: Serve using Nginx ---
FROM nginx:alpine

# Copy the built web static files from Stage 1 to the Nginx serving folder
COPY --from=build-env /app/build/web /usr/share/nginx/html

# Expose port 80 for the frontend
EXPOSE 80

CMD ["nginx", "-g", "daemon off;"]
