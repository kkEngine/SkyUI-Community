// The marker card on the world map. Every action is a request to the game (NirnLab_Map_*); the card shows
// only what the game sends back, nothing is added before the game confirms it.
class nirnlab.map.MarkerCard
{
  /* CONSTANTS */

	private static var WIDTH = 310;
	private static var HEIGHT = 366;
	private static var MARGIN = 8;
	private static var BOTTOM_BAR = 48;
	private static var MARKER_GAP = 23;
	// The card sits this far right of a player pin, clear of the pin's label.
	private static var PIN_OFFSET = 50;
	private static var ESCAPE = 1;

	// Card kinds of the protocol with the game (see nirnlab.map.MapMarkers).
	private static var LOCATION = "location";
	private static var USER = "user";
	private static var NEW = "new";

	// Request failures the game reports, and their texts.
	private static var REASONS = {
		enterName: "$NirnLab_MarkerEnterName",
		enterComment: "$NirnLab_MarkerEnterComment",
		nameTooLong: "$NirnLab_MarkerNameTooLong",
		commentTooLong: "$NirnLab_MarkerCommentTooLong",
		rejected: "$NirnLab_MarkerRejected",
		unavailable: "$NirnLab_MarkerUnavailable"
	};
	// Text of each faction state (Map.MapMarker.FACTION_*); neutral has none.
	private static var FACTIONS = [
		undefined,
		"$NirnLab_MarkerStormcloaks",
		"$NirnLab_MarkerImperial",
		"$NirnLab_MarkerContested",
		"$NirnLab_MarkerContested"
	];

  /* PRIVATE VARIABLES */

	private var _clip: MovieClip;
	private var _pins: nirnlab.map.MarkerPins;
	private var _title: TextField;
	private var _details: TextField;
	private var _feed: nirnlab.map.CommentFeed;
	private var _input: TextField;
	private var _status: TextField;
	private var _send: MovieClip;
	private var _remove: MovieClip;
	private var _closeButton: MovieClip;

	// The shown marker: kind is LOCATION, USER or NEW, undefined while the card is closed.
	private var _kind: String;
	private var _key: String;
	private var _location: Number;
	private var _canDelete: Boolean;
	// The request waiting for the game's answer.
	private var _request: Number;
	private var _nextRequest: Number = 0;

	private var _anchor: MovieClip;
	private var _point: Object;
	// Where the card may stand, from the stage's visible rect.
	private var _left: Number;
	private var _top: Number;
	private var _right: Number;
	private var _bottom: Number;

  /* INITIALIZATION */

	public function MarkerCard(a_clip: MovieClip, a_pins: nirnlab.map.MarkerPins)
	{
		this._clip = a_clip;
		this._pins = a_pins;
		this._clip._visible = false;
		this._point = {x: 0, y: 0};

		var background: MovieClip = this._clip.createEmptyMovieClip("background", 1);
		nirnlab.map.MarkerCard.panel(background, nirnlab.map.MarkerCard.WIDTH, nirnlab.map.MarkerCard.HEIGHT, 0x131A1C);
		// Takes the press so that it does not reach the pins and markers under the card.
		background.onPress = function() {};
		background.useHandCursor = false;

		this._title = this.field("title", 2, 14, 10, 282, 52, 24);
		this._details = this.field("details", 3, 14, 63, 281, 42, 17);
		var feedLabel: TextField = this.field("feedLabel", 4, 14, 107, 281, 22, 18);
		var feedFrame: MovieClip = this._clip.createEmptyMovieClip("feedFrame", 5);
		feedFrame._x = 14;
		feedFrame._y = 132;
		nirnlab.map.MarkerCard.panel(feedFrame, 281, 109, 0x232B2C);
		this._feed = new nirnlab.map.CommentFeed(this._clip, 6, 16, 132, 279, 109);
		this._input = this.field("comment", 8, 14, 250, 281, 43, 18);
		this._status = this.field("status", 9, 14, 294, 281, 34, 16);
		this._send = this.button("save", 10, 14, "onSend");
		this._remove = this.button("remove", 11, 134, "onRemove");
		this._closeButton = this.button("close", 12, 0, "onClose");

		feedLabel.text = nirnlab.map.MarkerCard.translate("$NirnLab_MarkerComments");
		nirnlab.map.MarkerCard.label(this._send, nirnlab.map.MarkerCard.translate("$NirnLab_MarkerSend"), null);
		nirnlab.map.MarkerCard.label(this._remove, nirnlab.map.MarkerCard.translate("$NirnLab_MarkerDelete"), null);
		nirnlab.map.MarkerCard.label(this._closeButton, nirnlab.map.MarkerCard.translate("$NirnLab_MarkerClose"), {keyCode: nirnlab.map.MarkerCard.ESCAPE});
		this._closeButton._x = nirnlab.map.MarkerCard.WIDTH - 14 - this._closeButton._width;

		this.bindInput(this._title);
		this.bindInput(this._input);
		var card: nirnlab.map.MarkerCard = this;
		this._pins.onMarkersChanged = function() { card.onMarkersChanged(); };
		this.onResize();
		Stage.addListener(this);
	}

