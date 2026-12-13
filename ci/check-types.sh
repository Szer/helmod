#!/usr/bin/env bash
set -euo pipefail
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
check() {
  "${LUA_LANGUAGE_SERVER:-lua-language-server}" --check="$1" --checklevel=Warning --logpath="$tmp/log" --configpath="$(pwd)/.luarc.json"
}
check src/model/launch
check src/model/energy
check src/model/recipe
check src/math/balance
mkdir -p "$tmp/linked/math/balance"
cp src/math/balance/MaterialBalance.lua "$tmp/linked/math/balance/"
cp src/math/linked/*.lua "$tmp/linked/"
ln -s "$PWD/doc" "$tmp/doc"
"${LUA_LANGUAGE_SERVER:-lua-language-server}" --check="$tmp/linked" --checklevel=Warning \
  --logpath="$tmp/log" --configpath="$PWD/ci/linked-profile.luarc.json"

mkdir -p "$tmp/controls/gui" "$tmp/controls/math/balance"
cp -R src/gui/controls "$tmp/controls/gui/"
cp src/math/balance/{ConstraintKind,ConstraintSide}.lua "$tmp/controls/math/balance/"
check "$tmp/controls"

# Check live callers before adding the intentionally invalid examples.
panel="$tmp/panel"
mkdir -p "$panel"/{gui/controls,data,selector,model/{recipe,energy,launch},math/{balance,linked,incremental}}
cp src/model/recipe/{FixedRecipe,RecipeTypes}.lua "$panel/model/recipe/"
cp src/model/{EntityType,Orbit,SiloRecipes}.lua "$panel/model/"
cp src/model/launch/PartRecipe.lua "$panel/model/launch/"
cp src/model/energy/{BoilerInlet,Generator}.lua "$panel/model/energy/"
cp src/data/{SheetPlanner,SheetDependencies,Model,ModelBuilder,ModelCompute,FluidFlow,BoilerRouting,FusionSupply,GeneratorTargets,RemoteAPI}.lua "$panel/data/"
cat > "$panel/globals.lua" <<'EOF'
Model = require "data.Model"
ModelBuilder = require "data.ModelBuilder"
ModelCompute = require "data.ModelCompute"
EOF
cp src/math/linked/*.lua "$panel/math/linked/"
cp src/math/{TemperatureLinks,SimplexBalance,RowConstraints,Matrix,SolverMatrix,SolverLinkedMatrix,SolverMatrixAlgebra,SolverLinkedMatrixAlgebra,SolverMatrixSimplex,SolverLinkedMatrixSimplex}.lua "$panel/math/"
cp src/math/balance/*.lua "$panel/math/balance/"
cp src/math/incremental/Unit.lua "$panel/math/incremental/"
cp src/edition/{RecipeEdition,BlockEdition}.lua "$panel/"
cp src/selector/{RecipeSearchIndex,RecipeSelector}.lua "$panel/selector/"
cp src/model/RecipePrototype.lua "$panel/model/"
cp src/model/{ProductionBlockMode,MatrixSupplies,EntityPrototype,Player}.lua "$panel/model/"
cp src/gui/controls/*.lua "$panel/gui/controls/"
cp src/gui/ProductionScroll.lua "$panel/gui/"
cp doc/runtime-api-model.lua src/dialog/ProductionPanel.lua "$panel/"
check_panel() {
  "${LUA_LANGUAGE_SERVER:-lua-language-server}" --check="$panel" --checklevel=Error \
    --logpath="$tmp/log" --configpath="$PWD/ci/production-panel.luarc.json" "$@"
}
check_panel

fixtures=(test/types/*.lua)
mkdir "$panel/types"
cp "${fixtures[@]}" "$panel/types/"
status=0
check_panel --check_format=json --check_out_path="$tmp/diagnostics.json" || status=$?
[[ $status == 1 ]] || { echo "Expected invalid fixtures to fail type checking (status $status)." >&2; exit 1; }
jq -r 'to_entries[] | (.key | split("/") | last) as $file | .value[]
  | [$file, (.range.start.line + 1), .code] | @tsv' "$tmp/diagnostics.json" | sort > "$tmp/actual"
awk '/-- expect / {file=FILENAME; sub(/^.*\//, "", file); print file "\t" FNR "\t" $NF}' "${fixtures[@]}" | sort > "$tmp/expected"
diff -u "$tmp/expected" "$tmp/actual"
echo "Verified $(wc -l < "$tmp/expected") expected LuaLS diagnostics."
