---@param row ProductionRowButton
---@param block ProductionBlockButton
---@param removal ChildRemovalAction
---@param header BlockRemovalAction
local function checkActions(row, block, removal, header)
    row("panel", removal.action, removal.model_id, removal.block_id, removal.child_id)
    block("panel", header.action, header.model_id, header.block_id)

    row("panel", "block-child-remvoe", "model", "parent", "child") -- expect param-type-mismatch
    row("panel", "block-child-remove", "model", "parent") -- expect missing-parameter
    row("panel", "tree-block-up", "model", "parent") -- expect missing-parameter
    row("panel", "tree-recipe-down", "model", "parent") -- expect missing-parameter
    block("panel", "block-remvoe", "model", "block") -- expect param-type-mismatch
    block("panel", "block-remove", "model") -- expect missing-parameter
    block("panel", "block-child-remove", "model", "parent") -- expect param-type-mismatch
    row("panel", "block-remove", "model", "parent", "child") -- expect param-type-mismatch

    if removal.action ~= "block-child-remove-canceled" then
        ---@type ConfirmChildRemoval
        local confirmed = removal -- expect assign-type-mismatch
    end
    if header.action ~= "block-remove-canceled" then
        ---@type ConfirmBlockRemoval
        local confirmed = header -- expect assign-type-mismatch
    end
end