  /* PUBLIC FUNCTIONS */

	// a_config: {maxNameLength, maxCommentLength}.
	public function setConfig(a_config: Object)
	{
		this._title.maxChars = a_config.maxNameLength;
		this._input.maxChars = a_config.maxCommentLength;
	}

	// Asks the game for a location's card; true if it is shown.
	public function openLocation(a_index: Number)
	{
		if (!this.showsLocation(a_index))
			nirnlab.map.MapMarkers.callGame("NirnLab_Map_OpenLocation", [a_index], this, "showCard");
		return this.showsLocation(a_index);
	}

	public function showsLocation(a_index: Number)
	{
		return this._kind == nirnlab.map.MarkerCard.LOCATION && this._location == a_index;
	}

	// Asks the game for a player marker's card; true if it is shown.
	public function openMarker(a_id: String)
	{
		if (this._kind != nirnlab.map.MarkerCard.USER || this._key != a_id)
			nirnlab.map.MapMarkers.callGame("NirnLab_Map_OpenMarker", [a_id], this, "showCard");
		return this._kind == nirnlab.map.MarkerCard.USER && this._key == a_id;
	}

	// Asks the game to start a new marker under a stage point.
	public function placeDraft(a_x: Number, a_y: Number)
	{
		nirnlab.map.MapMarkers.callGame("NirnLab_Map_PlaceDraft", [a_x, a_y], this, "showCard");
	}

	public function isOpen()
	{
		return this._kind != undefined;
	}

	// Open and next to its marker; an open card hides while its marker is off the map.
	public function isShown()
	{
		return this.isOpen() && this._clip._visible;
	}

	public function close()
	{
		if (this._kind == nirnlab.map.MarkerCard.NEW)
			nirnlab.map.MapMarkers.callGame("NirnLab_Map_CancelDraft", []);
		this.hide();
	}

	// Escape: true if the card took it.
	public function cancel()
	{
		if (!this.isOpen())
			return false;
		this.close();
		return true;
	}

