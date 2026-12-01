for _, force in pairs(game.forces) do
  if force.technologies.automobilism.researched then
    force.recipes["arcane-hoverboard"].enabled = true
    force.recipes["arcane-hoverboard-cell"].enabled = true
  end
end
