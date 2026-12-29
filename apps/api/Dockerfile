FROM ghcr.io/graalvm/native-image-community:21 AS build
RUN microdnf install -y findutils && microdnf clean all
WORKDIR /src
COPY gradlew settings.gradle.kts build.gradle.kts ./
COPY gradle gradle
RUN ./gradlew --no-daemon dependencies > /dev/null
COPY src/main src/main
ARG QUICK_BUILD=""
RUN ./gradlew --no-daemon nativeCompile ${QUICK_BUILD:+-PquickBuild}

FROM gcr.io/distroless/base-debian12:nonroot
COPY --from=build /src/build/native/nativeCompile/music-school-api /app/music-school-api
EXPOSE 8080
ENTRYPOINT ["/app/music-school-api"]
