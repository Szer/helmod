local planner = require "data.SheetPlanner"

return function(player, find)
    local model = Model.newModel()
    local block = model.block_root
    local editor = Controller:getView("HMRecipeEdition")

    local _, resource = ModelBuilder.addRecipeIntoProductionBlock(model, block, "uranium-ore", "resource")
    ModelCompute.updateNow(model)
    local factory = assert(resource.factory)
    Controller:send("on_gui_open", {name="OPEN", item1=model.id, item2=block.id, item3=resource.id}, "HMRecipeEdition")
    local tools, details = editor:getFactoryInfoPanel()
    assert(tools["tool-action"])
    resource.factory = nil
    editor:onUpdate({})
    assert(details["error-resource"], "missing resource machine guidance")
    assert(not tools["tool-action"], "missing machine retained the previous tools")
    resource.factory = factory
    editor:onUpdate({})
    assert(tools["tool-action"] and not details["error-resource"])
    editor:close()
    block.children[resource.id] = nil
    local filters = Controller:getView("HMPrototypeFiltersPanel")
    local content = filters:getContentPanel()
    assert(content.parent.type == "scroll-pane", "prototype filters must scroll")
    filters:close()

    local function checkField(name, kind, action, changes, read)
        local _, row = ModelBuilder.addRecipeIntoProductionBlock(model, block, name, kind)
        ModelCompute.updateNow(model)
        Controller:send("on_gui_open", {name="OPEN", item1=model.id, item2=block.id, item3=row.id}, "HMRecipeEdition")
        local fieldName = table.concat({"HMRecipeEdition", action, model.id, block.id, row.id}, "=")
        local function field()
            local el = assert(find(player.gui.screen.HMRecipeEdition, action, "textfield"), action)
            assert(el.name == fieldName, el.name)
            return el
        end

        local before = read(row)
        local input = field()
        input.text = changes[1][1]
        for position, key in ipairs({"item1", "item2", "item3"}) do
            local event = {action=action, element=input, player_index=player.index, item1=model.id, item2=block.id, item3=row.id}
            event[key] = "stale"
            editor:onEvent(event)
            assert(read(row) == before, action .. " accepted stale ID " .. position)
            event[key] = nil
            editor:onEvent(event)
            assert(read(row) == before, action .. " accepted missing ID " .. position)
        end
        for _, change in ipairs(changes) do
            input = field()
            input.text = change[1]
            EventController.onGuiClick{player_index=player.index, element=input}
            assert(not Player.getLastError(), action)
            assert(read(row) == change[2], action .. " after '" .. change[1] .. "' got " .. tostring(read(row)))
        end
        if action == "recipe-update-production" then
            input = field()
            input.text = "invalid"
            local previous = row.production
            local ok, err = pcall(editor.onEvent, editor, {action=action, element=input, player_index=player.index,
                item1=model.id, item2=block.id, item3=row.id})
            assert(not ok and type(err) == "table" and err.code == 1 and row.production == previous, "invalid percentage formula")
        end
        if action == "recipe-update-spoilage" then
            settings.global.helmod_incremental_percentages = {value=true}
            input = field()
            input.text = "60"
            EventController.onGuiClick{player_index=player.index, element=input}
            assert(planner.pending(model.id) and read(row) == 0.6)
            ModelBuilder.updateRecipeSpoilage(row, 0.8)
            ModelCompute.update(model, block)
            planner.finishPending()
            assert(tonumber(field().text) == 80, "confirmed spoilage hid another edit")
            field().text = "30+"
            ModelBuilder.updateRecipeSpoilage(row, 0.9)
            ModelCompute.update(model, block)
            planner.finishPending()
            assert(field().text == "30+" and read(row) == 0.9, "unsubmitted spoilage draft lost")
            settings.global.helmod_incremental_percentages = {value=false}
        end
        editor:close()
    end

    checkField("iron-gear-wheel", "recipe", "recipe-update-production",
        {{"25+25", 0.5}, {"", 0}, {"125", 1.25}}, function(row) return row.production end)
    checkField("yumako-processing", "recipe", "recipe-update-spoilage",
        {{"25+25", 0.5}, {"", 0}, {"125", 1.25}}, function(row) return row.spoilage_factor end)
    checkField("water->steam#165", "boiler", "boiler-inlet-update",
        {{"57.5", 57.5}, {"165", 57.5}, {"", nil}}, function(row) return row.factory.boiler_inlet_temperature end)
    checkField("fusion-reactor", "energy", "fusion-neighbours-update",
        {{"1.5", 1.5}, {"-1", 1.5}, {"0", 0}, {"", nil}}, function(row) return row.factory.fusion_neighbours end)
    checkField("fusion-generator", "energy", "fusion-inlet-update",
        {{"2000000", 2e6}, {"0", 2e6}, {"", nil}}, function(row) return row.factory.fusion_inlet_temperature end)
end
