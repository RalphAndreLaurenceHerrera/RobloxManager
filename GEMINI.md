# Project Rules: RobloxManager

- Target **AutoHotkey v2 (`#Requires AutoHotkey v2.0`)** strictly. Never use AHK v1 syntax (no `IfWinActive`, no legacy `:=` vs `=` confusion, no `Gosub`, no unparenthesized command calls).
- Preserve existing module boundaries (`modules\*.ahk`) and global `SendMode("Input")` unless a localized `SendEvent` is explicitly requested.
- Make minimal, targeted fixes only. Do not refactor unrelated functions or add new features without asking first.
- Ask for clarification before editing if a requirement or file dependency is ambiguous.
- Always check Win32 GDI/DllCall resource pairing (`SelectObject` restore before `GetDIBits`, `DeleteObject`, `DeleteDC`, `ReleaseDC`).