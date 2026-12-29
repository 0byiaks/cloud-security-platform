FROM ghcr.io/stefanprodan/podinfo:7.1.0 AS podinfo

FROM alpine:3.25.1

RUN apk add --no-cache ca-certificates \
    && addgroup -S app \
     && adduser -S -G app app 

WORKDIR /home/app

COPY --from=podinfo /home/app/podinfo ./podinfo
COPY --from=podinfo /home/app/kustomize ./kustomize
COPY --from=podinfo /usr/local/bin/podcli /usr/local/bin/podcli

RUN chown -R app:app /home/app
USER app

EXPOSE 9898
CMD ["./podinfo"]