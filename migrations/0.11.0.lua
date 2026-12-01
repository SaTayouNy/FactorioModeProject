for _, force in pairs(game.forces) do
  if force.technologies.automobilism.researched then
    force.recipes["arcane-hoverboard"].enabled = true
    force.recipes["arcane-hoverboard-cell"].enabled = true
  end
end

-- Any unburned chemical fuel from 0.10.0 is returned beside the board.
for _, surface in pairs(game.surfaces) do
  for _, board in pairs(surface.find_entities_filtered{name="arcane-hoverboard"}) do
    local fuel = board.get_fuel_inventory()
    for index=1,#fuel do
      local stack = fuel[index]
      if stack.valid_for_read and stack.name ~= "arcane-hoverboard-cell" then
        local spilled = surface.spill_item_stack{position=board.position, stack=stack,
          enable_looted=true, force=board.force, allow_belts=false}
        if #spilled > 0 then stack.clear() end
      end
    end
  end
end
