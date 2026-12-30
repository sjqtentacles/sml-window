(* textedit.sml - Backspace handling for the focused text field. *)

structure TextEdit :> TEXT_EDIT =
struct
  fun dropLast s =
    let
      val n = String.size s
      fun at i = Char.ord (String.sub (s, i))
      (* index of the last byte that is not a continuation byte *)
      fun lead i = if i > 0 andalso at i >= 0x80 andalso at i < 0xC0
                   then lead (i - 1) else i
      fun seqLen b = if b < 0xC0 then 1 else if b < 0xE0 then 2
                     else if b < 0xF0 then 3 else 4
    in
      if n = 0 then ""
      else
        let val i = lead (n - 1)
        in String.substring (s, 0, if seqLen (at i) = n - i then i else n - 1) end
    end

  fun activePage (pages, active) =
    if active >= 0 andalso active < List.length pages
    then [List.nth (pages, active)] else []

  (* The subtrees `Ui.frame` draws for a node. *)
  fun shown w =
    case w of
      Ui.Tabs { pages, active, ... } => activePage (pages, active)
    | Ui.Scroll { child, ... } => [child]
    | Ui.Modal { child, ... } => [child]
    | Ui.Panel { children, ... } => children
    | _ => []

  fun hasOpenModal w =
    (case w of Ui.Modal { open_, ... } => open_ | _ => false)
    orelse List.exists hasOpenModal (shown w)

  (* The `value` of text field `id` if it receives input this frame.  As in
     `Ui.frame`, an open Modal keeps the input to its own child. *)
  fun fieldValue tree id =
    let
      fun find live w =
        case w of
          Ui.TextField r => if live andalso #id r = id then SOME (#value r) else NONE
        | _ =>
            let val live' = live orelse
                            (case w of Ui.Modal { open_, ... } => open_ | _ => false)
            in first live' (shown w) end
      and first _ [] = NONE
        | first live (w :: ws) =
            (case find live w of NONE => first live ws | found => found)
    in find (not (hasOpenModal tree)) tree end

  fun backspace tree (st, raw : WinInput.raw) =
    let
      val presses = List.length (List.filter (fn k => k = WinInput.keyBackspace) (#keys raw))
      fun drop (0, s) = s
        | drop (k, s) = drop (k - 1, dropLast s)
    in
      case (presses, Ui.focusOf st) of
        (0, _) => (st, [])
      | (_, NONE) => (st, [])
      | (_, SOME id) =>
          (case fieldValue tree id of
             NONE => (st, [])
           | SOME value =>
               let
                 val old = Option.getOpt (Ui.textOf st id, value)
                 val new = drop (presses, old)
               in
                 if new = old then (st, [])
                 else (Ui.setText st id new, [ { id = id, kind = "input", value = new } ])
               end)
    end
end
