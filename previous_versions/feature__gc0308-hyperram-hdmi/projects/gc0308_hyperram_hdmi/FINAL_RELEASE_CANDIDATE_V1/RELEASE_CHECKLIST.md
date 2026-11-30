# Release Checklist — FINAL_RELEASE_CANDIDATE_V1

این checklist فقط با مشاهده نتیجه واقعی تیک بخورد.

## A. IP regeneration
- [ ] باز کردن همین GPRJ در Gowin IDE V1.9.11.03 برای GW1NSR-LV4CQN48PC6/I5
- [ ] Regenerate کردن Camera PLL از IPC با 27 MHz → 24 MHz
- [ ] Regenerate کردن Video PLL و تأیید خروجی 126 MHz
- [ ] Regenerate کردن HyperRAM IP: W956x8MKY، x8، 22-bit، BL32، 126 MHz
- [ ] بررسی پورت‌ها و clock خروجی HyperRAM generated source
- [ ] فعال کردن فقط HyperRAM source تازه‌تولیدشده در GPRJ؛ source قدیمی 96 MHz را فعال نکن

## B. Build
- [ ] Compile بدون error
- [ ] هیچ entity/module unresolved یا black-box ناخواسته وجود نداشته باشد
- [ ] بررسی warnings مربوط به latch، multiple driver، pin pair و unconstrained path
- [ ] تأیید نبود PA2014 برای همه ELVDS_OBUFها و اتصال مستقیم O/OB به پورت‌های P/N top-level
- [ ] Synthesis و P&R کامل
- [ ] تطبیق TMDS pairs: clock 28/27؛ data 30/29، 32/31، 35/34
- [ ] بررسی عدم استفاده از pin 10 به‌عنوان clock

## C. Clock / timing / CDC
- [ ] تأیید 27 MHz روی pin 45
- [ ] تأیید 24 MHz camera XCLK
- [ ] تأیید 126 MHz video/HyperRAM clock
- [ ] تأیید 25.2 MHz pixel clock و نسبت 5:1 serializer
- [ ] تأیید user clock واقعی HyperRAM
- [ ] افزودن generated-clock constraints با net names واقعی synthesis
- [ ] تعریف محدودیت برای asynchronous cam_pclk بر مبنای اندازه‌گیری سنسور
- [ ] بررسی CDC و reset recovery/removal
- [ ] timing report بدون clock/path بحرانی unconstrained

## D. Camera
- [ ] XCLK = 24 MHz
- [ ] I2C 7-bit address = 0x21
- [ ] Chip ID = 0x9B
- [ ] register 0x24 = 0xA6 (RGB565)
- [ ] registerهای frame timing: 0x01=0x32، 0x02=0x0C، 0x0F=0x01 و 0xE2–0xEB مطابق profile readback شوند
- [ ] register 0x25 = 0x0F و 0x26 = 0x03
- [ ] 480 active lines/frame
- [ ] 1280 valid bytes/active line
- [ ] 614,400 bytes/frame و 153,600 کلمه 32-bit
- [ ] بدون capture error و input FIFO overflow
- [ ] اندازه‌گیری VSYNC در چند ثانیه و ثبت min/avg/max frame rate زیر نور معمول و کم
- [ ] تأیید 30 unique camera frames/s در شرایط موردنیاز؛ به AEC و تغییر exposure توجه شود

## E. HyperRAM
- [ ] Confirm user address is 16-bit-word address (2 bytes/unit) in regenerated IP documentation/interface
- [ ] Confirm BL32 means 8 × 32-bit user beats and address stride 16
- [ ] Confirm 63 MHz user clock from 126 MHz Memory Clk
- [ ] Confirm 21-cycle command interval against regenerated IP and measured command acceptance
- [ ] Confirm 8 write beats and 8 read-valid beats per transaction on actual IP
- [ ] init calibration و reset sequence درست
- [ ] تست مستقل read/write و readback pattern
- [ ] هر BL32 دقیقاً 8 کلمه 32-bit
- [ ] command interval=21 cycle با IP واقعی تأیید شود
- [ ] address stride و slot map درست
- [ ] frame-slot ownership در capture/display هم‌زمان درست
- [ ] هر read burst دقیقاً 8 beat valid
- [ ] بدون timeout و پاسخ غیرمنتظره read data

## F. HDMI / board
- [ ] اندازه‌گیری TMDS clock روی برد
- [ ] مانیتور lock کند و No Signal برطرف شود
- [ ] 640×480V / حدود 60 Hz شناسایی شود
- [ ] byte order و RGB565→RGB888 با pattern یا live image درست
- [ ] تصویر پایدار و بدون tearing/dropout
- [ ] 30 fps camera capture و replay نزدیک 60 Hz
- [ ] power-cycleهای متعدد بدون گیرکردن PLL/reset

## Release sign-off
فقط پس از تکمیل A تا F با گزارش‌های واقعی نام پوشه را FINAL کن. تا آن زمان این پوشه FINAL_RELEASE_CANDIDATE_V1 باقی می‌ماند.