	// a_data: {kind, key, title, location, discovered, faction, canDelete, comments}, see nirnlab.map.MapMarkers.
	public function showCard(a_data: Object)
	{
		this.blur();
		this._kind = a_data.kind;
		this._key = a_data.key;
		this._location = a_data.location;
		this._canDelete = a_data.canDelete;
		this._request = undefined;
		this._anchor = undefined;
		if (this._kind == nirnlab.map.MarkerCard.NEW) {
			this._title.text = nirnlab.map.MarkerCard.translate("$NirnLab_MarkerNewName");
			this._details.text = nirnlab.map.MarkerCard.translate("$NirnLab_MarkerNewDetails");
		} else if (this._kind == nirnlab.map.MarkerCard.USER) {
			this._title.text = a_data.title;
			this._details.text = nirnlab.map.MarkerCard.translate("$NirnLab_MarkerPlayer");
		} else {
			this._title.text = a_data.title;
			var details: String = nirnlab.map.MarkerCard.translate(a_data.discovered ? "$NirnLab_MarkerDiscovered" : "$NirnLab_MarkerUndiscovered");
			if (nirnlab.map.MarkerCard.FACTIONS[a_data.faction] != undefined)
				details += "\n" + nirnlab.map.MarkerCard.translate(nirnlab.map.MarkerCard.FACTIONS[a_data.faction]);
			this._details.text = details;
		}
		this._input.text = "";
		this._status.text = "";
		this._remove._visible = this._canDelete;
		this.setPending(false);
		this.showComments(a_data.comments);
		var card: nirnlab.map.MarkerCard = this;
		this._clip.onEnterFrame = function() { card.follow(); };
		this.follow();
	}

	public function setComments(a_key: String, a_comments: Array)
	{
		if (this._kind != undefined && this._kind != nirnlab.map.MarkerCard.NEW && a_key == this._key)
			this.showComments(a_comments);
	}

	// The map does not pass the wheel to its movie; the game asks the card first. Returns whether the
	// card is under the cursor and takes the wheel (delta 0 only asks).
	public function wheel(a_delta: Number)
	{
		if (!this.underMouse())
			return false;
		if (a_delta != 0 && this._feed.contains(_root._xmouse, _root._ymouse))
			this._feed.scroll(a_delta);
		return true;
	}

	// a_result: {card} for a created marker, {removed: true} for a deleted one, {} for an added comment.
	public function onRequestDone(a_id: Number, a_result: Object)
	{
		if (a_id != this._request)
			return;
		this._request = undefined;
		if (a_result.card != undefined) {
			this.showCard(a_result.card);
			this._status.text = nirnlab.map.MarkerCard.translate("$NirnLab_MarkerAdded");
		} else if (a_result.removed) {
			this.hide();
		} else {
			this._input.text = "";
			this.setPending(false);
			this._status.text = nirnlab.map.MarkerCard.translate("$NirnLab_MarkerCommentAdded");
		}
	}

	// a_reason: a key of REASONS.
	public function onRequestFailed(a_id: Number, a_reason: String)
	{
		if (a_id != this._request)
			return;
		this._request = undefined;
		this.setPending(false);
		this.showReason(a_reason);
	}

	public function underMouse()
	{
		return this._clip._visible && this._clip.background.hitTest(_root._xmouse, _root._ymouse, true);
	}

	// A text field for game and player text: it is never taken for a translation key.
	public static function addText(a_parent: MovieClip, a_name: String, a_depth: Number, a_x: Number, a_y: Number,
		a_width: Number, a_height: Number, a_size: Number)
	{
		a_parent.createTextField(a_name, a_depth, a_x, a_y, a_width, a_height);
		var text: TextField = a_parent[a_name];
		text.setNewTextFormat(new TextFormat("$EverywhereFont", a_size, 0xEEE9DC));
		text.selectable = false;
		text.noTranslate = true;
		return text;
	}

  /* PRIVATE FUNCTIONS */

	// The card's texts: SkyUI's translation files, or Translator's fallbacks when SkyUI's plugin is not loaded
	// (the game reads translation files only for loaded plugins).
	private static function translate(a_key: String)
	{
		return skyui.util.Translator.translate(a_key);
	}

	private function showComments(a_comments: Array)
	{
		this._feed.setComments(a_comments, nirnlab.map.MarkerCard.translate("$NirnLab_MarkerNoComments"), nirnlab.map.MarkerCard.translate("$NirnLab_MarkerUnknownAuthor"));
	}

	private function showReason(a_reason: String)
	{
		this._status.text = nirnlab.map.MarkerCard.translate(nirnlab.map.MarkerCard.REASONS[a_reason] != undefined ? nirnlab.map.MarkerCard.REASONS[a_reason] : nirnlab.map.MarkerCard.REASONS.unavailable);
	}

