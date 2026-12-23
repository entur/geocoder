FROM gcr.io/distroless/java25-debian13:nonroot@sha256:1824306a43ade0e23658a606e8b6bd4422778a5e5d437cfc7c4035dce32396ca

WORKDIR /srv

COPY ./build/libs/proxy-all.jar proxy.jar

# No shell in distroless, so the java invocation that used to live in
# proxy-start.sh is inlined here. Heap and GC flags: JDK_JAVA_OPTIONS in
# helm/geocoder-proxy/values.yaml in entur/geocoder-deployment-config.
ENTRYPOINT ["java", \
  "--enable-native-access=ALL-UNNAMED", \
  "-jar", "proxy.jar"]
