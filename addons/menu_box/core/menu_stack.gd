@tool
@icon("res://addons/menu_box/icons/menu_stack.svg")
class_name MenuStack
extends RefCounted


##
## 菜单会话栈：管理页面会话，并统一仲裁压栈、弹栈、替换与清空。
##
## 会话按栈底到栈顶保存在 [member _sessions]。只有栈顶会话接收 [method dispatch]，
## 也只有栈顶会话的状态、焦点与拒绝信号会转发到栈。页面可通过
## [method push_page] 等接口交给 [MenuContext] 的工厂创建，也可用
## [method push_session] 直接接入已有会话。[br]
## 栈顶会话返回 SUBMITTED 时，栈先按当前页面标识查页面内动作，再用条目标识回退到
## 全局动作，然后同步调用 [code]handler(context, entry)[/code]。动作返回的
## [MenuResult] 决定是否切页或返回。动作只执行一次，返回 SUBMITTED、FOCUS_MOVED
## 或 NONE 只透传，不会再次派发。动作执行校验或切页创建失败时，栈返回新建的拒绝
## 结果并发拒绝通知。动作主动返回 REJECTED 时只补发通知并透传原结果。[br]
## 嵌套会话请求取消或动作返回 POP、CANCEL_REQUESTED 时，栈只弹出栈顶一层，
## 并把携带的 return_value 交给 [signal submenu_returned]。只剩根会话时不弹出，
## 只把请求结果原样交还调用方。[method pop] 是直接栈操作，可以弹出根会话，
## 非根弹出同样会发出子菜单返回通知。[br]
## 栈不读取设备输入、不持有视图、不等待动画。派发、动作与通知均同步完成。
## 处理期间（包括动作和同步信号回调）会拒绝非空重入派发与公共栈修改。[br]
## 公共栈修改失败时返回 false，不改变栈或发通知。派发中的拒绝会发
## [signal action_rejected]，但拒绝本身不改变栈顶或栈深度。
##


## 活动会话或栈本身发生变化后同步发出，不带参数。[br]
## 来源一：仅活动会话转发的 [signal MenuSession.changed]。
## 来源二：栈成功压入、弹出、替换或清空后，在 [signal active_session_changed]
## 之后发出。[br]
## 下层会话断开期间的变化不会转发。失败操作、拒绝和根会话未出栈的返回不会仅因此发出。
signal changed()

## 栈顶会话被压入、弹出、替换或随清空移除后同步发出。[br]
## [param previous_session] 是变化前的活动会话，空栈压入时为 null。[br]
## [param current_session] 是变化后的活动会话。根会话弹出或被清空时为 null。[br]
## 在会话列表与信号连接更新后发出，随后必发 [signal changed]。失败操作不发出。
## 直接修改与由结果触发的切页遵循同一时序。[br]
## 本信号只报告栈顶引用的切换，不表示已播放进出场动画或释放旧会话资源。
signal active_session_changed(previous_session: MenuSession, current_session: MenuSession)

## 转发活动会话的 [signal MenuSession.focus_changed]，不自行移动焦点或校验标识。[br]
## [param previous_id] 是会话更新前的焦点标识，从无焦点获得焦点时可为空。[br]
## [param current_id] 是会话更新后的焦点标识，清除或无可聚焦条目时可为空。[br]
## 状态更新后、[signal changed] 前同步发出。下层断开期间的变化不转发，恢复后重连。
signal focus_changed(previous_id: StringName, current_id: StringName)

## 转发活动会话的拒绝，也报告栈解析提交、动作结果或切页失败产生的拒绝。[br]
## [param entry_id] 是拒绝关联的标识：会话拒绝沿用其条目标识。动作错误使用被提交的
## 条目标识。PUSH 或 REPLACE 创建目标页面失败使用目标页面标识。[br]
## [param reason] 是 [enum MenuResult.RejectionReason]。栈级原因包括重入的 BUSY、
## ACTION_NOT_FOUND、INVALID_ACTION_RESULT、ENTRY_NOT_FOUND 与 PAGE_NOT_FOUND。[br]
## 栈级拒绝不改变栈或会话状态，也不自动发出 [signal changed]。动作主动返回 REJECTED
## 时，栈补发一次本信号，再原样返回该动作结果。
signal action_rejected(entry_id: StringName, reason: MenuResult.RejectionReason)

