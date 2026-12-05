-- Exercise the fixed paths with the planner data and player from the original repro save.
local recycling = require "test_recycling_balance"
local ConstraintView = require "gui.controls.ConstraintView"
local sheetJobs = require "test_sheet_jobs"
local checkConsumerControls = require "test_consumer_controls"
local checkRecipeFields = require "test_recipe_fields"
local checkToolbarPermissions = require "test_toolbar_permissions"
local Blueprint = require "core.Blueprint"
local BlockHeader = require "gui.controls.BlockHeader"
local BlockToolbar = require "gui.controls.BlockToolbar"
local function find(element, name, kind)
    if element.name:find(name, 1, true) and (kind == nil or element.type == kind) then return element end
    for _, child in pairs(element.children) do
        local found = find(child, name, kind)
        if found ~= nil then return found end
    end
end

local function click(player, name, exact)
    local element = assert(find(player.gui.screen, name), name)
    if exact then assert(element.name == name, "expected exact button name " .. name) end
    EventController.onGuiClickButton{player_index=player.index, element=element, button=defines.mouse_button_type.left}
    game.tick_paused = false
end

local function checkIngredientSearch(player)
    local function finishSearch()
        for _ = 1, 100 do
            if User.getParameter("next_event") == nil then return end
            Controller:onTick{tick=game.tick}
        end
        error("recipe search did not finish")
    end
    User.setParameter("recipe_group_selected", "helmod")
    click(player, "HMRecipeSelector=OPEN")
    local window = player.gui.screen.HMRecipeSelector
    local water = "HMRecipeSelector=element-select=fluid=water"
    finishSearch()
    assert(find(window, water), "unfiltered product list includes water extraction")
    local switch = assert(find(window, "recipe-filter-switch", "switch"))
    switch.switch_state = "right"
    EventController.onGuiClick{player_index=player.index, element=switch}
    finishSearch()
    assert(find(window, water), "unfiltered ingredient list includes water extraction")

    local field = assert(find(window, "recipe-filter=", "textfield"))
    local function search(text)
        field.text = text
        local submit = find(window, "recipe-filter=filter-button") or field
        EventController.onGuiClick{player_index=player.index, element=submit}
        finishSearch()
    end
    search("water")
    assert(not find(window, water), "water extraction does not consume water")
    assert(find(window, "element-select=boiler=water->steam#165"), "water matches a boiler ingredient")
    search("")
    assert(find(window, water), "clearing the ingredient search restores water extraction")
end

---@param model ModelData
---@param block BlockData
---@return ProductionPanel
local function openBlock(model, block)
    local panel = Controller:getView("HMProductionPanel")
    panel:close()
    User.setParameterObjects("HMProductionPanel", model.id, block.id)
    Controller:send("on_gui_open", {name="OPEN", item1=model.id, item2=block.id}, "HMProductionPanel")
    return panel
end

---@param player LuaPlayer
local function checkExcludedOutput(player)
    local model = Model.newModel()
    local root = model.block_root
    ModelBuilder.addRecipeIntoProductionBlock(model, root, "inserter-recycling", "recipe")
    local child = Model.newBlock(model, {name="inserter", type="recipe"})
    child.parent_id, child.index, child.by_product = root.id, 1, false
    root.children[child.id], model.blocks[child.id] = child, child
    ModelBuilder.addRecipeIntoProductionBlock(model, child, "inserter", "recipe")
    ModelCompute.update(model)
    local button = "production-recipe-product-add=" .. model.id .. "=" .. root.id .. "=" .. child.id .. "=inserter"
    local function shiftClick()
        local el = assert(find(player.gui.screen, button), "missing inserter output control")
        EventController.onGuiClickButton{player_index=player.index, element=el, button=defines.mouse_button_type.left, shift=true, control=false}
    end
    for _, threshold in ipairs({User.getPreferenceSetting("display_hidden_products"), 0}) do
        User.setPreference("display_hidden_products", nil, threshold)
        User.setParameter(BlockHeader.setting.products, false)
        openBlock(model, root)
        assert(child.products.inserter.amount == 1)
        shiftClick()
        assert(child.contraints.inserter.type == "exclude" and child.products.inserter.amount == 0)
        assert(not find(player.gui.screen, button), "hide the zero output in compact view")
        click(player, BlockHeader.action.products)
        shiftClick()
        assert(child.contraints.inserter == nil and child.products.inserter.amount == 1)
    end
end

