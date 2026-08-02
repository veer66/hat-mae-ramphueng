#!/bin/sh

set -e

: "${HAT_MAE_RAMPHUENG_PREFIX:=$HOME/.local/hat-mae-ramphung}"
: "${HAT_MAE_RAMPHUENG_WINE_VERSION:=11.14}"
export WINEARCH=win32
export WINEPREFIX=$HAT_MAE_RAMPHUENG_PREFIX/wine

line_exe=$(find $WINEPREFIX -name 'LINE.exe' | sed 's/.*drive_c/c:/')

if [ -e $line_exe ]; then
    echo "Cannot find LINE.exe" >&2
    exit 1
fi

cd $HAT_MAE_RAMPHUENG_PREFIX \
 	&& wine-$HAT_MAE_RAMPHUENG_WINE_VERSION-amd64/bin/wine $line_exe
