local RowFlows = require "math.balance.RowFlows"
local Electricity = require "model.energy.Electricity"

-------------------------------------------------------------------------------
---@class MatrixHeader
---@field child_id? string
---@field product_linked? ProductData
---@field index uint
---@field key string
---@field type string
---@field name string
---@field quality string
---@field sysname string
---@field tooltip string
---@field is_ingredient boolean
---@field product SolverMaterialFlow
MatrixHeader = newclass(function(base, type, name, quality, tooltip)
  base.name = name
  base.type = type
  base.quality = quality
  base.tooltip = tooltip
end)

-------------------------------------------------------------------------------
---@return string
function MatrixHeader:get_column_key()
  if self.sysname ~= nil then
    return self.sysname
  end
  return string.format("%s#%s#%s", self.type, self.name, self.quality)
end

-------------------------------------------------------------------------------
---@param other MatrixHeader
---@return boolean
function MatrixHeader:equals(other)
  if other == nil then return false end
  return self.name == other.name and self.type == other.type and self.quality == other.quality
end

-------------------------------------------------------------------------------
---@class MatrixRow
---@field type string
---@field name string
---@field quality string
---@field tooltip string
---@field header MatrixHeader
---@field columns {[integer] : MatrixHeader}
---@field values {[integer] : number}
---@field columnIndex {[string] : integer}
MatrixRow = newclass(function(base, type, name, quality, tooltip)
  base.name = name
  base.type = type
  base.quality = quality
  base.tooltip = tooltip
  base.header = MatrixHeader(type, name, quality, tooltip)
  base.columns = {}
  base.values = {}
  base.columnIndex = {}
end)

-------------------------------------------------------------------------------
---@param header MatrixHeader
---@param value number
function MatrixRow:add_value(header, value)
  local key = header:get_column_key()
  if self.columnIndex[key] then
    local icol = self.columnIndex[key]
    self.values[icol] = value or 0
  else
    local icol = #self.columns + 1
    self.columnIndex[key] = icol
    self.values[icol] = value or 0
    self.columns[icol] = header
  end
end

-------------------------------------------------------------------------------
---@param header MatrixHeader
function MatrixRow:get_value(header)
  local key = header:get_column_key()
  local icol = self.columnIndex[key]
  return self.values[icol] or 0
end

-------------------------------------------------------------------------------
---@class MatrixRowParameters
---@field temperature_transfer? TemperatureTransfer
---@field base string
---@field contraints? table<string, ContraintData>
---@field factory_count number
---@field factory_speed number
---@field recipe_count number
---@field recipe_production number
---@field recipe_energy number
---@field by_product? integer
---@field unlinked? integer
---@field consumer? integer
---@field pivot? integer
---@field voider integer?
---@field vent_material string?
---@field coefficient number
MatrixRowParameters = newclass(function(base, constraints)
  if constraints and next(constraints) then base.contraints = constraints end
  base.factory_count = 0
  base.factory_speed = 1
  base.recipe_count = 0
  base.recipe_production = 1
  base.recipe_energy = 1
  base.coefficient = 0
end)

