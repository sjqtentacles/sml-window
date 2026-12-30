(* test.sml - deterministic tests for the PURE half of sml-window.

   sml-window is an IMPURE tool (it opens a real OS window via minifb), but its
   two pure cores - WinInput (raw OS poll -> Ui.frameinput) and Settings (the
   demo's model: view + update) - are ordinary total functions and are tested
   here byte-identically, as is TextEdit (Backspace in a text field).  One integration test also routes a WinInput-produced
   click through the LIVE sml-ui engine to prove the end-to-end input path. *)

structure Tests =
struct
  open Harness

  fun readFile path =
    let val ins = TextIO.openIn path val s = TextIO.inputAll ins
    in TextIO.closeIn ins; s end
  val font = Font.parseBdf (readFile "data/font5x7.bdf")
  fun config (w, h) = { width = w, height = h, font = font, theme = Ui.defaultTheme }

  (* ---- WinInput.utf8 ---- *)
  fun utf8Tests () =
    ( section "WinInput.utf8"
    ; checkString "ascii A"        ("A", WinInput.utf8 65)
    ; checkString "ascii space"    (" ", WinInput.utf8 32)
    ; checkString "U+00A9 (c)"     ("\194\169", WinInput.utf8 0xA9)
    ; checkString "U+20AC euro"    ("\226\130\172", WinInput.utf8 0x20AC)
    ; checkString "U+1F600 emoji"  ("\240\159\152\128", WinInput.utf8 0x1F600)
    ; checkString "surrogate->FFFD"("\239\191\189", WinInput.utf8 0xD800)
    ; checkString "negative->FFFD" ("\239\191\189", WinInput.utf8 ~1) )

  (* helpers to inspect a frameinput's keys *)
  fun hasUp (fi : Ui.frameinput) =
    List.exists (fn Ui.Mouse (Ui.Up _) => true | _ => false) (#keys fi)
  fun hasDown (fi : Ui.frameinput) =
    List.exists (fn Ui.Mouse (Ui.Down _) => true | _ => false) (#keys fi)
  fun hasMove (fi : Ui.frameinput) =
    List.exists (fn Ui.Mouse (Ui.Move _) => true | _ => false) (#keys fi)
  fun typedOf (fi : Ui.frameinput) =
    String.concat (List.mapPartial (fn Ui.Char c => SOME c | _ => NONE) (#keys fi))
  fun hasFocusNext (fi : Ui.frameinput) =
    List.exists (fn Ui.FocusNext => true | _ => false) (#keys fi)
  fun keyCodes (fi : Ui.frameinput) =
    List.mapPartial (fn Ui.Key k => SOME k | _ => NONE) (#keys fi)

  fun stepTests () =
    let
      val raw0 = WinInput.emptyRaw
      (* press at (10,20) *)
      val press = { mouse_x = 10, mouse_y = 20, mouse_down = true, chars = [], keys = [] }
      val (s1, fi1) = WinInput.step WinInput.init press
      (* hold (no edge) *)
      val (s2, fi2) = WinInput.step s1 press
      (* release at same point *)
      val rel = { mouse_x = 10, mouse_y = 20, mouse_down = false, chars = [], keys = [] }
      val (s3, fi3) = WinInput.step s2 rel
      (* type "Hi" while idle *)
      val typ = { mouse_x = 10, mouse_y = 20, mouse_down = false
                , chars = [72, 105], keys = [] }
      val (_, fi4) = WinInput.step s3 typ
      (* tab + a special key *)
      val spc = { mouse_x = 10, mouse_y = 20, mouse_down = false
                , chars = [], keys = [WinInput.keyTab, WinInput.keyEscape] }
      val (_, fi5) = WinInput.step s3 spc
      (* move only *)
      val mv = { mouse_x = 40, mouse_y = 60, mouse_down = false, chars = [], keys = [] }
      val (_, fi6) = WinInput.step s3 mv
    in
      section "WinInput.step";
      checkBool "press edge -> Mouse Down" (true, hasDown fi1);
      checkBool "press sets mouse_down"    (true, #mouse_down fi1);
      checkBool "hold -> no Down edge"     (false, hasDown fi2);
      checkBool "release edge -> Mouse Up" (true, hasUp fi3);
      checkBool "release clears mouse_down"(false, #mouse_down fi3);
      checkString "typed chars decode"     ("Hi", typedOf fi4);
      checkBool "tab -> FocusNext"         (true, hasFocusNext fi5);
      checkIntList "escape -> Key code"    ([WinInput.keyEscape], keyCodes fi5);
      checkBool "moved pointer -> Move"    (true, hasMove fi6);
      let
        fun typedFrom cps =
          typedOf (#2 (WinInput.step s3 { mouse_x = 10, mouse_y = 20, mouse_down = false
                                        , chars = cps, keys = [] }))
      in
        checkString "control codes are not text" ("", typedFrom [0, 8, 9, 13, 27, 0x1F, 0x7F]);
        checkString "text around control codes"  ("a ~\194\128", typedFrom [97, 13, 32, 126, 127, 0x80])
      end;
      checkBool "emptyRaw not down"        (false, #mouse_down raw0)
    end

  (* ---- integration: WinInput click drives a LIVE sml-ui Button ----
     A bare Button occupies the whole root rect, so a release anywhere inside
     the viewport must register as a click. *)
  fun integrationTests () =
    let
      val cfg = config (120, 48)
      val tree = Ui.Button { id = "go", label = "OK" }
      (* press then release at (60,24) through the real mapper *)
      val press = { mouse_x = 60, mouse_y = 24, mouse_down = true, chars = [], keys = [] }
      val (s1, _) = WinInput.step WinInput.init press
      val rel = { mouse_x = 60, mouse_y = 24, mouse_down = false, chars = [], keys = [] }
      val (_, fiUp) = WinInput.step s1 rel
      val { events, ... } = Ui.frame cfg Ui.init fiUp tree
      val kinds = String.concatWith "," (map #kind events)
    in
      section "WinInput -> live sml-ui";
      checkString "release inside button fires click" ("click", kinds)
    end

  (* ---- Settings model ---- *)
  fun ev (id, kind, value) : Ui.event = { id = id, kind = kind, value = value }

  fun settingsTests () =
    let
      val m0 = Settings.init
      val mWrap = Settings.update [ev ("wrap", "toggle", "false")] m0
      val mGrid = Settings.update [ev ("grid", "toggle", "true")] m0
      val mTheme = Settings.update [ev ("theme", "select", "2")] m0
      val mZoom = Settings.update [ev ("zoom", "change", "33.00")] m0
      val mTab = Settings.update [ev ("tabs", "tab", "1")] m0
      val mOpen = Settings.update [ev ("quality", "open", "")] m0
      val mSel = Settings.update [ev ("quality", "select", "0")] mOpen
      val mAbout = Settings.update [ev ("menu", "menu", "ABOUT")] m0
      val mQuit = Settings.update [ev ("menu", "menu", "QUIT")] m0
      val mClose = Settings.update [ev ("about", "close", "")] mAbout
      val mName = Settings.update [ev ("name", "input", "BOB")] m0
      val mMaster = Settings.update [ev ("master", "change", "12.50")] m0
      (* a multi-event frame folds left to right *)
      val mMulti = Settings.update
        [ ev ("grid", "toggle", "true"), ev ("tabs", "tab", "1")
        , ev ("mute", "toggle", "true") ] m0
      (* An oversized integer setting value must not raise Overflow on 32-bit
         int (MLton) nor diverge from Poly/ML; it falls back to the 0 default,
         same as any other unparseable value. *)
      val mThemeBig = Settings.update [ev ("theme", "select", "99999999999")] m0
      val mThemeMax = Settings.update [ev ("theme", "select", "2147483648")] m0
      val mTabBig   = Settings.update [ev ("tabs", "tab", "99999999999")] m0
    in
      section "Settings.update";
      checkBool "init wrap true"          (true, #wrap m0);
      checkBool "toggle wrap off"         (false, #wrap mWrap);
      checkBool "toggle grid on"          (true, #grid mGrid);
      checkInt  "select theme=2"          (2, #theme mTheme);
      checkBool "zoom changed"            (true, Real.== (33.0, #zoom mZoom));
      checkInt  "switch to audio tab"     (1, #tab mTab);
      checkBool "dropdown open"           (true, #qualityOpen mOpen);
      checkInt  "dropdown select=0"       (0, #quality mSel);
      checkBool "select closes dropdown"  (false, #qualityOpen mSel);
      checkBool "menu ABOUT opens modal"  (true, #aboutOpen mAbout);
      checkBool "menu QUIT sets quit"     (true, #quit mQuit);
      checkBool "about close hides modal" (false, #aboutOpen mClose);
      checkString "name input buffer"     ("BOB", #name mName);
      checkBool "master slider changed"   (true, Real.== (12.5, #master mMaster));
      checkBool "multi: grid on"          (true, #grid mMulti);
      checkInt  "multi: tab=1"            (1, #tab mMulti);
      checkBool "multi: mute on"          (true, #mute mMulti);
      checkBool "unknown event no-op"     (true, #wrap (Settings.update [ev ("x","y","z")] m0));
      checkInt  "oversized theme -> 0"    (0, #theme mThemeBig);
      checkInt  "theme 2^31 -> 0"         (0, #theme mThemeMax);
      checkInt  "oversized tab -> 0"      (0, #tab mTabBig)
    end

  (* ---- TextEdit ---- *)
  fun rawKeys ks : WinInput.raw =
    { mouse_x = ~1, mouse_y = ~1, mouse_down = false, chars = [], keys = ks }
  val bksp = WinInput.keyBackspace

  fun textEditTests () =
    let
      val field = Ui.TextField { id = "name", value = "ADA" }
      val focused = Ui.setFocus Ui.init (SOME "name")
      fun edit tree st ks =
        let val (st', evs) = TextEdit.backspace tree (st, rawKeys ks)
        in [ Option.getOpt (Ui.textOf st' "name", "-")
           , String.concatWith ";"
               (map (fn { id, kind, value } => id ^ "/" ^ kind ^ "/" ^ value) evs) ]
        end
      fun modal (open_, child) =
        Ui.Modal { id = "m", title = "M", open_ = open_, child = child }
      fun column ws = Ui.Panel { dir = Layout.Column, gap = 0.0, children = ws }
      fun tabs active =
        Ui.Tabs { id = "t", labels = ["A", "B"], active = active
                , pages = [Ui.Label "x", field] }

      (* the whole demo path: Tab focuses NAME, then Backspace, then typing *)
      val cfg = config (540, 470)
      fun frame ks cs (win, st, m) =
        let
          val raw = { mouse_x = ~1, mouse_y = ~1, mouse_down = false, chars = cs, keys = ks }
          val (win', fi) = WinInput.step win raw
          val tree = Settings.view m
          val (st1, edits) = TextEdit.backspace tree (st, raw)
          val { state, events, ... } = Ui.frame cfg st1 fi tree
        in (win', state, Settings.update (edits @ events) m) end
      val s1 = frame [WinInput.keyTab] [] (WinInput.init, Ui.init, Settings.init)
      val s2 = frame [bksp] [] s1
      val s3 = frame [] [69] s2
    in
      section "TextEdit.dropLast";
      checkString "empty"              ("", TextEdit.dropLast "");
      checkString "one ASCII char"     ("", TextEdit.dropLast "a");
      checkString "ASCII"              ("a", TextEdit.dropLast "ab");
      checkString "2 bytes"            ("a", TextEdit.dropLast "a\195\169");
      checkString "3 bytes"            ("", TextEdit.dropLast "\226\130\172");
      checkString "4 bytes"            ("x", TextEdit.dropLast "x\240\159\152\128");
      checkString "ASCII after 2 bytes"("\195\169", TextEdit.dropLast "\195\169b");
      checkString "2 bytes twice"      ("\195\169", TextEdit.dropLast "\195\169\195\169");
      checkString "stray continuation" ("a", TextEdit.dropLast "a\169");
      checkString "cut-off sequence"   ("a\226", TextEdit.dropLast "a\226\130");

      section "TextEdit.backspace";
      checkStringList "starts from the widget value"
        (["AD", "name/input/AD"], edit field focused [bksp]);
      checkStringList "starts from the buffer once there is one"
        (["x", "name/input/x"], edit field (Ui.setText focused "name" "xy") [bksp]);
      checkStringList "once per press"
        (["A", "name/input/A"], edit field focused [bksp, WinInput.keyLeft, bksp]);
      checkStringList "more presses than text"
        (["", "name/input/"], edit field focused [bksp, bksp, bksp, bksp]);
      checkStringList "empty field: no event"
        (["", ""], edit field (Ui.setText focused "name" "") [bksp]);
      checkStringList "other keys" (["-", ""], edit field focused [WinInput.keyLeft]);
      checkStringList "no focus"   (["-", ""], edit field Ui.init [bksp]);
      checkStringList "field not in the tree"
        (["-", ""], edit (Ui.Label "x") focused [bksp]);
      checkStringList "field on the active tab"
        (["AD", "name/input/AD"], edit (tabs 1) focused [bksp]);
      checkStringList "field on a hidden tab" (["-", ""], edit (tabs 0) focused [bksp]);
      checkStringList "field in an open modal"
        (["AD", "name/input/AD"], edit (modal (true, column [field])) focused [bksp]);
      checkStringList "field in a closed modal's child"
        (["AD", "name/input/AD"], edit (modal (false, field)) focused [bksp]);
      checkStringList "field behind an open modal"
        (["-", ""], edit (column [field, modal (true, Ui.Label "x")]) focused [bksp]);

      section "Backspace through the demo's frame path";
      checkString "Tab then Backspace edits the model" ("AD", #name (#3 s2));
      checkString "typing continues from there"        ("ADE", #name (#3 s3))
    end

  (* ---- Settings.view renders through the live toolkit ---- *)
  fun digest ({ width, height, data } : Image.image) =
    let
      val prime = 0wx01000193 : Word32.word
      fun step (b, h) = Word32.* (Word32.xorb (h, Word32.fromInt (Word8.toInt b)), prime)
      fun mix (n, h) = step (Word8.fromInt (Int.rem (n, 256)),
                             step (Word8.fromInt (Int.rem (Int.quot (n, 256), 256)), h))
      val h1 = mix (width, mix (height, 0wx811c9dc5 : Word32.word))
    in StringCvt.padLeft #"0" 8 (Word32.toString (Word8Vector.foldl step h1 data)) end

  fun renderTests () =
    let
      val cfg = config (540, 470)
      val closed = Settings.init
      val open_ = Settings.update [ev ("menu", "menu", "ABOUT")] closed
      val { image = i1, ... } = Ui.render cfg Ui.init Ui.noInput (Settings.view closed)
      val { image = i2, ... } = Ui.render cfg Ui.init Ui.noInput (Settings.view closed)
      val { image = i3, ... } = Ui.render cfg Ui.init Ui.noInput (Settings.view open_)
      val d1 = digest i1 and d2 = digest i2 and d3 = digest i3
    in
      section "Settings.view (live render)";
      checkString "render is deterministic" (d1, d2);
      checkBool   "modal changes the frame" (true, d1 <> d3);
      checkInt    "frame width"  (540, #width i1);
      checkInt    "frame height" (470, #height i1)
    end

  fun run () =
    ( utf8Tests (); stepTests (); integrationTests ()
    ; settingsTests (); textEditTests (); renderTests () )
end
