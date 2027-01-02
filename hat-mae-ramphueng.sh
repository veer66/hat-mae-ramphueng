#!/bin/sh

set -eu

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd -P)
OSSLSIGNCODE=osslsigncode-2.17-linux-amd64/osslsigncode
CERTIN=./certin

die() {
    printf '%s\n' "$1" >&2
    exit 1
}

require_cmd() {
    cmd="$1"
    case "$cmd" in
        */*) [ -x "$cmd" ] || die "Cannot find $cmd and it is needed" ;;
        *) command -v "$cmd" >/dev/null 2>&1 || die "Cannot find $cmd and it is needed" ;;
    esac
}

# Wine requires an absolute WINEPREFIX path.
abs_path() {
    target="$1"
    while [ "$target" != "/" ] && [ "${target%/}" != "$target" ]; do
        target="${target%/}"
    done

    if [ -d "$target" ]; then
        (cd "$target" && pwd)
    else
        parent=$(dirname "$target")
        base=$(basename "$target")
        mkdir -p "$parent"
        parent_abs=$(cd "$parent" && pwd)
        if [ "$parent_abs" = "/" ]; then
            printf '/%s\n' "$base"
        else
            printf '%s/%s\n' "$parent_abs" "$base"
        fi
    fi
}

resolve_wineserver() {
    wine_bin="$1"
    case "$wine_bin" in
        */*)
            candidate="$(dirname "$wine_bin")/wineserver"
            if [ -x "$candidate" ]; then
                printf '%s\n' "$candidate"
                return 0
            fi
            ;;
    esac
    printf 'wineserver\n'
}

ensure_prefix() {
    prefix="$1"
    wine_bin="$2"
    wineserver_bin="$3"

    if [ ! -d "$prefix/drive_c/windows" ]; then
        printf 'Initializing Wine prefix: %s\n' "$prefix"
        WINEPREFIX="$prefix" "$wine_bin" wineboot --init
        WINEPREFIX="$prefix" "$wineserver_bin" -w
    elif [ ! -f "$prefix/system.reg" ] || ! grep -q 'CryptSIPDllGetSignedDataMsg' "$prefix/system.reg"; then
        printf 'Repairing Wine registry OID entries in: %s\n' "$prefix"
        # Remove .update-timestamp so wineboot -u re-applies wine.inf registrations.
        rm -f "$prefix/.update-timestamp"
        WINEPREFIX="$prefix" "$wine_bin" wineboot -u
        WINEPREFIX="$prefix" "$wineserver_bin" -w
    fi

    [ -d "$prefix/drive_c/windows" ] || die "Invalid Wine prefix (missing drive_c/windows): $prefix"
    [ -f "$prefix/system.reg" ] || die "Missing system.reg in Wine prefix: $prefix"
    grep -q 'CryptSIPDllGetSignedDataMsg' "$prefix/system.reg" ||
        die "CryptSIPDllGetSignedDataMsg OID entries still missing from $prefix/system.reg"
}

fetch() {
    url=$1

    if command -v wget > /dev/null; then
	wget "$url" -O -
    elif command -v curl > /dev/null; then
	curl --follow "$url"
    else
	die "Require wget or curl"
    fi
}

signed_count=0
skipped_count=0

