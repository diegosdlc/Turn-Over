extends TextureRect
## One physical page. Coordinates follow the book's 520 × 840 layout.
## Keep glyphs and illustrations at double density for reading zoom.
const CARD = preload("res://render/budget_card.gd")
const BODY = preload("res://manual/fonts/alegreya/Alegreya.ttf")
const ITALIC = preload("res://manual/fonts/baskervville/Baskervville-Italic.ttf")
const SMALL_CAPS = preload("res://manual/fonts/cinzel/Cinzel.ttf")
const PENCIL = preload("res://manual/fonts/caveat/Caveat.ttf")
const CRIMSON := Color("#a50000")
const ART := [
	preload("res://manual/paper.webp"), preload("res://manual/contents.webp"),
	preload("res://manual/missions.webp"), preload("res://manual/deployment.webp")
]
const SPREADS := 2
const DENSITY := 2
const CENTER := HORIZONTAL_ALIGNMENT_CENTER
const RIGHT := HORIZONTAL_ALIGNMENT_RIGHT
var book: Node3D
var bold := weighted(BODY)
var headline := weighted(ITALIC)

func weighted(base: Font) -> FontVariation:
	var face := FontVariation.new()
	face.base_font = base
	face.variation_opentype = {"wght":700}
	return face

func compose(notebook: Node3D, index: int) -> void:
	book = notebook
	name = ["Blank","Contents","Missions","Deployment"][index]
	texture = ART[index]
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	size = Vector2(520,840)*DENSITY
	scale = Vector2.ONE/DENSITY
	position.x = (index%2)*520
	match index:
		1: contents()
		2: missions()
		3: deployment()

func block(key: String, box: Rect2, points: float = 14.0, face: Font = BODY,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, color: Color = Color.BLACK) -> void:
	var ink := RichTextLabel.new()
	ink.name = key
	ink.position = box.position*DENSITY
	ink.size = box.size*DENSITY
	ink.scroll_active = false
	ink.bbcode_enabled = true
	ink.horizontal_alignment = align
	ink.add_theme_color_override("default_color",color)
	ink.add_theme_font_override("normal_font",face)
	ink.add_theme_font_override("bold_font",bold)
	ink.add_theme_constant_override("line_separation",0)
	add_child(ink)
	ink.text = book.tr_book("manual."+key)
	# Reflow the entire translation before reducing the type size.
	for px in range(roundi(points*DENSITY),15,-1):
		ink.add_theme_font_size_override("normal_font_size",px)
		ink.add_theme_font_size_override("bold_font_size",px)
		if ink.get_content_height() <= ink.size.y and ink.get_content_width() <= ink.size.x:
			break

func contents() -> void:
	block("motto",Rect2(53,223,362,32),18.5,ITALIC,CENTER)
	block("welcome",Rect2(44,266,426,25),17.5,SMALL_CAPS,CENTER)
	block("invitation",Rect2(44,290,426,55),17.5,SMALL_CAPS,CENTER)
	block("contents",Rect2(61,372,360,46),29,headline,HORIZONTAL_ALIGNMENT_LEFT,CRIMSON)
	var entries := ["rules","missions","world","settings"]
	for i in entries.size():
		block(entries[i],Rect2(95,418+i*36,350,36),28)

func missions() -> void:
	block("title",Rect2(61,74,370,46),29,headline,HORIZONTAL_ALIGNMENT_LEFT,CRIMSON)
	block("quote",Rect2(78,128,364,31),11,ITALIC)
	block("author",Rect2(70,160,376,17),10,SMALL_CAPS,RIGHT)
	block("missions",Rect2(71,197,380,43),28)
	block("challenges",Rect2(74,247,340,41))
	block("board",Rect2(74,290,340,57))
	block("phases",Rect2(168,528,276,88),14,BODY,RIGHT)
	block("deployment",Rect2(90,645,172,24),16,bold,CENTER)
	block("play",Rect2(264,645,158,24),16,bold,CENTER)
	block("deployment_summary",Rect2(96,675,160,112),14,BODY,CENTER)
	block("play_summary",Rect2(266,675,155,112),14,BODY,CENTER)

func deployment() -> void:
	block("deployment",Rect2(61,75,370,43),28,BODY,RIGHT)
	block("positions",Rect2(98,118,334,43),14,BODY,RIGHT)
	block("enemy_zone",Rect2(335,268,140,21),15,PENCIL)
	block("own_zone",Rect2(245,319,222,22),15,PENCIL)
	block("coin",Rect2(327,296,145,22),15,PENCIL)
	block("cost",Rect2(74,349,358,37))
	block("budget",Rect2(74,387,358,79))
	block("lock",Rect2(73,469,205,98))
	block("record",Rect2(73,571,205,100))
	example("player",472,[6,3,0])
	example("enemy",579,[4,2,0])
	block("cards",Rect2(285,680,181,23),15,PENCIL,CENTER)

func example(team: String, top: int, waves: Array) -> void:
	var panel := Control.new()
	panel.name = team
	panel.position = Vector2(300,top)*DENSITY
	panel.size = CARD.FACE
	panel.scale = Vector2.ONE*(150.0*DENSITY/CARD.FACE.x)
	add_child(panel)
	# Use the live ledger's drawing code without a game state or extra viewport.
	var card := CARD.new()
	card.book = book
	card.canvas = panel
	card.team = team
	card.data = {"mission":1,"budget":18,"quota":6,"waves":waves,"initial":0}
	card.paint_face()
	card.free()
