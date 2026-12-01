// The demo recording, made by scripts/captures/gen.sh, and its descriptions.
// The Hero and Keyboard and mouse players stop on the poster frame until the
// visitor presses play; the Write this one plays. The descriptions transcribe
// what the recording shows: update them when it is made again.

export const demoCast = "/captures/hot_reload_app.cast";

// 4 s in, after the two keys and the click.
export const demoPoster = "npt:0:04";

export const demoPosterAlt =
  "Recording of the hot_reload_app demo in a terminal, stopped on four lines: “hot-reloaded termoxide app”, then “ticks: 40 | key presses: 2 | last key: key none+Char('i')”, then “last mouse event: Down(Left) at 23:2 with none”, then “Controls: any key counts, the mouse is reported, q or Ctrl-C quits”.";

export const demoRecordingAlt =
  "Recording of the hot_reload_app demo in a terminal: the ticks count rises on its own, h and i are typed and key presses goes from 0 to 2, then a click on the third line shows “last mouse event: Down(Left) at 23:2 with none”.";
