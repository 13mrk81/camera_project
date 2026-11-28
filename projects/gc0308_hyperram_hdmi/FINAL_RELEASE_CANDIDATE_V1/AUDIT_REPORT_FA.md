# گزارش ممیزی فنی — GC0308 + HyperRAM + HDMI

تاریخ: 2026-11-29  
شاخه: `feature/gc0308-hyperram-hdmi`  
Commit مبنا: `328bc97b0abf528b27de48603624306e0034265b`  
وضعیت: **Final Release Candidate V1؛ هنوز hardware sign-off نشده است.**

## خلاصه نتیجه

علت اصلی و مستقیم `No Signal` در نسخه ممیزی‌شده، clock input اشتباه بود: پورت `clk8` به پایه 10 متصل شده بود. در Tang Nano 4K پایه 10 برای LED روی برد است؛ clock reference برد روی پایه 45 قرار دارد. هم‌زمان process آزادسازی `rst_n` نیز با `clk8` clock می‌شد. بنابراین بدون clock روی pin 10، reset از حالت active خارج نمی‌شد؛ در نتیجه reset ورودی CLKDIV فعال می‌ماند، `clk_pixel` تولید نمی‌شد و OSER10/TMDS clock شروع به ارسال نمی‌کردند.

Candidate این خطا را اصلاح می‌کند: ورودی 27 MHz روی pin 45 اکنون مرجع reset و هر دو PLL است. PLL دوربین از این مرجع 24 MHz تولید می‌کند.

## 1. Pinout و برد

منابع:
- Sipeed Tang Nano 4K board page: https://wiki.sipeed.com/hardware/en/tang/Tang-Nano-4K/Nano-4K.html
- Sipeed LED/pin tutorial: https://wiki.sipeed.com/hardware/en/tang/Tang-Nano-4K/examples/led.html
- Sipeed HDMI reference CST: https://github.com/sipeed/TangNano-4K-example/blob/main/hdmi_720p/src/hdmi.cst
- Sipeed camera-HDMI source/CST: https://github.com/sipeed/TangNano-4K-example/tree/main/camera_hdmi

| Function | FPGA pin(s) | Finding |
|---|---:|---|
| On-board 27 MHz reference clock | 45 | ورودی اصلی Candidate |
| On-board LED | 10 | clock input نیست؛ استفاده قبلی اشتباه بود |
| TMDS data 0 differential pair | 30/29 | با upstream Sipeed مطابق |
| TMDS data 1 differential pair | 32/31 | مطابق |
| TMDS data 2 differential pair | 35/34 | مطابق |
| TMDS clock differential pair | 28/27 | مطابق |
| GC0308 XCLK | 33 | حفظ شده |
| `key2_n_i` | 15 | انتخاب پروژه حفظ شده؛ عملکرد کلید روی برد باید تست شود |

CST قبلی pin 10 را به `clk8` وصل کرده بود. این constraint در Candidate حذف شده؛ نگاشت TMDS تغییر داده نشده است.

## 2. Clock tree و PLL

### Video PLL
Wrapper و نسبت selectorهای موجود در `Gowin_PLLVR.v`:
- input = 27 MHz
- `IDIV_SEL=2` → divide by 3
- `FBDIV_SEL=13` → multiply by 14
- `ODIV_SEL=8`

نسبت فرکانس خروجی wrapper: `27 × 14 / 3 = 126 MHz`. پس مقدار 125.875 MHz در IPC/مستندات قبلی با wrapper موجود سازگار نبود. Candidate مقدار IPC را به 126 MHz هماهنگ کرده است. CLKDIV با DIV_MODE=5، pixel clock برابر 25.2 MHz می‌دهد.

SVO adapter به‌صورت پیش‌فرض `SVO_MODE="640x480V"` دارد:
- H total = 16 + 96 + 48 + 640 = 800
- V total = 10 + 2 + 33 + 480 = 525
- 25.2 MHz / (800 × 525) = 60 Hz

