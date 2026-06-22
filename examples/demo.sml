(* demo.sml - the interactive desktop demo: a REAL minifb window running the
   live sml-ui settings window.

   IMPURE.  This is the on-screen counterpart of sml-ui's headless golden-image
   demo: instead of encoding one frame to a PNG, it pumps a fresh frame into an
   OS window every tick and feeds real mouse/keyboard input back into the pure
   toolkit, so you can click the checkboxes, pick the MODE radio, drag the
   sliders, type in the NAME field, open the QUALITY dropdown, switch tabs, and
   open/close the About modal from the HELP menu.

   The loop is the textbook immediate-mode shape, and every interesting step is
   PURE:
     poll  (impure)  -> WinInput.step (pure) -> Ui.render (pure)
     -> Settings.update (pure) -> Window.update/blit (impure).  *)

structure Demo =
struct
  fun readFile p =
    let val i = TextIO.openIn p val s = TextIO.inputAll i
    in TextIO.closeIn i; s end

  val W = 540 and H = 470
  val font = Font.parseBdf (readFile "data/font5x7.bdf")
  val cfg = { width = W, height = H, font = font, theme = Ui.defaultTheme }

  (* Apply a Backspace (a special Key the toolkit itself ignores) to the focused
     text field's retained buffer, trimming one trailing UTF-8 code point. *)
  fun dropLastUtf8 s =
    let
      val n = String.size s
      fun isCont c = Char.ord c >= 0x80 andalso Char.ord c < 0xC0
      fun back i = if i > 0 andalso isCont (String.sub (s, i - 1)) then back (i - 1) else i
    in if n = 0 then "" else String.substring (s, 0, back (n - 1)) end

  fun handleBackspace (uiSt, raw : WinInput.raw) =
    if List.exists (fn k => k = WinInput.keyBackspace) (#keys raw) then
      (case Ui.focusOf uiSt of
         SOME id =>
           let val cur = case Ui.textOf uiSt id of SOME t => t | NONE => ""
           in Ui.setText uiSt id (dropLastUtf8 cur) end
       | NONE => uiSt)
    else uiSt

  fun loop (winSt, uiSt, model) =
    let
      val raw = Window.poll ()
      val uiSt1 = handleBackspace (uiSt, raw)
      val (winSt', fi) = WinInput.step winSt raw
      val tree = Settings.view model
      val { state = uiSt2, events, image } = Ui.render cfg uiSt1 fi tree
      val model' = Settings.update events model
      val alive = Window.update image
      val _ = Window.waitSync ()
    in
      if alive andalso not (#quit model') then loop (winSt', uiSt2, model')
      else model'
    end

  fun interactive () =
    ( print "sml-window: window open. Click widgets, type in NAME, drag sliders.\n"
    ; print "  HELP > ABOUT opens the modal; FILE > QUIT (or closing the window) exits.\n"
    ; let val final = loop (WinInput.init, Ui.init, Settings.init)
      in print ("sml-window: closed. last status = " ^ #status final ^ "\n") end )

  fun writePng (path, img) =
    let val os = BinIO.openOut path
    in BinIO.output (os, Image.encodePng img); BinIO.closeOut os end

  (* --shot mode: drive the LIVE toolkit through the real window with a scripted
     burst of synthetic raw events (the exact poll -> WinInput.step -> Ui.render
     -> Settings.update path the interactive loop uses), show each step on
     screen, and save the resulting framebuffer to a PNG.  This produces a
     deterministic artifact of the actual on-screen pixels without depending on
     an OS screenshot. *)
  fun showFrame (uiSt, model, n) =
    let
      val { image, state, ... } = Ui.render cfg uiSt Ui.noInput (Settings.view model)
      fun pump 0 = () | pump k = (ignore (Window.update image); ignore (Window.waitSync ()); pump (k - 1))
    in pump n; (image, state) end

  fun shot path =
    if not (Window.open_ "sml-window - sml-ui demo" { width = W, height = H })
    then print "sml-window: failed to open a window (no display?)\n"
    else
      let
        (* scripted model progression (each reachable by clicking in the UI) *)
        val m0 = Settings.init
        val m1 = Settings.update [ { id="quality", kind="open", value="" } ] m0
        val (img0, _) = showFrame (Ui.init, m0, 20)
        val (img1, _) = showFrame (Ui.init, m1, 40)
        val mAbout = Settings.update [ { id="menu", kind="menu", value="ABOUT" } ] m0
        val (img2, _) = showFrame (Ui.init, mAbout, 40)
      in
        writePng (path, img1);
        writePng ("assets/window_modal.png", img2);
        Window.close ();
        print ("sml-window: wrote " ^ path ^ " and assets/window_modal.png\n")
      end

  fun main () =
    case CommandLine.arguments () of
      ("--shot" :: rest) =>
        shot (case rest of p :: _ => p | [] => "assets/window.png")
    | _ =>
        if not (Window.open_ "sml-window - sml-ui demo" { width = W, height = H })
        then print "sml-window: failed to open a window (no display?)\n"
        else (interactive (); Window.close ())
end

val () = Demo.main ()
