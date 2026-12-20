extends "res://ui/menus/shop/shop_item.gd"


const FENGLIU_RAINBOW = preload("res://mods-unpacked/FengLiu-FengAddMods/ui/fengliu_unique/fengliu_rainbow_visuals.gd")

var material_ui_icon = load("res://items/materials/material_ui.png")


var effect_fengliu_stats_stop = Keys.generate_hash("fengliu_stats_stop")
var effect_fengliu_shop_item_count = Keys.generate_hash("fengliu_shop_item_count")
var effect_fengliu_temporary_stats_stop = Keys.generate_hash("fengliu_temporary_stats_stop")
var effect_fengliu_barter_purchases = Keys.generate_hash("fengliu_barter_purchases")
var effect_fengliu_barter_same_tier = Keys.generate_hash("fengliu_barter_same_tier")

var fengliu_item_gold_value = 0 # 道具材料原价（hp_shop 会把 value 改成 ÷20 后的血量价）


# 切换到指定属性的代付图标与价格
func _fengliu_stats_shop_item_icon(stats_hash: int, ratio: int) -> void:
    var stat_icon: Resource = RunData.fengliu_stats_stop_icon(stats_hash)
    if stat_icon == null:
        stat_icon = material_ui_icon
    var material_icon: Image = stat_icon.get_data()
    var texture: = ImageTexture.new()
    texture.create_from_image(material_icon)

    var base_price: int = fengliu_item_gold_value

    if base_price <= 0:
        base_price = value
    # 切换为属性代付图标与价格
    _button.set_material_icon(texture)
    _button.set_value(int(ceil(base_price / float(max(1, ratio)))), RunData.fengliu_stats_stop_amount(stats_hash, player_index))


# 属性代付：材料足够且允许时保留材料，否则用属性代付显示
func fengliu_stats_stop(effect: Array) -> void:
    # 材料足够且允许材料购买
    if RunData.get_player_gold(player_index) >= fengliu_item_gold_value and effect[2]:
        value = fengliu_item_gold_value
        _button.set_material_icon(material_ui_icon, Utils.GOLD_COLOR)
        _button.set_value(value, RunData.get_player_gold(player_index))
        return

    _fengliu_stats_shop_item_icon(effect[0], effect[1])


# 临时代偿：用最高主属性折算代付图标与价格
func fengliu_temporary_stats_stop():
    # 用最高主要属性折算代付比例
    var stats_hash = RunData.fengliu_get_highest_stat_hash(player_index)
    _fengliu_stats_shop_item_icon(stats_hash, RunData.fengliu_get_stat_ratios_from_price(stats_hash))


# 以物换物：本格待换道具的 id 记在商品数据上，同一波内刷新保持同一件
func fengliu_get_barter_id() -> int:
    if item_data == null:
        return 0

    return int(item_data.get_meta("fengliu_barter_id", 0))


func fengliu_set_barter_id(barter_id: int) -> void :
    if item_data != null:
        item_data.set_meta("fengliu_barter_id", barter_id)


# 以物换物同品阶：本格是否要换成与待换道具同品阶的随机商品
func fengliu_is_barter_same_tier_active() -> bool:
    return RunData.get_player_effect(effect_fengliu_barter_same_tier, player_index).size() > 0


# 以物换物：本格用来支付的道具。不适用时返回 null
func fengliu_get_barter_item():
    if item_data == null:
        return null

    # 普通道具与角色商品可以用已有道具支付，武器 / meca 维持原逻辑
    var category = item_data.get_category()
    if (category != Category.ITEM and category != Category.CHARACTER) or item_data.is_meca:
        fengliu_set_barter_id(0)
        return null

    if RunData.get_player_effect(effect_fengliu_barter_purchases, player_index) <= 0:
        fengliu_set_barter_id(0)
        return null

    var candidates = RunData.fengliu_get_barter_candidates(player_index)
    if candidates.empty():
        fengliu_set_barter_id(0)
        return null

    # 已选定的道具只要还在身上就保持不变，避免刷新时重新随机
    var saved_id = fengliu_get_barter_id()
    if saved_id != 0:
        for candidate in candidates:
            if candidate.my_id_hash == saved_id:
                return candidate

    var picked = Utils.get_rand_element(candidates)
    fengliu_set_barter_id(picked.my_id_hash)
    return picked


# 属性代付显示
func _fengliu_refresh_pay_display() -> void:
    if item_data == null:
        return

    # 以物换物优先级最高：价格直接换成“将被消耗的已有道具”图标
    var barter_item = fengliu_get_barter_item()
    if barter_item != null and barter_item.icon != null:
        _button.set_material_icon(barter_item.icon)
        _button.set_value(1, 1)
        return

    var temporary_stats_stop_count = RunData.get_player_effect(effect_fengliu_temporary_stats_stop, player_index) 
    if temporary_stats_stop_count > 0:
        # 用材料原价显示/扣除（兼容 hp_shop 的 ÷20 血量价）
        value = fengliu_item_gold_value
        fengliu_temporary_stats_stop()
        return

    # 普通属性代付效果
    var effects = RunData.get_player_effect(effect_fengliu_stats_stop, player_index)
    if effects is Array and effects.size() > 0:
        fengliu_stats_stop(effects[0])
        return

    # 原版 hp_shop
    if RunData.get_player_effect_bool(Keys.hp_shop_hash, player_index):
        value = fengliu_item_gold_value
        _fengliu_stats_shop_item_icon(Keys.stat_max_hp_hash, 20)
        value = int(ceil(fengliu_item_gold_value / 20.0))
        return

    # 无任何代付：还原材料图标与材料价格（避免残留临时属性图标）
    _button.set_material_icon(material_ui_icon, Utils.GOLD_COLOR)
    _button.set_value(value, RunData.get_player_currency(player_index))


