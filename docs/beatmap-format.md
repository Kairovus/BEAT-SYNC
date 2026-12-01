# BSYN Chart Format v1

This is the proposed and currently implemented binary container contract shared by `tools/bsyn_convert.py`, `software/include/bsyn_format.h`, and the future PL chart loader.

## Compatibility rules

- Magic: ASCII `BSYN`.
- Version: `1`.
- Byte order: little-endian for all integer fields.
- Header size: exactly 64 bytes.
- Note record size: exactly 16 bytes.
- Records are tightly packed with no padding between records.
- Reserved fields must be written as zero and ignored on read.
- A reader must reject an unsupported version, header size, record size, lane count, or required flag rather than guessing.
- The PL consumes binary records only; it never parses `.osu` text.

## File layout

```text
offset 0       64-byte BSYN header
offset 64      note record 0
offset 80      note record 1
...
```

The expected file size is `header_bytes + note_count * record_bytes`. Extra trailing bytes are not part of v1 and should be rejected by strict tooling.

## Header layout

| Offset | Size | Field | Type | Meaning |
| ---: | ---: | --- | --- | --- |
| 0 | 4 | `magic` | `char[4]` | ASCII `BSYN` |
| 4 | 2 | `version` | `uint16` | format version, currently `1` |
| 6 | 2 | `header_bytes` | `uint16` | currently `64` |
| 8 | 4 | `flags` | `uint32` | feature flags |
| 12 | 1 | `key_count` | `uint8` | currently `4` |
| 13 | 1 | `record_bytes` | `uint8` | currently `16` |
| 14 | 2 | `reserved0` | `uint16` | zero |
| 16 | 4 | `note_count` | `uint32` | number of note records |
| 20 | 4 | `duration_ms` | `uint32` | maximum note end time, or zero for an empty chart |
| 24 | 4 | `lead_in_us` | `int32` | signed PS/PL timing offset; v1 converter writes zero |
| 28 | 4 | `audio_rate_hz` | `uint32` | expected sample rate, default `48000` |
| 32 | 24 | `audio_name` | `char[24]` | UTF-8 audio filename, NUL-terminated and zero padded |
| 56 | 4 | `chart_crc32` | `uint32` | CRC of all note-record bytes from offset 64 to EOF |
| 60 | 4 | `reserved1` | `uint32` | zero |

The C representation is packed. It must remain 64 bytes; use a compile-time size assertion in any new C consumer.

### Flags

| Bit | Symbol | Meaning |
| ---: | --- | --- |
| 0 | `BSYN_FLAG_MANIA` | chart uses osu!mania semantics; required in v1 |
| 1 | `BSYN_FLAG_HAS_HOLDS` | at least one record has `kind = 1` |
| 2 | `BSYN_FLAG_SORTED` | records sorted by start time, lane, end time, then note ID |

Unknown flag bits must be ignored by a v1 reader unless a future version declares them incompatible.

## Note record layout

| Offset within record | Size | Field | Type | Meaning |
| ---: | ---: | --- | --- | --- |
| 0 | 4 | `start_ms` | `uint32` | tap/h hold hit time in absolute song milliseconds |
| 4 | 4 | `end_ms` | `uint32` | equal to `start_ms` for a tap; release time for a hold |
| 8 | 1 | `lane` | `uint8` | 0 leftmost through 3 rightmost |
| 9 | 1 | `kind` | `uint8` | 0 tap, 1 hold |
| 10 | 2 | `flags` | `uint16` | reserved for future per-note features; zero in v1 |
| 12 | 4 | `note_id` | `uint32` | stable source-object ordinal assigned by the converter |

For a hold, `end_ms >= start_ms`. A zero-length hold is legal at the container level but should be normalized to a tap by the converter if the source format treats it as one.

## osu!mania conversion rules

The current converter supports only `Mode: 3` with `CircleSize: 4`. It maps the osu! x coordinate to a lane using:

```text
lane = min(3, floor(x * 4 / 512))
```

Valid x coordinates are 0 through 511. Hit object times are already absolute milliseconds in osu! files, so the PL can schedule directly from `start_ms` without parsing BPM.

Hold objects use the osu!mania type bit `128`; their end time is read from the first value before the `:` in the object payload.

## Timing points and BPM

Timing points are a PS-side parsing concern. The current converter uses absolute hit-object times and does not yet expose or serialize a timing-point/BPM table. This is a known Phase 1 gap, not a claim that timing-point extraction is complete.

The planned parser must read timing points and make their effective beat length/BPM available to software validation and metadata consumers. BSYN v1 does not require that table in the PL payload because the PL needs absolute event times only. If future gameplay needs tempo changes, add an explicitly versioned extension rather than overloading reserved fields.

## CRC

`chart_crc32` covers the exact record byte sequence beginning at file offset 64. The current converter computes it as:

```text
binascii.crc32(record_bytes) & 0xffffffff
```

The PS must validate the CRC before writing chart BRAM. The PL does not need to recompute it in v1.

## Limits and unsupported features

- Only four-key osu!mania charts are supported.
- The current converter supports taps and standard holds.
- Other osu! modes, other key counts, unsupported object syntax, and malformed holds are rejected.
- Metadata is parsed only as needed for conversion and is not stored in the v1 header.
- The audio filename is limited to 23 UTF-8 bytes plus a NUL terminator.
- `note_count`, times, and duration are limited by their unsigned 32-bit fields.
- Timing-point/BPM tables are not serialized in v1.
- No per-note color, SV, gimmick, LN subtype, or visual metadata is defined.
- Songs and copyrighted `.osu` files should remain user-provided or local; repository fixtures should be minimal and redistributable.