## 非根活动会话因返回类结果弹出后同步发出，携带返回数据与父子关系。[br]
## [param child_page_id] 是被弹出会话的 page_id。其 state 为 null 时为空标识。[br]
## [param child_session] 是被弹出的会话对象，已断开信号，不再位于栈中。[br]
## [param parent_session] 是弹出后恢复并重新连接的父会话，即新的栈顶。[br]
## [param return_value] 是触发弹出的 POP 或 CANCEL_REQUESTED 结果所带的返回值。
## 直接调用 [method pop] 时恒为 null。[br]
## [param cancelled] 仅在触发结果为 CANCEL_REQUESTED 时为 true。POP 与直接弹出时为 false。[br]
## 时序为 [signal active_session_changed]、[signal changed]，最后是本信号。
## 根会话不会随返回结果出栈。替换、清空及不带结果的私有弹出分支不发出。
signal submenu_returned(
	child_page_id: StringName,
	child_session: MenuSession,
	parent_session: MenuSession,
	return_value: Variant,
	cancelled: bool,
)


## 栈共享的菜单上下文，默认使用构造时新建的空 [MenuContext]。原对象直接保存，不复制。[br]
## 页面工厂从中按页面标识创建会话，动作解析与调用也使用此上下文和实际条目引用。[br]
## 字段可在使用前替换。替换引用本身不发出通知，也不解除正在进行的派发锁。
var context: MenuContext

## 栈内会话列表，按从栈底到栈顶排列，初始为空。末项即活动会话。[br]
## 只有栈顶会话的三个信号连接到栈。下层会话保留原位但已断开，恢复为栈顶时重连。
var _sessions: Array[MenuSession] = []

## [method dispatch] 的同步重入锁，初始为 false。[br]
## 一次非空且获准的派发开始处理时置为 true，覆盖同步调用会话、动作与发信号的期间，
## 返回前复位。期间公共修改方法返回 false，嵌套非空派发以 BUSY 拒绝。[br]
## null 意图在检查本标志前直接返回 NONE。本标志不阻止读取查询或直接操作会话对象。
var _is_processing: bool = false


## 使用指定上下文初始化空栈。
##
## [param p_context] 是共享的 [MenuContext]。传 null 时新建空上下文，否则直接使用原
## 对象而不复制。构造只保存引用，不注册页面或动作，不连接会话，也不发通知。
func _init(p_context: MenuContext = null) -> void:
	if p_context == null:
		context = MenuContext.new()
	else:
		context = p_context


## 返回当前活动会话，即栈顶会话。空栈返回 null。[br]
## 返回的是原会话引用，不复制，也不修改状态或发通知。
func get_active_session() -> MenuSession:
	if _sessions.is_empty():
		return null
	return _sessions[_sessions.size() - 1]


## 返回栈内会话总数，空栈为 0。[br]
## 压入加一、弹出减一，替换保持不变，清空归零。只读，不发通知。
func get_depth() -> int:
	return _sessions.size()


## 判断栈内是否没有任何会话。与 [method get_depth] 返回 0 等价。[br]
## 只读，不检查处理锁，不修改状态或发通知。
func is_empty() -> bool:
	return _sessions.is_empty()


## 返回按栈底到栈顶排列的会话数组副本。[br]
## 副本与栈数组相互独立，增删副本不影响栈。元素仍是原会话引用，不复制会话。[br]
## 只读，不改变连接状态，也不发通知。
func get_sessions() -> Array[MenuSession]:
	var copy: Array[MenuSession] = []
	copy.assign(_sessions)
	return copy


