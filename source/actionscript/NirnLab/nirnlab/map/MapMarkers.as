// NirnLab's markers on the SkyUI world map: the player's pins, the marker card with its comment feed, and what a
// press on the map means for them. A press on a pin or a location opens its card, a press on empty ground starts
// a new marker there. The view stays off until the game calls init, so the map works as before without NirnLab.
//
// The view asks the game for every change and shows only what the game sends back (NirnLabPlugin,
// MapMarkersController). The protocol:
//
// View -> game, GameDelegate calls. The answer to an Open* or PlaceDraft call arrives before the call returns.
//   NirnLab_Map_OpenLocation(index)                  SkyUI marker clip index -> showCard
//   NirnLab_Map_OpenMarker(id)                       player marker id -> showCard
//   NirnLab_Map_PlaceDraft(x, y)                     stage point -> draft pin, then showCard
//   NirnLab_Map_CancelDraft()                        the new marker's card closed
//   NirnLab_Map_CreateMarker(request, name, comment) from the draft
//   NirnLab_Map_AddComment(request, key, text)
//   NirnLab_Map_DeleteMarker(request, key)
//   NirnLab_Map_TextInput(focused)                   a card field took or lost the keyboard
// Requests carry the view's request id; each is answered once with onRequestDone or onRequestFailed.
//
// Game -> view, methods of _root.WorldMap.nirnlabMarkers:
//   init(config)                      {maxNameLength, maxCommentLength, locationFinder, language}; locationFinder
//                                     false takes SkyUI's Find Location out of the map; language: sLanguage:General
//   showCard(card)                    {kind, key, title, location, discovered, faction, canDelete, comments}
//   setComments(key, comments)        a marker's comments changed
//   onRequestDone(request, result)    {card} created, {removed: true} deleted, {} comment added
//   onRequestFailed(request, reason)  enterName, enterComment, nameTooLong, commentTooLong, rejected, unavailable
//   setMarkers(markers, draft)        player markers of the shown world space: [{id, name}]; draft: a pin is placed
//   markerPositions, refreshMarkers() [shown, x, y] per marker, then the draft, written every frame
//   wheel(delta), cancel()            input the map does not pass to its movie; true if the view took it
//
// kind is "location" (key: form key, title: marker name, location: SkyUI clip index, discovered, faction:
// "stormcloaks", "imperial", "contested" or none), "user" (key: player marker id, title: marker name) or
// "new" (key: world space); comments: [{id, author, text, time}], oldest first.
class nirnlab.map.MapMarkers
{
  /* CONSTANTS */

	private static var DRAG_THRESHOLD = 5;
	private static var LOCATION_HIT_RADIUS = 14;
	private static var LOCATION_TYPE_END = 60;

  /* PUBLIC VARIABLES */

	public var markerPositions: Array;

  /* PRIVATE VARIABLES */

	private var _menu: Object;
	private var _pins: nirnlab.map.MarkerPins;
	private var _card: nirnlab.map.MarkerCard;

	private var _pressX: Number;
	private var _pressY: Number;
	private var _pressed: Boolean = false;
	// The press opened another location's card: dragging the map from it closes the card again.
	private var _openedOnPress: Boolean = false;

  /* INITIALIZATION */

	// a_menu: the world map's Map.MapMenu.
	public function MapMarkers(a_menu: Object)
	{
		this._menu = a_menu;
	}

  /* PUBLIC FUNCTIONS */

	public function init(a_config: Object)
	{
		// The card's texts fall back to the game language (skyui.util.Translator); set before the card is built.
		if (a_config.language != undefined)
			skyui.util.Translator.setFallbackLanguage(a_config.language);
		if (this._card == undefined) {
			this._pins = new nirnlab.map.MarkerPins(_root);
			this.markerPositions = this._pins.positions;
			// The card stays above the pins.
			var cardClip: MovieClip = _root.createEmptyMovieClip("NirnLabMarkerCard", _root.getNextHighestDepth());
			this._card = new nirnlab.map.MarkerCard(cardClip, this._pins);
			Mouse.addListener(this);
		}
		this._card.setConfig(a_config);
		this._menu.setLocationFinderEnabled(a_config.locationFinder != false);
	}

	public function showCard(a_card: Object)
	{
		this._card.showCard(a_card);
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

	public function setMarkers(a_markers: Array, a_hasDraft: Boolean)
	{
		this._pins.setMarkers(a_markers, a_hasDraft);
	}

	public function refreshMarkers()
	{
		this._pins.refresh();
	}

	public function wheel(a_delta: Number)
	{
		return this._card != undefined && this._card.wheel(a_delta);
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
		if (this._card.isShown())
			this._card.close();
		else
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

	public static function callGame(a_method: String, a_args: Array)
	{
		gfx.io.GameDelegate.call(a_method, a_args);
	}

  /* PRIVATE FUNCTIONS */

	private function onMouseMove()
	{
		if (this._pressed && this._openedOnPress &&
			(Math.abs(_root._xmouse - this._pressX) > nirnlab.map.MapMarkers.DRAG_THRESHOLD || Math.abs(_root._ymouse - this._pressY) > nirnlab.map.MapMarkers.DRAG_THRESHOLD)) {
			this._openedOnPress = false;
			this._card.close();
		}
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