local function checkZeroFlows(player)
    local model, row = recycling.buildNestedFoundries()
    local root = model.block_root
    root.products["tungsten-carbide#legendary"].input = 1
    ModelCompute.updateNow(model)
    User.setParameter(BlockHeader.setting.products, false)
    User.setParameter(BlockHeader.setting.ingredients, false)
    openBlock(model, root)

    local function carbide(side, quality)
        local key = "tungsten-carbide#" .. quality
        local prefix = side .. "=" .. model.id .. "=" .. root.id .. "=" .. row.id .. "=tungsten-carbide="
        if side == ConstraintView.action.ingredient then prefix = prefix .. "tungsten-carbide=" end
        return find(player.gui.screen, prefix .. key)
    end
    local product, ingredient = ConstraintView.action.product, ConstraintView.action.ingredient
    local function toggle(element, shift)
        EventController.onGuiClickButton{player_index=player.index, element=assert(element), button=defines.mouse_button_type.left,
            control=not shift, shift=shift}
        assert(not Player.getLastError())
    end
    local function marked(element, kind)
        local icons = element.mask_contrain
        return icons and icons[GuiElement.getSprite(defines.sprite_info[kind])] ~= nil
    end
    for _, quality in ipairs({"uncommon", "rare", "epic"}) do
        assert(not carbide(product, quality) and not carbide(ingredient, quality), "hide balanced "..quality.." flows")
    end
    assert(carbide(product, "legendary"), "keep the requested output")
    click(player, BlockHeader.action.products)
    for _, quality in ipairs({"uncommon", "rare", "epic"}) do
        assert(carbide(product, quality) and not carbide(ingredient, quality), "expand only outputs")
    end
    click(player, BlockHeader.action.ingredients)
    for _, shift in ipairs({false, true}) do
        local kind = shift and ConstraintView.kind.exclude or ConstraintView.kind.master
        toggle(carbide(product, "uncommon"), shift)
        assert(marked(carbide(product, "uncommon"), kind) and not marked(carbide(ingredient, "uncommon"), kind))
        assert(not (row.matrix_supplies or {})["tungsten-carbide#uncommon"])
        assert(not (root.matrix_supplies or {})["tungsten-carbide#uncommon"])
        click(player, BlockHeader.action.products)
        assert(not carbide(product, "uncommon") and carbide(ingredient, "epic"), "independent input filter")
        click(player, BlockHeader.action.products)
        toggle(carbide(product, "uncommon"), shift)
        assert(not row.contraints["tungsten-carbide#uncommon"], "clear on the original output")
        toggle(carbide(ingredient, "uncommon"), shift)
        assert(marked(carbide(ingredient, "uncommon"), kind) and not marked(carbide(product, "uncommon"), kind))
        toggle(carbide(ingredient, "uncommon"), shift)
        assert(not row.contraints["tungsten-carbide#uncommon"], "clear on the original input")
    end
end

---@param player LuaPlayer
local function checkHeaderRemoval(player)
    local model = Model.newModel()
    local root = model.block_root
    local parent = Model.newBlock(model, {name="iron-gear-wheel", type="recipe"})
    parent.parent_id, parent.index = root.id, 0
    root.children[parent.id], model.blocks[parent.id] = parent, parent
    local child = Model.newBlock(model, {name="iron-gear-wheel", type="recipe"})
    child.parent_id, child.index = parent.id, 0
    parent.children[child.id], model.blocks[child.id] = child, child
    ModelBuilder.addRecipeIntoProductionBlock(model, child, "iron-gear-wheel", "recipe")
    ModelCompute.update(model)
    local panel = openBlock(model, child)
    local target = "=" .. model.id .. "=" .. child.id
    local _, _, rows = panel:getDataPanel()
    local navigator = panel:getNavigatorPanel()
    click(player, "HMProductionPanel=block-remove" .. target, true)
    assert(rows.valid and navigator.valid, "requesting removal must keep the current block viewport")
    click(player, "HMProductionPanel=block-remove-canceled" .. target, true)
    assert(parent.children[child.id] == child, "cancel must keep the selected block")
    assert(not find(player.gui.screen, "block-remove-confirmed" .. target), "cancel must close confirmation")
    click(player, "HMProductionPanel=block-remove" .. target, true)
    child.parent_id = nil
    click(player, "HMProductionPanel=block-remove-confirmed" .. target, true)
    assert(parent.children[child.id] == nil and storage.models[model.id] == model)
    local current, selected = panel:getParameterObjects()
    assert(current == model and selected == parent and not rows.valid, "nested deletion must open a fresh parent viewport")
    openBlock(model, root)
    target = "=" .. model.id .. "=" .. root.id
    click(player, "HMProductionPanel=block-remove" .. target, true)
    assert(storage.models[model.id] == model, "request must keep the model")
    click(player, "HMProductionPanel=block-remove-confirmed" .. target, true)
    assert(storage.models[model.id] == nil, "root confirmation must delete the model")
    current = panel:getParameterObjects()
    assert(current ~= nil and current.id ~= model.id, "root deletion must leave the deleted sheet")
