# Running on a console

Needs a New 3DS or New 2DS XL with Luma3DS and the Homebrew Launcher, on the same network as the PC.

## Send a program
1. Open the Homebrew Launcher and press **Y**. It shows the console's IP address and waits.
2. On the PC: `scripts/px send dist/hello.3dsx IP`
3. The program starts by itself. The test app shows `RMXP3DS_TEST hello PASS ... new3ds=1`.
4. Press **START** to leave.

The first version of this app hung on a black screen here (2026-12-31): it waited for a connection to
the PC. If a program ever hangs like that, hold the power button until the console turns off.

## Fetch the results
1. Open ftpd on the console. It shows an address with port 5000.
2. On the PC: `scripts/px logs IP`. Files land in `console-results/`.

To leave out the IP, put it in a file named `.px.local` in the repository root, which Git ignores:
`PX_CONSOLE=192.168.0.10`

Without Wi-Fi, copy the `.3dsx` into `/3ds/` on the SD card and read the results from
`/rmxp3ds/test/`.

## Audio
Sound in homebrew needs `sdmc:/3ds/dspfirm.cdc`, dumped once from your own console with DSP1. Phase 0
does not use it.
