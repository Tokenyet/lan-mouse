# 用快捷鍵在 Windows 和 Mac 之間切換

[English](#english)

這是改過的 Lan Mouse 0.12.0：用 Windows PC 的滑鼠和鍵盤控制 Mac，按快捷鍵來回切換，滑鼠碰到螢幕邊緣不會切換。改的只有 Windows 這一邊，Mac 裝[官方版](https://github.com/feschber/lan-mouse/releases/tag/v0.12.0)就好。

| 按鍵 | 作用 |
|---|---|
| Ctrl + D + C，再全部放開 | 切到 Mac；再按一次切回 PC |
| 按住 Ctrl + D，再按 ↑ 或 ↓ | 調快或調慢 Mac 的滑鼠，每次 10%，會記住 |

平常的 Ctrl + D 還是可以用，放開 D 時才會送出。

## 跟官方版差在哪裡

- **只用快捷鍵切換。** 兩邊都不看螢幕邊緣。`mac-switch.ahk` 透過 Lan Mouse 的控制連線（127.0.0.1:5252）下指令：`{"Enter":0}` 切過去，`"Leave"` 切回來。
- **Mac 的滑鼠手感跟 PC 一樣。** 官方版送的是滑鼠的原始數值，Mac 直接照著移動，那邊的滑鼠速度設定管不到，所以會太靈敏。這一版改送 Windows 算好的移動量，再除以 PC 的顯示縮放比例。`{"PointerSpeed":80}` 可以再調快慢，單位是 %。
- **PC 的游標會讓開。** 切到 Mac 時停在螢幕最右邊，切回來時放回原位。
- **只接受這台 PC 自己的連線。** Windows 防火牆不會跳出來問，但也因此不能反過來用 Mac 控制 PC。這一版也不要裝在 Mac 上。

只在 Windows 11 26H2 上測過。

## 需要什麼

- [AutoHotkey v2](https://www.autohotkey.com/)
- Rust（當時用 1.101.0）和 Visual Studio 的 C++ 編譯工具。這裡沒有附編譯好的程式。

## 怎麼用

1. 在專案的最上層資料夾編譯：

   ```
   cargo build --release --locked --no-default-features -p lan-mouse
   ```

2. 把檔案排成這樣：

   ```
   mac-switch.ahk
   LanMouse-0.12.0\
     lan-mouse-hotkey.exe    由 target\release\lan-mouse.exe 改名
     config.toml             由 config.example.toml 複製，填上 Mac 的 IP
     lan-mouse.exe、*.dll    官方 Windows 版，只用來開設定視窗，可以不放
   ```

3. Mac 打開官方版的 Lan Mouse，PC 執行 `mac-switch.ahk`，按 Ctrl + D + C。第一次連線時，Mac 會問要不要允許這台 PC。

想換快捷鍵，就改 `mac-switch.ahk` 開頭的 `FirstKey` 和 `SecondKey`，再把 `config.toml` 的 `release_bind` 改成同一組。

## English

A modified Lan Mouse 0.12.0 for the Windows side. **Ctrl + D + C** hands mouse and keyboard to a Mac, and the same keys take them back. Touching a screen edge never switches.

- `mac-switch.ahk` (AutoHotkey v2) runs `lan-mouse-hotkey.exe` in the background and sends `{"Enter":0}`, `"Leave"` and `{"PointerSpeed":80}` to its control connection on 127.0.0.1:5252.
- The pointer on the Mac feels like the one on the PC. The official version sends the raw counts of the mouse, and a Mac applies them as they are, whatever tracking speed is set there. This version sends the movement Windows works out from them, divided by the display scale of the PC. Hold **Ctrl + D** and press **↑** or **↓** to make it 10 % faster or slower.
- It accepts connections from the PC itself only, so a Mac can't control the PC with it. Don't install it on the Mac, use the [official release](https://github.com/feschber/lan-mouse/releases/tag/v0.12.0) there.

Build it with `cargo build --release --locked --no-default-features -p lan-mouse`, rename `target\release\lan-mouse.exe` to `lan-mouse-hotkey.exe`, copy `config.example.toml` to `config.toml` with the IP address of the Mac, and arrange the files as shown above. No prebuilt program is provided. Tested on Windows 11 26H2 only.

## 授權 / License

GPL-3.0，和 [Lan Mouse](https://github.com/feschber/lan-mouse) 相同。 / GPL-3.0, like Lan Mouse itself.
