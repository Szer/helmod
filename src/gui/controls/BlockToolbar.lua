local BlockToolbar = {}

---@enum BlockToolbarAction
BlockToolbar.action = {
    electricity = "model-with-energy",
    deep = "display-count-deep",
    limit = "block-limit",
    reset = "reset-production",
    logistics = "change-logistic",
    item = "change-logistic-item",
    fluid = "change-logistic-fluid",
    location = "change-location",
}

BlockToolbar.tooltip = {
    enableElectricity = "helmod_label.with-electrical-consumption",
    disableElectricity = "helmod_label.without-electrical-consumption",
    deep = "tooltip.display-deep-count",
    limit = "helmod_label.assembler-limitation",
    reset = "helmod_button.reset-block-production",
    logistics = "tooltip.display-logistic-row",
}

BlockToolbar.setting = {
    deep = "display_count_deep",
    logistics = "display_logistic_row",
    item = "logistic_row_item",
    fluid = "logistic_row_fluid",
}

return BlockToolbar