## 直接把现有会话压入栈顶，并使其成为活动会话。
##
## [param p_session] 是要压入的 [MenuSession]。为 null 或已在栈中任意位置时返回
## false，不改变连接、顺序或状态，也不发通知。[br]
## 派发期间同样返回 false。成功后断开原栈顶的三个信号，把新会话追加到栈顶并连接，
## 然后依次发 [signal active_session_changed]、[signal changed]，最后返回 true。[br]
## 下层会话与其状态原样保留。本方法不调用工厂或动作，也不播放界面动画。
func push_session(p_session: MenuSession) -> bool:
	if _is_processing or p_session == null or _sessions.has(p_session):
		return false
	var previous: MenuSession = get_active_session()
	if previous != null:
		_disconnect_session(previous)
	_sessions.append(p_session)
	_connect_session(p_session)
	_emit_active_session_changed(previous, p_session)
	return true


## 直接弹出栈顶会话，并恢复下层会话为活动会话。
##
## 没有参数。处理派发期间或空栈时返回 false，不发通知。成功弹出后返回 true。[br]
## 弹出时断开被移除会话，恢复并连接新栈顶，依次发 [signal active_session_changed]、
## [signal changed]。若弹出后仍有父会话，再发 [signal submenu_returned]。[br]
## 该子菜单返回使用 [method MenuResult.pop] 的结果，return_value 为 null，cancelled
## 为 false。弹出根会话或最后一个会话后栈为空，活动会话通知的当前参数为 null，
## 且不发 [signal submenu_returned]。本方法不调用动作，也不等待动画。
func pop() -> bool:
	if _is_processing or _sessions.is_empty():
		return false
	_pop_active_session(MenuResult.pop())
	return true


## 用另一个已创建的会话替换栈顶，并保留下层全部会话。
##
## [param p_session] 是新的栈顶会话。为 null、已在栈中任意位置（含当前栈顶）时返回
## false，不改变连接或栈，也不发通知。[br]
## 处理派发期间或空栈时同样返回 false。成功后断开旧栈顶，将末项原位替换为
## p_session 并连接，再依次发 [signal active_session_changed]、[signal changed]，
## 最后返回 true。[br]
## 深度、下层会话及其状态保持不变。不发出 [signal submenu_returned]，不调用工厂
## 或动作。被换下的会话已不在栈中，之后可重新压入或替换进来。
func replace_session(p_session: MenuSession) -> bool:
	if _is_processing or _sessions.is_empty() or p_session == null:
		return false
	if _sessions.has(p_session):
		return false
	var previous: MenuSession = get_active_session()
	_disconnect_session(previous)
	_sessions[_sessions.size() - 1] = p_session
	_connect_session(p_session)
	_emit_active_session_changed(previous, p_session)
	return true


## 清空整个会话栈，一次性移除包括下层在内的全部会话。
##
## 没有参数。处理派发期间或空栈时返回 false，不改变状态也不发通知。[br]
## 成功时断开当前栈顶（下层此前已断开）并清空列表，随后依次发一次
## [signal active_session_changed]（旧栈顶变为 null）和 [signal changed]，返回 true。[br]
## 所有被移除的会话都不会收到 [signal submenu_returned]，也不调用动作或工厂。
func clear() -> bool:
	if _is_processing or _sessions.is_empty():
		return false
	var previous: MenuSession = get_active_session()
	_disconnect_session(previous)
	_sessions.clear()
	_emit_active_session_changed(previous, null)
	return true


## 通过 [member context] 的页面工厂创建会话并压入栈顶。
##
## [param p_page_id] 是注册的页面标识，原样交给 [method MenuContext.create_session]。
## 未注册、工厂无效或返回的会话不是同标识的有效页面时，创建失败并返回 false。[br]
## [param p_payload] 是传给页面工厂的任意载荷，默认 null，原样传递而不复制。[br]
## 处理派发期间或 [member context] 为 null 时返回 false，且不调用工厂。创建返回
## null 或新会话已在栈中时也返回 false。失败均不发通知、不改变栈。成功时按
## [method push_session] 的时序发出活动会话与变化通知，最后返回 true。不执行动作。
func push_page(p_page_id: StringName, p_payload: Variant = null) -> bool:
	if _is_processing or context == null:
		return false
	var session: MenuSession = context.create_session(p_page_id, p_payload)
	if session == null:
		return false
	return push_session(session)