end

---@param player LuaPlayer
local function checkTreeControls(player)
    local model = Model.newModel()
    local root = model.block_root
    local parent = Model.newBlock(model, {name="iron-gear-wheel", type="recipe"})
    parent.parent_id, parent.index = root.id, 0
    root.children[parent.id], model.blocks[parent.id] = parent, parent
    for i = 1, 16 do
        ModelBuilder.addRecipeIntoProductionBlock(model, parent, "iron-gear-wheel", "recipe")
    end
    local child = Model.newBlock(model, {name="copper-cable", type="recipe"})
    child.parent_id, child.index = parent.id, 16
    parent.children[child.id], model.blocks[child.id] = child, child
    ModelBuilder.addRecipeIntoProductionBlock(model, child, "copper-cable", "recipe")
    local _, recipe = ModelBuilder.addRecipeIntoProductionBlock(model, parent, "copper-cable", "recipe")
    ModelCompute.update(model)
    local panel = openBlock(model, parent)
    local _, _, pane = panel:getDataPanel()
    local function press(action, target)
        local name = "HMProductionPanel=" .. action .. "=" .. model.id .. "=" .. target
        pane.scroll_to_element(assert(find(pane, name)))
        click(player, name, true)
        assert(pane.valid, action .. " replaced the scrolled viewport")
    end
    local iconName = "HMProductionPanel=row-block-mode=" .. model.id .. "=" .. child.id
    local function useIcon(control, shift)
        local icon = assert(find(pane, iconName), "expected a sub-block icon with mode shortcuts")
        pane.scroll_to_element(icon)
        EventController.onGuiClickButton{player_index=player.index, element=icon,
            button=defines.mouse_button_type.left, control=control, shift=shift}
    end
    local consumer, ingredients = child.consumer == true, child.by_product == false
    local function verifyModes()
        assert((child.consumer == true) == consumer and (child.by_product == false) == ingredients)
        local tooltip = helpers.table_to_json(assert(find(pane, iconName)).tooltip)
        assert(tooltip:find("tooltip.edit-sub-block", 1, true))
        assert(tooltip:find(consumer and "helmod_label.block-consumer" or "helmod_label.block-no-consumer", 1, true))
        assert(tooltip:find(ingredients and "helmod_label.input-ingredient" or "helmod_label.input-product", 1, true))
        assert(pane.valid and select(2, panel:getParameterObjects()) == parent)
    end
    for _ = 1, 2 do
        useIcon(true, false)
        consumer = not consumer
        verifyModes()
        useIcon(false, true)
        ingredients = not ingredients
        verifyModes()
    end
    useIcon(false, false)
    assert(select(2, panel:getParameterObjects()) == child, "plain click opens the sub-block")
    local target = "=" .. model.id .. "=" .. child.id
    click(player, "HMProductionPanel=block-consumer" .. target, true)
    assert((child.consumer == true) ~= consumer and (child.by_product == false) == ingredients)
    click(player, "HMProductionPanel=block-by-product" .. target, true)
    assert((child.consumer == true) ~= consumer and (child.by_product == false) ~= ingredients)
    click(player, "HMProductionPanel=block-consumer" .. target, true)
    click(player, "HMProductionPanel=block-by-product" .. target, true)
    panel = openBlock(model, parent)
    _, _, pane = panel:getDataPanel()
    local before = child.unlinked == true
    press("block-unlink", child.id)
    assert(child.unlinked ~= before)
    press("block-unlink", child.id)
    assert(child.unlinked == before)
    local originalDirection = parent.by_product
    for _, byProduct in ipairs({true, false}) do
        parent.by_product = byProduct
        ModelCompute.update(model)
        panel = openBlock(model, parent)
        _, _, pane = panel:getDataPanel()
        local buttons = assert(find(pane, "block-child-remove=" .. model.id .. "=" .. parent.id .. "=" .. recipe.id)).parent.children
        local target = "=" .. model.id .. "=" .. parent.id .. "=" .. recipe.id
        local actions = {"tree-recipe-down", byProduct and "block-child-up" or "block-child-down",
            "block-child-remove", "tree-recipe-up", byProduct and "block-child-down" or "block-child-up", "recipe-copy"}
        for index, action in ipairs(actions) do
            assert(buttons[index].name == "HMProductionPanel=" .. action .. target, "unexpected recipe button at " .. index)
        end
    end
    parent.by_product = originalDirection
    ModelCompute.update(model)
    panel = openBlock(model, parent)
    _, _, pane = panel:getDataPanel()
    local originalIndex = recipe.index
    local target = parent.id .. "=" .. recipe.id
    press("block-child-up", target)
    assert(recipe.index == originalIndex - 1)
    press("block-child-down", target)
    assert(recipe.index == originalIndex)
    local count = table_size(parent.children)
    press("recipe-copy", target)
    assert(table_size(parent.children) == count + 1 and parent.children[recipe.id] == recipe)
    for _, row in ipairs({child, recipe}) do
        local prefix = row == child and "tree-block-" or "tree-recipe-"
        local target = parent.id .. "=" .. row.id
        local left = assert(find(pane, prefix .. "down=" .. model.id .. "=" .. target))
        local right = assert(find(pane, prefix .. "up=" .. model.id .. "=" .. target))
        assert(left.tooltip[1] == "tooltip.down-element-in-tree" and right.tooltip[1] == "tooltip.up-element-in-tree")
        press(prefix .. "up", target)
        local wrapper = parent.children[row.parent_id]
        assert(wrapper and wrapper.children[row.id] == row)
        ModelBuilder.addRecipeIntoProductionBlock(model, wrapper, "iron-gear-wheel", "recipe")
        ModelCompute.update(model)
        panel = openBlock(model, wrapper)
        _, _, pane = panel:getDataPanel()
        press(prefix .. "down", wrapper.id .. "=" .. row.id)
        assert(parent.children[row.id] == row)
        panel = openBlock(model, parent)
        _, _, pane = panel:getDataPanel()
    end
