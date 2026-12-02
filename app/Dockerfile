# ---- Giai đoạn build: Gradle + JDK 17 ----
FROM gradle:8.10.2-jdk17-alpine AS build
WORKDIR /src
# Tải thư viện trước để tận dụng cache layer
COPY build.gradle settings.gradle ./
RUN gradle dependencies --no-daemon > /dev/null 2>&1 || true
COPY src ./src
RUN gradle bootJar --no-daemon -x test

# ---- Giai đoạn chạy: chỉ JRE 17 + jar ----
FROM eclipse-temurin:17-jre-alpine
WORKDIR /app
RUN addgroup -S shop && adduser -S shop -G shop
COPY --from=build --chown=shop:shop /src/build/libs/shoplite.jar /app/shoplite.jar

ARG APP_VERSION=dev
ENV APP_VERSION=${APP_VERSION}

USER shop
EXPOSE 8080
# Dùng SERVER_PORT nếu có (mặc định 8080)
HEALTHCHECK --interval=10s --timeout=5s --start-period=60s --retries=5 \
  CMD wget -qO- "http://localhost:${SERVER_PORT:-8080}/actuator/health" | grep -q '"status":"UP"' || exit 1
ENTRYPOINT ["java", "-jar", "/app/shoplite.jar"]
