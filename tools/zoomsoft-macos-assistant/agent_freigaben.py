"""Suppress only MeshAgent's unconditional permission-onboarding routine.

The upstream MeshAgent_Create calls kvm_check_permission before reading settings.
That routine requests screen/accessibility consent and opens Full Disk Access
unconditionally. The GUI owns onboarding instead. Real macOS authorization checks
on capture, input and file operations are not altered.

Release agents are stripped. Identify the routine using Mach-O function boundaries
and its three distinctive imported calls in Apple's disassembly, never guessed
file offsets. Validate every architecture before changing the copied agent. The
builder then signs the modified copy with its own Developer ID.
"""
import bisect
from pathlib import Path
import re
import struct
import subprocess

REQUIRED = {"_CGRequestScreenCaptureAccess", "_AXIsProcessTrustedWithOptions", "_LSOpenCFURLRef"}
CPUS = {0x01000007: ("x86_64", b"\xc3"), 0x0100000C: ("arm64", b"\xc0\x03\x5f\xd6")}


def _unpack(fmt, data, offset, limit):
    if offset < 0 or offset + struct.calcsize(fmt) > limit:
        raise ValueError("Unvollständige Mach-O-Metadaten des Agenten.")
    return struct.unpack_from(fmt, data, offset)


def architectures(data):
    """Return verified 64-bit executable slices and function starts."""
    if data[:4] != b"\xca\xfe\xba\xbe":
        raise ValueError("Für die Freigabesteuerung wird ein Universal-Mach-O-Agent benötigt.")
    count, = _unpack(">I", data, 4, len(data))
    if count != 2:
        raise ValueError("Der Agent muss Intel und Apple Silicon enthalten.")
    found = []
    for index in range(count):
        cpu, _, base, size, _ = _unpack(">iiIII", data, 8 + index * 20, len(data))
        if cpu not in CPUS or base + size > len(data):
            raise ValueError("Unbekannte oder unvollständige Architektur des Agenten.")
        limit = base + size
        magic, inner_cpu, _, kind, commands, command_bytes, _, _ = _unpack("<IiiIIIII", data, base, limit)
        if magic != 0xFEEDFACF or inner_cpu != cpu or kind != 2 or commands > 512:
            raise ValueError("Ungültiger ausführbarer Mach-O-Agent.")
        cursor = base + 32
        commands_end = cursor + command_bytes
        if commands_end > limit:
            raise ValueError("Ungültige Mach-O-Ladekommandos.")
        text_base = text = starts_data = None
        for _ in range(commands):
            command, length = _unpack("<II", data, cursor, commands_end)
            if length < 8 or cursor + length > commands_end:
                raise ValueError("Ungültige Länge eines Mach-O-Ladekommandos.")
            if command == 0x19:  # LC_SEGMENT_64
                _, _, segment, address, _, _, _, _, _, sections, _ = _unpack("<II16sQQQQiiII", data, cursor, cursor + length)
                if segment.rstrip(b"\0") == b"__TEXT":
                    text_base = address
                for section in range(sections):
                    name, segment, address, length_in_bytes, offset, _, _, _, flags, _, _, _ = _unpack(
                        "<16s16sQQIIIIIIII", data, cursor + 72 + section * 80, cursor + length)
                    if name.rstrip(b"\0") == b"__text" and segment.rstrip(b"\0") == b"__TEXT":
                        if offset + length_in_bytes > size or not (flags & 0x80000000):
                            raise ValueError("Ungültiger Maschinencodebereich des Agenten.")
                        text = (address, length_in_bytes, offset)
            elif command == 0x26:  # LC_FUNCTION_STARTS, offsets relative to the slice
                offset, length_in_bytes = _unpack("<II", data, cursor + 8, cursor + length)
                if offset + length_in_bytes > size:
                    raise ValueError("Ungültige Funktionsgrenzen des Agenten.")
                starts_data = data[base + offset:base + offset + length_in_bytes]
            cursor += length
        if text_base is None or text is None or starts_data is None:
            raise ValueError("Dem Agenten fehlen prüfbare Mach-O-Funktionsgrenzen.")
        starts, address, delta, shift = [], text_base, 0, 0
        for byte in starts_data:
            delta |= (byte & 0x7f) << shift
            if byte & 0x80:
                shift += 7
                if shift > 63:
                    raise ValueError("Ungültige Funktionsadresse des Agenten.")
                continue
            if delta == 0:
                break
            address += delta
            if text[0] <= address < text[0] + text[1]:
                starts.append(address)
            delta = shift = 0
        if not starts or starts != sorted(set(starts)):
            raise ValueError("Keine eindeutigen Funktionsgrenzen des Agenten.")
        name, instruction = CPUS[cpu]
        found.append({"arch": name, "base": base, "size": size, "text": text,
                      "starts": starts, "return": instruction})
    if {item["arch"] for item in found} != {"x86_64", "arm64"}:
        raise ValueError("Der Agent enthält nicht beide benötigten Architekturen.")
    return found


def permission_function(info, disassembly):
    """Locate the unique function containing all three onboarding API calls."""
    calls = {}
    for line in disassembly.splitlines():
        match = re.match(r"^\s*([0-9a-fA-F]{8,16})\s+(.+)", line)
        if not match or not re.search(r"\b(callq?|bl|jmpq?|b)\s", match[2]):
            continue
        used = {name for name in REQUIRED if re.search(re.escape(name) + r"\b", match[2])}
        if not used:
            continue
        address = int(match[1], 16)
        index = bisect.bisect_right(info["starts"], address) - 1
        if index < 0 or address >= info["text"][0] + info["text"][1]:
            continue
        start = info["starts"][index]
        calls.setdefault(start, set()).update(used)
    matches = [start for start, names in calls.items() if names == REQUIRED]
    if len(matches) != 1:
        raise ValueError("Die automatische Freigabeabfrage ist für " + info["arch"] +
                         " nicht eindeutig erkennbar. Der Agent wurde nicht verändert.")
    start = matches[0]
    index = info["starts"].index(start)
    end = info["starts"][index + 1] if index + 1 < len(info["starts"]) else info["text"][0] + info["text"][1]
    if not len(info["return"]) <= end - start <= 4096:
        raise ValueError("Unerwartete Größe der Freigabeabfrage des Agenten.")
    return start


def prepare_agent(path, disassemble=None):
    """Change the copy only after both routines have been positively identified."""
    path = Path(path)
    original = path.read_bytes()
    infos = architectures(original)
    changes = []
    for info in infos:
        if disassemble is None:
            listing = subprocess.run(["/usr/bin/xcrun", "otool", "-arch", info["arch"], "-tvV", str(path)],
                                     text=True, capture_output=True, check=True, timeout=120).stdout
        else:
            listing = disassemble(info["arch"])
        start = permission_function(info, listing)
        offset = info["base"] + info["text"][2] + start - info["text"][0]
        changes.append({"arch": info["arch"], "function": "kvm_check_permission",
                        "address": start, "offset": offset, "return": info["return"].hex(),
                        "original": original[offset:offset + len(info["return"])].hex()})
    modified = bytearray(original)
    for change in changes:
        replacement = bytes.fromhex(change["return"])
        modified[change["offset"]:change["offset"] + len(replacement)] = replacement
    path.write_bytes(modified)
    return changes
