"""Check the frozen GAO context on an injected configuration failure."""
import re
import sys
from pathlib import Path

case = int(sys.argv[1])
# reason, last WAIT ordinal, bank (-1 = unknown), address, expectation, mask, actual
# An absent actual value denotes a write, NACK or timeout.
cases = {
    1: (1, 2, -1, 0xFE, 0, 0, None),
    2: (2, 4, 0, 0x00, 0x9B, 0xFF, None),
    3: (3, 4, 0, 0x00, 0x9B, 0xFF, 0x00),
    4: (4, 6, 0, 0xFE, 0x80, 0, None),
    5: (5, 9, 1, 0x30, 0x03, 0, None),
    6: (6, 12, 0, 0x23, 0x00, 0x07, None),
    7: (7, 12, 0, 0x23, 0x00, 0x07, 0x81),
    8: (8, 14, 0, 0x24, 0xA6, 0xFF, None),
    9: (9, 14, 0, 0x24, 0xA6, 0xFF, 0xA2),
    10: (10, 17, 0, 0xFE, 1, 0, None),
    11: (11, 12, 0, 0x23, 0, 7, None),
    16: (7, 12, 1, 0x54, 0x11, 0xFF, 0x22),
}
reason, state, page, addr, expected, mask, actual = cases[case]
wanted = {
    'error_code_sig': reason, 'transaction_state_dbg': state, 'cfg_state_dbg': 16,
    'verify_page_known_sig': int(page >= 0), 'verify_addr_sig': addr,
    'verify_expect_sig': expected, 'verify_mask_sig': mask,
    'readback_valid_sig': int(actual is not None),
}
if page >= 0:
    wanted['verify_page_sig'] = page
if actual is not None:
    wanted['last_readback_sig'] = actual

symbols, values = {}, {}
with Path(sys.argv[2]).open() as trace:
    for line in trace:
        if line.startswith('$var '):
            _, _, _, symbol, name, *_ = line.split()
            name = name.split('[')[0]
            if name in wanted:
                symbols[symbol] = name
        elif line.startswith('b'):
            data, symbol = line[1:].split()
            if symbol in symbols:
                values[symbols[symbol]] = data
        elif line[0] in '01xz':
            symbol = line[1:].strip()
            if symbol in symbols:
                values[symbols[symbol]] = line[0]
for name, expected_value in wanted.items():
    data = values.get(name, '')
    if not re.fullmatch('[01]+', data) or int(data, 2) != expected_value:
        raise SystemExit(f'case {case}: {name} expected {expected_value:#x}, saw {data!r}')
print(f'GAO context passed for case {case}')
