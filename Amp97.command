#!/bin/bash
# Finder starts .command files outside the extracted directory.
set -e
cd "$(dirname "$0")"
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
py=.venv/bin/python
if ! "$py" -c 'import sys; assert sys.version_info >= (3,10)' 2>/dev/null; then
    found=no
    for candidate in python3.12 python3.13 python3.11 python3.10 python3.14 python3; do
        path=$(command -v "$candidate" || true)
        # Avoid triggering the Command Line Tools installer via Apple's stub.
        if [[ -z "$path" || "$path" == /usr/bin/* ]]; then continue; fi
        if "$path" -c 'import sys; assert sys.version_info >= (3,10)' 2>/dev/null; then
            "$path" -m venv .venv
            found=yes
            break
        fi
    done
    if [[ $found == no ]]; then
        echo "Install Python 3.12 from https://www.python.org/downloads/macos/ and reopen Amp97.command."
        exit 1
    fi
fi
if ! "$py" -c 'from PySide6.QtWidgets import QApplication' 2>/dev/null; then
    echo "Setting up Amp97 in .venv..."
    "$py" -m pip --version >/dev/null 2>&1 || "$py" -m ensurepip --upgrade
    "$py" -m pip install -r requirements.txt
fi
if [[ ${1:-} == --build-mac ]]; then
    "$py" -m pip install "pyinstaller>=6.12,<7"
    "$py" mac_icon.py
    /usr/bin/iconutil -c icns build/Amp97.iconset -o build/Amp97.icns
    export AMP97_AUDIO=0
    if [[ $(sw_vers -productVersion | cut -d. -f1) -ge 13 ]] && xcode-select -p >/dev/null 2>&1; then
        if xcrun clang -O2 -dynamiclib -fobjc-arc -fblocks -mmacosx-version-min=13.0 \
            -arch "$("$py" -c 'import platform; print(platform.machine())')" \
            -framework Foundation -framework ScreenCaptureKit -framework CoreMedia \
            -framework AudioToolbox mac_audio.m -o build/AmpAudio.dylib; then
            "$py" -m pip install "numpy>=1.26,<3"
            export AMP97_AUDIO=1
        fi
    fi
    if [[ $AMP97_AUDIO == 0 ]]; then
        echo "Building without live meters. Requires macOS 13+ and current Xcode Command Line Tools."
    fi
    "$py" -m PyInstaller --noconfirm Amp97.spec
    /usr/bin/codesign --verify --deep --strict dist/Amp97.app
    dist/Amp97.app/Contents/MacOS/Amp97 --check-bundle
    echo "Drag Amp97.app into Applications. Quit any previous copy first."
    /usr/bin/open -R "$PWD/dist/Amp97.app"
    exit 0
fi
exec "$py" amp97.py "$@"
