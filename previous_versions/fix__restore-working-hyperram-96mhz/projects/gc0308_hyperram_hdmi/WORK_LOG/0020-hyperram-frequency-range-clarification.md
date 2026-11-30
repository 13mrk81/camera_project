# 0020 — Clarify HyperRAM IP frequency range mapping

Date: 2026-11-28
Branch: feature/gc0308-hyperram-hdmi

The previous notes referred to the IPUG944-2.1E Memory Clock parameter options as a 50–166 MHz range. That wording was too specific.

The official guide states:
- W956x8MKY maximum operating frequency: 200 MHz (Section 3.2, p.4).
- The Memory Clock parameter options are shown as device/configuration-dependent ranges: 50–100 / 50–166 / 50–200 MHz (Table 6-1, p.16).

The table's compact option text does not justify assigning the 50–166 MHz range specifically to W956x8MKY. The defensible statement is that 125.875 MHz is below the stated 200 MHz maximum for W956x8MKY. Whether the installed Gowin V1.9.11.03 Education generator exposes and correctly generates this exact setting for the legacy IP configuration must still be checked locally.

No RTL or clock configuration changed. No simulation, synthesis, P&R or board test was run.

Official source: https://cdn.gowinsemi.com.cn/IPUG944E.pdf
