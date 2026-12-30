(* window.sig

   The IMPURE half of sml-window: a thin wrapper over the C/minifb shim
   (c/smlwin.c) that opens a real OS window, blits an `Image.image`
   framebuffer, and polls the keyboard/mouse into a `WinInput.raw`.

   This is the ONE quarantined, compiler-specific edge of the GUI stack.  It
   uses MLton's `_import` FFI and is NOT part of the dual-compiler byte-identical
   guarantee.  Everything it returns is non-deterministic (it depends on what
   the user does with the mouse and keyboard), so it has no deterministic tests;
   its pure counterpart `WinInput` (raw -> Ui.frameinput) is what is tested. *)

signature WINDOW =
sig
  (* Open a window of the given framebuffer size with the given title.  Returns
     false if the window could not be created, or if width or height is not
     positive.  Only one window at a time: while one is open, returns false and
     leaves it as it is. *)
  val open_  : string -> { width : int, height : int } -> bool

  (* Blit an Image.image (RGBA8) into the window and pump OS events.  The image
     should match the size passed to `open_`; a differing size reallocates the
     backing buffer.  Returns false once the user has closed the window, and
     (without drawing) for an image whose `data` is not width * height * 4 bytes
     or whose width or height is not positive. *)
  val update : Image.image -> bool

  (* Snapshot all input pending since the last `update` as a pure WinInput.raw
     (mouse position + left button, typed codepoints, special keys).  The mouse
     position is in pixels of the last image shown, also when the user has
     resized the window and the image is stretched to it. *)
  val poll   : unit -> WinInput.raw

  (* Block briefly to cap the frame rate (~60 FPS); false if the window closed. *)
  val waitSync : unit -> bool

  (* Destroy the window and release the backing buffer. *)
  val close  : unit -> unit
end
