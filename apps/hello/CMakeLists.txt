# SPDX-License-Identifier: GPL-3.0-or-later
# Build: scripts/px build hello
cmake_minimum_required(VERSION 3.13)
project(portal_xp_hello C)

add_executable(hello main.c)
target_compile_options(hello PRIVATE -Wall -Wextra -Werror)

ctr_generate_smdh(hello.smdh
  NAME "Portal XP hello"
  DESCRIPTION "Portal XP toolchain test"
  AUTHOR "Portal XP"
)
ctr_create_3dsx(hello SMDH hello.smdh)
