"""Записывает вид окна DMG в .DS_Store. Аргумент: папка смонтированного образа."""
import os
import sys

from ds_store import DSStore
from mac_alias import Alias

volume = sys.argv[1]
width, height, title_bar = 600, 380, 28

window = {
    "WindowBounds": "{{240, 240}, {%d, %d}}" % (width, height + title_bar),
    "ShowStatusBar": False,
    "ShowTabView": False,
    "ShowToolbar": False,
    "ShowPathbar": False,
    "ShowSidebar": False,
    "ContainerShowSidebar": False,
    "PreviewPaneVisibility": False,
}
icons = {
    "viewOptionsVersion": 1,
    # Только alias: из-за записи pBBk новые версии Finder фон не показывают.
    "backgroundType": 2,
    "backgroundImageAlias": Alias.for_file(os.path.join(volume, ".background.tiff")).to_bytes(),
    "backgroundColorRed": 1.0,
    "backgroundColorGreen": 1.0,
    "backgroundColorBlue": 1.0,
    "arrangeBy": "none",
    "gridOffsetX": 0.0,
    "gridOffsetY": 0.0,
    "gridSpacing": 100.0,
    "iconSize": 120.0,
    "textSize": 13.0,
    "labelOnBottom": True,
    "showIconPreview": False,
    "showItemInfo": False,
    "scrollPositionX": 0.0,
    "scrollPositionY": 0.0,
}
with DSStore.open(os.path.join(volume, ".DS_Store"), "w+") as store:
    store["."]["vSrn"] = ("long", 1)
    store["."]["bwsp"] = window
    store["."]["icvp"] = icons
    store["."]["icvl"] = ("type", b"icnv")
    store["ADB Screenshot.app"]["Iloc"] = (150, 165)
    store["Applications"]["Iloc"] = (450, 165)
