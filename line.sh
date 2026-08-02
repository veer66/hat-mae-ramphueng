#!/bin/sh

HAT_MAE_RAMPHUENG_PREFIX=$HOME/.local/hat-mae-ramphung
HAT_MAE_RAMPHUENG_WINE_VERSION=11.14

cd $HAT_MAE_RAMPHUENG_PREFIX || die "Cannot find $HAT_MAE_RAMPHUENG_PREFIX"

wine-$HAT_MAE_RAMPHUENG_WINE_VERSION-amd64/bin/wine 'wine/drive_c/users/veer/AppData/Roaming/Microsoft/Windows/Start Menu/Programs/LINE/LINE.lnk'
