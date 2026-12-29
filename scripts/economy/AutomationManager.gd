extends Node

## Automation Manager - Handles all purchasable upgrades and passive income
## Phase 1: Studio Assistant (passive income generator)

# Studio Assistant state
var studio_assistant_active: bool = false
var assistant_timer: float = 0.0
var assistant_payout_accumulated: int = 0  # grows each cycle based on visitor count
var assistant_style: String = "studio"  # how the assistant paints its wall, see ASSISTANT_STYLES

# Studio Assistant constants
const ASSISTANT_COST: int = 2000
const ASSISTANT_INTERVAL: float = 300.0  # 5 minutes in seconds
const ASSISTANT_PAYOUT: int = 100  # $100 base per painting
const VISITOR_BONUS_PER_CYCLE: int = 5   # $ added to accumulated bonus per visitor per cycle
const ASSISTANT_MAX_BONUS: int = 150     # cap: ASSISTANT_PAYOUT * 10 * 0.15
## Painting styles, in the order the Psy Wheel steps through them:
## studio = the autoplay bot's studio rounds, hall_of_fame = the bot's style
## before that (branch autoplay-painter-v1), random = random stickers anywhere
const ASSISTANT_STYLES: Array[String] = ["studio", "hall_of_fame", "random", "aerial_map"]
## The player can ask the assistant in chat to speed up or slow down his sticker
## pace for a while (zack 2026-12-29). Each step doubles or halves it.
const PACE_STEP: float = 2.0            # how much one "faster" or "slower" changes the pace (2 = twice as fast / half as fast)
const PACE_MAX_STEPS: int = 2           # most steps either way ("even faster" stacks up to this)
const PACE_SECONDS: float = 300.0       # how long a pace change lasts before he goes back to his visitor pace (5 minutes)
var _pace_steps: int = 0                # + faster, - slower; not saved, it's only for a few minutes
var _pace_until_msec: int = 0

# Audio
@export var payout_sound: AudioStream  # Sound played when assistant completes painting
var audio_player: AudioStreamPlayer = null

# Signals
signal assistant_purchased
signal assistant_payout(amount: int)
signal assistant_progress(time_remaining: float, progress_percent: float)
signal assistant_style_changed(style: String)
signal assistant_pace_changed

func _ready():
	print("AutomationManager: Initialized")

	# Create audio player for payout sounds
	if payout_sound:
		audio_player = AudioStreamPlayer.new()
		audio_player.name = "AssistantAudio"
		audio_player.bus = "SFX"
		add_child(audio_player)

func _process(delta: float):
	if studio_assistant_active:
		_tick_assistant(delta)

func _tick_assistant(delta: float):
	"""Tick the assistant timer and generate payouts"""
	assistant_timer += delta

	# Emit progress signal for UI updates
	var time_remaining = ASSISTANT_INTERVAL - assistant_timer
	var progress_percent = (assistant_timer / ASSISTANT_INTERVAL) * 100.0
	assistant_progress.emit(time_remaining, progress_percent)

	# Check if painting is complete
	if assistant_timer >= ASSISTANT_INTERVAL:
		_complete_assistant_painting()
		assistant_timer = 0.0  # Reset timer

func _complete_assistant_painting():
	"""Complete one assistant painting and award money"""
	if not has_node("/root/EconomyManager"):
		push_error("AutomationManager: EconomyManager not found!")
		return

	var actual_payout = ASSISTANT_PAYOUT + assistant_payout_accumulated
	EconomyManager.add_money(actual_payout, "studio_assistant")
	assistant_payout.emit(actual_payout)

	var visitor_count: int = 0
	if has_node("/root/WorldStateManager"):
		visitor_count = WorldStateManager.get_gallery_visitor_count()
	assistant_payout_accumulated = min(assistant_payout_accumulated + visitor_count * VISITOR_BONUS_PER_CYCLE, ASSISTANT_MAX_BONUS)

	print("AutomationManager: Studio Assistant +$%d (bonus: $%d/$%d)" % [actual_payout, assistant_payout_accumulated, ASSISTANT_MAX_BONUS])

	# Play payout sound
	if payout_sound and audio_player:
		audio_player.stream = payout_sound
		audio_player.play()

func can_purchase_assistant() -> bool:
	"""Check if player can afford studio assistant"""
	if studio_assistant_active:
		return false  # Already purchased

	if not has_node("/root/EconomyManager"):
		return false

	return EconomyManager.get_money() >= ASSISTANT_COST

