// NirnLab's markers on the SkyUI world map: the player's pins, the marker card with its comment feed, and what a
// press on the map means for them. A press on a pin or a location opens its card, a press on empty ground starts
// a new marker there. The view stays off until the game calls initializeView.
//
// The view asks the game for every change and shows only what the game sends back (NirnLabPlugin,
// MapMarkersController). The protocol:
//
// View -> game, GameDelegate calls. An Open* or PlaceDraft call is answered with the card, or not at all.
//   NirnLab_Map_OpenLocation(index)                  SkyUI marker clip index -> card
//   NirnLab_Map_OpenMarker(id)                       player marker id -> card
//   NirnLab_Map_PlaceDraft(x, y)                     stage point -> SetPins with the draft pin, then the card
//   NirnLab_Map_CancelDraft()                        the new marker's card closed
//   NirnLab_Map_CreateMarker(request, name, comment) from the draft
//   NirnLab_Map_AddComment(request, key, text)
//   NirnLab_Map_DeleteMarker(request, key)
//   NirnLab_Map_TextInput(focused)                   a card field took or lost the keyboard
//   NirnLab_Map_HoldWheel(held)                      the open card is under the cursor: the wheel comes to the
//                                                    movie instead of zooming the map
// Requests carry the view's request id; each is answered once with onRequestDone or onRequestFailed.
//
// Game -> view, GameDelegate callbacks:
//   NirnLab_Map_SetComments(key, comments)         a marker's comments changed
//   NirnLab_Map_RequestDone(request, result)       {card} created, {removed: true} deleted, {} comment added
//   NirnLab_Map_RequestFailed(request, reason)     enterName, enterComment, nameTooLong, commentTooLong, rejected, unavailable
//   NirnLab_Map_SetPins(markers, draft)             [{id, name}] for the current world space, plus the draft flag
//   NirnLab_Map_RefreshPins(positions)              flat [shown, x, y] tuples per pin, then the draft
//   NirnLab_Map_SetFactionStates(states)            flat [index, state] pairs for the tinted location markers
// Direct calls to _root.WorldMap.nirnlabMarkers have return values. initializeView(config) confirms setup
// ({maxNameLength, maxCommentLength, locationFinder, language}); cancel() reports whether it took Escape.
//
// A card is {kind, key, title, location, discovered, faction, canDelete, comments};
// kind is "location" (key: form key, title: marker name, location: SkyUI clip index, discovered, faction:
// Map.MapMarker.FACTION_*), "user" (key: player marker id, title: marker name) or
// "new" (key: world space); comments: [{id, author, text, time}], oldest first.
class nirnlab.map.MapMarkers
{
  /* CONSTANTS */

	private static var DRAG_THRESHOLD = 5;
	private static var LOCATION_HIT_RADIUS = 14;
	private static var LOCATION_TYPE_END = 60;

  /* PRIVATE VARIABLES */

	private var _menu: Object;
	private var _pins: nirnlab.map.MarkerPins;
	private var _card: nirnlab.map.MarkerCard;
	private var _factionStates: Array;
	private var _factionTicker: MovieClip;

	private var _pressX: Number;
	private var _pressY: Number;
	private var _pressed: Boolean = false;
	// The press opened another location's card: dragging the map from it closes the card again.
	private var _openedOnPress: Boolean = false;
	private var _hoverIndex: Number;

  /* INITIALIZATION */

	// a_menu: the world map's Map.MapMenu.
	public function MapMarkers(a_menu: Object)
	{
		this._menu = a_menu;
		this._factionStates = [];
		gfx.io.GameDelegate.addCallBack("NirnLab_Map_SetComments", this, "setComments");
		gfx.io.GameDelegate.addCallBack("NirnLab_Map_RequestDone", this, "onRequestDone");
		gfx.io.GameDelegate.addCallBack("NirnLab_Map_RequestFailed", this, "onRequestFailed");
		gfx.io.GameDelegate.addCallBack("NirnLab_Map_SetPins", this, "setPins");
		gfx.io.GameDelegate.addCallBack("NirnLab_Map_RefreshPins", this, "refreshPins");
		gfx.io.GameDelegate.addCallBack("NirnLab_Map_SetFactionStates", this, "setFactionStates");
	}