end

---@param player LuaPlayer
local function checkToolbarScroll(player)
    local model = Model.newModel()
    local block = model.block_root
    local last
    for _ = 1, 24 do
        local _, recipe = ModelBuilder.addRecipeIntoProductionBlock(model, block, "iron-gear-wheel", "recipe")
        last = recipe
    end
    last.production = 0.5
    User.setParameter("logistic_row_item", defines.constant.logistic_list_for_item[1])
    User.setParameter("logistic_row_fluid", defines.constant.logistic_list_for_fluid[1])
    User.setParameter("display_logistic_row", false)
    User.setParameter("display_count_deep", false)
    ModelCompute.update(model)
    local panel = openBlock(model, block)
    local target = "=" .. model.id .. "=" .. block.id
    local exercised = {}
    local function press(action, index)
        local _, _, pane = panel:getDataPanel()
        pane.scroll_to_element(assert(find(pane, "block-child-remove" .. target .. "=" .. last.id)))
        local kind = index and "drop-down" or "sprite-button"
        local name = "HMProductionPanel=" .. action
        local el = assert(find(player.gui.screen, name, kind), name)
        assert(el.name == name)
        if index then
            el.selected_index = index
            EventController.onGuiClick{player_index=player.index, element=el}
        else
            EventController.onGuiClickButton{player_index=player.index, element=el, button=defines.mouse_button_type.left}
        end
        assert(pane.valid, action .. " replaced the scrolled viewport")
        exercised[action:match("^[^=]+")] = true
    end
    for _, enabled in ipairs({true, false}) do
        press(BlockToolbar.action.electricity .. target)
        assert(model.with_energy == enabled)
        press("display-count-deep" .. target)
        assert(User.getParameter("display_count_deep") == enabled)
        press("change-logistic")
        assert(User.getParameter("display_logistic_row") == enabled)
        if enabled then
            press("change-logistic-item", 2)
            assert(User.getParameter("logistic_row_item") == defines.constant.logistic_list_for_item[2])
            press("change-logistic-fluid", 2)
            assert(User.getParameter("logistic_row_fluid") == defines.constant.logistic_list_for_fluid[2])
            press("change-location", 2)
            assert(model.location.key == Player.getHMLocations()[2].key)
        end
        local limit, consumer = block.by_limit == true, block.consumer == true
        press("block-limit" .. target)
        assert((block.by_limit == true) ~= limit)
        press("block-consumer" .. target)
        assert((block.consumer == true) ~= consumer)
    end
    press("reset-production" .. target)
    assert(last.production == 1)
    for _, action in pairs(BlockToolbar.action) do
        assert(exercised[action], "missing toolbar regression for " .. action)
    end
