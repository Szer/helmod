local FusionControl = {}

FusionControl.element = {
    neighboursLabel = "label-fusion-neighbours",
    neighboursRow = "fusion-neighbours",
    plasmaTemperature = "fusion-plasma-temperature",
    inletLabel = "label-fusion-inlet",
    inletRow = "fusion-inlet",
    inletStatus = "fusion-inlet-status",
}
FusionControl.caption = {
    neighbours = "helmod_label.fusion-neighbours",
    plasmaTemperature = "helmod_label.fusion-temperature",
    ratedOutput = "helmod_label.fusion-inlet-nominal",
    ambiguousInlet = "helmod_label.fusion-inlet-ambiguous",
    invalidInlet = "helmod_label.fusion-inlet-invalid",
}
FusionControl.tooltip = {
    neighbours = "tooltip.fusion-neighbours",
    inlet = "tooltip.fusion-inlet",
}

---@param text string
---@param minimum number
---@param maximum number
---@return boolean valid, number? value Empty text restores the default.
function FusionControl.parse(text, minimum, maximum)
    if text == "" then return true, nil end
    local value = tonumber(text)
    if value and value >= minimum and value <= maximum and value < math.huge then return true, value end
    return false, nil
end

return FusionControl
