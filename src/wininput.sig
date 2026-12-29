(* wininput.sig

   The PURE half of sml-window: translate a raw, OS-agnostic poll snapshot
   (mouse position/button + typed codepoints + special keycodes) into the pure
   `Ui.frameinput` the toolkit consumes.  This is ordinary total data-shuffling
   with NO FFI, NO clock and NO OS types, so it is deterministic and fully
   unit-testable on both compilers - it is the piece of sml-window covered by
   the deterministic test suite.

   The impure `Window` shim produces a `raw` each frame (its C side translates
   minifb's own key enum into the small stable `KEY_*` set below); `step` does
   the edge-detection (button press/release, position change) and codepoint ->
   UTF-8 conversion that turns it into a `Ui.frameinput`. *)

signature WIN_INPUT =
sig
  (* A raw poll snapshot for one frame.  Coordinates are in framebuffer pixels
     (the demo blits the UI 1:1, so UI coordinates equal device pixels).
     `chars` are unicode scalar values typed this frame, in order; `keys` are
     non-text special keys pressed this frame (see KEY_* below). *)
  type raw =
    { mouse_x : int, mouse_y : int
    , mouse_down : bool
    , chars : int list
    , keys : int list }
  val emptyRaw : raw

  (* Stable, backend-independent special keycodes.  The C shim maps minifb's
     KB_KEY_* enum onto exactly these, so the SML side never depends on minifb's
     numbering. *)
  val keyBackspace : int
  val keyEnter     : int
  val keyTab       : int
  val keyEscape    : int
  val keyLeft      : int
  val keyRight     : int
  val keyUp        : int
  val keyDown      : int

  (* Persistent state carried across frames (the previous mouse button and
     position) so press/release/move edges can be derived. *)
  type t
  val init : t

  (* Translate a raw poll into a pure Ui.frameinput, returning the next state.
     Button-down edge -> Mouse(Down); button-up edge -> Mouse(Up) (the toolkit's
     "click"); a moved pointer -> Mouse(Move); each typed codepoint -> Char (its
     UTF-8 bytes), except that ASCII control codes (below 0x20, and 0x7F) are
     dropped, since those keys arrive in `keys`; the Tab key -> FocusNext; every other special key -> Key. *)
  val step : t -> raw -> t * Ui.frameinput

  (* UTF-8 encode one unicode scalar value (exposed for testing). Out-of-range
     code points encode as the replacement character U+FFFD. *)
  val utf8 : int -> string
end
