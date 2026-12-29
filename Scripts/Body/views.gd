extends RefCounted
# The extra pictures each spider has, for when it isn't flat on the ground:
#   Rise = rearing up, so you see its face    Dive = headfirst, so you see its back end
#   Belly = upside down
# After each file is where its eyes are in the Rise picture, so they still glow.
# To draw your own, just save over the picture. jumping_spider.gd loads them.

const FOLDER := "res://Assets/Sprites/Enemies/"

const ART := {
	"jumper": [FOLDER + "Jumping Spider/Jumping Spider", [Vector2(3.4, -3.9), Vector2(3.4, 3.9)]],
	"spitter": [FOLDER + "Spitting Spider/Spitting Spider", [Vector2(6, -4.5), Vector2(6, 4.5)]],
	"cellar": [FOLDER + "Cellar Spider/Cellar Spider", [Vector2(2.9, -3.4), Vector2(2.9, 3.4)]],
	"wheel": [FOLDER + "Wheel Spider/Wheel Spider", [Vector2(1.1, -1.7), Vector2(1.1, 1.7), Vector2(1.1, -3.9), Vector2(1.1, 3.9)]],
	"bell": [FOLDER + "Diving Bell Spider/Diving Bell Spider", [Vector2(2.9, -2.8), Vector2(2.9, 2.8), Vector2(1.1, -3.9), Vector2(1.1, 3.9)]],
	"mirror": [FOLDER + "Mirror Spider/Mirror Spider", [Vector2(3.8, -1.7), Vector2(3.8, 1.7), Vector2(5.6, -1.7), Vector2(5.6, 1.7)]],
	"trapdoor": [FOLDER + "Trapdoor Spider/Trapdoor Spider", [Vector2(-0.5, -1.5), Vector2(-0.5, 1.5), Vector2(-1.5, -3.5), Vector2(-1.5, 3.5)]],
	"fishing": [FOLDER + "Fishing Spider/Fishing Spider", [Vector2(-0.5, -2.5), Vector2(-0.5, 2.5), Vector2(1.5, -3.5), Vector2(1.5, 3.5)]],
	"regius": [FOLDER + "Elites/Regius", [Vector2(4.4, -5), Vector2(4.4, 5)]],
	"rattlejaw": [FOLDER + "Elites/Rattlejaw", [Vector2(4.8, -7.8), Vector2(4.8, 7.8)]],
	"landlord": [FOLDER + "Elites/Landlord", [Vector2(3.4, -4.5), Vector2(3.4, 4.5)]],
	"hive": [FOLDER + "Elites/Hive Mind", [Vector2(5.7, -2.8), Vector2(5.7, 2.8)]],
	"lynx": [FOLDER + "Lynx Boss/Lynx Boss", [Vector2(2.6, -4.5), Vector2(2.6, 4.5), Vector2(2.1, -1.7), Vector2(2.1, 1.7)]],
	"goliath": [FOLDER + "Goliath Birdeater/Goliath Birdeater", [Vector2(17, -2.8), Vector2(17, 2.8)]],
}
