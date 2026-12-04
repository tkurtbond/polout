MODULE LoutDeflate;
(* LoutDeflate: the compression of a PDF page's content stream
   (PLAN.md, decision 8), the one module that imports polibz's Zlib;
   also, polout's own, whole buffers inflated and deflated for PNG
   images (Inflate, Deflate).

   The C fills a raw buffer of 4096 bytes and gives it to zlib's
   deflate whenever a write would overrun it, and once more, with
   Z_FINISH, at the stream's end. The compressed bytes are the same
   only if zlib is fed in the same pieces, so the buffer and its rule
   are kept as the C has them, odd as they are: a write that exactly
   fills the buffer leaves it full until the next write.

   The compressed bytes, too, wait in a buffer of 4096 bytes, written
   only when full and at the stream's end, as the C's are. A finished
   stream's bytes are the same without it, but a run that stops with a
   fatal error leaves only what was written, and it must leave what
   the C leaves.

   zlib's own errors (the C's 48.9 to 48.13, "zlib error occurred")
   come only from a broken stream or from want of memory; polibz halts
   on them (its codes 66 to 69), and no input reaches them.

   Translated to Oberon-2 for polout from Basser Lout 3.41's z48.c
   (PDFPage_FlushCompressedBuffer, PDFPage_FlushRawBuffer, the
   compressing parts of PDFPage_WriteStream, PDFPage_Begin and
   PDFPage_End):

   THE LOUT DOCUMENT FORMATTING SYSTEM (VERSION 3.41)
   COPYRIGHT (C) 1991, 2023 Jeffrey H. Kingston

   This program is free software; you can redistribute it and/or modify
   it under the terms of the GNU General Public License as published by
   the Free Software Foundation; either Version 3, or (at your option)
   any later version.

   This program is distributed in the hope that it will be useful,
   but WITHOUT ANY WARRANTY; without even the implied warranty of
   MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
   GNU General Public License for more details (COPYING). *)

IMPORT Zlib;

CONST
  rawSize = 4096;  (* the C's g_raw_output *)
  compSize = 4096; (* the C's g_compressed_output *)

TYPE
  Bytes* = Zlib.Bytes;

  (* Where the compressed bytes go: buf[pos .. pos+n-1] *)
  Writer* = PROCEDURE (VAR buf: ARRAY OF CHAR; pos, n: LONGINT);

  Sink = POINTER TO RECORD (Zlib.SinkDesc) END;

VAR
  raw: ARRAY rawSize OF CHAR;
  ptr: LONGINT;      (* bytes in raw *)
  comp: ARRAY compSize OF CHAR;
  cptr: LONGINT;     (* bytes in comp *)
  writer: Writer;
  sink: Sink;
  d: Zlib.Deflater;  (* the current stream, or NIL *)

(* deflate's output, into comp, which is written whenever it is full *)
PROCEDURE (s: Sink) Write*(VAR buf: ARRAY OF CHAR; n: LONGINT);
  VAR i: LONGINT;
BEGIN
  i := 0;
  WHILE i < n DO
    comp[cptr] := buf[i]; INC(cptr); INC(i);
    IF cptr = compSize THEN writer(comp, 0, compSize); cptr := 0 END
  END
END Write;

(* deflate over the raw buffer, which is then empty *)
PROCEDURE FlushRaw;
BEGIN
  IF ptr > 0 THEN d.Write(raw, 0, ptr) END;
  ptr := 0
END FlushRaw;

(* Begin(w): a new compressed stream, its bytes going to w *)
PROCEDURE Begin*(w: Writer);
BEGIN
  ASSERT(d = NIL);
  writer := w;
  NEW(sink);
  d := Zlib.NewDeflater(sink, Zlib.DefaultCompression, Zlib.ZlibFormat);
  ptr := 0; cptr := 0
END Begin;

(* Write(s): s up to its 0X, into the stream *)
PROCEDURE Write*(s: ARRAY OF CHAR);
  VAR i, n, len: LONGINT; flush: BOOLEAN;
BEGIN
  ASSERT(d # NIL);
  n := 0; WHILE (n < LEN(s)) & (s[n] # 0X) DO INC(n) END;
  i := 0;
  WHILE n > 0 DO
    len := n;
    flush := ptr + len > rawSize;
    IF flush THEN len := rawSize - ptr END;
    WHILE len > 0 DO
      raw[ptr] := s[i]; INC(ptr); INC(i); DEC(len); DEC(n)
    END;
    IF flush THEN FlushRaw END
  END
END Write;

(* End: the stream finished. The C drops a last newline from the raw
   buffer, which its caller then writes after the compressed bytes. *)
PROCEDURE End*;
BEGIN
  ASSERT(d # NIL);
  IF (ptr > 0) & (raw[ptr-1] = 0AX) THEN DEC(ptr) END;
  FlushRaw;
  d.Finish;
  IF cptr > 0 THEN writer(comp, 0, cptr); cptr := 0 END;
  d.Close;
  d := NIL; sink := NIL
END End;

(* Polout's own, for PNG images in PDF (PLAN.md, Phase 14.1.4) *)

(* Inflate(data, n, out, len): the zlib stream data[0 .. n-1]
   decompressed into out[0 .. len-1]; FALSE if it is not one, as a
   damaged image's may not be *)
PROCEDURE Inflate*(VAR data: ARRAY OF CHAR; n: LONGINT;
                   VAR out: Zlib.Bytes; VAR len: LONGINT): BOOLEAN;
  VAR b: Zlib.Buffer; err: Zlib.Error;
BEGIN
  IF Zlib.Uncompress(data, 0, n, Zlib.ZlibFormat, b, err) THEN
    out := b.data; len := b.len; RETURN TRUE
  ELSE out := NIL; len := 0; RETURN FALSE
  END
END Inflate;

(* Deflate(data, n, out, len): data[0 .. n-1] compressed as a zlib
   stream, PDF's /FlateDecode, into out[0 .. len-1] *)
PROCEDURE Deflate*(VAR data: ARRAY OF CHAR; n: LONGINT;
                   VAR out: Zlib.Bytes; VAR len: LONGINT);
  VAR b: Zlib.Buffer;
BEGIN
  b := Zlib.Compress(data, 0, n, Zlib.DefaultCompression, Zlib.ZlibFormat);
  out := b.data; len := b.len
END Deflate;

END LoutDeflate.