---@param row MatrixRow
---@param child RecipeData|BlockData
---@param is_block boolean
---@param products table
---@param ingredients table<string, {type: string, amount: number}>
function MatrixRowParameters:setVoider(row, child, is_block, products, ingredients)
  if not is_block and child.type ~= defines.mod.recipes.energy.name and (child.energy_total or 0) > 0 then
    self.vent_material = Electricity.ventMaterial(products, ingredients)
  end
  if self.vent_material ~= nil or (row.values ~= nil and #row.values == 1 and row.values[1] < 0) then
    self.voider = 1
  end
end

-------------------------------------------------------------------------------
---@class Matrix : BalanceTableau
---@field column_sum table<string,number>
---@field columns {[integer] : MatrixHeader}
---@field headers {[integer] : MatrixHeader}
---@field rows {[integer] : {[integer] : number}}
---@field columnIndex {[string] : integer}
---@field parameters {[integer] : MatrixRowParameters}
---@field objectives table<string,ObjectiveData>
---@field temperature_routes? TemperatureRoute[] Links from produced temperatures without a matching real input key
---@field linked_exports? table<string,table<string,boolean>> Solved export keys by child block ID
---@field external_supplies? table<string,boolean>
---@field objective_values {[integer] : number}
---@field states? number[]

Matrix = newclass(function(base)
  base.columns = {}
  base.headers = {}
  base.parameters = {}
  base.rows = {}
  base.columnIndex = {}
end)

-------------------------------------------------------------------------------
---@param header MatrixHeader
---@return integer
function Matrix:get_column_index(header)
  local key = header:get_column_key()
  if self.columnIndex[key] then
    return self.columnIndex[key]
  end
  return -1
end

-------------------------------------------------------------------------------
---@param header MatrixHeader
function Matrix:add_column(header)
  local key = header:get_column_key()
  if self.columnIndex[key] == nil then
    local icol = #self.columns + 1
    self.columns[icol] = header
    self.columnIndex[key] = icol
  end
end

-------------------------------------------------------------------------------
---@param row MatrixRow
---@param parameters MatrixRowParameters
function Matrix:add_row(row, parameters)
  local irow = #self.headers + 1
  self.headers[irow] = row.header
  self.parameters[irow] = parameters
  -- add new columns
  for _, header in pairs(row.columns) do
    self:add_column(header)
  end
  for icol, column in pairs(self.columns) do
    local cell_value = row:get_value(column) or 0
    if self.rows[irow] == nil then self.rows[irow]={} end
    self.rows[irow][icol] = cell_value
  end
end

---@class MatrixMaterial : SolverMaterial
---@field amount? number
---@field constant? boolean

---@param child RecipeData|BlockData
---@param materials table<string|integer, MatrixMaterial>
---@param ingredient boolean
---@return table<string, SolverMaterialFlow>
local function collectFlows(child, materials, ingredient)
  local flows = {}
  for _, material in pairs(materials) do
    local product = Product(material)
    local amount
    if Model.isBlock(child) then
      amount = material.amount or 0
    elseif ingredient and child.type == defines.mod.recipes.technology.name then
      amount = product:getDrainedAmount(child)
    elseif ingredient and not material.constant then
      amount = product:getAmount()
    else
      amount = product:getAmount(child)
    end
    RowFlows.add(flows, product:getTableKey(), material, amount)
  end
  return flows
end

---@param row MatrixRow
---@param parameters MatrixRowParameters
---@param child RecipeData|BlockData
---@param products table<string|integer, MatrixMaterial>
---@param ingredients table<string|integer, MatrixMaterial>
---@param indices table<string, integer>
---@param byProduct boolean?
---@param factor number
function Matrix:add_material_row(row, parameters, child, products, ingredients, indices, byProduct, factor)
  local outputs = collectFlows(child, products, false)
  local inputs = collectFlows(child, ingredients, true)
  local recipes = defines.mod.recipes
  local separate = row.type == recipes.resource.name or row.type == recipes.energy.name

  ---@param flows table<string, SolverMaterialFlow>
  ---@param ingredient boolean
  ---@param previous? table<string, SolverMaterialFlow>
  local function addSide(flows, ingredient, previous)
    for key, flow in pairs(flows) do
      local index = indices[key] or 1
      local other = previous and previous[key]
      if other and (separate or (flow.amount > 0 and flow.amount == other.amount)) then
        index = index + 1
      end
      indices[key] = index
      local header = MatrixHeader()
      header.sysname = key .. index
      header.tooltip = header.sysname .. (ingredient and "\nIngredient" or "\nProduit")
      header.index = index
      header.key = key
      header.is_ingredient = ingredient
      header.product = flow
      local value = flow.amount * factor
      if ingredient then value = -value end
      row:add_value(header, row:get_value(header) + value)
      self.column_sum[key] = (self.column_sum[key] or 0) + value
    end
  end

  if byProduct == false then
    addSide(inputs, true)
    addSide(outputs, false, inputs)
  else
    addSide(outputs, false)
    addSide(inputs, true, outputs)
    parameters:setVoider(row, child, Model.isBlock(child), outputs, inputs)
  end
  if #row.columns > 0 then self:add_row(row, parameters) end
end
