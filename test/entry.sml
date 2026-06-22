(* entry.sml - reset the harness, run the pure suites, then report. *)
fun main () =
  ( Harness.reset ()
  ; Tests.run ()
  ; if Harness.run ()
    then OS.Process.exit OS.Process.success
    else OS.Process.exit OS.Process.failure )