func update_color() -> void :
    .update_color()
    _fengliu_refresh_pay_display()


# 独特武器：商店卡片右上→左下彩虹边框 + 内部淡淡一层
func _set_panel_lock_style() -> void:
    if not RunData.is_coop_run:
        FENGLIU_RAINBOW.clear_border(_panel)

    ._set_panel_lock_style()

    if RunData.is_coop_run:
        return

    if not FENGLIU_RAINBOW.is_unique(item_data):
        return

    FENGLIU_RAINBOW.apply_border(_panel, 0.06, 12.0)


# 材料原价（与基类同源：get_value + is_meca 武器的拆解价 markup）
func fengliu_get_item_gold_value(p_item_data: ItemParentData, p_wave_value: int) -> int:
    var gold_value: int = ItemService.get_value(p_wave_value, p_item_data.value, player_index, true, p_item_data is WeaponData, p_item_data.my_id_hash)
    if p_item_data is WeaponData and p_item_data.is_meca:
        var dlc_data = ItemService.get_dlc_data_by_id("primal_dread")
        if dlc_data != null:
            gold_value += dlc_data.get_dismantle_price(p_wave_value, player_index)
    return gold_value


# 扩展设置商店道具
func set_shop_item(p_item_data: ItemParentData, p_wave_value: int = RunData.current_wave) -> void :
    # 材料原价必须在基类调用前算：hp_shop 会把基类的 value 改成 ÷20 后的血量价
    fengliu_item_gold_value = fengliu_get_item_gold_value(p_item_data, p_wave_value)

    .set_shop_item(p_item_data, p_wave_value)

    _fengliu_refresh_pay_display()
    fengliu_refresh_item_set_icon(item_data)

    if _item_description != null and is_instance_valid(_item_description) and _item_description.has_method("fengliu_set_item_description_hidden"):
        _item_description.fengliu_set_item_description_hidden(true)


# 商店道具的物品套组图标
func fengliu_refresh_item_set_icon(p_item_data: ItemParentData) -> void :
    if _item_description == null or not is_instance_valid(_item_description):
        return

    var icon_set = _item_description.get("_icon_item_set")
    if icon_set == null:
        return

    # 原版路径优先
    var update_data = ItemService.get_update_data_from_item(p_item_data)
    if update_data == null:
        update_data = ItemService.get_update_data_by_item_id(p_item_data)

    if update_data == null:
        icon_set.visible = false
        return

    icon_set.visible = true
    icon_set.texture = update_data.icon


# 是否达到锁定上限
func _fengliu_is_lock_limit_reached() -> bool:
    var effects = RunData.get_player_effect(effect_fengliu_shop_item_count, player_index)
    # 无道具数效果时不限制可锁定数量
    if effects.size() == 0:
        return false
    return RunData.locked_shop_items[player_index].size() >= effects[0][6]


# 当前道具是否已锁定
func _fengliu_is_item_locked() -> bool:
    if item_data == null:
        return false

    # 与已锁定列表逐个比对 my_id
    for entry in RunData.locked_shop_items[player_index]:
        if entry[0].my_id == item_data.my_id:
            return true
    return false


# 刷新所有商店道具的锁定按钮状态
func _fengliu_refresh_lock_buttons() -> void:
    # 从父节点遍历同级商店道具
    var parent = get_parent()
    if parent == null:
        return
        
    for child in parent.get_children():
        if child is ShopItem:
            child.manage_lock_button_visibility()


# 达到锁定上限时，禁用未锁定道具的锁定按钮
func manage_lock_button_visibility() -> void:
    .manage_lock_button_visibility()

    # 物品本身不可锁定时，强制禁用并隐藏，防止刷新时被重新激活
    if item_data == null or not item_data.is_lockable:
        _lock_button.disable()
        _lock_button.hide()
        return

    if _fengliu_is_lock_limit_reached() and not _fengliu_is_item_locked():
        _lock_button.disable()


# 达到锁定上限时禁止新增锁定，并在切换后刷新所有道具按钮
func change_lock_status(button_pressed: bool) -> void:
    # 不可锁定道具与已达锁定上限时不允许新增锁定
    if button_pressed and item_data != null and not item_data.is_lockable:
        return

    if button_pressed and _fengliu_is_lock_limit_reached():
        return

    .change_lock_status(button_pressed)

    _fengliu_refresh_lock_buttons()

    if button_pressed and item_data != null:
        _fengliu_refresh_pay_display()