	// Keeps the card next to its marker; hidden while the marker is not drawn.
	private function follow()
	{
		if (!nirnlab.map.MapMarkers.isWorldMap()) {
			this.close();
			return;
		}
		var target: MovieClip = this.findAnchor();
		// A confirmed marker's pin appears a frame after its card: stay where the draft was.
		if (target == undefined)
			return;
		if (!this.drawn(target)) {
			this.setVisible(false);
			return;
		}
		this._point.x = 0;
		this._point.y = 0;
		target.localToGlobal(this._point);
		this._clip._parent.globalToLocal(this._point);
		var x: Number = this._point.x + (this._kind == nirnlab.map.MarkerCard.LOCATION ? 0 : nirnlab.map.MarkerCard.PIN_OFFSET);
		x = x + nirnlab.map.MarkerCard.MARKER_GAP <= this._right ? x + nirnlab.map.MarkerCard.MARKER_GAP : x - nirnlab.map.MarkerCard.WIDTH - nirnlab.map.MarkerCard.MARKER_GAP;
		var y: Number = this._point.y + 10;
		this._clip._x = Math.min(Math.max(x, this._left), this._right);
		this._clip._y = Math.min(Math.max(y, this._top), this._bottom);
		this.setVisible(true);
	}

	private function findAnchor()
	{
		// SkyUI rebuilds its marker clips and the pin layer its pins, so look the clip up again.
		if (this._anchor._parent == undefined) {
			if (this._kind == nirnlab.map.MarkerCard.LOCATION)
				this._anchor = _root.MarkerClips["Marker" + this._location];
			else
				this._anchor = this._kind == nirnlab.map.MarkerCard.USER ? this._pins.pin(this._key) : this._pins.draftPin();
		}
		return this._anchor;
	}

	private function onMarkersChanged()
	{
		this._anchor = undefined;
		if (this._kind == nirnlab.map.MarkerCard.USER && !this._pins.hasMarker(this._key))
			this.hide();
	}

	private function hide()
	{
		delete this._clip.onEnterFrame;
		this.setVisible(false);
		this._kind = undefined;
		this._key = undefined;
		this._location = undefined;
		this._request = undefined;
		this._anchor = undefined;
	}

	private function onResize()
	{
		var rect: Object = Stage["visibleRect"];
		this._left = rect.left + nirnlab.map.MarkerCard.MARGIN;
		this._top = rect.top + nirnlab.map.MarkerCard.MARGIN;
		this._right = Math.max(this._left, rect.right - nirnlab.map.MarkerCard.WIDTH - nirnlab.map.MarkerCard.MARGIN);
		this._bottom = Math.max(this._top, rect.bottom - nirnlab.map.MarkerCard.HEIGHT - nirnlab.map.MarkerCard.BOTTOM_BAR);
	}

	private function drawn(a_target: MovieClip)
	{
		for (var parent: MovieClip = a_target; parent != undefined && parent != _root; parent = parent._parent) {
			if (!parent._visible)
				return false;
		}
		return true;
	}

	private function setVisible(a_visible: Boolean)
	{
		if (this._clip._visible == a_visible)
			return;
		if (!a_visible)
			this.blur();
		this._clip._visible = a_visible;
	}

	// The game checks the texts again; a blank one is answered here without asking it.
	private function onSend()
	{
		if (this._request != undefined)
			return;
		if (this._kind == nirnlab.map.MarkerCard.NEW) {
			if (nirnlab.map.MarkerCard.blank(this._title.text)) {
				this.showReason("enterName");
				return;
			}
			this.submit("NirnLab_Map_CreateMarker", [this._title.text, this._input.text]);
		} else if (nirnlab.map.MarkerCard.blank(this._input.text)) {
			this.showReason("enterComment");
		} else {
			this.submit("NirnLab_Map_AddComment", [this._key, this._input.text]);
		}
	}