end

---@param player LuaPlayer
local function checkRefreshScroll(player)
    local model = Model.newModel()
    local root = model.block_root
    local last
    for _ = 1, 24 do
        local _, recipe = ModelBuilder.addRecipeIntoProductionBlock(model, root, "iron-gear-wheel", "recipe")
        last = recipe
    end
    ModelCompute.update(model)
    local panel = openBlock(model, root)
    local _, _, rows = panel:getDataPanel()
    local target = "block-child-remove=" .. model.id .. "=" .. root.id .. "=" .. last.id
    rows.scroll_to_element(assert(find(rows, target)))
    local inputs = assert(find(rows, "ingredients=" .. last.id, "scroll-pane"))
    local _, _, header = panel:getLeftInfoPanel2()
    local nav = panel:getNavigatorPanel()
    local sheets = assert(find(player.gui.screen, "scroll_table", "scroll-pane"))
    local function assertView()
        assert(rows.valid and header.valid and nav.valid and sheets.valid and inputs.valid, "same block lost a scroll pane")
        assert(find(rows, target), "refreshed table must still contain the recipe")
    end
    click(player, "HMProductionPanel=refresh-model=" .. model.id, true)
    assertView()
    for _, refresh in ipairs({"on_gui_update", "on_gui_refresh", "on_gui_recipe_update"}) do
        Controller:send(refresh, {}, panel.classname)
        assertView()
    end
    User.setSetting("recipe_edition_scroll_groups", false)
    click(player, "HMRecipeEdition=OPEN=" .. model.id .. "=" .. root.id .. "=" .. last.id)
    local dialog = assert(player.gui.screen.HMRecipeEdition)
    local tab = assert(find(dialog, "change-tab", "tabbed-pane"))
    tab.selected_tab_index = 2
    EventController.onGuiClick{player_index=player.index, element=tab}
    assert(User.getParameter("scroll_element") == nil, "changing editor tabs must not queue a row jump")
    local field = assert(find(dialog, "recipe-update-production", "textfield"))
    field.text = "50"
    EventController.onGuiClick{player_index=player.index, element=field}
    assert(last.production == 0.5)
    assertView()
    local rowIndex = last.index
    click(player, "block-child-up=" .. model.id .. "=" .. root.id .. "=" .. last.id)
    assert(last.index == rowIndex - 1 and User.getParameter("scroll_element") == nil)
    local list = rows["list-data"]
    local action = list["action=" .. last.id]
    local columns = list.column_count
    assert(math.floor((inputs.get_index_in_parent() - 1) / columns) == math.floor((action.get_index_in_parent() - 1) / columns),
        "retained ingredients must move with their recipe")
    assertView()
    EventController.onRuntimeModSettingChanged{player_index=player.index}
    assertView()
    local before = rows["list-data"].column_count
    local pollution = User.getPreferenceSetting("display_pollution")
    User.setPreference("display_pollution", nil, not pollution)
    Controller:send("on_gui_refresh", {}, panel.classname)
    assert(rows.valid and header.valid and rows["list-data"].column_count ~= before)
    assert(not inputs.valid, "changing column count rebuilds the inner table")
    User.setPreference("display_pollution", nil, pollution)
    local model2 = Model.newModel()
    panel:updateIndexPanel(model)
    assert(model2.block_root.id == root.id, "fixture needs colliding block IDs across sheets")
    click(player, "HMProductionPanel=change-model=" .. model2.id)
    assert(not rows.valid and select(1, panel:getParameterObjects()) == model2, "switching sheets needs a fresh viewport")
end