## 通过 [member context] 的页面工厂创建新会话，并替换当前栈顶。
##
## [param p_page_id] 是注册的页面标识。未注册、工厂无效或未返回同标识的有效会话时，
## 创建失败并返回 false。创建成功但会话已在栈中时，[method replace_session] 失败。[br]
## [param p_payload] 是传给页面工厂的任意载荷，默认 null，原样传递而不复制。[br]
## 处理派发期间、空栈或 [member context] 为 null 时先返回 false，不调用工厂。
## 成功时下层保持，深度不变，按 [method replace_session] 的时序发出活动会话变化与
## [signal changed]，最后返回 true。不发出 [signal submenu_returned]，也不执行动作。
func replace_page(p_page_id: StringName, p_payload: Variant = null) -> bool:
	if _is_processing or _sessions.is_empty() or context == null:
		return false
	var session: MenuSession = context.create_session(p_page_id, p_payload)
	if session == null:
		return false
	return replace_session(session)


## 向活动会话派发一条意图，并同步处理提交结果，返回最终的 [MenuResult]。
##
## [param p_intent] 是要派发的 [MenuIntent]。传 null 时无论是否正在处理、是否空栈，
## 都直接返回 NONE，不发信号，也不检查重入锁。[br]
## 重入锁生效时，以当前活动会话的焦点标识（无活动会话或状态则为空）和 BUSY 拒绝，
## 发出 [signal action_rejected] 并返回新拒绝结果，不向会话或动作转发意图。[br]
## 空栈收到非 null 意图时返回 NONE。否则在锁内只让栈顶会话处理意图：SUBMITTED 会
## 解析并同步调用一次动作，再应用动作返回的结果。其他结果由 [_apply_result] 解释。
## 通常返回会话或动作的原结果。动作或切页校验失败时，返回新建的拒绝结果。[br]
## 返回前复位重入锁。处理期间，动作与同步信号回调中的非空派发会以 BUSY 被拒绝，
## 公共栈修改会返回 false。动作本身可自行选择是否修改会话状态。
func dispatch(p_intent: MenuIntent) -> MenuResult:
	if p_intent == null:
		return MenuResult.none()
	if _is_processing:
		return _reject_stack(_get_active_focus_id(), MenuResult.RejectionReason.BUSY)
	_is_processing = true
	var result: MenuResult = _dispatch_to_active(p_intent)
	_is_processing = false
	return result


## 把一次意图交给当前栈顶会话处理，并应用其返回结果。不检查或修改重入锁。
##
## [param p_intent] 是待处理的非 null 意图，直接传给栈顶的
## [method MenuSession.handle_intent]。空栈没有可转发的会话，返回 NONE 且不发通知。[br]
## 会话返回 SUBMITTED 时转入 [_dispatch_submitted] 查找并执行动作。其他结果交由
## [_apply_result] 解释后返回，通常是原结果，成功切页时仍返回同一结果对象。
func _dispatch_to_active(p_intent: MenuIntent) -> MenuResult:
	var session: MenuSession = get_active_session()
	if session == null:
		return MenuResult.none()
	var result: MenuResult = session.handle_intent(p_intent)
	if result.kind == MenuResult.Kind.SUBMITTED:
		return _dispatch_submitted(session, result)
	return _apply_result(result)


