# Layout of the disk image, read by dmgbuild.
import plistlib

app = "dist/Anglais.app"
with open(app + "/Contents/Info.plist", "rb") as plist:
    info = plistlib.load(plist)

format = "UDZO"
files = [app]
symlinks = {"Applications": "/Applications"}
icon = "Resources/AppIcon.icns"
background = "Resources/dmg-background.tiff"
window_rect = ((200, 200), (660, 420))
icon_size = 112
text_size = 13
icon_locations = {"Anglais.app": (180, 236), "Applications": (480, 236)}