---@param player LuaPlayer
local function checkQuantityScroll(player)
    local model = Model.newModel()
    local block = model.block_root
    local last
    for _ = 1, 24 do
        local _, recipe = ModelBuilder.addRecipeIntoProductionBlock(model, block, "iron-gear-wheel", "recipe")
        last = recipe
    end
    for _, byProduct in ipairs({true, false}) do
        block.by_product = byProduct
        ModelCompute.update(model)
        local panel = openBlock(model, block)
        local _, _, rows = panel:getDataPanel()
        rows.scroll_to_element(assert(find(rows, "block-child-remove=" .. model.id .. "=" .. block.id .. "=" .. last.id)))
        local name = byProduct and "iron-gear-wheel" or "iron-plate"
        local _, _, header = panel:getLeftInfoPanel2()
        local product = assert(find(header, "HMProductionPanel=product-edition"))
        EventController.onGuiClickButton{player_index=player.index, element=product, button=defines.mouse_button_type.left}
        assert(rows.valid, "opening Edit Product must keep the viewport")
        local dialog = assert(player.gui.screen.HMProductEdition)
        local field = assert(find(dialog, "product-update", "textfield"))
        field.text = "2*6"
        if byProduct then
            click(player, field.name .. "=validation", true)
        else
            EventController.onGuiClick{player_index=player.index, element=field}
        end
        assert(not dialog.valid, "confirm must close the editor")
        local element = (byProduct and block.products or block.ingredients)[name]
        assert(element.input == 12 and element.amount == 12, "quantity must recalculate")
        assert(rows.valid, "confirming Edit Product replaced the scrolled production table")
    end
end

---@param player LuaPlayer
local function checkHeaderScroll(player)
    local model = Model.newModel()
    local block = model.block_root
    local last
    for i = 1, 24 do
        local _, row = ModelBuilder.addRecipeIntoProductionBlock(model, block, "iron-gear-wheel", "recipe")
        last = row
    end
    for _, byProduct in ipairs({true, false}) do
        block.by_product = byProduct
        ModelCompute.update(model)
        local elements = byProduct and block.products or block.ingredients
        local key = byProduct and "iron-gear-wheel" or "iron-plate"
        elements[key].input = 12
        ModelCompute.update(model)
        local panel = openBlock(model, block)
        local function press(action)
            local _, _, pane = panel:getDataPanel()
            local _, _, left = panel:getLeftInfoPanel2()
            local _, _, right = panel:getRightInfoPanel2()
            local row = assert(find(pane, "block-child-remove=" .. model.id .. "=" .. block.id .. "=" .. last.id))
            pane.scroll_to_element(row)
            click(player, "HMProductionPanel=" .. action .. "=" .. model.id .. "=" .. block.id, true)
            assert(pane.valid and left.valid and right.valid, action .. " replaced the scrolled viewport")
        end
        for _, side in ipairs({"ingredient", "product"}) do
            local setting = "block_all_" .. side .. "_visible"
            local original = User.getParameter(setting) == true
            for _ = 1, 2 do
                local before = User.getParameter(setting) == true
                press("block-all-" .. side .. "-visible")
                assert((User.getParameter(setting) == true) ~= before)
            end
            assert((User.getParameter(setting) == true) == original)
        end
        elements = byProduct and block.products or block.ingredients
        assert(elements[key].input == 12)
        press("block-reset-input")
        elements = byProduct and block.products or block.ingredients
        assert(elements[key].input == nil, "clear must remove the entered quantity")
    end
end

---@param player LuaPlayer
local function checkRowRemoval(player)
    local model = Model.newModel()
    local block = model.block_root
    local rows = {}
    for i = 1, 24 do
        local _, row = ModelBuilder.addRecipeIntoProductionBlock(model, block, "firearm-magazine", "recipe")
        rows[i] = row
    end
    local child = Model.newBlock(model, {name="iron-gear-wheel", type="recipe"})
    child.parent_id, child.index = block.id, #rows
    block.children[child.id], model.blocks[child.id] = child, child
    ModelBuilder.addRecipeIntoProductionBlock(model, child, "iron-gear-wheel", "recipe")
    ModelCompute.update(model)
    local panel = openBlock(model, block)
    local _, _, pane = panel:getDataPanel()
    local navigator = panel:getNavigatorPanel()
    for _, i in ipairs({12, 24}) do
        local button = "block-child-remove=" .. model.id .. "=" .. block.id .. "=" .. rows[i].id
        pane.scroll_to_element(assert(find(pane, button)))
        click(player, button)
        assert(block.children[rows[i].id] == nil, "clicked row must be removed")
        assert(pane.valid and navigator.valid, "row removal must preserve both scroll panes")
        assert(not find(pane, button), "removed row must disappear from the table")
    end
    local target = "=" .. model.id .. "=" .. block.id .. "=" .. child.id
    for _, action in ipairs({"remove", "remove-canceled", "remove", "remove-confirmed"}) do
        click(player, "block-child-" .. action .. target)
        assert(pane.valid and navigator.valid, "block removal controls must preserve both scroll panes")
        if action ~= "remove-confirmed" then
            assert(block.children[child.id] == child, "only confirmation may delete the block")
        end
        if action == "remove" then
            assert(find(pane, "block-child-remove-confirmed" .. target), "request must offer confirmation")
        elseif action == "remove-canceled" then
            assert(not find(pane, "block-child-remove-confirmed" .. target), "cancel must close confirmation")
        end
    end
    assert(block.children[child.id] == nil, "confirmed block must be removed")
