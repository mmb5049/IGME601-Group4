extends Node

class_name SoundPlayer

@export var sound_lookup:Dictionary[Global.SoundEffect,AudioStreamPlayer] = {}

func play_sfx(effect:Global.SoundEffect) -> bool:
	if sound_lookup.has(effect):
		print("Playing sound: " + str(effect))
		sound_lookup[effect].play();
		return true
	return false