func purchase_studio_assistant() -> bool:
	"""Purchase the studio assistant upgrade"""
	if not can_purchase_assistant():
		push_warning("AutomationManager: Cannot purchase studio assistant (insufficient funds)")
		return false

	if not has_node("/root/EconomyManager"):
		return false

	# Spend money
	if not EconomyManager.spend_money(ASSISTANT_COST, "studio_assistant_purchase"):
		return false

	# Activate assistant
	studio_assistant_active = true
	assistant_timer = 0.0

	print("AutomationManager: Studio Assistant purchased! Passive income active.")
	assistant_purchased.emit()

	if SteamManager:
		SteamManager.unlock_achievement("ACH_STUDIO_ASSISTANT")

	return true

func get_assistant_status() -> Dictionary:
	"""Get current assistant status for UI display"""
	return {
		"active": studio_assistant_active,
		"cost": ASSISTANT_COST,
		"interval": ASSISTANT_INTERVAL,
		"payout": ASSISTANT_PAYOUT,
		"time_remaining": ASSISTANT_INTERVAL - assistant_timer if studio_assistant_active else 0.0,
		"progress_percent": (assistant_timer / ASSISTANT_INTERVAL) * 100.0 if studio_assistant_active else 0.0
	}

func change_assistant_pace(change: String) -> bool:
	"""Apply a pace request from the assistant chat: "faster", "slower" or
	"normal". Returns true if it was applied."""
	match change:
		"faster": _pace_steps = clampi(get_assistant_pace_steps() + 1, -PACE_MAX_STEPS, PACE_MAX_STEPS)
		"slower": _pace_steps = clampi(get_assistant_pace_steps() - 1, -PACE_MAX_STEPS, PACE_MAX_STEPS)
		"normal": _pace_steps = 0
		_: return false
	_pace_until_msec = Time.get_ticks_msec() + int(PACE_SECONDS * 1000.0) if _pace_steps != 0 else 0
	assistant_pace_changed.emit()
	return true

func get_assistant_pace_steps() -> int:
	"""Steps faster (+) or slower (-) the player asked for, 0 once it ran out."""
	if _pace_steps != 0 and Time.get_ticks_msec() >= _pace_until_msec:
		_pace_steps = 0
	return _pace_steps

func get_assistant_pace_seconds_left() -> float:
	if get_assistant_pace_steps() == 0:
		return 0.0
	return (_pace_until_msec - Time.get_ticks_msec()) / 1000.0

func get_assistant_pace_factor() -> float:
	"""Multiply the sticker interval by this (0.5 = twice as fast)."""
	return pow(PACE_STEP, -get_assistant_pace_steps())

func next_assistant_style() -> String:
	"""Step to the next painting style. The assistant switches on its next sticker."""
	var i := ASSISTANT_STYLES.find(assistant_style)
	assistant_style = ASSISTANT_STYLES[(i + 1) % ASSISTANT_STYLES.size()]
	assistant_style_changed.emit(assistant_style)
	return assistant_style

func is_assistant_active() -> bool:
	"""Check if studio assistant is active"""
	return studio_assistant_active

# ============================================================================
# Save/Load Support
# ============================================================================

func get_save_data() -> Dictionary:
	"""Get automation state for saving"""
	return {
		"studio_assistant_active": studio_assistant_active,
		"assistant_timer": assistant_timer,
		"assistant_payout_accumulated": assistant_payout_accumulated,
		"assistant_style": assistant_style
	}

func load_save_data(data: Dictionary):
	"""Load automation state from save"""
	studio_assistant_active = data.get("studio_assistant_active", false)
	assistant_timer = data.get("assistant_timer", 0.0)
	assistant_payout_accumulated = data.get("assistant_payout_accumulated", 0)
	assistant_style = data.get("assistant_style", "studio")
	if not assistant_style in ASSISTANT_STYLES:
		assistant_style = "studio"

	if studio_assistant_active:
		print("AutomationManager: Studio Assistant restored (%.1fs until next payout)" % (ASSISTANT_INTERVAL - assistant_timer))
		assistant_purchased.emit()

func clear_state():
	"""Reset all automation state (called on new game)"""
	studio_assistant_active = false
	assistant_timer = 0.0
	assistant_payout_accumulated = 0
	assistant_style = "studio"
	print("AutomationManager: State cleared")