  /* PUBLIC FUNCTIONS */

	public function initializeView(a_config: Object)
	{
		// The card's texts fall back to the game language (skyui.util.Translator); set before the card is built.
		if (a_config.language != undefined)
			skyui.util.Translator.setFallbackLanguage(a_config.language);
		if (this._card == undefined) {
			this._pins = new nirnlab.map.MarkerPins(_root);
			// The card stays above the pins.
			var cardClip: MovieClip = _root.createEmptyMovieClip("NirnLabMarkerCard", _root.getNextHighestDepth());
			this._card = new nirnlab.map.MarkerCard(cardClip, this._pins);
			Mouse.addListener(this);
		}
		this._card.setConfig(a_config);
		this._menu.setLocationFinderEnabled(a_config.locationFinder != false);
		if (this._factionStates.length != 0)
			this.setFactionStates([]);
		return true;
	}

	public function setComments(a_key: String, a_comments: Array)
	{
		this._card.setComments(a_key, a_comments);
	}

	public function onRequestDone(a_request: Number, a_result: Object)
	{
		this._card.onRequestDone(a_request, a_result);
	}

	public function onRequestFailed(a_request: Number, a_reason: String)
	{
		this._card.onRequestFailed(a_request, a_reason);
	}

	public function setPins(a_markers: Array, a_hasDraft: Boolean)
	{
		this._pins.setMarkers(a_markers, a_hasDraft);
	}

	public function refreshPins(a_positions: Array)
	{
		this._pins.refresh(a_positions);
	}

	public function setFactionStates(a_states: Array)
	{
		var active: Object = {};
		var i: Number;
		for (i = 0; i < a_states.length; i += 2)
			active[a_states[i]] = true;

		var markers: Array = this._menu._markerList;
		for (i = 0; i < this._factionStates.length; i += 2) {
			var index: Number = this._factionStates[i];
			var marker: Map.MapMarker = markers[index];
			if (!active[index] && marker != undefined)
				marker.applyFactionColor(Map.MapMarker.FACTION_NEUTRAL, 1);
		}
		this._factionStates = a_states;
		if (a_states.length == 0) {
			this._factionTicker.removeMovieClip();
			this._factionTicker = undefined;
		} else {
			if (this._factionTicker == undefined) {
				this._factionTicker = _root.createEmptyMovieClip("NirnLabFactionTicker", _root.getNextHighestDepth());
				this._factionTicker.onEnterFrame = mx.utils.Delegate.create(this, this.refreshFactionColors);
			}
			this.refreshFactionColors();
		}
	}

	public function cancel()
	{
		return this._card != undefined && this._card.cancel();
	}

	// MapMenu.onMouseDown: true if the press was taken here and goes no further.
	public function onMapPress()
	{
		if (this._card == undefined)
			return false;
		var x: Number = _root._xmouse;
		var y: Number = _root._ymouse;
		this._pressed = true;
		this._openedOnPress = false;
		this._pressX = x;
		this._pressY = y;
		if (!nirnlab.map.MapMarkers.isWorldMap())
			return false;
		if (this._card.underMouse())
			return true;
		if (_root.bottomBar.hitTest(x, y, true))
			return false;
		var id: String = this._pins.markerAt(x, y);
		if (id != undefined)
			return this._card.openMarker(id);
		var index: Number = this.locationAt(x, y);
		if (index != undefined) {
			var other: Boolean = !this._card.showsLocation(index);
			if (this._card.openLocation(index)) {
				this._openedOnPress = other;
				return true;
			}
			return false;
		}
		var openCard: Boolean = this._card.isShown() && !this._card.isPreview();
		if (this._card.isShown())
			this._card.close();
		if (!openCard)
			this._card.placeDraft(x, y);
		return false;
	}

