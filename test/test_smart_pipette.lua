return function()
    local model = Model.newModel()
    local block, cable = ModelBuilder.addRecipeIntoProductionBlock(model, model.block_root, "copper-cable", "recipe")
    Model.setFactory(cable, "electromagnetic-plant")
    ModelCompute.update(model)
    block.products["copper-cable"].input = 30
    ModelCompute.update(model)
    assert(block.ingredients["copper-plate"].amount == 10)

    -- Read back the actual Factorio blueprint before the temporary inventory is destroyed.
    local player = Player.native()
    local clipboard
    player.add_to_clipboard = function(stack) clipboard = stack.get_blueprint_entities() end
    player.activate_paste = function() end

    local failures = {}
    local function check(label, export)
        clipboard = nil
        local ok, message = pcall(export)
        if not ok then table.insert(failures, label .. ": " .. message) end
    end

    for _, linked in ipairs({false, true}) do
        model.with_energy = linked
        ModelCompute.update(model)
        if linked then assert(block.ingredients.energy.amount > 0) end
        local mode = linked and "linked" or "unlinked"
        check(mode .. " combinator", function()
            Player.setSmartToolRecipeConstantCombinator(cable, "ingredient", -1, linked)
            local sections = clipboard[1].control_behavior.sections.sections
            local filters = sections[1].filters
            assert(#sections == 1 and #filters == 1 and filters[1].name == "copper-plate")
            assert(filters[1].count == 10, "expected 10 copper plates, got " .. filters[1].count)
        end)
        check(mode .. " display", function()
            Player.setSmartToolRecipeDisplayPanel(cable, "ingredient", -1, false, linked)
            assert(#clipboard == 1 and clipboard[1].icon.name == "copper-plate" and clipboard[1].text == "10")
        end)
    end

    check("single product", function()
        Player.setSmartToolRecipeConstantCombinator(cable, "product", 1, true)
        local filter = clipboard[1].control_behavior.sections.sections[1].filters[1]
        assert(filter.name == "copper-cable" and filter.count == 30)
    end)
    check("electricity only", function()
        local inputs = RecipePrototype(cable):getQualityIngredients(cable, true)
        assert(inputs[2].type == "energy")
        Player.setSmartToolRecipeDisplayPanel(cable, "ingredient", 2, true, true)
        Player.setSmartToolRecipeConstantCombinator(cable, "ingredient", 2, true)
        assert(clipboard == nil, "an unsupported signal must leave the clipboard alone")
    end)
    check("mixed ingredients", function()
        local sheet = Model.newModel()
        local root, chip = ModelBuilder.addRecipeIntoProductionBlock(sheet, sheet.block_root, "processing-unit", "recipe")
        chip.quality = "uncommon"
        Model.setFactory(chip, "assembling-machine-3")
        ModelCompute.update(sheet)
        root.products["processing-unit#uncommon"].input = 1
        ModelCompute.update(sheet)
        Player.setSmartToolRecipeConstantCombinator(chip, "ingredient", -1, false)
        local signals = {}
        for _, section in ipairs(clipboard[1].control_behavior.sections.sections) do
            for _, filter in ipairs(section.filters) do signals[filter.name] = filter end
        end
        assert(signals["electronic-circuit"].quality == "uncommon" and signals["electronic-circuit"].count == 20)
        assert(signals["sulfuric-acid"].count == 5)
        local inputs = RecipePrototype(chip):getQualityIngredients(chip, false)
        Player.setSmartToolRecipeDisplayPanel(chip, "ingredient", 2, true, false)
        assert(#clipboard == 1 and clipboard[1].icon.name == inputs[2].name and clipboard[1].always_show)
    end)
    player.add_to_clipboard, player.activate_paste = nil, nil
    assert(#failures == 0, table.concat(failures, "\n"))
end
