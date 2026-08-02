#!/bin/sh

set -e

die() {
    echo "$1" >&2
    exit 1
}

: "${HAT_MAE_RAMPHUENG_PREFIX:=$HOME/.local/hat-mae-ramphung}"
: "${HAT_MAE_RAMPHUENG_WINE_VERSION:=11.14}"

command -v wget 2> /dev/null || die "Cannot find wget and it is needed"

mkdir -p $HAT_MAE_RAMPHUENG_PREFIX
cd $HAT_MAE_RAMPHUENG_PREFIX

wget https://desktop.line-scdn.net/win/new/LineInst.exe || die "Cannot download LineInst.exe"
wget https://github.com/Kron4ek/Wine-Builds/releases/download/$HAT_MAE_RAMPHUENG_WINE_VERSION/wine-$HAT_MAE_RAMPHUENG_WINE_VERSION-amd64.tar.xz -O - \
    | tar -xJvf - \
    || die "Cannot download and extract WINE"

export WINEARCH=win32
export WINEPREFIX=$HAT_MAE_RAMPHUENG_PREFIX/wine

wine-$HAT_MAE_RAMPHUENG_WINE_VERSION-amd64/bin/wine LineInst.exe
