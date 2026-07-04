(* settings.sml - the pure settings-window model (view + update). *)

structure Settings :> SETTINGS =
struct
  type model =
    { tab : int
    , wrap : bool, grid : bool
    , theme : int
    , zoom : real
    , name : string
    , quality : int
    , qualityOpen : bool
    , master : real, music : real
    , mute : bool
    , aboutOpen : bool
    , status : string
    , quit : bool }

  val init : model =
    { tab = 0
    , wrap = true, grid = false
    , theme = 1
    , zoom = 70.0
    , name = "ADA"
    , quality = 2
    , qualityOpen = false
    , master = 40.0, music = 80.0
    , mute = false
    , aboutOpen = false
    , status = "READY"
    , quit = false }

  fun row children = Ui.Panel { dir = Layout.Row, gap = 10.0, children = children }

  fun general (m : model) =
    Ui.Panel
      { dir = Layout.Column, gap = 9.0
      , children =
          [ Ui.Label "DISPLAY"
          , Ui.Checkbox { id = "wrap", label = "WRAP TEXT", checked = #wrap m }
          , Ui.Checkbox { id = "grid", label = "SHOW GRID", checked = #grid m }
          , Ui.Radio { id = "theme", label = "MODE"
                     , options = ["LIGHT", "DARK", "AUTO"], selected = #theme m }
          , row [ Ui.Label "ZOOM"
                , Ui.Slider { id = "zoom", lo = 0.0, hi = 100.0, value = #zoom m } ]
          , row [ Ui.Label "NAME", Ui.TextField { id = "name", value = #name m } ]
          , row [ Ui.Label "QUALITY"
                , Ui.Dropdown { id = "quality", options = ["LOW", "MEDIUM", "HIGH"]
                              , selected = #quality m, open_ = #qualityOpen m } ]
          , row [ Ui.Button { id = "ok", label = "OK" }
                , Ui.Button { id = "cancel", label = "CANCEL" } ] ] }

  fun audio (m : model) =
    Ui.Panel
      { dir = Layout.Column, gap = 9.0
      , children =
          [ Ui.Label "AUDIO"
          , row [ Ui.Label "MASTER"
                , Ui.Slider { id = "master", lo = 0.0, hi = 100.0, value = #master m } ]
          , row [ Ui.Label "MUSIC"
                , Ui.Slider { id = "music", lo = 0.0, hi = 100.0, value = #music m } ]
          , Ui.Checkbox { id = "mute", label = "MUTE ALL", checked = #mute m } ] }

  fun base (m : model) =
    Ui.Panel
      { dir = Layout.Column, gap = 8.0
      , children =
          [ Ui.MenuBar { id = "menu"
                       , menus = [ ("FILE", ["NEW", "OPEN", "SAVE", "QUIT"])
                                 , ("EDIT", ["UNDO", "REDO"])
                                 , ("HELP", ["ABOUT"]) ] }
          , Ui.Tabs { id = "tabs", labels = ["GENERAL", "AUDIO"], active = #tab m
                    , pages = [ general m, audio m ] }
          , Ui.Label ("STATUS: " ^ #status m) ] }

  fun view (m : model) =
    Ui.Modal
      { id = "about", title = "ABOUT SML-UI", open_ = #aboutOpen m
      , child = base m }
    (* When the modal is closed, Ui.Modal renders its child directly, so a single
       Modal node serves both states. *)

  (* Parse an integer setting value, defaulting to 0 when absent, malformed, or
     out of the signed 32-bit range.  Int.fromString RAISES Overflow past the
     fixed Int width (32-bit on MLton, 63-bit on Poly/ML), so we parse via
     IntInf and range-check to keep behavior identical across both compilers. *)
  fun parseInt s =
    case IntInf.fromString s of
        SOME n => if n >= ~2147483648 andalso n <= 2147483647
                  then IntInf.toInt n else 0
      | NONE => 0
  fun parseReal s = case Real.fromString s of SOME r => r | NONE => 0.0

  fun apply (e : Ui.event, m : model) : model =
    let
      val { tab, wrap, grid, theme, zoom, name, quality, qualityOpen
          , master, music, mute, aboutOpen, status, quit } = m
      val id = #id e and kind = #kind e and value = #value e
    in
      case (id, kind) of
        ("wrap", "toggle")  => { tab=tab, wrap = value="true", grid=grid, theme=theme, zoom=zoom, name=name, quality=quality, qualityOpen=qualityOpen, master=master, music=music, mute=mute, aboutOpen=aboutOpen, status="TOGGLED WRAP", quit=quit }
      | ("grid", "toggle")  => { tab=tab, wrap=wrap, grid = value="true", theme=theme, zoom=zoom, name=name, quality=quality, qualityOpen=qualityOpen, master=master, music=music, mute=mute, aboutOpen=aboutOpen, status="TOGGLED GRID", quit=quit }
      | ("mute", "toggle")  => { tab=tab, wrap=wrap, grid=grid, theme=theme, zoom=zoom, name=name, quality=quality, qualityOpen=qualityOpen, master=master, music=music, mute = value="true", aboutOpen=aboutOpen, status="TOGGLED MUTE", quit=quit }
      | ("theme", "select") => { tab=tab, wrap=wrap, grid=grid, theme = parseInt value, zoom=zoom, name=name, quality=quality, qualityOpen=qualityOpen, master=master, music=music, mute=mute, aboutOpen=aboutOpen, status="SET MODE", quit=quit }
      | ("zoom", "change")  => { tab=tab, wrap=wrap, grid=grid, theme=theme, zoom = parseReal value, name=name, quality=quality, qualityOpen=qualityOpen, master=master, music=music, mute=mute, aboutOpen=aboutOpen, status="SET ZOOM", quit=quit }
      | ("master", "change")=> { tab=tab, wrap=wrap, grid=grid, theme=theme, zoom=zoom, name=name, quality=quality, qualityOpen=qualityOpen, master = parseReal value, music=music, mute=mute, aboutOpen=aboutOpen, status="SET MASTER", quit=quit }
      | ("music", "change") => { tab=tab, wrap=wrap, grid=grid, theme=theme, zoom=zoom, name=name, quality=quality, qualityOpen=qualityOpen, master=master, music = parseReal value, mute=mute, aboutOpen=aboutOpen, status="SET MUSIC", quit=quit }
      | ("name", "input")   => { tab=tab, wrap=wrap, grid=grid, theme=theme, zoom=zoom, name = value, quality=quality, qualityOpen=qualityOpen, master=master, music=music, mute=mute, aboutOpen=aboutOpen, status="EDITED NAME", quit=quit }
      | ("quality", "select") => { tab=tab, wrap=wrap, grid=grid, theme=theme, zoom=zoom, name=name, quality = parseInt value, qualityOpen = false, master=master, music=music, mute=mute, aboutOpen=aboutOpen, status="SET QUALITY", quit=quit }
      | ("quality", "open")  => { tab=tab, wrap=wrap, grid=grid, theme=theme, zoom=zoom, name=name, quality=quality, qualityOpen = true, master=master, music=music, mute=mute, aboutOpen=aboutOpen, status=status, quit=quit }
      | ("quality", "close") => { tab=tab, wrap=wrap, grid=grid, theme=theme, zoom=zoom, name=name, quality=quality, qualityOpen = false, master=master, music=music, mute=mute, aboutOpen=aboutOpen, status=status, quit=quit }
      | ("tabs", "tab")      => { tab = parseInt value, wrap=wrap, grid=grid, theme=theme, zoom=zoom, name=name, quality=quality, qualityOpen=qualityOpen, master=master, music=music, mute=mute, aboutOpen=aboutOpen, status=status, quit=quit }
      | ("menu", "menu")     =>
          let
            val openAbout = value = "ABOUT"
            val doQuit = value = "QUIT"
          in
            { tab=tab, wrap=wrap, grid=grid, theme=theme, zoom=zoom, name=name, quality=quality, qualityOpen=qualityOpen, master=master, music=music, mute=mute, aboutOpen = aboutOpen orelse openAbout, status = "MENU: " ^ value, quit = quit orelse doQuit }
          end
      | ("about", "close")   => { tab=tab, wrap=wrap, grid=grid, theme=theme, zoom=zoom, name=name, quality=quality, qualityOpen=qualityOpen, master=master, music=music, mute=mute, aboutOpen = false, status=status, quit=quit }
      | ("close", "click")   => { tab=tab, wrap=wrap, grid=grid, theme=theme, zoom=zoom, name=name, quality=quality, qualityOpen=qualityOpen, master=master, music=music, mute=mute, aboutOpen = false, status="CLOSED ABOUT", quit=quit }
      | ("ok", "click")      => { tab=tab, wrap=wrap, grid=grid, theme=theme, zoom=zoom, name=name, quality=quality, qualityOpen=qualityOpen, master=master, music=music, mute=mute, aboutOpen=aboutOpen, status="OK", quit=quit }
      | ("cancel", "click")  => { tab=tab, wrap=wrap, grid=grid, theme=theme, zoom=zoom, name=name, quality=quality, qualityOpen=qualityOpen, master=master, music=music, mute=mute, aboutOpen=aboutOpen, status="CANCEL", quit=quit }
      | _ => m
    end

  fun update events m = List.foldl apply m events
end
