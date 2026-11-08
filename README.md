# Redis base image with static linking
This is a build container to compile redis-server and redis-cli to run on a gcr.io/distroless/cc

## check release versions
* https://github.com/redis/redis/releases

## build image

```bash
export $(cat .env | xargs)
# build without cache to test new build parameters
docker build --no-cache --build-arg REDIS_VERSION=$REDIS_VERSION -t redis .
# build with cache
docker build --build-arg REDIS_VERSION=$REDIS_VERSION -t redis .

# ACL-User anlegen (Passwort-Hash statt Klartext), siehe users.acl.example
cp users.acl.example users.acl && chmod 644 users.acl   # muss für UID 65532 lesbar sein

# Ports nur auf localhost veröffentlichen
docker run --name redis --rm -p 127.0.0.1:6379:6379 -p 127.0.0.1:9121:9121 \
  -v ./data:/data -v ./redis.conf:/etc/redis.conf:ro \
  -v ./users.acl:/run/secrets/redis-users.acl:ro redis
```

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
