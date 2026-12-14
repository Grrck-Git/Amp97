# Third-party license guide

Amp97 uses the following runtime and libraries. The [requirements file](requirements.txt) lists direct package dependencies. This guide summarizes the main components and does not replace the license texts or notices required for a particular build.

| Component | Role | License reference |
| --- | --- | --- |
| [CPython](https://docs.python.org/3/license.html) | Python runtime and standard library | PSF License Agreement and included notices |
| [PySide6 Essentials and Shiboken6](https://doc.qt.io/qtforpython-6/licenses.html) | Qt interface and Python bindings | LGPL-3.0-only, GPL-2.0-only or GPL-3.0-only for the bindings. Check each Qt module and plugin separately. |
| [PyWinRT](https://github.com/pywinrt/pywinrt) | Windows media sessions, Foundation, Collections, Storage Streams and runtime | MIT |
| [PyAudioWPatch](https://pypi.org/project/PyAudioWPatch/) | Windows output visualization | Apache-2.0 for the patch project. Check bundled [PortAudio](https://www.portaudio.com/license.html) and upstream notices too. |
| [NumPy](https://numpy.org/doc/stable/license.html) | Spectrum and waveform analysis | BSD-3-Clause for NumPy. Binary wheels may include additional libraries and notices. |

[PyInstaller](https://pyinstaller.org/en/stable/license.html) builds the optional Mac app locally. Its GPL license includes a bootloader exception. It is not required to run Amp97 from source.

## Sharing a build

A source checkout installs dependencies separately. A portable ZIP or installer may redistribute Python, Qt, plugins and compiled libraries. Before publishing one, inventory the exact files and versions shipped, include applicable license texts, copyright and attribution notices, and check source distribution requirements.

If relying on LGPLv3 for Qt, review [Qt’s LGPL obligations](https://www.qt.io/licensing/open-source-lgpl-obligations). Include the required notices and license texts, provide corresponding library source as required, and preserve the ability to replace or relink the libraries and debug modifications. Check that every bundled module is available under the terms you intend to use.

User-supplied skins and third-party branding remain subject to their owners’ rights. Amp97 does not bundle skin archives.
