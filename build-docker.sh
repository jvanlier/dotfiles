#!/usr/bin/env bash
set -ex

docker build --tag dotfiles-ubuntu24 -f docker/ubuntu-24-lts/Dockerfile .
docker build --tag dotfiles-debian12 -f docker/debian-12-bookworm/Dockerfile .
