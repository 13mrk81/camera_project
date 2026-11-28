# GC0308 + HyperRAM + HDMI

## هدف
ساخت مسیر دریافت تصویر از GC0308، ذخیرهٔ فریم در HyperRAM و خواندن آن برای نمایش از طریق HDMI روی Tang Nano 4K.

## مبنای فنی
- مسیر دوربین و RGB565: نسخهٔ `gowin_cameradrive/` در شاخهٔ `main`.
- مسیر ویدئو، Frame Buffer و HDMI: اگزمپل Sipeed با نام `camera_hdmi` که در `camera_hdmi_reference/` به‌صورت دست‌نخورده نگهداری شده است.
- الگوی هدف: capture → HyperRAM frame buffer → frame readout → video timing → TMDS.
- بخش OV2640 اگزمپل با تنظیمات و DVP capture دوربین GC0308 جایگزین می‌شود.

## قواعد کار
1. فایل‌های `camera_hdmi_reference/` فقط مرجع‌اند و ویرایش نمی‌شوند.
2. توالی رجیسترهای GC0308 و RGB565 از نسخهٔ `gowin_cameradrive/` استخراج و با رابط دوربین تطبیق داده می‌شود.
3. قیود پایه‌ها از پروژهٔ GC0308 و pinout واقعی Tang Nano 4K گرفته می‌شوند؛ قیود OV2640 بدون بازبینی کپی نمی‌شوند.
4. رابط HyperRAM، کلاک‌ها، عرض و ترتیب داده، آدرس‌دهی، burst و latency پیش از اتصال بررسی می‌شوند.
5. موفقیت Synthesis، Place & Route یا تست برد تا اجرای واقعی آن‌ها ادعا نمی‌شود.

## وضعیت اولیه
- [x] ایجاد ساختار مستقل پروژه
- [x] قرار دادن snapshot دست‌نخوردهٔ Sipeed camera_hdmi در پروژه
- [ ] تطبیق interfaceهای GC0308، HyperRAM و HDMI
- [ ] تعیین mapping دقیق RGB565 به قالب Frame Buffer
- [ ] اتصال capture به حافظه
- [ ] اتصال readout حافظه به video pipeline
- [ ] بررسی constraints، clock domains و reset
- [ ] Synthesis و Place & Route
- [ ] تست روی Tang Nano 4K

## تفاوت مهم با اگزمپل
اگزمپل Sipeed از OV2640 استفاده می‌کند و پروژهٔ ما از GC0308. بنابراین معماری عمومی مسیر تصویر و HDMI مرجع است، اما sensor configuration و DVP capture باید GC0308-specific باشد.
