# 02 — Bootloader unlock (official MiUnlock flow from Linux)

## Status

- The phone is still **LOCKED** (`fastboot getvar unlocked` → `no`).
- On **2026-12-18 19:18 +07** the Xiaomi unlock API replied:
  ```
  code: 20036
  description: Please unlock 29 hours later. And do not add your account in MIUI again, otherwise you will wait from scratch
  ```
  → **unlock allowed after 2026-12-20 00:18 +07** (recommend 01:18+, i.e. 30 h after reply). Allow a small tolerance and re-check.
- **Do not** remove/logout the Xiaomi account on the phone, and do not use "Add account and device" again — both reset the 72 h timer.

## History / error codes

1. `code: 20041 — Sorry, your MI ID is not associated with a phone number`
   - Cause: the Xiaomi account (userId `6844322095`, same as on device in `dumpsys account`, type `com.xiaomi`) had **no phone number bound**.
   - Fix: open `https://account.xiaomi.com/pass/serviceLogin?checkSafePhone=true` (special link from the MiUnlockTool error dictionary; redirects to login with `checkSafePhone=true`) → log in with the same account → add + verify a phone number by OTP. (Normal Settings/web "phone number" entry is hidden for email-only accounts.)
   - After that, also run Settings → Developer options → Mi Unlock status → Add account and device (to be sure the binding is current), then reboot to fastboot and re-run the tool.
2. `code: 20036 — Please unlock 29 hours later...` → normal 72 h waiting period (we had used ~43 h already).
   - As a side effect of this success, the API now had the account's phone binding and a countdown.

Other known codes (for reference): 20033 account not authorized (try enabling Find Device or another account), 10013 device not activated (boot into MIUI once, use it, log in), 20041 phone number not associated.

## Tooling set up in `~/creek-flash`

- `.venv/` with `miunlock` (open-source MiUnlock CLI, `miunlock` package) + deps.
- `unlock-creek.sh`:
  ```bash
  #!/usr/bin/env bash
  # checks adb/fastboot presence, then runs .venv/bin/miunlock interactively
  ```
  It prints adb/fastboot device lists and asks Enter before starting.
- MiUnlock session is cached in `~/.migatesession/unlockApi/session.json` (userId 6844322095). `miunlock` prompts:
  1. `How would you like to log in?  1 - Browser (default)  2 - Terminal  3 - QR code`
     - 1 (browser) uses the desktop browser OAuth flow; on this machine the login was done with browser and succeeded ("Login successful, Account Region: TH, dataCenterZone: Singapore").
  2. `(Enter to continue, m to change dataCenterZone)` — Singapore is correct for TH.
  3. `[ Ensure your Xiaomi device is in fastboot mode ] <` → checks `fastboot devices`
  4. `The device will clear user data when unlocked` → `Press 'Enter' to continue — unlock(encryptData)`.

### How the unlock was driven (tmux)

`tmux new-session -d -s unlock2 -c ~/creek-flash './unlock-creek.sh; ...'` then `tmux send-keys -t unlock2 Enter` at each prompt, `tmux capture-pane -p -S -80 -t unlock2` to read output. Working device: `8c788fb1 fastboot`.

## Unlock command (when timer is up)

```bash
adb reboot bootloader            # or: connect while holding Vol- + Power
fastboot devices                 # expect 8c788fb1 fastboot
cd ~/creek-flash && ./unlock-creek.sh
# (already-logged-in prompt: Enter; dataCenterZone: Enter; confirm wipe: Enter)
fastboot getvar unlocked         # -> unlocked: yes
```
Unlock **wipes user data** (encryption data + userdata). FRP: the phone had ~20 Google accounts; per crDroid install notes delete Google accounts before the wipe to avoid Factory Reset Protection at setup. If a Google account prompt appears after wipe, sign in with one of the previously used accounts.

## After unlock

- `fastboot getvar unlocked` must print `unlocked: yes`.
- Continue with `docs/06-flash-and-rollback.md`.
- Keep `~/creek-flash/backup-stock/` for rollback (flash back stock `boot_a.img` etc. at any time with fastboot).
