# SPDX-License-Identifier: GPL-3.0-or-later
# An error that no script handles and that has no backtrace, as when memory or the stack runs out. The app must
# show it and close in order (the check reads that in its log). The emulator does not notice writes to read-only
# memory on the way: "fail" of the remote control does the same on the console.
Unplaced = Class.new(StandardError) { def backtrace = nil }

Graphics.update
raise Unplaced, 'on purpose'
