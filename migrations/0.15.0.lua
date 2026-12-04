for _,force in pairs(game.forces) do
  if force.technologies.automobilism.researched then
    force.recipes["arcane-drone-tablet"].enabled=true
    force.recipes["arcane-ram-drone"].enabled=true
  end
end
