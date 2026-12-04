-- Two apprenticeships open at the junction. Their practices pair a workshop
-- benefit with a spell or field skill. Both routes can be learned.
return {
  quarry={
    {name="prospector", {resource_reach=2,survey_radius=12}, {mining=0.16,gather_radius=2}},
    {name="core", {health=16,repair_amount=20}, {ore_mana=2}, team={drill_productivity=0.06}}},
  forge={
    {name="winder", {crafting=0.16,lightning_cost=-0.08}, {regen=0.5},team={component_productivity=0.04}},
    {name="toolmaker", {inventory=4,repair_amount=24}, {craft_mana=1,build=2}}},
  spire={
    {name="optics", {survey_radius=16,research_xp=8}, {max_mana=8},team={lab_speed=0.10}},
    {name="theory", {survey_cost=-0.12,regen=0.5}, {reach=1},team={lab_productivity=0.04}}},
  gantry={
    {name="rigging", {build=2,gather_targets=6}, {repair_radius=3},team={robot_battery=0.12}},
    {name="rivet", {interaction=2,repair_targets=2}, {crafting=0.12,repair_amount=50}}},
  caravan={
    {name="courier", {pickup=1,dash_cost=-0.10}, {gather_radius=2},team={robot_speed=0.12}},
    {name="freight", {inventory=5,gather_targets=8}, {gather_cooldown=-45},team={robot_cargo=1}}},
  storm={
    {name="coil", {lightning_targets=1,crafting=0.1}, {lightning_power=0.15,regen=0.5}},
    {name="ground", {health=15,lightning_cost=-0.08}, {lightning_targets=2,interaction=1}}},
  glacier={
    {name="shelf", {health=18,frost_radius=1}, {mining=0.12,frost_targets=5}},
    {name="lens", {survey_radius=12,frost_power=0.16}, {reach=1,frost_targets=4}}},
  lifeline={
    {name="medic", {mend_radius=3,speed=0.03}, {heal=30,inventory=4}},
    {name="suture", {repair_amount=20,health=15}, {mend_cooldown=-45,repair_targets=2}}},
  horizon={
    {name="outrider", {dash_reach=2,resource_reach=1}, {dash_haste=0.3,survey_radius=16}},
    {name="scout", {survey_cooldown=-180,pickup=1}, {dash_cost=-0.12,build=2}}},
  acoustics={
    {name="harmonics", {scan_radius=3,reach=1}, {haste=0.12,scan_limit=2}},
    {name="silence", {scan_limit=3,max_mana=10}, {cost_factor=-0.08,scan_radius=3}}},
}
