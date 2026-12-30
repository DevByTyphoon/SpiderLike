extends RefCounted
# The detailed legs. Each spider has a picture with six strips, 16 pixels tall:
#   front thigh, front shin, front foot, back thigh, back shin, back foot
# Edit the picture to change how the legs look. Edit this table to change the pose:
#   hips, angles, reaches, bends = where each leg starts, points, ends, and folds
#   knee, ankle = how far along the leg they sit      front = how many pairs use the front art
#   lengths = how long each strip is in the picture, not counting the 4 pixel gap at the start

const FOLDER := "res://Assets/Sprites/"
const MARGIN := 4
const ROW := 16

const STYLES := {
	"Wolf": {"sheet": "Character/Wolf Spider/Wolf_Legs.png",
		"hips": [25.0, 17.0, 8.0, -1.0], "angles": [28.0, 64.0, 112.0, 150.0],
		"reaches": [66.0, 54.0, 54.0, 70.0], "bends": [0.9, 0.5, -0.5, -0.9],
		"size": 0.92, "width": 8.0, "knee": 0.42, "ankle": 0.8, "front": 2,
		"lengths": [14, 12, 7, 15, 13, 8], "color": Color("8a5418"), "outline": Color("302117")},
	"Jumper": {"sheet": "Enemies/Jumping Spider/Jumping Spider Legs.png",
		"hips": [22.0, 15.0, 7.0, 0.0], "angles": [24.0, 62.0, 114.0, 150.0],
		"reaches": [46.0, 36.0, 36.0, 44.0], "bends": [1.0, 0.5, -0.5, -1.0],
		"size": 0.85, "width": 12.0, "knee": 0.45, "ankle": 0.8, "front": 1,
		"lengths": [10, 7, 5, 9, 7, 5], "color": Color("6b5560"), "outline": Color("1a1416")},
	"Spitter": {"sheet": "Enemies/Spitting Spider/Spitting Spider Legs.png",
		"hips": [20.0, 13.0, 5.0, -3.0], "angles": [36.0, 70.0, 110.0, 144.0],
		"reaches": [96.0, 80.0, 80.0, 100.0], "bends": [-0.8, -0.8, 0.8, 0.8],
		"size": 1.2, "width": 9.0, "knee": 0.3, "ankle": 0.68, "front": 0,
		"lengths": [23, 23, 21, 24, 24, 22], "color": Color("93a84e"), "outline": Color("1c2016")},
	"Goliath": {"sheet": "Enemies/Goliath Birdeater/Goliath Birdeater Legs.png",
		"hips": [17.0, 12.5, 8.0, 3.0], "angles": [26.0, 62.0, 112.0, 150.0],
		"reaches": [66.0, 53.0, 53.0, 71.0], "bends": [0.9, 0.5, -0.5, -0.9],
		"size": 1.9, "width": 7.5, "knee": 0.42, "ankle": 0.8, "front": 2,
		"lengths": [29, 24, 15, 32, 26, 16], "color": Color("5f3c26"), "outline": Color("17100c")},
	"Lynx": {"sheet": "Enemies/Lynx Boss/Lynx Boss Legs.png",
		"hips": [15.0, 10.5, 5.5, 1.0], "angles": [27.0, 64.0, 114.0, 152.0],
		"reaches": [104.0, 84.0, 82.0, 110.0], "bends": [0.8, 0.62, -0.62, -0.8],
		"size": 1.6, "width": 6.0, "knee": 0.4, "ankle": 0.77, "front": 2,
		"lengths": [37, 31, 21, 39, 33, 22], "color": Color("9cc43c"), "outline": Color("16301a")},
	"Regius": {"sheet": "Enemies/Elites/Regius Legs.png",
		"hips": [20.0, 13.5, 5.5, -3.0], "angles": [24.0, 60.0, 114.0, 150.0],
		"reaches": [60.0, 48.0, 48.0, 57.0], "bends": [1.0, 0.5, -0.5, -1.0],
		"size": 1.45, "width": 15.0, "knee": 0.45, "ankle": 0.8, "front": 1,
		"lengths": [22, 16, 11, 21, 15, 10], "color": Color("5a3488"), "outline": Color("140c1c")},
	"Rattlejaw": {"sheet": "Enemies/Elites/Rattlejaw Legs.png",
		"hips": [15.0, 8.0, 1.0, -6.0], "angles": [36.0, 70.0, 110.0, 144.0],
		"reaches": [96.0, 80.0, 80.0, 100.0], "bends": [-0.8, -0.8, 0.8, 0.8],
		"size": 1.35, "width": 13.0, "knee": 0.3, "ankle": 0.68, "front": 0,
		"lengths": [26, 25, 23, 27, 27, 24], "color": Color("8c8a28"), "outline": Color("1a1c0c")},
	"Landlord": {"sheet": "Enemies/Elites/Landlord Legs.png",
		"hips": [17.0, 10.0, 2.0, -6.0], "angles": [27.0, 66.0, 112.0, 152.0],
		"reaches": [62.0, 52.0, 52.0, 64.0], "bends": [0.9, 0.55, -0.55, -0.9],
		"size": 1.35, "width": 12.0, "knee": 0.42, "ankle": 0.8, "front": 2,
		"lengths": [20, 16, 10, 20, 17, 10], "color": Color("a39378"), "outline": Color("1c1814")},
	"Hive": {"sheet": "Enemies/Elites/Hive Mind Legs.png",
		"hips": [19.0, 12.0, 4.0, -4.0], "angles": [28.0, 66.0, 112.0, 150.0],
		"reaches": [78.0, 64.0, 64.0, 80.0], "bends": [0.9, 0.5, -0.5, -0.9],
		"size": 1.35, "width": 11.0, "knee": 0.42, "ankle": 0.8, "front": 1,
		"lengths": [25, 20, 12, 25, 21, 13], "color": Color("c8502c"), "outline": Color("2a1210")},
	"Wheel": {"sheet": "Enemies/Wheel Spider/Wheel Spider Legs.png",
		"hips": [10.0, 4.0, -2.0, -8.0], "angles": [30.0, 66.0, 112.0, 148.0],
		"reaches": [54.0, 44.0, 44.0, 56.0], "bends": [0.95, 0.5, -0.5, -0.95],
		"size": 0.95, "width": 9.0, "knee": 0.44, "ankle": 0.8, "front": 2,
		"lengths": [13, 10, 6, 13, 10, 6], "color": Color("a2a692"), "outline": Color("77796f")},
	"Cellar": {"sheet": "Enemies/Cellar Spider/Cellar Spider Legs.png",
		"hips": [13.0, 11.0, 8.0, 5.0], "angles": [30.0, 72.0, 116.0, 158.0],
		"reaches": [150.0, 122.0, 92.0, 132.0], "bends": [-0.38, -0.6, -0.75, -0.8],
		"size": 1.2, "width": 4.0, "knee": 0.34, "ankle": 0.66, "front": 2,
		"lengths": [33, 29, 31, 34, 27, 30], "color": Color("a8744a"), "outline": Color("2e2620")},
	"Bell": {"sheet": "Enemies/Diving Bell Spider/Diving Bell Spider Legs.png",
		"hips": [17.0, 11.0, 4.0, -3.0], "angles": [28.0, 66.0, 112.0, 150.0],
		"reaches": [60.0, 48.0, 48.0, 62.0], "bends": [0.95, 0.5, -0.5, -0.95],
		"size": 0.9, "width": 8.0, "knee": 0.42, "ankle": 0.8, "front": 2,
		"lengths": [12, 10, 6, 13, 10, 6], "color": Color("8e4a30"), "outline": Color("1c1620")},
	"Mirror": {"sheet": "Enemies/Mirror Spider/Mirror Spider Legs.png",
		"hips": [20.0, 15.0, 9.0, 4.0], "angles": [32.0, 70.0, 110.0, 146.0],
		"reaches": [92.0, 62.0, 56.0, 84.0], "bends": [0.8, 0.6, -0.6, -0.8],
		"size": 0.85, "width": 5.0, "knee": 0.36, "ankle": 0.72, "front": 2,
		"lengths": [23, 23, 21, 24, 24, 22], "color": Color("b3af90"), "outline": Color("515045")},
	"Fishing": {"sheet": "Enemies/Fishing Spider/Fishing Spider Legs.png",
		"hips": [20.0, 13.0, 5.0, -2.0], "angles": [30.0, 66.0, 112.0, 150.0],
		"reaches": [84.0, 66.0, 64.0, 86.0], "bends": [0.8, 0.5, -0.5, -0.8],
		"size": 0.95, "width": 8.0, "knee": 0.42, "ankle": 0.78, "front": 2,
		"lengths": [14, 12, 7, 15, 13, 8], "color": Color("7e6044"), "outline": Color("1e1612")},
	"Ogre": {"sheet": "Enemies/Ogre Spider/Ogre Spider Legs.png",
		"hips": [20.0, 14.0, 6.0, 0.0], "angles": [24.0, 64.0, 116.0, 156.0],
		"reaches": [104.0, 70.0, 66.0, 100.0], "bends": [0.7, 0.5, -0.5, -0.7],
		"size": 0.9, "width": 5.0, "knee": 0.36, "ankle": 0.72, "front": 2,
		"lengths": [23, 23, 21, 24, 24, 22], "color": Color("8a7462"), "outline": Color("1c1512")},
	"Molting": {"sheet": "Enemies/Molting Spider/Molting Spider 1 Legs.png",
		"hips": [14.0, 8.0, 2.0, -4.0], "angles": [28.0, 64.0, 112.0, 150.0],
		"reaches": [78.0, 64.0, 62.0, 80.0], "bends": [0.9, 0.55, -0.55, -0.9],
		"size": 1.0, "width": 7.0, "knee": 0.42, "ankle": 0.8, "front": 2,
		"lengths": [24, 20, 12, 24, 20, 12], "color": Color("cf8a50"), "outline": Color("2c1712")},
	"Peacock": {"sheet": "Enemies/Peacock Spider/Peacock Spider Legs.png",
		"hips": [12.0, 7.0, 2.0, -3.0], "angles": [28.0, 64.0, 112.0, 150.0],
		"reaches": [74.0, 60.0, 58.0, 76.0], "bends": [0.9, 0.55, -0.55, -0.9],
		"size": 1.0, "width": 6.0, "knee": 0.42, "ankle": 0.8, "front": 2,
		"lengths": [24, 20, 12, 24, 20, 12], "color": Color("5c6b99"), "outline": Color("171a28")},
	"Slingshot": {"sheet": "Enemies/Slingshot Spider/Slingshot Spider Legs.png",
		"hips": [12.0, 7.0, 2.0, -3.0], "angles": [28.0, 64.0, 112.0, 150.0],
		"reaches": [56.0, 46.0, 46.0, 58.0], "bends": [0.9, 0.55, -0.55, -0.9],
		"size": 1.0, "width": 6.0, "knee": 0.42, "ankle": 0.8, "front": 2,
		"lengths": [24, 20, 12, 24, 20, 12], "color": Color("2a8070"), "outline": Color("0a2124")},
	"Bolas": {"sheet": "Enemies/Bolas Spider/Bolas Spider Legs.png",
		"hips": [18.0, 13.0, 6.0, 0.0], "angles": [28.0, 64.0, 112.0, 150.0],
		"reaches": [70.0, 54.0, 50.0, 62.0], "bends": [0.9, 0.55, -0.55, -0.9],
		"size": 1.0, "width": 6.0, "knee": 0.42, "ankle": 0.8, "front": 2,
		"lengths": [24, 20, 12, 24, 20, 12], "color": Color("ce998c"), "outline": Color("381c24")},
	"Pelican": {"sheet": "Enemies/Pelican Spider/Pelican Spider Legs.png",
		"hips": [4.0, 0.0, -4.0, -8.0], "angles": [38.0, 72.0, 112.0, 150.0],
		"reaches": [82.0, 66.0, 64.0, 82.0], "bends": [0.9, 0.55, -0.55, -0.9],
		"size": 1.0, "width": 6.0, "knee": 0.42, "ankle": 0.8, "front": 2,
		"lengths": [24, 20, 12, 24, 20, 12], "color": Color("994c28"), "outline": Color("281212")},
	"Dewdrop": {"sheet": "Enemies/Dewdrop Spider/Dewdrop Spider Legs.png",
		"hips": [4.0, 0.0, -3.0, -6.0], "angles": [28.0, 64.0, 112.0, 150.0],
		"reaches": [50.0, 42.0, 40.0, 52.0], "bends": [0.9, 0.55, -0.55, -0.9],
		"size": 1.0, "width": 4.0, "knee": 0.42, "ankle": 0.8, "front": 2,
		"lengths": [24, 20, 12, 24, 20, 12], "color": Color("5c6080"), "outline": Color("141420")},
	"Trapdoor": {"sheet": "Enemies/Trapdoor Spider/Trapdoor Spider Legs.png",
		"hips": [21.0, 14.0, 6.0, -1.0], "angles": [27.0, 66.0, 112.0, 152.0],
		"reaches": [58.0, 47.0, 47.0, 60.0], "bends": [0.9, 0.55, -0.55, -0.9],
		"size": 0.9, "width": 9.0, "knee": 0.42, "ankle": 0.8, "front": 2,
		"lengths": [12, 10, 6, 13, 10, 6], "color": Color("5a3426"), "outline": Color("1c1210")},
}

# Middle legs first, so the long front and back ones overlap them
const ORDER := [1, 2, 5, 6, 0, 3, 4, 7]

static func get_sheet(style: String) -> Texture2D:
	var path: String = FOLDER + STYLES[style].sheet
	if not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D

static func paint_leg(node: Node2D, sheet: Texture2D, style: Dictionary, number: int, points: Array, fade: float):
	# points = hip, knee, ankle, foot. The thigh goes on last, so it covers the joints
	var row := 0 if number % 4 < int(style.front) else 3
	var side := -1.0 if number < 4 else 1.0
	for part: int in [2, 1, 0]:
		var from: Vector2 = points[part]
		var gap: Vector2 = points[part + 1] - from
		var long := gap.length()
		if long < 1.0:
			continue
		var length: int = style.lengths[row + part]
		# One pixel of the picture is two units in the world, just like the sprites
		node.draw_set_transform(from, gap.angle(), Vector2(long / (length * 2.0), side))
		node.draw_texture_rect_region(sheet,
			Rect2(-MARGIN * 2.0, -ROW, (length + MARGIN * 2) * 2.0, ROW * 2.0),
			Rect2(0, (row + part) * ROW, length + MARGIN * 2, ROW), Color(1, 1, 1, fade))