پس این design در وضعیت فعلی 720p نیست؛ خروجی SVO برابر VGA 640×480 در حدود 60 Hz است.

### Camera PLL
Wrapper قبلی ورودی 8 MHz را انتظار داشت، اما آن ورودی به pin 10 (LED) متصل شده بود. Candidate مقادیر محاسباتی 27→24 MHz را قرار می‌دهد:
- `IDIV_SEL=8` یعنی divide by 9
- `FBDIV_SEL=7` یعنی multiply by 8
- `ODIV_SEL=32`
- PFD = 27/9 = 3 MHz
- CLKOUT = 27×8/9 = 24 MHz
- VCO = 24×32 = 768 MHz

این یک نقطه‌کار محاسباتی است؛ قبول شدن دقیق پارامترها باید از طریق Gowin IP Core Generator روی GW1NSR-4C بررسی شود. فایل wrapper دستی در Candidate جایگزین regeneration رسمی نیست.

## 3. HDMI transmitter path

مسیر:
`RGB565 FIFO -> rgb565_fifo_stream -> SVO encoder -> 3x TMDS encoder -> 3x OSER10 -> ELVDS_OBUF -> HDMI connector`

بررسی:
- TMDS encoder موجود از پیاده‌سازی SVO upstream گرفته شده و تغییر تصادفی در آن لازم نبود.
- OSER10 نسبت 10:1 را از دو clock با نسبت 5:1 pixel/fast clock می‌گیرد.
- نگاشت differential pairs با Sipeed `hdmi_720p` مطابقت دارد.
- SVO mode واقعی 640x480V است، نه 720p.

بنابراین مشکل No Signal پیش از pixel/serializer data path و در ورودی کلاک/reset قرار داشت.

## 4. GC0308 configuration و DVP

مراجع:
- Espressif register definitions: https://github.com/espressif/esp32-camera/blob/master/sensors/private_include/gc0308_regs.h
- Linux mainline driver: https://github.com/torvalds/linux/blob/master/drivers/media/i2c/gc0308.c
- GalaxyCore GC0308 datasheet (public PDF source referenced in project research)

نقاط تطبیق‌شده:
- I2C 7-bit address = `0x21`; byte آدرس write روی bus برابر `0x42` است.
- Chip ID مورد انتظار در readback = `0x9B`.
- Register `0x24=0xA6`: nibble پایینی `0x6` انتخاب RGB565 است. مقدار `0xA2` در بعضی driverها حالت YCbYCr/YUV422 است و نباید به‌جای RGB565 خوانده شود.
- `0x25=0x0F` و `0x26=0x03` مطابق sequence پروژه برای خروجی DVP و polarity sync استفاده شده‌اند.
- sequence دارای readback برای Chip ID، window و mode registers است؛ سپس register 0x24 جداگانه با A6 مقایسه می‌شود.
- capture path به 640×480 و 1280 byte در active line متکی است؛ این تعداد باید روی برد از line counters سنسور تأیید شود.

Sipeed camera-HDMI رسمی برای OV2640 است. از آن برای pinout/clock/HDMI PHY استفاده شده، نه برای register sequence سنسور GC0308.

## 5. Reset و CDC

Candidate اصلاحات زیر را دارد:
- reset عمومی با `hdmi_ref_clk` (27 MHz) deassert می‌شود.
- reset محلی camera PCLK با دو مرحله synchronizer در `cam_pclk` آزاد می‌شود.
- packer، write side از FIFO ورودی و source reset دو pulse CDC از `cam_pclk_rst_n` استفاده می‌کنند.
- reset داخلی capture در `camera_interface` همچنان synchronizer مخصوص PCLK خود را دارد.
- I2C controller به direct entity instantiation تبدیل شده؛ پورت‌های واقعی entity صریحاً map شده‌اند و debug/ack_count استفاده‌نشده `open` هستند. این کار mismatch بین component declaration قدیمی و interface فعلی را حذف می‌کند.

## 6. HyperRAM — build blocker

پیکربندی IPC:
- W956x8MKY, DQ x8
- 22-bit user address
- Burst Mode 32 (8 × 32-bit words)
- MEMORY_CLK = 126 MHz