## 为已提交条目解析并同步调用一次业务动作，再解释动作返回的结果。
##
## [param p_session] 是提交来源的活动会话。其 [member MenuSession.state] 为 null 时，
## 以 p_result.entry_id 和 ENTRY_NOT_FOUND 拒绝。否则从 state 中按条目标识取实际
## 条目引用，条目不存在也作相同拒绝。[br]
## [param p_result] 是会话返回的 SUBMITTED 结果。其 entry_id 同时用于查找条目、
## 解析动作和标识栈级动作错误。本方法不会重新派发该提交，也不重新确认焦点条目。[br]
## [member context] 为 null 时按找不到动作处理。否则用
## [method MenuContext.resolve_action] 按当前页面标识与条目标识解析：优先页面内动作。
## 没有有效页面动作时，回退到以条目标识为键的全局动作。无有效回调时以
## ACTION_NOT_FOUND 拒绝。[br]
## 有效回调同步调用一次，参数为当前上下文和上述实际条目。返回值不是 [MenuResult]
## 时以 INVALID_ACTION_RESULT 拒绝。是 REJECTED 时先发出 [signal action_rejected]，
## 再原样返回。其他种类交给 [_apply_result] 处理，不递归调用动作。[br]
## 上述校验失败产生的栈级拒绝会新建结果并发信号，不切页、不改变状态，也不复位重入锁。
func _dispatch_submitted(p_session: MenuSession, p_result: MenuResult) -> MenuResult:
	if p_session.state == null:
		return _reject_stack(p_result.entry_id, MenuResult.RejectionReason.ENTRY_NOT_FOUND)
	var entry: MenuEntryState = p_session.state.find_entry(p_result.entry_id)
	if entry == null:
		return _reject_stack(p_result.entry_id, MenuResult.RejectionReason.ENTRY_NOT_FOUND)
	var handler: Callable = Callable()
	if context != null:
		handler = context.resolve_action(p_session.state.page_id, p_result.entry_id)
	if not handler.is_valid():
		return _reject_stack(p_result.entry_id, MenuResult.RejectionReason.ACTION_NOT_FOUND)
	var action_result: Variant = handler.call(context, entry)
	if not action_result is MenuResult:
		return _reject_stack(
			p_result.entry_id,
			MenuResult.RejectionReason.INVALID_ACTION_RESULT,
		)
	var typed_result: MenuResult = action_result
	if typed_result.kind == MenuResult.Kind.REJECTED:
		action_rejected.emit(typed_result.entry_id, typed_result.reason)
	return _apply_result(typed_result)


## 解释会话或动作返回的结果，只对切页与返回类结果执行栈操作。
##
## [param p_result] 是要解释的结果，调用方保证非 null。按 kind 分派：PUSH 与 REPLACE
## 分别交给对应私有方法创建会话并切页，失败时返回新的 PAGE_NOT_FOUND 拒绝。
## POP 与 CANCEL_REQUESTED 仅在深度大于 1 时弹出栈顶一层，根会话不弹出。其余种类
## 不做栈操作。[br]
## 除 PUSH/REPLACE 创建失败外，返回值就是传入的 p_result。嵌套 POP 或
## CANCEL_REQUESTED 弹出时会按该结果发出活动会话变化、通用变化及
## [signal submenu_returned]。根会话的返回请求只透传，既不弹栈也不发栈通知。
func _apply_result(p_result: MenuResult) -> MenuResult:
	match p_result.kind:
		MenuResult.Kind.PUSH:
			return _push_result_page(p_result)
		MenuResult.Kind.REPLACE:
			return _replace_result_page(p_result)
		MenuResult.Kind.POP:
			if _sessions.size() > 1:
				_pop_active_session(p_result)
			return p_result
		MenuResult.Kind.CANCEL_REQUESTED:
			if _sessions.size() > 1:
				_pop_active_session(p_result)
			return p_result
	return p_result


## 按 PUSH 结果创建目标页面会话并压入栈顶，成功后透传该结果。
##
## [param p_result] 是动作返回的 PUSH 结果，从中读取目标 page_id、payload，并在
## 成功后原样返回。调用方不应传入其他种类或 null。[br]
## [member context] 为 null、[method MenuContext.create_session] 返回 null，或返回的
## 会话已在栈中时，以 p_result.page_id 和 PAGE_NOT_FOUND 拒绝：发出
## [signal action_rejected]、返回新拒绝结果，不改变栈。[br]
## 创建有效且未在栈中的会话时，断开原栈顶，追加并连接新会话，然后依次发
## [signal active_session_changed]、[signal changed]，返回原 p_result。旧会话保留为
## 下层，焦点不变。不发出 [signal submenu_returned]。
func _push_result_page(p_result: MenuResult) -> MenuResult:
	if context == null:
		return _reject_stack(p_result.page_id, MenuResult.RejectionReason.PAGE_NOT_FOUND)
	var session: MenuSession = context.create_session(p_result.page_id, p_result.payload)
	if session == null or _sessions.has(session):
		return _reject_stack(p_result.page_id, MenuResult.RejectionReason.PAGE_NOT_FOUND)
	var previous: MenuSession = get_active_session()
	if previous != null:
		_disconnect_session(previous)
	_sessions.append(session)
	_connect_session(session)
	_emit_active_session_changed(previous, session)
	return p_result


