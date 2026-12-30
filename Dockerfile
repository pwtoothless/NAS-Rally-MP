# Stage 1: Build the Kotlin web application
FROM ubuntu:24.04 AS builder
WORKDIR /app

# Install OpenJDK 17 and all necessary web build tools in a modern OS environment
RUN apt-get update && \
    apt-get install -y openjdk-17-jdk git python3 make g++ curl libatomic1 && \
    rm -rf /var/lib/apt/lists/*

# Set JAVA_HOME so Gradle can locate the JDK
ENV JAVA_HOME=/usr/lib/jvm/java-17-openjdk-amd64

# Copy build configuration files first for caching
COPY gradlew .
COPY gradle gradle
COPY build.gradle.kts settings.gradle.kts gradle.properties ./

# Copy the rest of the source code
COPY . .

# Compile the production web distribution
# Note: Depending on your Kotlin/JS or Compose Web setup, this task might be 
# :webApp:wasmJsBrowserDistribution or :webApp:build
RUN ./gradlew :webApp:wasmJsBrowserDistribution --no-daemon

# Stage 2: Serve the static files with Nginx
FROM nginx:alpine

# Copy custom nginx configuration with CSP and cache control
COPY nginx.conf /etc/nginx/conf.d/default.conf

# Copy the generated static files into the Nginx HTML directory
COPY --from=builder /app/webApp/build/dist/wasmJs/productionExecutable /usr/share/nginx/html

# Copy root legal markdown files and ensure static /privacy, /privacy-policy, /terms, and /delete-account routes exist
COPY privacy-policy.md /usr/share/nginx/html/privacy-policy.md
COPY terms_of_service.md /usr/share/nginx/html/terms_of_service.md
COPY webApp/src/webMain/resources/privacy-policy/index.html /usr/share/nginx/html/privacy/index.html
COPY webApp/src/webMain/resources/privacy-policy/index.html /usr/share/nginx/html/privacy-policy/index.html
COPY webApp/src/webMain/resources/terms/index.html /usr/share/nginx/html/terms/index.html
COPY webApp/src/webMain/resources/delete-account/index.html /usr/share/nginx/html/delete-account/index.html

# Expose port 8089
EXPOSE 8089

CMD ["nginx", "-g", "daemon off;"]
