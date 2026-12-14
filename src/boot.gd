extends Control
func _ready():
 var back=ColorRect.new()
 back.color=Color("071019")
 add_child(back)
 back.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
 var title=Label.new()
 add_child(title)
 title.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
 var font=SystemFont.new()
 font.font_names=PackedStringArray(["KaiTi","SimSun","Microsoft YaHei"])
 title.add_theme_font_override("font",font)
 title.add_theme_font_size_override("font_size",25)
 title.add_theme_color_override("font_color",Color("e6ce99"))
 title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 title.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
 title.text="烬   渡      /      A S H E N   P A S S\n\n正在载入失钟谷……"
 await get_tree().process_frame
 await get_tree().process_frame
 get_tree().change_scene_to_file("res://game.tscn")
