(* textedit.sig

   Text editing the toolkit leaves to the host: `Ui` appends typed characters to
   the focused TextField but ignores Backspace, which reaches the host as a
   special key in `WinInput.raw`.  Pure and deterministic, so it is tested on
   both compilers. *)

signature TEXT_EDIT =
sig
  (* Remove the last UTF-8 code point; "" stays "".  If the text does not end in
     a complete multi-byte sequence, only the last byte is removed. *)
  val dropLast : string -> string

  (* Apply every Backspace in the raw poll to the focused text field of `tree`,
     one code point each.  The text edited is what the field shows: its retained
     buffer, or the widget's `value` while it has none.  When the text changes,
     returns the same "input" event typing would fire, for the host to pass to
     its update ahead of the events of this frame's `Ui.render`.  Does nothing if
     no field of `tree` that currently receives input has the focus. *)
  val backspace : Ui.widget -> Ui.state * WinInput.raw -> Ui.state * Ui.event list
end
