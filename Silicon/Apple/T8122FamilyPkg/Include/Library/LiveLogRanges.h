/** @file
  Coprocessor log segments that keep being written after iBoot (pure, host-tested).

  iBoot leaves some coprocessors (DCP, DCPEXT, ...) running. Their ADT nodes carry
  "segment-ranges": packed { UINT64 phys, iova, remap; UINT32 size, flags } entries; flag
  0xA marks the live __OS_LOG ring the firmware keeps writing by DMA (m1n1 hv_display.c and
  mcc.c report them as "live log"; on J613 iBoot puts the DCP/DCPEXT logs near stage 1).
  Any such range inside the RAM handed to Windows must be reserved, or Windows allocates
  pages a coprocessor overwrites behind its back.

  Copyright (c) 2026, the windows-on-m1 contributors.
  SPDX-License-Identifier: BSD-2-Clause-Patent
**/

#ifndef LIVE_LOG_RANGES_H_
#define LIVE_LOG_RANGES_H_

#define LIVE_LOG_ENTRY_SIZE  32u
#define LIVE_LOG_FLAG        0xAu
#define LIVE_LOG_PAGE        0x4000ull     // the SoC's 16 KiB page
#define LIVE_LOG_MAX_SIZE    0x1000000ull  // 16 MiB: anything larger is not a log ring

STATIC
UINT64
LiveLogRead (
  IN CONST UINT8  *Bytes,
  IN UINTN        Count
  )
{
  UINT64  Value = 0;

  while (Count-- > 0) {
    Value = (Value << 8) | Bytes[Count];
  }

  return Value;
}

/**
  Entry Index of a "segment-ranges" value: TRUE and the 16 KiB aligned range when it is
  a live log (flag 0xA, non-empty, at most LIVE_LOG_MAX_SIZE, no wrap).
**/
STATIC
BOOLEAN
LiveLogRange (
  IN  CONST UINT8  *Ranges,
  IN  UINTN        Length,
  IN  UINTN        Index,
  OUT UINT64       *Base,
  OUT UINT64       *Size
  )
{
  CONST UINT8  *Entry;
  UINT64       Phys, Len, Start, End;

  if ((Ranges == NULL) || (Index >= Length / LIVE_LOG_ENTRY_SIZE)) {
    return FALSE;
  }

  Entry = Ranges + Index * LIVE_LOG_ENTRY_SIZE;
  Phys  = LiveLogRead (Entry, 8);
  Len   = LiveLogRead (Entry + 24, 4);
  if ((LiveLogRead (Entry + 28, 4) != LIVE_LOG_FLAG) || (Len == 0) || (Len > LIVE_LOG_MAX_SIZE)) {
    return FALSE;
  }

  if (Phys > ~0ull - Len - LIVE_LOG_PAGE) {
    return FALSE;
  }

  Start = Phys & ~(LIVE_LOG_PAGE - 1);
  End   = (Phys + Len + LIVE_LOG_PAGE - 1) & ~(LIVE_LOG_PAGE - 1);
  *Base = Start;
  *Size = End - Start;
  return TRUE;
}

/**
  The part of [Base, Base + Size) inside [WindowBase, WindowBase + WindowSize):
  FALSE when they do not overlap.
**/
STATIC
BOOLEAN
LiveLogClip (
  IN  UINT64  Base,
  IN  UINT64  Size,
  IN  UINT64  WindowBase,
  IN  UINT64  WindowSize,
  OUT UINT64  *OutBase,
  OUT UINT64  *OutSize
  )
{
  UINT64  Start = Base > WindowBase ? Base : WindowBase;
  UINT64  End   = Base + Size;
  UINT64  WEnd  = WindowBase + WindowSize;

  if (WEnd < End) {
    End = WEnd;
  }

  if ((Size == 0) || (WindowSize == 0) || (Start >= End)) {
    return FALSE;
  }

  *OutBase = Start;
  *OutSize = End - Start;
  return TRUE;
}

#endif
