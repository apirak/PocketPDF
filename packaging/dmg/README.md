# PocketPDF disk image

GitHub Actions builds an ad hoc signed DMG on each push to main and publishes
it as a GitHub prerelease. Each workflow attempt creates a separate tag and
release for the commit built. The app is not notarized, so Gatekeeper may block
it on other Macs. Manual runs are restricted to main.

Run from the repository root on macOS with Python 3. Use a built PocketPDF.app
and a new output path. The script preserves the app's existing signature.

```sh
python3 -m venv /tmp/pocketpdf-dmg-env
/tmp/pocketpdf-dmg-env/bin/python -m pip install dmgbuild==2.0.0
PATH="/tmp/pocketpdf-dmg-env/bin:$PATH" packaging/dmg/build.sh /path/to/PocketPDF.app PocketPDF-1.0.dmg
```

The script verifies the disk image checksum. Open the DMG in Finder to check
the layout and the Applications link. For public distribution, use a Developer ID
signed Release app, then sign, notarize and staple the DMG separately.

Keep the 640 × 380 background and its 2× version aligned with the icon centers
in settings.py. Finder supplies both icons and their labels.