فایل generated موجود در snapshot قبلی برای 96 MHz بوده و در GPRJ غیرفعال است. این رفتار درست است: نباید خروجی قدیمی روی memory clock جدید فعال شود. پیش از build باید IP از IPC با 126 MHz دوباره تولید شود، پورت‌ها و latency بررسی شوند و بعد source جدید فعال شود.

## 7. موارد باز برای sign-off

### اصلاحات انجام‌شده در Candidate
1. حذف pin 10 به‌عنوان clock.
2. استفاده از clock مرجع pin 45 برای reset و PLLها.
3. هماهنگ‌سازی video PLL IPC روی 126 MHz مطابق wrapper.
4. camera PCLK-domain reset synchronization.
5. direct I2C entity instantiation با port map کامل.

### هنوز تأیید نشده
1. Regeneration رسمی هر دو PLL و HyperRAM IP در Gowin IDE.
2. Compile، synthesis و place-and-route روی GW1NSR-4C.
3. Generated clocks و timing closure؛ SDC فعلی فقط primary clock را تعریف می‌کند.
4. CDC بررسی‌شده بین cam_pclk، usr_clk و clk_pixel.
5. تأیید command acceptance، BL32 و read-data-valid latency در IP تولیدشده.
6. تأیید 480 line/frame و 1280 byte/line در capture زنده.
7. تأیید TMDS clock و monitor lock روی برد.
8. تأیید 30 unique fps از دوربین و replay نزدیک 60 Hz.

**نتیجه:** Candidate از نظر static logic ممیزی و اصلاح شده، اما تا تکمیل موارد بالا نباید به‌عنوان hardware-verified final release معرفی شود.

## 8. منابع مرجع تکمیلی
- Gowin GW1NSR-4C device datasheet DS861 و PLLVR documentation.
- Gowin OSER10 user guide.
- Sipeed Tang Nano 4K official examples: `hdmi_720p`, `camera_hdmi`.
- Community HDMI TX reference: https://github.com/dhia-zerrari/nano4k_hdmi_tx

در release نهایی باید commit/tag منابع upstream نیز ثبت شوند تا ممیزی قابل تکرار بماند.


## 9. Reset input pull-up
ورودی `key2_n_i` روی pin 15 از `PULL_MODE=NONE` به `PULL_MODE=UP` تغییر داده شده است. مثال رسمی Sipeed برای کلید متصل به pin 15 از pull-up استفاده می‌کند؛ این کار باعث می‌شود ورودی reset در حالت رها بودن کلید floating نماند. نوع IO و شماره پایه عوض نشده‌اند.


## 10. ELVDS_OBUF complementary-output connectivity

The pre-candidate transmitter connected each `ELVDS_OBUF.OB` output to an internal `*_unused` net instead of exposing it at the design top level. The top-level ports exposed only the P side. Gowin's PA2014 warning/error refers to a primitive output pin that is not connected to a top-level port; this exact pattern is therefore a direct candidate for the PA2014 reported in the earlier build.

Candidate V1 now exposes:
- `O_tmds_clk_p` and `O_tmds_clk_n`
- `O_tmds_data_p[2:0]` and `O_tmds_data_n[2:0]`

The `OB` ports now map directly to the corresponding N ports through `svo_stream_tx` and the VHDL top-level. The CST retains Sipeed's differential pair location convention on each P port; no duplicate N-side pin locations were invented. This is a static RTL correction, not a claim that Gowin P&R has been rerun.


## 11. GC0308 frame-rate qualification — do not assume fixed 30 fps

The selected register sequence is based on Espressif's GC0308 default register profile, with `0x24` changed to `0xA6` for RGB565. The Candidate drives the sensor XCLK at 24 MHz. The GC0308 datasheet gives **up to** 30 fps in VGA at 24 MHz; it is a maximum rating, not a guarantee that every frame period remains 33.333 ms.

