# SPDX-License-Identifier: GPL-3.0-or-later
# Build: scripts/px build sdbench
cmake_minimum_required(VERSION 3.13)
project(portal_xp_sdbench C)

add_executable(sdbench main.c)
target_compile_options(sdbench PRIVATE -Wall -Wextra -Werror)

ctr_generate_smdh(sdbench.smdh
  NAME "Portal XP sdbench"
  DESCRIPTION "Portal XP SD card measurement"
  AUTHOR "Portal XP"
)
ctr_create_3dsx(sdbench SMDH sdbench.smdh)
