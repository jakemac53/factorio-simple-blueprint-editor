data:extend({
  {
    type = "selection-tool",
    name = "bpb-resource-brush",
    icon = "__base__/graphics/icons/electric-mining-drill.png",
    icon_size = 64,
    flags = { "only-in-cursor", "spawnable", "not-stackable" },
    hidden = true,
    subgroup = "tool",
    order = "z[bpb-resource-brush]",
    stack_size = 1,
    select = {
      border_color = { 0.2, 0.9, 0.4 },
      cursor_box_type = "entity",
      mode = { "nothing" },
    },
    alt_select = {
      border_color = { 0.95, 0.3, 0.25 },
      cursor_box_type = "not-allowed",
      mode = { "nothing" },
    },
    reverse_select = {
      border_color = { 0.95, 0.3, 0.25 },
      cursor_box_type = "not-allowed",
      mode = { "nothing" },
    },
  },
})