	// MapMarker.MarkerClick, e.g. when the game clicks the marker under the cursor: true if it opened the card.
	public function onMarkerClick(a_index: Number)
	{
		return this._card != undefined && nirnlab.map.MapMarkers.isWorldMap() && this._card.openLocation(a_index);
	}

	// SkyUI uses this state for both the local map and the location finder.
	public static function isWorldMap()
	{
		var state: Number = _root.localMapFader.MapClip._state;
		return _root.locationFinderFader != undefined && (state == undefined || state == 0);
	}

	// a_scope[a_callBack] gets the game's answer, if any, before the call returns.
	public static function callGame(a_method: String, a_args: Array, a_scope: Object, a_callBack: String)
	{
		gfx.io.GameDelegate.call(a_method, a_args, a_scope, a_callBack);
	}

  /* PRIVATE FUNCTIONS */

	private function refreshFactionColors()
	{
		var markers: Array = this._menu._markerList;
		var pulse: Number = 1 + 0.4 * (1 + Math.sin(getTimer() * 0.003));
		for (var i: Number = 0; i < this._factionStates.length; i += 2) {
			var marker: Map.MapMarker = markers[this._factionStates[i]];
			if (marker != undefined && marker.markerType > 0 && marker.markerType < nirnlab.map.MapMarkers.LOCATION_TYPE_END)
				marker.applyFactionColor(this._factionStates[i + 1], pulse);
		}
	}

	private function onMouseMove()
	{
		if (this._pressed && this._openedOnPress &&
			(Math.abs(_root._xmouse - this._pressX) > nirnlab.map.MapMarkers.DRAG_THRESHOLD || Math.abs(_root._ymouse - this._pressY) > nirnlab.map.MapMarkers.DRAG_THRESHOLD)) {
			this._openedOnPress = false;
			this._card.close();
		}
		if (this._pressed || !nirnlab.map.MapMarkers.isWorldMap() ||
			(this._card.isOpen() && !this._card.isPreview()))
			return;
		var x: Number = _root._xmouse;
		var y: Number = _root._ymouse;
		var index: Number;
		if (!_root.bottomBar.hitTest(x, y, true) && this._pins.markerAt(x, y) == undefined)
			index = this.locationAt(x, y);
		if (this._card.overPreview() || (index != undefined && this._card.showsLocation(index)))
			return;
		if (this._card.isPreview())
			this._card.close();
		if (index != undefined && index != this._hoverIndex)
			this._card.previewLocation(index);
		this._hoverIndex = index;
	}

	private function onMouseUp()
	{
		this._pressed = false;
		this._openedOnPress = false;
	}

	// Index of the closest location marker SkyUI draws near a stage point.
	private function locationAt(a_x: Number, a_y: Number)
	{
		var clips: MovieClip = this._menu._markerContainer;
		var markers: Array = this._menu._markerList;
		if (clips == undefined || !clips._visible)
			return undefined;
		var x: Number = a_x - clips._x;
		var y: Number = a_y - clips._y;
		var closest: Number = nirnlab.map.MapMarkers.LOCATION_HIT_RADIUS * nirnlab.map.MapMarkers.LOCATION_HIT_RADIUS;
		var found: Number;
		for (var i: Number = 0; i < markers.length; i++) {
			var marker: MovieClip = markers[i];
			if (marker == undefined || !marker._visible || !(marker.markerType > 0) || marker.markerType >= nirnlab.map.MapMarkers.LOCATION_TYPE_END)
				continue;
			var dx: Number = marker._x - x;
			var dy: Number = marker._y - y;
			if (dx * dx + dy * dy < closest) {
				closest = dx * dx + dy * dy;
				found = marker.index;
			}
		}
		return found;
	}
}
