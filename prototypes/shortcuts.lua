data:extend({
  {
    type = "custom-input",
    name = "bpb-toggle-editor-input",
    key_sequence = "SHIFT + B",
    consuming = "none",
  },
  {
    type = "shortcut",
    name = "bpb-toggle-editor",
    order = "d[blueprint]-z[bpb-toggle-editor]",
    action = "lua",
    toggleable = true,
    associated_control_input = "bpb-toggle-editor-input",
    icon = "__base__/graphics/icons/shortcut-toolbar/mip/new-blueprint-x56.png",
    icon_size = 56,
    small_icon = "__base__/graphics/icons/shortcut-toolbar/mip/new-blueprint-x24.png",
    small_icon_size = 24,
    style = "blue",
  },
})
