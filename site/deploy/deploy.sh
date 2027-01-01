#!/bin/sh
# Puts ../public on the server, with the newest release for the Adopt button: deploy.sh [user@host]
set -eu
cd "$(dirname "$0")/../public"
host=${1:-db@dbhetz-ubu26}
gh release download --repo davidbudac/catpaw --pattern '*.dmg' --output CatPaw.dmg --clobber
gzip -9 -n -k -f cat.wasm
trap 'rm -f cat.wasm.gz' EXIT
rsync -rtv --delete --chmod=Du=rwx,Dgo=rx,Fu=rw,Fgo=r ./ "$host:/var/www/catpaw/"
