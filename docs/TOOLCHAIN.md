# Toolchain

`.devcontainer/Dockerfile` pins every version and checksum; this page explains them.

| Tool | Version | Source |
|---|---|---|
| devkitARM, libctru, citro3d, portlibs | image `devkitpro/devkitarm:20260610` | Docker Hub |
| Base image | Debian trixie (Azahar and makerom need glibc 2.38 or later) | Docker Hub |
| Host Ruby | 3.1.3, the version embedded in the engine | ruby-build |
| Azahar | 2126.2 | GitHub releases of azahar-emu/azahar |
| makerom | 0.19.0 | GitHub releases of 3DSGuy/Project_CTR |
| bannertool | 1.2.2 | GitHub releases of Epicpkmn11/bannertool |

Ruby 3.1.3 is past its end of life. It must match the engine, and it only processes local files.