sign_dir() {
    dir="$1"
    cert="$2"
    key="$3"
    tmp_dir="$4"

    [ -d "$dir" ] || return 0

    for dll in "$dir"/*.dll "$dir"/*.DLL; do
        [ -e "$dll" ] || continue
        base=$(basename "$dll")
        staged="$tmp_dir/$base.signed"

        if err=$($OSSLSIGNCODE sign \
            -certs "$cert" \
            -key "$key" \
            -n "LINE Wine Prefix DLL" \
            -in "$dll" \
            -out "$staged" 2>&1); then
            mv -f "$staged" "$dll"
            signed_count=$((signed_count + 1))
        else
            rm -f "$staged"
            case "$err" in
                *"Unrecognized DOS file type"* | *"unsupported input file type"*)
                    # Wine ships 16-bit NE DLLs (e.g. syswow64/avifile.dll) that
                    # Authenticode cannot sign; skip without aborting the loop.
                    skipped_count=$((skipped_count + 1))
                    ;;
                *)
                    die "osslsigncode failed on $dll: $err"
                    ;;
            esac
        fi
    done
}

sign_prefix_dlls() {
    prefix="$1"

    work_dir=$(mktemp -d "${TMPDIR:-/tmp}/fix-line.XXXXXX")
    trap 'rm -rf "$work_dir"' EXIT INT TERM

    key="$work_dir/code-sign.key"
    cert="$work_dir/code-sign.crt"

    $CERTIN create "$key" "$cert" \
	   --key-type rsa-2048 \
	   --duration 10y \
	   --o "Microsoft Corporation" \
	   --cn "Microsoft Windows" \
	   >/dev/null 2>&1
    # openssl req -x509 -newkey rsa:2048 -nodes \
    #     -keyout "$key" \
    #     -out "$cert" \
    #     -days 3650 \
    #     -subj "/O=Microsoft Corporation/CN=Microsoft Windows" >/dev/null 2>&1

    sign_dir "$prefix/drive_c/windows/system32" "$cert" "$key" "$work_dir"
    sign_dir "$prefix/drive_c/windows/syswow64" "$cert" "$key" "$work_dir"

    if [ -d "$prefix/drive_c/windows/winsxs" ]; then
        for sxs_dir in "$prefix/drive_c/windows/winsxs"/*; do
            [ -d "$sxs_dir" ] || continue
            sign_dir "$sxs_dir" "$cert" "$key" "$work_dir"
        done
    fi

    rm -rf "$work_dir"
    trap - EXIT INT TERM

    printf 'Fixed %s (signed %d PE DLLs, skipped %d non-PE files).\n' \
        "$prefix" "$signed_count" "$skipped_count"
}

: "${HAT_MAE_RAMPHUENG_PREFIX:=$HOME/.local/hat-mae-ramphung}"

require_cmd openssl
require_cmd $OSSLSIGNCODE


HAT_MAE_RAMPHUENG_PREFIX=$(abs_path "$HAT_MAE_RAMPHUENG_PREFIX")
: "${HAT_MAE_RAMPHUENG_WINE_VERSION:=11.23}"
mkdir -p "$HAT_MAE_RAMPHUENG_PREFIX"
cd "$HAT_MAE_RAMPHUENG_PREFIX"

fetch https://desktop.line-scdn.net/win/new/LineInst.exe > LineInst.exe || die "Cannot download LineInst.exe"

fetch https://github.com/Kron4ek/Wine-Builds/releases/download/$HAT_MAE_RAMPHUENG_WINE_VERSION/wine-$HAT_MAE_RAMPHUENG_WINE_VERSION-amd64.tar.xz \
    | tar -xJvf - \
    || die "Cannot download and extract WINE"

wine_bin=wine-$HAT_MAE_RAMPHUENG_WINE_VERSION-amd64/bin/wine
wineserver_bin=$(resolve_wineserver "$wine_bin")

fetch https://github.com/mtrojnar/osslsigncode/releases/download/2.17/osslsigncode-2.17-linux-amd64.tar.gz | tar xzvf -
fetch https://github.com/joemiller/certin/releases/download/v0.3.7/certin_linux_amd64.tar.gz | tar -xzvf - certin

require_cmd "$wine_bin"
require_cmd "$wineserver_bin"
require_cmd $OSSLSIGNCODE
require_cmd $CERTIN

export WINEPREFIX="$HAT_MAE_RAMPHUENG_PREFIX/wine"

ensure_prefix "$WINEPREFIX" "$wine_bin" "$wineserver_bin"
sign_prefix_dlls "$WINEPREFIX"

"$wine_bin" LineInst.exe
