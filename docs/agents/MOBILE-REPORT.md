# Mobile report (Claude 3, branch launch-mobile)

TASK M1 | COMMIT 0891903 | FILES src/Client/Device.luau, src/Client/TouchDevice.luau (its pure rules), Config.Touch (new), tests/touchdevice.spec.luau | CHECKS tests 531 passed, selene, luau-lsp, NativeCheck same | STUDIO-CHECKS Device Simulator on a phone: `Device.isTouch()` and `isPhone()` true, `safeArea()` leaves out the notch; on a tablet `isPhone()` false; without the simulator both false and `safeArea()` the whole window | REQUESTS none | DECISIONS none
- `safeArea()` counts from the screen's real top left (a ScreenGui with IgnoreGuiInset) and doesn't leave out Roblox's top bar.
- A touch-screen laptop with a mouse is PC. A tablet with only a keyboard or gamepad is still touch, since it has no mouse to aim with.
- The phone limit, a shorter side under 500 pixels, is `Config.Touch.PhoneShortSide`, not yet checked on devices.
