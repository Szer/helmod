local condensate = table.deepcopy(data.raw.fluid.water)
condensate.name = "test-condensate"
condensate.default_temperature = 25
condensate.max_temperature = 100
condensate.heat_capacity = "1kJ"
local steam = table.deepcopy(data.raw.fluid.steam)
steam.name = "test-exhaust-steam"
steam.fuel_value = "60kJ"
steam.spent_fluid = {name=condensate.name, amount=0.8}
data:extend{condensate, steam}

for _, name in ipairs({"test-condenser", "test-fluid-return", "test-no-outlet", "test-capped-return", "test-scaled-return", "test-burning-return", "test-empty-return", "test-warm-condenser"}) do
    local engine = table.deepcopy(data.raw.generator["steam-engine"])
    engine.name = name
    engine.fluid_box.filter = steam.name
    if name == "test-capped-return" or name == "test-scaled-return" then
        engine.max_power_output = "450kW"
        engine.scale_fluid_usage = name == "test-scaled-return"
    end
    if name == "test-burning-return" then
        engine.burns_fluid = true
        engine.fluid_box.filter = nil
        engine.max_power_output = "900kW"
        engine.scale_fluid_usage = true
    elseif name == "test-empty-return" then
        engine.fluid_box.filter = "steam"
    end
    if name ~= "test-no-outlet" then
        engine.output_fluid_box = {
            production_type="output", volume=200, pipe_connections={
                {flow_direction="output", direction=defines.direction.east, position={1, 0}}
            }
        }
        if name == "test-empty-return" then engine.output_fluid_box.filter = condensate.name end
        if name == "test-condenser" or name == "test-warm-condenser" then
            engine.output_fluid_box.filter = condensate.name
            engine.spent_fluid = {name=condensate.name, amount=0.25, temperature=name == "test-condenser" and 70 or 40}
        end
    end
    data:extend{engine}
end
