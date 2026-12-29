(* shim.sml - tests for the impure half: `Window` over c/smlwin.c, linked to the
   fake minifb in minifb_fake.c.  MLton only, no display needed. *)

structure ShimTests =
struct
  open Harness

  val userClose = _import "fake_user_close" : unit -> unit;
  val resize    = _import "fake_resize"     : int * int -> unit;
  val mouse     = _import "fake_mouse"      : int * int -> unit;
  val opened    = _import "fake_opened"     : unit -> int;
  val misuse    = _import "fake_misuse"     : unit -> int;
  val updates   = _import "fake_updates"    : unit -> int;

  fun image (w, h, bytes) : Image.image =
    { width = w, height = h, data = Word8Vector.tabulate (bytes, fn _ => 0w0) }
  fun size (w, h) = { width = w, height = h }
  fun pointer () = let val r = Window.poll () in [#mouse_x r, #mouse_y r] end

  fun openTests () =
    ( section "Window.open_"
    ; checkBool "zero width"      (false, Window.open_ "t" (size (0, 10)))
    ; checkBool "negative height" (false, Window.open_ "t" (size (10, ~1)))
    ; checkInt  "minifb not called for a bad size" (0, opened ())
    ; checkBool "opens"           (true, Window.open_ "A" (size (100, 100)))
    ; checkBool "second open refused" (false, Window.open_ "B" (size (200, 200)))
    ; checkInt  "only one window" (1, opened ())
    ; checkBool "first window still works" (true, Window.update (image (100, 100, 40000)))
    ; Window.close ()
    ; checkBool "opens again after close" (true, Window.open_ "B" (size (200, 200)))
    ; Window.close () )

  fun updateTests () =
    let
      val _ = Window.open_ "t" (size (2, 2))
      val drawn0 = updates ()
    in
      section "Window.update image size";
      checkBool "no data"          (false, Window.update (image (2, 2, 0)));
      checkBool "one byte short"   (false, Window.update (image (2, 2, 15)));
      checkBool "one pixel over"   (false, Window.update (image (2, 2, 20)));
      checkBool "zero size"        (false, Window.update (image (0, 0, 0)));
      checkBool "negative size"    (false, Window.update (image (~2, ~2, 16)));
      checkBool "4*w*h past 2^31"  (false, Window.update (image (65536, 65536, 0)));
      checkInt  "none of these drawn" (drawn0, updates ());
      checkBool "exact size"       (true, Window.update (image (2, 2, 16)));
      checkBool "another size"     (true, Window.update (image (3, 1, 12)));
      checkInt  "both drawn"       (drawn0 + 2, updates ());
      Window.close ()
    end

  fun mouseTests () =
    ( section "mouse position in a resized window"
    ; ignore (Window.open_ "t" (size (540, 470)))
    ; mouse (100, 60); checkIntList "same size"      ([100, 60], pointer ())
    ; resize (1080, 940)
    ; mouse (200, 120); checkIntList "doubled"       ([100, 60], pointer ())
    ; mouse (1079, 939); checkIntList "last pixel"   ([539, 469], pointer ())
    ; mouse (~1, ~3); checkIntList "outside stays outside" ([~1, ~2], pointer ())
    ; resize (270, 940)
    ; mouse (50, 120); checkIntList "axes independent" ([100, 60], pointer ())
    ; ignore (Window.update (image (270, 235, 270 * 235 * 4)))
    ; checkIntList "follows the image size" ([50, 30], pointer ())
    ; Window.close () )

  fun closeTests () =
    let
      val img = image (10, 10, 400)
      fun afterwards name =
        ( checkBool (name ^ ": update is false") (false, Window.update img)
        ; checkBool (name ^ ": waitSync is false") (false, Window.waitSync ())
        ; checkIntList (name ^ ": poll is harmless") ([0, 0], pointer ())
        ; Window.close ()
        ; checkInt (name ^ ": dead window never touched") (0, misuse ()) )
    in
      section "the user closes the window";
      ignore (Window.open_ "t" (size (10, 10)));
      userClose ();
      afterwards "seen by update";
      ignore (Window.open_ "t" (size (10, 10)));
      userClose ();
      checkBool "waitSync reports it" (false, Window.waitSync ());
      afterwards "seen by waitSync";
      ignore (Window.open_ "t" (size (10, 10)));
      userClose ();
      ignore (Window.update img);
      checkBool "a new window can be opened" (true, Window.open_ "u" (size (10, 10)));
      checkBool "and drawn to" (true, Window.update img);
      Window.close ()
    end

  fun run () = (openTests (); updateTests (); mouseTests (); closeTests ())
end

val () =
  ( Harness.reset ()
  ; ShimTests.run ()
  ; OS.Process.exit
      (if Harness.run () then OS.Process.success else OS.Process.failure) )
