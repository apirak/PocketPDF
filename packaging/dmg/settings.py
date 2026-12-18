# dmgbuild loads background@2x.png alongside the standard image.
app = defines["app"]
files = [(app, "PocketPDF.app")]
symlinks = {"Applications": "/Applications"}
icon = app + "/Contents/Resources/AppIcon.icns"
background = defines["assets"] + "/background.png"
window_rect = ((180, 160), (640, 380))
icon_size = 116
text_size = 14
icon_locations = {"PocketPDF.app": (164, 204), "Applications": (476, 204)}
