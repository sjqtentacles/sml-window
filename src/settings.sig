(* settings.sig

   The PURE model of the interactive demo's "settings window".  This is the
   second deterministic, FFI-free half of sml-window: a plain immutable record
   plus `view : model -> Ui.widget` (build the widget tree) and
   `update : Ui.event list -> model -> model` (fold the toolkit's events back
   into the model).  The impure `Window` shim and the demo loop only do I/O
   around these two pure functions, so the entire application logic - clicking a
   checkbox, opening the dropdown, dragging a slider, switching tabs, opening the
   About modal, quitting from the menu - is unit-tested headlessly. *)

signature SETTINGS =
sig
  type model =
    { tab : int                 (* 0 = GENERAL, 1 = AUDIO *)
    , wrap : bool, grid : bool   (* display checkboxes *)
    , theme : int                (* MODE radio: 0 LIGHT, 1 DARK, 2 AUTO *)
    , zoom : real                (* 0..100 *)
    , name : string              (* text field buffer *)
    , quality : int              (* dropdown selection *)
    , qualityOpen : bool         (* dropdown open? *)
    , master : real, music : real(* audio sliders, 0..100 *)
    , mute : bool                (* audio checkbox *)
    , aboutOpen : bool           (* About modal open? *)
    , status : string            (* last action, shown in the footer *)
    , quit : bool }              (* set when the user chooses File > Quit *)

  val init : model

  (* Build the widget tree for the current model (menu bar + tabs + the active
     page + footer; the About modal overlays when open). *)
  val view : model -> Ui.widget

  (* Fold one frame's worth of fired events into the model. *)
  val update : Ui.event list -> model -> model
end
