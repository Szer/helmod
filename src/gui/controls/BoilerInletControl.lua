local BoilerInletControl = {}

BoilerInletControl.caption = {
    inlet = "helmod_label.boiler-inlet",
    automatic = "helmod_label.boiler-inlet-auto",
}

---@param text string
---@param minimum number Inclusive inlet limit in °C.
---@param maximum number Inclusive inlet limit in °C.
---@param target number Outlet temperature in °C.
---@return boolean valid, number? temperature Empty text selects automatic detection.
function BoilerInletControl.parse(text, minimum, maximum, target)
    if text == "" then return true, nil end
    local temperature = tonumber(text)
    if temperature and temperature >= minimum and temperature <= maximum and temperature < target then
        return true, temperature
    end
    return false, nil
end

return BoilerInletControl
