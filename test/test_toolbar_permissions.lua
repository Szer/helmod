return function(player, openBlock, find)
    local admin = player.admin
    player.admin = false
    for _, writer in ipairs({false, true}) do
        local model = Model.newModel()
        local root = model.block_root
        local _, row = ModelBuilder.addRecipeIntoProductionBlock(model, root, "iron-gear-wheel", "recipe")
        local child = Model.newBlock(model, {name="copper-cable", type="recipe"})
        child.parent_id, child.index = root.id, 1
        root.children[child.id], model.blocks[child.id] = child, child
        ModelBuilder.addRecipeIntoProductionBlock(model, child, "copper-cable", "recipe")
        model.owner, model.share = "sheet owner", writer and 3 or 1
        assert(User.isReader(model) and User.isWriter(model) == writer and not User.isDeleter(model))
        row.production = 0.5
        root.by_product, child.by_product = true, true
        ModelCompute.update(model)
        root.products["iron-gear-wheel"].input = 12
        User.setParameter("display_logistic_row", false)
        local panel = openBlock(model, root)
        local target = "=" .. model.id .. "=" .. root.id
        local icon = "row-block-mode=" .. model.id .. "=" .. child.id .. "=" .. child.name

        local function controlFor(action)
            local name = "HMProductionPanel=" .. action
            local el = assert(find(player.gui.screen, name), name)
            assert(el.name == name, el.name)
            return el
        end

        local function press(action, index, control, shift)
            local el = controlFor(action)
            if index then
                el.selected_index = index
                EventController.onGuiClick{player_index=player.index, element=el}
            else
                EventController.onGuiClickButton{player_index=player.index, element=el,
                    button=defines.mouse_button_type.left, control=control, shift=shift}
            end
        end

        for action, setting in pairs({
            ["display-count-deep"]="display_count_deep",
            ["block-all-product-visible"]="block_all_product_visible",
            ["block-all-ingredient-visible"]="block_all_ingredient_visible",
        }) do
            local previous = User.getParameter(setting) == true
            press(action .. target)
            assert((User.getParameter(setting) == true) ~= previous, action)
        end
        press("change-logistic")
        assert(User.getParameter("display_logistic_row"))
        for action, values in pairs({item=defines.constant.logistic_list_for_item, fluid=defines.constant.logistic_list_for_fluid}) do
            local setting = "logistic_row_" .. action
            local index = User.getParameter(setting) == values[1] and 2 or 1
            press("change-logistic-" .. action, index)
            assert(User.getParameter(setting) == values[index], action)
        end
        local locations = Player.getHMLocations()
        local index = model.location and model.location.key == locations[2].key and 1 or 2
        press("change-location", index)
        assert(model.location.key == locations[index].key)

        for _, side in ipairs({"ingredients", "products"}) do
            local suffix = target .. "=" .. side
            controlFor("block-combinator-solids" .. suffix)
            controlFor("block-combinator-fluids" .. suffix)
            press("block-combinator-select" .. suffix)
            assert(User.getParameter("combinator_select_mode") == side)
            press("block-combinator-select" .. suffix)
            assert(User.getParameter("combinator_select_mode") == nil)
        end
        for _, action in ipairs({"model-index-up", "model-index-down"}) do
            assert(not controlFor(action .. target).enabled, "only the owner can move the sheet")
        end
        controlFor("past-block" .. target)
        press("copy-block" .. target)
        assert(Converter.read(User.getParameter("copy_past")).id == root.id)
        press("refresh-model=" .. model.id)
        press("change-time=" .. model.id, 2)
        assert(model.time == (writer and 60 or 1), "base time")
        press("change-time=" .. model.id, 1)
        press("change-computing" .. target, 3)
        assert((root.solver == true) == writer, "matrix mode")
        press("change-computing" .. target, 1)
        assert(not root.solver and not root.by_factory, "element mode")

        local previousEnergy = model.with_energy
        for _, ids in ipairs({{model.id, child.id}, {"other sheet", root.id}, {model.id}}) do
            panel:onEvent{action="model-with-energy", item1=ids[1], item2=ids[2]}
            panel:onEvent{action="block-reset-input", item1=ids[1], item2=ids[2]}
            assert(model.with_energy == previousEnergy and root.products["iron-gear-wheel"].input == 12, "stale toolbar target")
        end

        press("block-reset-input" .. target)
        local input = root.products["iron-gear-wheel"].input
        assert((writer and input == nil) or (not writer and input == 12), "clear inputs")
        press("reset-production" .. target)
        assert(row.production == (writer and 1 or 0.5), "reset production")
        for action, field in pairs({["block-limit"]="by_limit", ["block-consumer"]="consumer", ["block-by-product"]="by_product"}) do
            local previous = root[field] == true
            press(action .. target)
            assert(((root[field] == true) ~= previous) == writer, action)
        end
        local energy = model.with_energy == true
        press("model-with-energy" .. target)
        assert(((model.with_energy == true) ~= energy) == writer, "electricity")

        for _, modifier in ipairs({"control", "shift"}) do
            local field = modifier == "control" and "consumer" or "by_product"
            local previous = child[field] == true
            press(icon, nil, modifier == "control", modifier == "shift")
            assert(((child[field] == true) ~= previous) == writer, modifier)
            assert(select(2, panel:getParameterObjects()) == root)
        end
        press(icon)
        assert(select(2, panel:getParameterObjects()) == child, "readers and writers can open a sub-block")
    end
    player.admin = admin
end
