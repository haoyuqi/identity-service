#!/bin/sh
set -eu

origin=$1
preferred=$2
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

check_css() {
    curl -fsS --retry 5 --retry-connrefused --compressed -H "Accept-Encoding: $1" \
        -D "$tmp/headers" -o "$tmp/body" "$origin/css/auth.css"
    grep -i '^Content-Type: text/css' "$tmp/headers"
    grep -i '^Vary:.*Accept-Encoding' "$tmp/headers"
    actual=$(awk 'tolower($1) == "content-encoding:" {print $2}' "$tmp/headers" | tr -d '\r')
    if [ "$actual" != "$2" ]; then
        echo "For $1 expected '$2', got '$actual'" >&2
        exit 1
    fi
    cmp public/css/auth.css "$tmp/body"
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
