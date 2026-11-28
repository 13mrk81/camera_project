# GC0308 + HyperRAM + HDMI — Final Release Candidate V1

این پوشه یک snapshot مستقل در همان branch است. اصلاحات اینجا اعمال شده‌اند و نسخه اصلی پروژه در مسیر والد دست‌نخورده باقی مانده است.

## وضعیت
- علت اصلی No Signal در نسخه بررسی‌شده، استفاده از pin 10 به‌عنوان clock، اصلاح شده است.
- مرجع 27 MHz برد از pin 45 به هر دو PLL می‌رسد.
- reset آزادسازی بخش‌های clocked-by-cam_pclk با synchronizer محلی انجام می‌شود.
- I2C controller با direct entity instantiation و port map کامل متصل شده است.
- HDMI TMDS pin pairs مطابق reference رسمی Sipeed حفظ شده‌اند.

**این پوشه هنوز hardware-signoff نشده است.** فایل generated HyperRAM VHDL داخل snapshot خروجی قدیمی 96 MHz است و عمداً در manifest غیرفعال مانده. پیش از build، IPها باید طبق `IP_REGENERATION_REQUIRED.md` regenerate و بررسی شوند.

## باز کردن پروژه
همین فایل `gc0308_hyperram_hdmi.gprj` را در Gowin IDE V1.9.11.03 باز کن.

## Data path
`GC0308 -> camera_interface -> RGB565 packer -> input async FIFO -> HyperRAM writer/arbiter -> HyperRAM -> reader/arbiter -> output async FIFO -> RGB565 stream -> SVO/TMDS -> HDMI`

دو FIFO streaming حفظ شده‌اند:
1. Camera to HyperRAM
2. HyperRAM to HDMI pixel stream

## HyperRAM qualification
The address/stride and theoretical scheduler service budget have been checked against Gowin IPUG944-2.1E. This is static reasoning only; protected generated HyperRAM IP must be regenerated at 126 MHz and its real beat/command timing verified before use. See `AUDIT_REPORT_FA.md`, `IP_REGENERATION_REQUIRED.md`, and `RELEASE_CHECKLIST.md`.

## Camera frame-rate qualification
The camera profile targets up to 30 VGA frames/s at 24 MHz XCLK, but the GC0308 maximum is not a fixed-rate guarantee. The current profile keeps AEC enabled and actual frame period can vary with exposure and lighting. Measure VSYNC over time before claiming 30 unique fps. See `AUDIT_REPORT_FA.md` and `RELEASE_CHECKLIST.md`.

## Clock plan
- Board reference: 27 MHz, pin 45.
- Camera PLL: 27 -> 24 MHz.
- Video PLL: 27 -> 126 MHz.
- Gowin CLKDIV /5: 25.2 MHz pixel clock.
- SVO mode: 640x480V، totals برابر 800 x 525، nominal 60 Hz.
- HyperRAM IP باید در 126 MHz دوباره تولید شود؛ user clock خروجی حدود 63 MHz انتظار می‌رود و باید از خروجی واقعی IP تأیید شود.

## ابتدا این فایل‌ها را بخوان
1. `AUDIT_REPORT_FA.md`
2. `IP_REGENERATION_REQUIRED.md`
3. `RELEASE_CHECKLIST.md`
4. `WORK_LOG/CURRENT_STATE.md`
5. `WORK_LOG/0027-full-repository-audit-and-clock-source-fix.md`

## Release status
هیچ ادعایی مبنی بر Gowin compile، synthesis، P&R، timing closure، CDC sign-off یا تست برد وجود ندارد. تا تکمیل checklist، این پوشه فقط Release Candidate است، نه final production release.
