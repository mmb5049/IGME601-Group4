extends Entity

class_name Character

@export var movement:CharacterMovement
@export var health:Health
@export var mesh:MeshInstance3D
@export var hologram:Hologram
@export var user_interface:CharacterUI
var attack_mask:Global.EntityMask = Global.EntityMask.ALL

var number_display = preload("res://Misc/number_display.tscn")

var ability_queue: AbilityQueue = AbilityQueue.new()

var self_enhance_stacks: int = 0
const SELF_ENHANCE_MULTIPLIER: float = 1.5

func activate_self_enhance() -> void:
	# Every activation adds another stack.
	self_enhance_stacks += 1

func execute_queued_ability(_entry: QueuedAbility) -> bool:
	return false

## Single-tile attacks store their target relative to the execution cell.
func face_attack_target(ability: Ability, target: AbilityTarget) -> void:
	if ability.type == Global.AbilityType.ATTACK and target.targeting_type == Global.TargetingType.SINGLE_TILE:
		var cell := movement.current_cell + target.target_cell
		movement.face_movement_direction(HexGrid.to_global(HexGrid.hex_to_world(cell)) - global_position)

## Connected to AnimationManager.take_action, and also called directly as a fallback.
# Deals damage based on ability and target. Enter a character_mask to only 
# damage entities with that flag
func _apply_attack(ability:Ability, target:AbilityTarget, _action_num:int = 0, 
character_mask:Global.EntityMask = attack_mask, use_preview = false) -> void:
	# action_num is for attacks triggered by animations.
	# if we want to deal damage multiple times in one ability,
	# this number signifies the index of which attack it is

	# Calculate damage
	var final_damage: int = ability.damage
	if self_enhance_stacks > 0:
		var multiplier: float = pow(SELF_ENHANCE_MULTIPLIER, self_enhance_stacks)
		final_damage = roundi(final_damage * multiplier)
	
	# Apply damage to all tiles
	for target_cell: Vector2i in target.resolve_cells(movement.current_cell):
		# Get victim from preview grid or normal grid
		var victim: Variant = null
		if not use_preview:
			victim = HexGrid.occupied_cells.get(target_cell)
		else:
			victim = HexGrid.occupied_cells_preview.get(target_cell)
		
		# Deal damage if it's a viable victim
		if (is_instance_valid(victim) and victim.health and not victim.is_queued_for_deletion() 
		and Global.contains_all_flags(character_mask,victim.entity_type)):
			victim.health.damage(final_damage, !use_preview)
			if sound_player:
				sound_player.play_sfx(ability.sound_action)
		elif not use_preview:
			var new_display: Node3D = number_display.instantiate()
			get_parent().add_child(new_display)
			new_display.global_position = HexGrid.hex_to_world(target_cell) + Vector3(0, 0.5, 0)
			new_display.set_number(0)
			if sound_player:
				sound_player.play_sfx(ability.sound_fail)

## Reuses one evaluation result for grid highlighting, indicator feedback, and
## final confirmation so all three always agree about target legality.
func update_ability_preview(origin:Vector2i, ability:Ability, 
show_possible:bool, target:AbilityTarget) -> void:
	var possible_material: ShaderMaterial = Global.get_target_material(ability)
	var target_material: ShaderMaterial = HexGrid.material_select
	
	if not show_possible:
		# use color to show ability type when previewing
		target_material = possible_material
	match ability.targeting_type:
		Global.TargetingType.DIRECTION:
			if show_possible:
				for direction: Vector2i in HexGrid.DIRECTIONS:
					var length:int = HexGrid.hex_distance(
						origin,
						HexGrid.raycast(origin,direction,ability.range,Global.EntityMask.ALL,true)
						)
					HexGrid.highlight_line(
						possible_material,
						origin,
						direction,
						length
					)
			if target and target.is_valid:
				var length:int = HexGrid.hex_distance(
						origin,
						HexGrid.raycast(origin,target.direction,ability.range,Global.EntityMask.ALL,true)
						)
				HexGrid.highlight_line(
					target_material,
					origin,
					target.direction,
					length
				)

		Global.TargetingType.SINGLE_TILE:
			if show_possible:
				var cells: Array[Vector2i] = []
				for radius in range(1, ability.range + 1):
					cells.append_array(HexGrid.get_ring(origin, radius))
				HexGrid.highlight_cells(possible_material, cells)
			if target and target.is_valid:
				HexGrid.create_highlight(target_material,
					target.target_cell + origin)

		Global.TargetingType.ANNULAR:
			if show_possible:
				var cells: Array[Vector2i] = []
				for radius in range(1, ability.range + 1):
					cells.append_array(HexGrid.get_ring(origin, radius))
				HexGrid.highlight_cells(possible_material, cells)
			if target and target.is_valid:
				HexGrid.highlight_cells(target_material, target.resolve_cells(origin))

		Global.TargetingType.SHAPE:
			pass

		Global.TargetingType.NONE:
			pass
func die() -> void:
	if sound_player:
		sound_player.reparent(get_parent())
