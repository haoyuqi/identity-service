#!/bin/sh
set -eu

origin=$1
preferred=$2
container=${3:-}
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# The login page must reference the Vite-built, content-hashed stylesheet, and
# that exact URL must resolve to the file that ships in the image.
curl -fsS "$origin/admin/login" -o "$tmp/login.html"
stylesheet=$(sed -n 's/.*<link rel="stylesheet" href="\([^"]*\)"[^>]*>.*/\1/p' "$tmp/login.html")
case "$stylesheet" in
    "$origin"/*) asset_path=${stylesheet#"$origin"} ;;
    /*) asset_path=$stylesheet ;;
    *) echo "Unexpected login stylesheet URL: '$stylesheet'" >&2; exit 1 ;;
esac
case "$asset_path" in
    /build/assets/auth-*.css) ;;
    *) echo "Login stylesheet must be a content-hashed Vite asset: '$asset_path'" >&2; exit 1 ;;
esac
if [ -n "$container" ]; then
    docker exec "$container" test -f "public$asset_path"
    docker exec "$container" cat "public$asset_path" > "$tmp/reference.css"
fi

check_css() {
    curl -fsS --retry 5 --retry-connrefused --compressed -H "Accept-Encoding: $1" \
        -D "$tmp/headers" -o "$tmp/body" "$origin$asset_path"
    grep -i '^Content-Type: text/css' "$tmp/headers"
    grep -i '^Vary:.*Accept-Encoding' "$tmp/headers"
    actual=$(awk 'tolower($1) == "content-encoding:" {print $2}' "$tmp/headers" | tr -d '\r')
    if [ "$actual" != "$2" ]; then
        echo "For $1 expected '$2', got '$actual'" >&2
        exit 1
    fi
    if [ -n "$container" ]; then
        cmp "$tmp/reference.css" "$tmp/body"
    else
        test -s "$tmp/body"
    fi
}

check_css 'gzip, deflate, br, zstd' "$preferred"
check_css 'br;q=0, gzip' gzip
check_css 'br;q=0.000, gzip;q=0, identity' ''
check_css 'identity' ''

if [ "$preferred" = br ]; then
    check_css 'br' br
    curl -fsS -H 'Accept-Encoding: br, gzip' -D "$tmp/headers" -o /dev/null "$origin/admin/login"
    if grep -i '^Content-Encoding:' "$tmp/headers"; then
        echo 'Login HTML must stay uncompressed.' >&2
        exit 1
    fi
else
    check_css 'br' ''
fi
