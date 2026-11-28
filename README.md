# Redis base image with static linking
This is a build container that compiles redis-server and redis-cli statically from source and copies them into a small runtime image. `Dockerfile` builds on Debian and runs on distroless (`gcr.io/distroless/base-nossl-debian13`), `Dockerfile.ubi` builds on UBI 10 and runs on `ubi-micro`.

The Redis version comes from `REDIS_VERSION` in `.env`. Both builds disable TLS, systemd support and the Redis modules, because the modules need Rust.

## check release versions
* https://github.com/redis/redis/releases

## Dockerfiles

| File | Build base | Runtime base | Runtime user |
|------|-----------|--------------|--------------|
| `Dockerfile` | `debian:trixie-slim` | `gcr.io/distroless/base-nossl-debian13:nonroot` | `65532` |
| `Dockerfile.ubi` | `ubi10/ubi` | `ubi10/ubi-micro` | `1001` (GID 0) |

## build image

```bash
export $(cat .env | xargs)

# Debian / distroless (tag: redis)
docker build --build-arg REDIS_VERSION=$REDIS_VERSION -t redis .

# UBI 10 / ubi-micro (tag: redis:ubi)
docker build -f Dockerfile.ubi --build-arg REDIS_VERSION=$REDIS_VERSION -t redis:ubi .

# build without cache to test new build parameters (add --no-cache)
docker build --no-cache --build-arg REDIS_VERSION=$REDIS_VERSION -t redis .
docker build --no-cache -f Dockerfile.ubi --build-arg REDIS_VERSION=$REDIS_VERSION -t redis:ubi .
```

## run image

```bash
# ACL-User anlegen (Passwort-Hash statt Klartext), siehe users.acl.example
cp users.acl.example users.acl && chmod 644 users.acl   # muss für UID 65532 bzw. 1001 lesbar sein

# Debian / distroless – Ports nur auf localhost veröffentlichen
docker run --name redis --rm -p 127.0.0.1:6379:6379 -p 127.0.0.1:9121:9121 \
  -v ./data:/data -v ./redis.conf:/etc/redis.conf:ro \
  -v ./users.acl:/run/secrets/redis-users.acl:ro redis

# UBI – gleiche Optionen, anderes Image
docker run --name redis-ubi --rm -p 127.0.0.1:6379:6379 -p 127.0.0.1:9121:9121 \
  -v ./data:/data -v ./redis.conf:/etc/redis.conf:ro \
  -v ./users.acl:/run/secrets/redis-users.acl:ro redis:ubi
```

`./data` muss für den Container-User schreibbar sein (`65532` bzw. `1001`).

Vor dem ersten `docker run` selbst anlegen, sonst erzeugt Docker das Verzeichnis als root. Per ACL
bleibt es im Besitz des eigenen Users und braucht kein `sudo`:

```bash
mkdir -p data
setfacl -m u:65532:rwx,u:1001:rwx data      # Zugriff für beide Container-User
setfacl -d -m u:65532:rwx,u:1001:rwx data   # Default-ACL: neue Dateien erben die Rechte
```

Alternative: `sudo chown 65532:65532 data` (Debian/distroless) bzw. `sudo chown 1001:1001 data` (UBI).

## image
```
REPOSITORY         TAG       IMAGE ID       CREATED             SIZE
redis              latest    f66e558e611f   4 seconds ago       52.1MB
```

## revs
* https://redis.io/docs/latest/operate/oss_and_stack/install/build-stack/debian-bookworm/

## non static build run errors
```
/usr/local/bin/redis-server: /usr/lib/x86_64-linux-gnu/libstdc++.so.6: version `GLIBCXX_3.4.32' not found (required by /usr/local/bin/redis-server)
/usr/local/bin/redis-server: /lib/x86_64-linux-gnu/libm.so.6: version `GLIBC_2.38' not found (required by /usr/local/bin/redis-server)
/usr/local/bin/redis-server: /lib/x86_64-linux-gnu/libc.so.6: version `GLIBC_2.38' not found (required by /usr/local/bin/redis-server)
```

## non systemd-dev build run errors
```
/usr/local/bin/redis-server: error while loading shared libraries: libsystemd.so.0: cannot open shared object file: No such file or directory
```
