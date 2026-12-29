(* wininput.sml - implementation of the pure raw-poll -> Ui.frameinput mapper. *)

structure WinInput :> WIN_INPUT =
struct
  type raw =
    { mouse_x : int, mouse_y : int
    , mouse_down : bool
    , chars : int list
    , keys : int list }
  val emptyRaw : raw =
    { mouse_x = ~1, mouse_y = ~1, mouse_down = false, chars = [], keys = [] }

  (* These are sml-window's own stable codes; the C shim translates minifb's
     enum to them.  Kept distinct from any printable ASCII so they can never be
     confused with a typed character. *)
  val keyBackspace = 8
  val keyTab       = 9
  val keyEnter     = 13
  val keyEscape    = 27
  val keyLeft      = 1001
  val keyRight     = 1002
  val keyUp        = 1003
  val keyDown      = 1004

  type t = { down : bool, x : int, y : int }
  val init : t = { down = false, x = ~1, y = ~1 }

  fun utf8 cp =
    let
      fun byte w = Char.chr (Word.toInt (Word.andb (w, 0wxFF)))
      val w = Word.fromInt cp
    in
      if cp < 0 orelse cp > 0x10FFFF orelse (cp >= 0xD800 andalso cp <= 0xDFFF)
      then "\239\191\189" (* U+FFFD replacement char *)
      else if cp < 0x80 then String.str (Char.chr cp)
      else if cp < 0x800 then
        String.implode
          [ byte (Word.orb (0wxC0, Word.>> (w, 0w6)))
          , byte (Word.orb (0wx80, Word.andb (w, 0wx3F))) ]
      else if cp < 0x10000 then
        String.implode
          [ byte (Word.orb (0wxE0, Word.>> (w, 0w12)))
          , byte (Word.orb (0wx80, Word.andb (Word.>> (w, 0w6), 0wx3F)))
          , byte (Word.orb (0wx80, Word.andb (w, 0wx3F))) ]
      else
        String.implode
          [ byte (Word.orb (0wxF0, Word.>> (w, 0w18)))
          , byte (Word.orb (0wx80, Word.andb (Word.>> (w, 0w12), 0wx3F)))
          , byte (Word.orb (0wx80, Word.andb (Word.>> (w, 0w6), 0wx3F)))
          , byte (Word.orb (0wx80, Word.andb (w, 0wx3F))) ]
    end

  (* Map one special keycode to a Ui.input. Tab focuses the next widget; the
     rest pass through as Key codes the host app can interpret. *)
  fun keyInput k =
    if k = keyTab then Ui.FocusNext else Ui.Key k

  fun step (prev : t) (r : raw) : t * Ui.frameinput =
    let
      val x = #mouse_x r and y = #mouse_y r
      val nowDown = #mouse_down r
      val fx = real x and fy = real y

      val moved = (x <> #x prev orelse y <> #y prev)
      val moveEv = if moved then [Ui.Mouse (Ui.Move (fx, fy))] else []
      val edgeEv =
        if nowDown andalso not (#down prev) then [Ui.Mouse (Ui.Down (fx, fy))]
        else if (not nowDown) andalso #down prev then [Ui.Mouse (Ui.Up (fx, fy))]
        else []
      (* Some backends report Enter, Tab, Escape or Backspace as text too. *)
      fun isControl cp = (cp >= 0 andalso cp < 0x20) orelse cp = 0x7F
      val charEv = List.map (fn cp => Ui.Char (utf8 cp))
                            (List.filter (not o isControl) (#chars r))
      val keyEv  = List.map keyInput (#keys r)

      val keys = moveEv @ edgeEv @ charEv @ keyEv
      val fi : Ui.frameinput =
        { mouse_x = fx, mouse_y = fy, mouse_down = nowDown, keys = keys }
    in
      ({ down = nowDown, x = x, y = y }, fi)
    end
end
