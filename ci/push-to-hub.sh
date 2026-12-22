#!/usr/bin/env bash
# shellcheck source=/dev/null
. .env

# ATTENTION! remember to change the uid and gid to defaults 1000/1000 
# see build-docker-image.sh

# docker login -u parrotrueper
echo "runs on host"
docker image tag "${RESULT_IMAGE:?}" "${HUB_TAG:?}:${VERSION_TAG:?}"
docker push "${HUB_TAG:?}:${VERSION_TAG:?}"