## 按 REPLACE 结果创建目标页面会话并替换栈顶，成功后透传该结果。
##
## [param p_result] 是动作返回的 REPLACE 结果，从中读取目标 page_id、payload，并在
## 成功后原样返回。调用方不应传入其他种类或 null。[br]
## [member context] 为 null、[method MenuContext.create_session] 返回 null，或返回的
## 会话已在栈中时，以 p_result.page_id 和 PAGE_NOT_FOUND 拒绝：发出
## [signal action_rejected]、返回新拒绝结果，不改变栈。[br]
## 创建有效且未在栈中的会话后，断开旧栈顶，用新会话原位替换末项并连接，然后依次发
## [signal active_session_changed]、[signal changed]，返回原 p_result。深度与下层
## 保持不变。旧栈顶被移出栈，不发出 [signal submenu_returned]。
func _replace_result_page(p_result: MenuResult) -> MenuResult:
	if context == null:
		return _reject_stack(p_result.page_id, MenuResult.RejectionReason.PAGE_NOT_FOUND)
	var session: MenuSession = context.create_session(p_result.page_id, p_result.payload)
	if session == null or _sessions.has(session):
		return _reject_stack(p_result.page_id, MenuResult.RejectionReason.PAGE_NOT_FOUND)
	var previous: MenuSession = get_active_session()
	_disconnect_session(previous)
	_sessions[_sessions.size() - 1] = session
	_connect_session(session)
	_emit_active_session_changed(previous, session)
	return p_result


## 弹出当前栈顶并通知活动变化，按传入结果决定是否发出子菜单返回通知。
##
## [param p_result] 是弹出所依据的结果。为 null 时只做弹出与栈通知，不发子菜单返回。
## 非 null 且弹出后仍有父会话时，读取 return_value 发出 [signal submenu_returned]。
## 仅当 kind 为 CANCEL_REQUESTED 时 cancelled 为 true，POP 等其他种类均为 false。
## 直接 [method pop] 传入 [method MenuResult.pop]，所以子会话弹出也发返回通知，且
## return_value 为 null、cancelled 为 false。[br]
## 调用方须保证栈非空且已获准修改。本方法不检查重入锁或深度。它断开旧栈顶、移除
## 末项，若还有下层则连接新栈顶，然后依次发 [signal active_session_changed]、
## [signal changed]。仅当 p_result、旧栈顶与新栈顶均非 null 时最后发
## [signal submenu_returned]。旧会话 state 为 null 时 child_page_id 为空标识。
func _pop_active_session(p_result: MenuResult = null) -> void:
	var previous: MenuSession = get_active_session()
	_disconnect_session(previous)
	_sessions.remove_at(_sessions.size() - 1)
	var current: MenuSession = get_active_session()
	if current != null:
		_connect_session(current)
	_emit_active_session_changed(previous, current)
	if p_result == null or previous == null or current == null:
		return
	var child_page_id: StringName = &""
	if previous.state != null:
		child_page_id = previous.state.page_id
	submenu_returned.emit(
		child_page_id,
		previous,
		current,
		p_result.return_value,
		p_result.kind == MenuResult.Kind.CANCEL_REQUESTED,
	)


## 在栈成员或栈顶已更新后，同步发出活动会话变化与通用变化通知。
##
## [param p_previous_session] 是变更前的活动会话，可为 null。[br]
## [param p_current_session] 是变更后的活动会话或 null。[br]
## 先发 [signal active_session_changed] 并传入两个参数，随后总会发出 [signal changed]。
## 本方法不修改栈、不检查重入锁。派发路径上调用时锁仍为 true。
func _emit_active_session_changed(
	p_previous_session: MenuSession,
	p_current_session: MenuSession,
) -> void:
	active_session_changed.emit(p_previous_session, p_current_session)
	changed.emit()


