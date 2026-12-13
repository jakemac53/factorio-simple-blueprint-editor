local styles = data.raw["gui-style"].default

styles.bpb_toolbar_frame = {
  type = "frame_style",
  parent = "frame",
  padding = 4,
  use_header_filler = false,
}

styles.bpb_palette_slot_button = {
  type = "button_style",
  parent = "slot_button",
  size = 40,
}

styles.bpb_palette_slot_button_selected = {
  type = "button_style",
  parent = "yellow_slot_button",
  size = 40,
}
