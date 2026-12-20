extends "res://ui/menus/run/character_selection.gd"


const FENGLIU_MOD_ID = "FengAddMods"
const FENGLIU_POTATO_WORLD_NET = preload("res://mods-unpacked/FengLiu-FengAddMods/net/potato_world_net.gd")
const FENGLIU_TITLE_PATH = "MarginContainer/VBoxContainer/Title"
const FENGLIU_TITLE_KEY = "CHARACTER_SELECTION"
const FENGLIU_ROOM_CODE_KEY = "MENU_POTATO_WORLD_ROOM_CODE"

var _fengliu_title_label: Label = null
var _fengliu_pw_session = null


# 原版 _ready 负责区域/联机等初始化，先执行原逻辑再挂标题 token
func _ready() -> void:
	if not _coop_button.is_connected("coop_initialized", self, "_on_coop_initialized"):
		._ready()

	_fengliu_pw_bind_title()


# 离开界面时断开全局会话信号
func _exit_tree() -> void:
	_fengliu_pw_unbind_session()
	._exit_tree()


# 取标题节点并监听会话就绪/关闭
func _fengliu_pw_bind_title() -> void:
	_fengliu_title_label = get_node_or_null(FENGLIU_TITLE_PATH) as Label
	if _fengliu_title_label == null:
		ModLoaderLog.warning("Character selection title not found, Potato World token hidden.", FENGLIU_MOD_ID)
		return

	var session = FENGLIU_POTATO_WORLD_NET.get_session()
	if session == null:
		_fengliu_pw_refresh_title()
		return

	_fengliu_pw_session = session
	if not session.is_connected("session_ready", self, "_fengliu_pw_on_session_ready"):
		session.connect("session_ready", self, "_fengliu_pw_on_session_ready")
	if not session.is_connected("session_closed", self, "_fengliu_pw_on_session_closed"):
		session.connect("session_closed", self, "_fengliu_pw_on_session_closed")
	_fengliu_pw_refresh_title()


func _fengliu_pw_on_session_ready(_info: Dictionary) -> void:
	_fengliu_pw_refresh_title()


func _fengliu_pw_on_session_closed(_reason: String) -> void:
	_fengliu_pw_refresh_title()


# 标题 = 翻译后的原题 +（已连接时）房间验证码
func _fengliu_pw_refresh_title() -> void:
	if _fengliu_title_label == null or not is_instance_valid(_fengliu_title_label):
		return

	var token: String = ""
	if _fengliu_pw_session != null and is_instance_valid(_fengliu_pw_session):
		token = _fengliu_pw_session.get_token()

	var title: String = Text.text(FENGLIU_TITLE_KEY)
	if token != "":
		title += "   " + Text.text(FENGLIU_ROOM_CODE_KEY) + ": " + token
	_fengliu_title_label.text = title


# 断开全局会话信号，避免挂在已释放的界面节点上
func _fengliu_pw_unbind_session() -> void:
	if _fengliu_pw_session == null or not is_instance_valid(_fengliu_pw_session):
		return
	if _fengliu_pw_session.is_connected("session_ready", self, "_fengliu_pw_on_session_ready"):
		_fengliu_pw_session.disconnect("session_ready", self, "_fengliu_pw_on_session_ready")
	if _fengliu_pw_session.is_connected("session_closed", self, "_fengliu_pw_on_session_closed"):
		_fengliu_pw_session.disconnect("session_closed", self, "_fengliu_pw_on_session_closed")
	_fengliu_pw_session = null


# 套组需求在 update_data_list 中找不到对应数据时也按禁用处理
func _is_element_disabled(element: InventoryElement) -> bool:
	if ._is_element_disabled(element):
		return true

	if element == null or element.is_random or element.item == null:
		return false
	if element.item.is_locked:
		return false

	return ItemService.fengliu_get_missing_required_item_set(element.item) != ""


# 随机分支先排除缺失套组，再交给父类，保留其他 mod 对 _on_element_pressed 的扩展链
func _on_element_pressed(element: InventoryElement, inventory_player_index: int) -> void:
	if not element.is_random:
		._on_element_pressed(element, inventory_player_index)
		return

	var original_elements = displayed_elements[0]
	var filtered_elements: = []
	var has_available_element := false
	for displayed_element in original_elements:
		if ItemService.fengliu_get_missing_required_item_set(displayed_element) != "":
			continue
		filtered_elements.push_back(displayed_element)
		if displayed_element.is_locked:
			continue
		if _get_item_disabled_update(displayed_element) != null:
			continue
		if _get_item_disabled_dlc_stat(displayed_element) != "":
			continue
		has_available_element = true

	if not has_available_element:
		return

	if filtered_elements.size() == original_elements.size():
		._on_element_pressed(element, inventory_player_index)
		return

	displayed_elements[0] = filtered_elements
	._on_element_pressed(element, inventory_player_index)
	displayed_elements[0] = original_elements


func _clear_unavailable_selection(player_index: int) -> void:
	if player_index < 0 or player_index >= _player_characters.size():
		return

	._clear_unavailable_selection(player_index)

	var character = _player_characters[player_index]
	if character != null and ItemService.fengliu_get_missing_required_item_set(character) != "":
		_clear_selected_element(player_index)


# 缺失套组而被禁用的角色：悬停只显示锁定说明，不执行临时入库的属性预览
func _on_element_focused(element: InventoryElement, inventory_player_index: int, displayPanelData: bool = true) -> void:
	var suppressed_item = null
	if element != null and not element.is_random and element.item != null and not element.item.is_locked and ItemService.fengliu_get_missing_required_item_set(element.item) != "":
		suppressed_item = element.item

	var previous_suppressed_item = RunData.fengliu_character_preview_suppressed_item
	if suppressed_item != null:
		RunData.fengliu_character_preview_suppressed_item = suppressed_item

	._on_element_focused(element, inventory_player_index, displayPanelData)

	if suppressed_item != null:
		RunData.fengliu_character_preview_suppressed_item = previous_suppressed_item


# 套组数据缺失时显示“订阅{0}来选择这个角色”，其余锁定状态交给父类
func _update_locked_panel(element: InventoryElement, player_index: int) -> void:
	var locked_panels: = _get_locked_panels()
	if player_index >= 0 and player_index < locked_panels.size() and element != null and not element.is_random and element.item != null and not element.item.is_locked:
		var missing_required_item_set: String = ItemService.fengliu_get_missing_required_item_set(element.item)
		if missing_required_item_set != "" and _get_element_disabled_update(element) == null:
			var locked_panel = locked_panels[player_index]
			locked_panel.visible = element.is_special
			if locked_panel.visible:
				locked_panel.player_color_index = player_index if RunData.is_coop_run else - 1
				locked_panel.set_description(ItemService.fengliu_get_missing_required_item_set_text(element.item, missing_required_item_set))
			return

	._update_locked_panel(element, player_index)