## 创建栈级拒绝结果、同步发出拒绝通知，然后返回该结果。
##
## [param p_entry_id] 写入结果的 entry_id 并原样传给 [signal action_rejected]。
## 调用方按场景传条目标识、目标页面标识或当前焦点标识。[br]
## [param p_reason] 写入结果的 reason 并原样传给 [signal action_rejected]。结果为
## 新建的 REJECTED [MenuResult]。本方法不修改栈或会话，不发 [signal changed]。
func _reject_stack(
	p_entry_id: StringName,
	p_reason: MenuResult.RejectionReason,
) -> MenuResult:
	var result: MenuResult = MenuResult.rejected(p_entry_id, p_reason)
	action_rejected.emit(p_entry_id, p_reason)
	return result


## 读取活动会话当前的焦点标识，供栈级 BUSY 拒绝使用。[br]
## 没有活动会话或其 [member MenuSession.state] 为 null 时返回空标识，否则返回
## [member MenuState.focus_id]。不验证条目是否可用，不修改状态，也不发通知。
func _get_active_focus_id() -> StringName:
	var session: MenuSession = get_active_session()
	if session == null or session.state == null:
		return &""
	return session.state.focus_id


## 连接会话对栈可见的三个信号，使其变化、焦点与拒绝通知可由栈转发。
##
## [param p_session] 是要连接的会话，调用方保证它非 null 且当前未连接。本方法连接
## [signal MenuSession.changed]、[signal MenuSession.focus_changed] 与
## [signal MenuSession.action_rejected]，不修改会话状态，也不发出栈通知。
func _connect_session(p_session: MenuSession) -> void:
	p_session.changed.connect(_on_session_changed)
	p_session.focus_changed.connect(_on_session_focus_changed)
	p_session.action_rejected.connect(_on_session_action_rejected)


## 断开会话在栈上注册的三个转发连接，不影响会话自身状态。
##
## [param p_session] 是要断开的会话，调用方保证它非 null。仅当各信号确有连接时分别
## 断开 changed、focus_changed 与 action_rejected。可重复调用而不报错，也不发栈通知。[br]
## 断开后该会话的变化不再影响栈监听者。再次成为栈顶时由 [_connect_session] 重连。
func _disconnect_session(p_session: MenuSession) -> void:
	if p_session.changed.is_connected(_on_session_changed):
		p_session.changed.disconnect(_on_session_changed)
	if p_session.focus_changed.is_connected(_on_session_focus_changed):
		p_session.focus_changed.disconnect(_on_session_focus_changed)
	if p_session.action_rejected.is_connected(_on_session_action_rejected):
		p_session.action_rejected.disconnect(_on_session_action_rejected)


## 接收已连接活动会话的 [signal MenuSession.changed]，原样发出 [signal changed]。
##
## 没有参数。不处理下层会话。在派发路径中同步转发时，栈的重入锁仍为 true。
func _on_session_changed() -> void:
	changed.emit()


## 接收活动会话的 [signal MenuSession.focus_changed]，同步转发为栈的同名信号。
##
## [param p_previous_id] 是会话传出的变化前焦点标识，从无焦点获得焦点时可为空。[br]
## [param p_current_id] 是会话传出的变化后焦点标识，清除或无可聚焦条目时可为空。[br]
## 不修改会话状态，也不解释标识。仅活动会话已连接，因此下层通知不会到达此处。
func _on_session_focus_changed(p_previous_id: StringName, p_current_id: StringName) -> void:
	focus_changed.emit(p_previous_id, p_current_id)


## 接收活动会话的 [signal MenuSession.action_rejected] 并原样转发为栈的
## [signal action_rejected]，不修改会话或栈。
##
## [param p_entry_id] 是会话拒绝关联的条目标识，可为空。[br]
## [param p_reason] 是会话给出的具体拒绝原因，原样转发。不补发变化通知。
func _on_session_action_rejected(
	p_entry_id: StringName,
	p_reason: MenuResult.RejectionReason,
) -> void:
	action_rejected.emit(p_entry_id, p_reason)