The Linux GC0308 driver documents frame-time dependence on exposure time and AEC, noting that frame rate varies with ambient light when AEC is enabled. The Candidate writes `0x22=0x57` and `0xD2=0x90`, preserving automatic exposure behavior. Therefore 30 unique fps has not been established by register values alone.

Espressif's newer sensor component also exposes a distinct 640x480 RGB565 profile qualified as 16 fps at 20 MHz XCLK. This is a separate tuned profile, not evidence that the Candidate necessarily runs at 16 fps or 30 fps. Do not linearly extrapolate its rate without measuring sensor timing.

Candidate improvement: `C_VERIFY_TABLE` now reads back HBLANK `0x01=0x32`, VBLANK `0x02=0x0C`, timing mode `0x0F=0x01`, and exposure/anti-flicker threshold registers `0xE2–0xEB`. This checks that the intended timing profile was written; it does **not** prove the resulting frame rate.

Release gate: measure consecutive VSYNC frame intervals for multiple seconds under representative lighting, record minimum/average/maximum fps, and confirm 30 unique frames/s if this is a hard requirement. If AEC reduces the rate, evaluate a controlled exposure/blanking profile as a separate sensor-tuning change; do not guess register edits.


## 12. HyperRAM protocol/address/service-budget audit

### Address unit and frame map
Gowin IPUG944-2.1E defines the user address as a 16-bit-word address (one address unit = 2 bytes), and continuous Burst Mode 32 operation advances by burst length / 2. With DQ_WIDTH=8, one user data beat is 32 bits (4 bytes), a BL32 transaction is eight 32-bit beats, and the correct user-address increment is 16.

For one 640×480 RGB565 frame:
- 614,400 bytes
- 153,600 32-bit words
- 19,200 BL32 bursts
- 16 user-address units per burst
- 307,200 user-address units per frame

So the Candidate slot map in `frame_slot_controller` is dimensionally consistent:
- slot0: 0
- slot1: 307,200
- slot2: 614,400
- slot3: 921,600
- end-exclusive: 1,228,800 user-address units (2,457,600 bytes)
The map fits in 22-bit user-address space and within nominal 8 MB W956x8MKY capacity.

### Clock, command interval and throughput estimate
Candidate HyperRAM IPC uses `MEMORY_CLK=126` MHz. Gowin documents the user `clk_out` at one half of Memory Clk, therefore expected usr_clk is 63 MHz. W956x8MKY's documented maximum operating frequency is 200 MHz, and the IP guide lists the BL32 command interval minimum as 19 user-clock cycles for speeds up to 166 MHz. The arbiter is configured to 21 cycles, giving a 2-cycle nominal margin.

At 63 MHz usr_clk and 21 clocks per BL32 command:
`(8 words × 4 bytes × 63 MHz) / 21 = 96 MB/s`
This is a simplified scheduler service-rate estimate, not a measurement. The intended stream demand is:
- camera writes: 614,400 × 30 = 18.432 MB/s
- HDMI reads: 614,400 × 60 = 36.864 MB/s
- aggregate: 55.296 MB/s

The 2:1 read/write arbitration preference matches this nominal traffic ratio. The simplified estimate gives about 1.74× throughput margin before additional stalls, turn-around, refresh, PHY and implementation effects. The IP guide separately quotes 42% BL32 efficiency; that is an aggregate IP figure and not proof that this project's complete request schedule achieves 96 MB/s.

### Critical limitation
The checked-in HyperRAM VHDL is protected/encrypted generated IP. The source text cannot expose its internals for validating command acceptance edge, data beat alignment, latency, read-valid burst length, or regenerated 126 MHz behavior. The current IP source was generated for the earlier 96 MHz profile and remains disabled. Therefore the address and rate calculations are logically consistent with the published IP guide, but the memory interface is **not build-verified** until the local Gowin V1.9.11.03 Education IP generator regenerates the IP and its actual interface/timing are checked.

The official guide also specifies that `cmd=0` is read and `cmd=1` is write; the Candidate arbiter follows that convention. No actual memory transaction has been observed on the board.
