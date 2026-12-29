(* window.sml - MLton _import bindings over the c/smlwin.c minifb shim.

   IMPURE / MLton-only.  Compiled with `-default-ann 'allowFFI true'` and linked
   against the built minifb static library (see the Makefile). *)

structure Window :> WINDOW =
struct
  val c_open      = _import "smlwin_open"       : CharArray.array * int * int -> int;
  val c_update    = _import "smlwin_update"     : Word8Vector.vector * int * int -> int;
  val c_mouse_x   = _import "smlwin_mouse_x"     : unit -> int;
  val c_mouse_y   = _import "smlwin_mouse_y"     : unit -> int;
  val c_mouse_dn  = _import "smlwin_mouse_down"  : unit -> int;
  val c_poll_char = _import "smlwin_poll_char"   : unit -> int;
  val c_poll_key  = _import "smlwin_poll_key"    : unit -> int;
  val c_wait      = _import "smlwin_wait"        : unit -> int;
  val c_close     = _import "smlwin_close"       : unit -> unit;

  (* A NUL-terminated CharArray so the C side sees a valid `char *`. *)
  fun cstr s =
    let val a = CharArray.array (String.size s + 1, #"\000")
    in CharArray.copyVec { src = s, dst = a, di = 0 }; a end

  fun open_ title { width, height } =
    width > 0 andalso height > 0
    andalso c_open (cstr title, width, height) <> 0

  fun update ({ width, height, data } : Image.image) =
    let
      (* Image.image is a plain record, so nothing else ties `data` to the size.
         Divide rather than multiply: 4 * width * height can overflow. *)
      val bytes = Word8Vector.length data
      val sized = width > 0 andalso height > 0
                  andalso bytes mod 4 = 0
                  andalso (bytes div 4) mod width = 0
                  andalso (bytes div 4) div width = height
    in
      sized andalso c_update (data, width, height) <> 0
    end

  fun drain f =
    let fun go acc = case f () of ~1 => List.rev acc | v => go (v :: acc)
    in go [] end

  fun poll () : WinInput.raw =
    { mouse_x = c_mouse_x ()
    , mouse_y = c_mouse_y ()
    , mouse_down = c_mouse_dn () <> 0
    , chars = drain c_poll_char
    , keys = drain c_poll_key }

  fun waitSync () = c_wait () <> 0
  fun close () = c_close ()
end
