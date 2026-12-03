local config = require("shared")
local selectors = require("scripts.selectors")

script.on_init(selectors.initialize)
script.on_configuration_changed(selectors.initialize)

script.on_event({
    defines.events.on_built_entity,
    defines.events.on_robot_built_entity,
    defines.events.on_space_platform_built_entity,
    defines.events.script_raised_built,
    defines.events.script_raised_revive,
}, function(event)
    selectors.register(event.entity, true)
end)

script.on_event(defines.events.on_entity_cloned, selectors.on_cloned)

script.on_event(defines.events.on_script_trigger_effect, function(event)
    if event.effect_id == config.selector_created_effect then
        selectors.register(event.target_entity or event.source_entity)
    end
end)

-- Also retry a failed transfer after the player has removed incompatible items
-- or circuit settings. Opening or closing the picker never chooses a tier.
script.on_event(defines.events.on_gui_closed, function(event)
    selectors.retry(event.entity)
end)

script.on_event(defines.events.on_gui_opened, function(event)
    selectors.retry(event.entity)
end)

script.on_event(defines.events.on_object_destroyed, selectors.on_object_destroyed)

script.on_event({defines.events.on_research_finished, defines.events.on_research_reversed}, function(event)
    selectors.update_recipes(event.research.force)
end)

script.on_event({defines.events.on_force_created, defines.events.on_force_reset,
    defines.events.on_technology_effects_reset}, function(event)
    selectors.update_recipes(event.force)
end)

script.on_event(defines.events.on_forces_merged, function(event)
    selectors.update_recipes(event.destination)
end)

-- Native recipe changes have no dedicated runtime event. Check registered
-- working silos each tick so their lift capacity follows the player's choice.
-- Replacements run outside native GUI callbacks.
script.on_nth_tick(1, selectors.poll_working)
script.on_nth_tick(10, selectors.poll)