end

return function(case)
    local done = false
    script.on_nth_tick(1, function()
        if done then return end
        done = true
        local player = game.players[1]
        Player.set(player)
        Controller:getViews()
        Player.getStorageDebug()[player.index] = nil
        assert(storage.models, "original sheets must migrate")
        local _, model = next(storage.models)
        assert(model and model.block_root, "expected a saved sheet")
        if case == "recipe-fields" then
            checkRecipeFields(player, find)
        elseif case == "consumer-controls" then
            checkConsumerControls(player)
        elseif case == "zero-row-flows" then
            checkZeroFlows(player)
        elseif case == "excluded-output" then
            checkExcludedOutput(player)
        elseif case == "electricity-inputs" then
            local sheet = Model.newModel()
            local block, recipe = ModelBuilder.addRecipeIntoProductionBlock(sheet, sheet.block_root, "iron-gear-wheel", "recipe")
            Model.setFactory(recipe, "assembling-machine-1")
            ModelCompute.update(sheet)
            openBlock(sheet, block)
            assert(sheet.with_energy == false and block.ingredients.energy == nil)
            for _, enabled in ipairs({true, false, true}) do
                click(player, BlockToolbar.action.electricity)
                assert(sheet.with_energy == enabled and (block.ingredients.energy ~= nil) == enabled)
            end
            local demand = block.ingredients.energy.amount
            assert(demand > 0)
            assert(User.getPreferenceSetting("show_electricity_inputs") == false)
            openBlock(sheet, block)
            Controller:send("on_gui_open", {name="OPEN"}, "HMPreferenceEdition")
            for _, show in ipairs({false, true, false}) do
                local checkbox = assert(find(player.gui.screen, "preference-setting=show_electricity_inputs", "checkbox"))
                if checkbox.state ~= show then
                    checkbox.state = show
                    EventController.onGuiClick{player_index=player.index, element=checkbox}
                end
                assert(User.getPreferenceSetting("show_electricity_inputs") == show)
                for _, name in ipairs({"input-table", "ingredients=" .. recipe.id}) do
                    local container = assert(find(player.gui.screen, name, "table"))
                    assert((find(container, "=energy") ~= nil) == show, name)
                    assert(find(container, "=iron-plate"), name)
                end
                assert(block.ingredients.energy.amount == demand)
            end
        elseif case == "header-block-removal" then
            checkHeaderRemoval(player)
        elseif case == "toolbar-scroll" then
            checkToolbarScroll(player)
            checkToolbarPermissions(player, openBlock, find)
        elseif case == "sheet-jobs" then
            sheetJobs.check(player)
        elseif case == "refresh-scroll" then
            checkRefreshScroll(player)
        elseif case == "quantity-scroll" then
            checkQuantityScroll(player)
        elseif case == "header-scroll" then
            checkHeaderScroll(player)
        elseif case == "tree-controls" then
            checkTreeControls(player)
        elseif case == "row-removal-scroll" then
            checkRowRemoval(player)
        elseif case == "quantity-confirm" then
            sheetJobs.afterLoad()
            local input = assert(find(player.gui.screen.HMProductEdition, "product-update", "textfield"))
            input.text = "10"
            EventController.onGuiClick{player_index=player.index, element=input}
            local _, block = Model.getParameterObjects{model=model.id, block=storage.fork_test_block}
            assert(block.id == storage.fork_test_block)
            assert(block and block.products["iron-gear-wheel"].input == 10, "quantity after reload")
        else
            User.setParameterObjects("HMProductionPanel", model.id, model.block_root.id)
            Controller:send("on_gui_open", {name="OPEN",item1=model.id,item2=model.block_root.id}, "HMProductionPanel")
            if case == "empty-explorer" then
                local count = table_size(model.block_root.children)
                click(player, "HMRecipeExplorer=OPEN")
                click(player, "HMRecipeExplorer=generate-block")
                assert(table_size(model.block_root.children) == count)
            elseif case == "custom-recipe-quality" or case == "custom-recipe-categories" then
                local name, saved = next(assert(storage.customized_recipes))
                assert(name, "expected the original custom recipe")
                click(player, "HMRecipeCustomization=OPEN")
                click(player, "HMRecipeCustomization=recipe-select")
                local prototype = RecipePrototype(saved)
                assert(next(prototype:getAllowedMachines()), "expected a crafting machine")
                local ingredients = prototype:getQualityIngredients({quality="normal"})
                if case == "custom-recipe-quality" then
                    assert(#ingredients == 1 and ingredients[1].quality == "normal")
                else
                    assert(#ingredients == 0)
                    local editor = player.gui.screen.HMRecipeCustomization
                    local picker = assert(find(editor, "recipe-category", "drop-down"))
                    for index, category in ipairs(picker.items) do
                        if category == "chemistry" then picker.selected_index = index end
                    end
                    EventController.onGuiClick{player_index=player.index, element=picker}
                    local machines = {}
                    for _, button in pairs(assert(find(editor, "crafting-table")).children) do
                        machines[button.elem_value] = true
                    end
                    assert(machines["chemical-plant"] and not machines["assembling-machine-1"], "preview the unsaved category")
                    click(player, "HMRecipeCustomization=recipe-save")
                    assert(Player.getCustomizedRecipe(name).categories[1] == "chemistry")
                end
                assert(#prototype:getQualityProducts({quality="normal"}) > 0)
            elseif case == "empty-ingredient-search" then
                checkIngredientSearch(player)
            elseif case == "blank-selector-rule" then
                local blank = false
                for _, rule in pairs(Model.getRules()) do
                    if rule.name == "selector-filter" and rule.value == nil then blank = true end
                end
                assert(blank, "expected a persisted incomplete rule")
                Player.getRules("selector-filter")
                local rules = Model.getRules()
                local count = table_size(rules)
                click(player, "HMAdminPanel=OPEN")
                local tab = assert(find(player.gui.screen, "HMAdminPanel=change-tab"))
                tab.selected_tab_index = 2
                EventController.onGuiClick{player_index=player.index, element=tab}
                click(player, "HMRuleEdition=OPEN")
                click(player, "HMRuleEdition=save")
                assert(table_size(rules) == count, "incomplete rule must not be saved")
                Controller:getView("HMRuleEdition"):close()
                Controller:getView("HMAdminPanel"):close()
                click(player, "HMRecipeSelector=OPEN")
            elseif case == "truncated-import" then
                local count = table_size(storage.models)
                click(player, "HMDownload=OPEN=" .. model.id .. "=download")
                local box = assert(find(player.gui.screen.HMDownload, "data-text"))
                box.text = "do local"
                click(player, "HMDownload=download-model")
                assert(table_size(storage.models) == count)
                local valid = Converter.read(Converter.write({time=60}))
                assert(valid and valid.time == 60, "valid export must still decode")
            elseif case == "empty-blueprint-book" then
                player.clear_cursor()
                player.cursor_stack.set_stack{name="blueprint-book"}
                local encoded = player.cursor_stack.export_stack()
                local book = helpers.json_to_table(helpers.decode_string(encoded:sub(2)))
                assert(book.blueprint_book and next(Blueprint.get_entities(book)) == nil)
                assert(next(Blueprint.get_tiles(book)) == nil)
            elseif case == "quantity-after-reload" then
                local block = ModelBuilder.addRecipeIntoProductionBlock(model, model.block_root, "iron-gear-wheel", "recipe")
                ModelCompute.update(model)
                sheetJobs.queueForSave(player)
                storage.fork_test_block = block.id
                User.setParameterObjects("HMProductionPanel", model.id, block.id)
                Controller:send("on_gui_update", {item1=model.id,item2=block.id}, "HMProductionPanel")
                click(player, "HMProductionPanel=product-edition")
                assert(player.gui.screen.HMProductEdition)
                game.tick_paused = false
                if game.is_multiplayer() then
                    game.server_save("fork-quantity")
                else
                    game.auto_save("fork-quantity")
                end
            end
        end
        assert(Player.getLastError() == nil, tostring(Player.getLastError()))
        log("FORK REGRESSION PASS " .. case)
    end)
end
