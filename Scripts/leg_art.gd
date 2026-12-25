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