	private function onClose()
	{
		this.close();
	}

	private function onRemove()
	{
		if (this._canDelete)
			this.submit("NirnLab_Map_DeleteMarker", [this._key]);
	}

	private function submit(a_method: String, a_args: Array)
	{
		if (this._request != undefined || this._kind == undefined)
			return;
		this._request = ++this._nextRequest;
		this.setPending(true);
		this._status.text = nirnlab.map.MarkerCard.translate("$NirnLab_MarkerSending");
		a_args.unshift(this._request);
		nirnlab.map.MapMarkers.callGame(a_method, a_args);
	}

	private function setPending(a_pending: Boolean)
	{
		if (a_pending)
			this.blur();
		nirnlab.map.MarkerCard.editable(this._title, this._kind == nirnlab.map.MarkerCard.NEW && !a_pending);
		nirnlab.map.MarkerCard.editable(this._input, !a_pending);
		this._send.disabled = a_pending;
		this._remove.disabled = a_pending;
		this._send._alpha = a_pending ? 50 : 100;
		this._remove._alpha = this._send._alpha;
	}

	// The map handles keys itself: while a field has focus the game passes them to the movie instead.
	private function bindInput(a_text: TextField)
	{
		var card: nirnlab.map.MarkerCard = this;
		a_text.onSetFocus = function()
		{
			nirnlab.map.MapMarkers.callGame("NirnLab_Map_TextInput", [true]);
		};
		a_text.onKillFocus = function()
		{
			nirnlab.map.MapMarkers.callGame("NirnLab_Map_TextInput", [false]);
		};
		a_text.onChanged = function()
		{
			if (card._request == undefined)
				card._status.text = "";
		};
	}

	private function blur()
	{
		var focus: String = Selection.getFocus();
		if (focus == String(this._title) || focus == String(this._input))
			Selection.setFocus(null);
	}

	private function field(a_name: String, a_depth: Number, a_x: Number, a_y: Number, a_width: Number, a_height: Number,
		a_size: Number)
	{
		var text: TextField = nirnlab.map.MarkerCard.addText(this._clip, a_name, a_depth, a_x, a_y, a_width, a_height, a_size);
		text.multiline = true;
		text.wordWrap = true;
		return text;
	}

	private function button(a_name: String, a_depth: Number, a_x: Number, a_handler: String)
	{
		var mapped: MovieClip = this._clip.attachMovie("MappedButton", a_name, a_depth, {_x: a_x, _y: 331});
		// Keyboard focus stays with the map, which handles its own keys.
		mapped.disableFocus = true;
		// As in SkyUI's bottom bar the background only takes the mouse.
		mapped.background._alpha = 0;
		mapped.setPlatform(0);
		mapped.addEventListener("click", this, a_handler);
		return mapped;
	}

	private static function blank(a_text: String)
	{
		for (var i: Number = 0; i < a_text.length; i++) {
			if (a_text.charCodeAt(i) > 32)
				return false;
		}
		return true;
	}

	private static function label(a_mapped: MovieClip, a_text: String, a_control: Object)
	{
		a_mapped.setButtonData({text: a_text, controls: a_control != null ? [a_control] : []});
	}

	private static function editable(a_text: TextField, a_edit: Boolean)
	{
		a_text.type = a_edit ? "input" : "dynamic";
		a_text.selectable = a_edit;
		a_text.background = a_edit;
		a_text.backgroundColor = 0x232B2C;
		a_text.border = a_edit;
		a_text.borderColor = 0x9A835B;
	}

	private static function panel(a_target: MovieClip, a_width: Number, a_height: Number, a_color: Number)
	{
		a_target.lineStyle(1, 0x9A835B, 100);
		a_target.beginFill(a_color, 100);
		a_target.moveTo(0, 0);
		a_target.lineTo(a_width, 0);
		a_target.lineTo(a_width, a_height);
		a_target.lineTo(0, a_height);
		a_target.lineTo(0, 0);
		a_target.endFill();
	}
}
