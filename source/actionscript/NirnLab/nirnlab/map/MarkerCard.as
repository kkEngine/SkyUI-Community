// The marker card on the world map. Every action is a request to the game (NirnLab_Map_*); the card shows
// only what the game sends back, nothing is added before the game confirms it.
class nirnlab.map.MarkerCard
{
  /* CONSTANTS */

	private static var WIDTH = 326;
	private static var FRAME = 0x778681;
	private static var RULE = 0x46514E;
	private static var SILVER = 0xCCD3CC;
	private static var GOLD = 0xDEC59B;
	private static var MARGIN = 8;
	private static var BOTTOM_BAR = 48;
	private static var MARKER_GAP = 16;
	// The card sits this far right of a player pin, clear of the pin's label.
	private static var PIN_OFFSET = 50;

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
	private var _heading: TextField;
	private var _title: TextField;
	private var _nameLabel: TextField;
	private var _commentLabel: TextField;
	private var _feedLabel: TextField;
	private var _background: MovieClip;
	private var _headerIcon: MovieClip;
	private var _leader: MovieClip;
	private var _expand: MovieClip;
	private var _expanded: Boolean;
	private var _height: Number;
	private var _details: TextField;
	private var _factionLabel: TextField;
	private var _feed: nirnlab.map.CommentFeed;
	private var _feedHeight: Number;
	private var _input: TextField;
	private var _placeholder: TextField;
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
	private var _holdsWheel: Boolean = false;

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
		this._height = 0;

		this._background = this._clip.createEmptyMovieClip("background", 1);
		this._background.onPress = function() {};
		this._background.useHandCursor = false;
		this._leader = this._clip.createEmptyMovieClip("leader", 2);
		this._headerIcon = this._clip.createEmptyMovieClip("headerIcon", 3);
		this._heading = nirnlab.map.MarkerCard.addText(this._clip, "heading", 4, 39, 9, 210, 61, 27, "$EverywhereMediumFont");
		this._heading.multiline = true;
		this._heading.wordWrap = true;
		this._heading.autoSize = "left";
		var headingFormat: TextFormat = this._heading.getNewTextFormat();
		headingFormat.letterSpacing = 0.8;
		headingFormat.kerning = true;
		this._heading.setNewTextFormat(headingFormat);
		this._details = this.field("details", 5, 14, 52, 298, 24, 13);
		this._nameLabel = this.field("nameLabel", 6, 14, 53, 298, 22, 16);
		this._title = this.field("title", 7, 14, 77, 298, 37, 18);
		this._feedLabel = this.field("feedLabel", 8, 14, 82, 298, 22, 13);
		this._feed = new nirnlab.map.CommentFeed(this._clip, 9, 14, 108, 298, 160);
		this._commentLabel = this.field("commentLabel", 11, 14, 120, 298, 22, 16);
		this._input = this.field("comment", 12, 14, 146, 298, 61, 17);
		this._status = this.field("status", 13, 14, 216, 298, 34, 16);
		this._send = this.button("save", 14, 217, 95, "onSend", "primary");
		this._remove = this.button("remove", 15, 252, 27, "onRemove", "remove");
		this._placeholder = this.field("placeholder", 16, 19, 146, 197, 24, 13);
		this._closeButton = this.button("close", 17, 286, 27, "onClose", "close");
		this._expand = this.button("expand", 18, 278, 34, "onExpand", "expand");
		this._factionLabel = this.field("factionLabel", 19, 14, 52, 105, 24, 13);
		this._factionLabel.text = nirnlab.map.MarkerCard.translate("$NirnLab_MarkerFaction");
		this._factionLabel.textColor = nirnlab.map.MarkerCard.SILVER;
		this._feedLabel.text = nirnlab.map.MarkerCard.translate("$NirnLab_MarkerComments");
		this._nameLabel.text = nirnlab.map.MarkerCard.translate("$NirnLab_MarkerName");
		this._placeholder.text = nirnlab.map.MarkerCard.translate("$NirnLab_MarkerCommentPlaceholder");
		this._placeholder.textColor = 0xAAB6B0;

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
		if (this.showsLocation(a_index))
			this.onExpand();
		else
			nirnlab.map.MapMarkers.callGame("NirnLab_Map_OpenLocation", [a_index], this, "showCard");
		return this.showsLocation(a_index);
	}

	public function previewLocation(a_index: Number)
	{
		nirnlab.map.MapMarkers.callGame("NirnLab_Map_OpenLocation", [a_index], this, "showPreview");
	}

	public function showPreview(a_data: Object)
	{
		this.showCard(a_data, true);
	}

	public function isPreview()
	{
		return this.isOpen() && !this._expanded;
	}

	// Preserve the route from a marker to its arrow across the connector.
	public function overPreview()
	{
		if (!this.isPreview() || !this._clip._visible)
			return false;
		var x: Number = _root._xmouse;
		var y: Number = _root._ymouse;
		return this.underMouse() || (Math.abs(y - this._point.y) <= 12 &&
			x >= Math.min(this._point.x, this._clip._x + nirnlab.map.MarkerCard.WIDTH) &&
			x <= Math.max(this._point.x, this._clip._x));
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
		var expanded: Boolean = this._expanded;
		this.close();
		return expanded;
	}

	// a_data: {kind, key, title, location, discovered, faction, canDelete, comments}, see nirnlab.map.MapMarkers.
	public function showCard(a_data: Object, a_preview: Boolean)
	{
		this.blur();
		this._kind = a_data.kind;
		this._key = a_data.key;
		this._location = a_data.location;
		this._canDelete = a_data.canDelete;
		this._heading._width = this._canDelete ? 210 : 235;
		this._request = undefined;
		this._anchor = undefined;
		var draft: Boolean = this._kind == nirnlab.map.MarkerCard.NEW;
		this._expanded = !a_preview;
		this._heading.text = draft ? nirnlab.map.MarkerCard.translate("$NirnLab_MarkerNewName") : a_data.title;
		this._title.text = "";
		this._details.text = "";
		this._details.textColor = nirnlab.map.MarkerCard.SILVER;
		if (this._kind == nirnlab.map.MarkerCard.USER) {
			this._details.text = nirnlab.map.MarkerCard.translate("$NirnLab_MarkerPlayer");
		} else if (!draft && nirnlab.map.MarkerCard.FACTIONS[a_data.faction] != undefined) {
			this._details.text = nirnlab.map.MarkerCard.translate(nirnlab.map.MarkerCard.FACTIONS[a_data.faction]);
			this._details.textColor = a_data.faction == 1 ? 0xACCBEA : a_data.faction == 2 ? 0xEDB5AA : nirnlab.map.MarkerCard.GOLD;
		}
		this._commentLabel.text = nirnlab.map.MarkerCard.translate(draft ? "$NirnLab_MarkerOptionalComment" : "$NirnLab_MarkerComment");
		this._send.textField.text = nirnlab.map.MarkerCard.translate(draft ? "$NirnLab_MarkerCreate" : "$NirnLab_MarkerSend");
		this._input.text = "";
		this._status.text = "";
		this.setPending(false);
		this.showComments(a_data.comments);
		this.layout();
		var card: nirnlab.map.MarkerCard = this;
		this._clip.onEnterFrame = function() { card.follow(); card.updateWheel(); };
		this.follow();
	}

	public function setComments(a_key: String, a_comments: Array)
	{
		if (this._kind != undefined && this._kind != nirnlab.map.MarkerCard.NEW && a_key == this._key)
			this.showComments(a_comments);
	}

	// a_result: {card} for a created marker, {removed: true} for a deleted one, {} for an added comment.
	public function onRequestDone(a_id: Number, a_result: Object)
	{
		if (a_id != this._request)
			return;
		this._request = undefined;
		if (a_result.card != undefined) {
			this.showCard(a_result.card);
			this.setStatus(nirnlab.map.MarkerCard.translate("$NirnLab_MarkerAdded"));
		} else if (a_result.removed) {
			this.hide();
		} else {
			this._input.text = "";
			this.setPending(false);
			this.setStatus(nirnlab.map.MarkerCard.translate("$NirnLab_MarkerCommentAdded"));
			this.layout();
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
		return this._clip._visible && this._background.hitTest(_root._xmouse, _root._ymouse, true);
	}

	// A text field for game and player text: it is never taken for a translation key.
	public static function addText(a_parent: MovieClip, a_name: String, a_depth: Number, a_x: Number, a_y: Number,
		a_width: Number, a_height: Number, a_size: Number, a_font: String)
	{
		a_parent.createTextField(a_name, a_depth, a_x, a_y, a_width, a_height);
		var text: TextField = a_parent[a_name];
		text.setNewTextFormat(new TextFormat(a_font == undefined ? "$EverywhereFont" : a_font, a_size, 0xEFECE0));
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
		this._feedLabel.text = nirnlab.map.MarkerCard.translate("$NirnLab_MarkerComments") + " (" + a_comments.length + ")";
		var oldHeight: Number = this._feedHeight;
		this._feedHeight = this._feed.setComments(a_comments, nirnlab.map.MarkerCard.translate("$NirnLab_MarkerNoComments"),
			nirnlab.map.MarkerCard.translate("$NirnLab_MarkerUnknownAuthor"));
		if (this._expanded && this._kind != nirnlab.map.MarkerCard.NEW && oldHeight != this._feedHeight)
			this.layout();
	}

	private function showReason(a_reason: String)
	{
		this.setStatus(nirnlab.map.MarkerCard.translate(nirnlab.map.MarkerCard.REASONS[a_reason] != undefined ? nirnlab.map.MarkerCard.REASONS[a_reason] : nirnlab.map.MarkerCard.REASONS.unavailable));
	}

	private function setStatus(a_text: String)
	{
		var sizeChanged: Boolean = (this._status.text.length == 0) != (a_text.length == 0);
		this._status.text = a_text;
		if (sizeChanged)
			this.layout();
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
		var gap: Number = this._kind == nirnlab.map.MarkerCard.LOCATION ? nirnlab.map.MarkerCard.MARKER_GAP : nirnlab.map.MarkerCard.PIN_OFFSET;
		var width: Number = nirnlab.map.MarkerCard.WIDTH;
		var rightSide: Boolean = this._point.x + gap <= this._right;
		var x: Number = rightSide ? this._point.x + gap : this._point.x - width - gap;
		var y: Number = this._point.y - 24;
		this._clip._x = Math.min(Math.max(x, this._left), this._right);
		this._clip._y = Math.min(Math.max(y, this._top), this._bottom);
		this._leader.clear();
		var edge: Number = rightSide ? 0 : width;
		var pinX: Number = this._point.x - this._clip._x;
		var pinY: Number = this._point.y - this._clip._y;
		if ((rightSide ? pinX < edge : pinX > edge) && pinY >= 0 && pinY <= this._height) {
			this._leader.lineStyle(1, nirnlab.map.MarkerCard.FRAME, 100);
			this._leader.moveTo(edge, pinY);
			this._leader.lineTo(pinX, pinY);
		}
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

	// The map zooms on the wheel and keeps it from the movie. While the open card is under the cursor the game
	// passes the wheel on, and the comment feed scrolls itself.
	private function updateWheel()
	{
		var hold: Boolean = this._expanded && this.underMouse();
		if (hold != this._holdsWheel) {
			this._holdsWheel = hold;
			nirnlab.map.MapMarkers.callGame("NirnLab_Map_HoldWheel", [hold]);
		}
	}

	private function hide()
	{
		delete this._clip.onEnterFrame;
		this.setVisible(false);
		this.updateWheel();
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
		this._bottom = Math.max(this._top, rect.bottom - this._height - nirnlab.map.MarkerCard.BOTTOM_BAR);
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
	private function onExpand()
	{
		if (this._expanded)
			return;
		this._expanded = true;
		this.setPending(false);
		this.layout();
		this.follow();
	}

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
		this.setStatus(nirnlab.map.MarkerCard.translate("$NirnLab_MarkerSending"));
		a_args.unshift(this._request);
		nirnlab.map.MapMarkers.callGame(a_method, a_args);
	}

	private function setPending(a_pending: Boolean)
	{
		if (a_pending)
			this.blur();
		nirnlab.map.MarkerCard.editable(this._title, this._kind == nirnlab.map.MarkerCard.NEW && !a_pending);
		nirnlab.map.MarkerCard.editable(this._input, this._expanded && !a_pending);
		this._send.disabled = a_pending;
		this._remove.disabled = a_pending;
		this._send._alpha = a_pending ? 50 : 100;
		this._remove._alpha = this._send._alpha;
		this.updatePlaceholder();
	}

	// The map handles keys itself: while a field has focus the game passes them to the movie instead.
	private function bindInput(a_text: TextField)
	{
		var card: nirnlab.map.MarkerCard = this;
		a_text.onSetFocus = function()
		{
			nirnlab.map.MapMarkers.callGame("NirnLab_Map_TextInput", [true]);
			if (a_text == card._input)
				card._placeholder._visible = false;
		};
		a_text.onKillFocus = function()
		{
			nirnlab.map.MapMarkers.callGame("NirnLab_Map_TextInput", [false]);
		};
		a_text.onChanged = function()
		{
			if (card._request == undefined) {
				card.setStatus("");
				if (a_text == card._input && card._kind != nirnlab.map.MarkerCard.NEW)
					card.layout();
			}
		};
	}

	private function blur()
	{
		var focus: String = Selection.getFocus();
		if (focus == String(this._title) || focus == String(this._input))
			Selection.setFocus(null);
		this.updatePlaceholder();
	}

	private function updatePlaceholder()
	{
		this._placeholder._visible = this._expanded && this._kind != nirnlab.map.MarkerCard.NEW &&
			this._input.text.length == 0 && Selection.getFocus() != String(this._input) && this._request == undefined;
	}

	private function field(a_name: String, a_depth: Number, a_x: Number, a_y: Number, a_width: Number, a_height: Number,
		a_size: Number)
	{
		var text: TextField = nirnlab.map.MarkerCard.addText(this._clip, a_name, a_depth, a_x, a_y, a_width, a_height, a_size, "$CClub_Font");
		text.multiline = true;
		text.wordWrap = true;
		return text;
	}

	private function layout()
	{
		var draft: Boolean = this._kind == nirnlab.map.MarkerCard.NEW;
		var user: Boolean = this._kind == nirnlab.map.MarkerCard.USER;
		var hasDetails: Boolean = this._details.text.length > 0;
		var hasFeed: Boolean = this._expanded && !draft;
		var headerHeight: Number = Math.max(48, this._heading.textHeight + 21);
		var headerCenter: Number = Math.round(headerHeight / 2);
		this._heading._y = Math.round((headerHeight - this._heading.textHeight) / 2) - 2;
		this._headerIcon._y = headerCenter - 22;
		this._remove._y = this._closeButton._y = this._expand._y = headerCenter - 15;
		var y: Number = headerHeight;
		this._headerIcon.clear();
		if (this._kind == nirnlab.map.MarkerCard.LOCATION) {
			this._headerIcon.beginFill(nirnlab.map.MarkerCard.SILVER, 100);
			this._headerIcon.moveTo(24, 15);
			this._headerIcon.lineTo(32, 22);
			this._headerIcon.lineTo(30, 22);
			this._headerIcon.lineTo(30, 29);
			this._headerIcon.lineTo(26, 29);
			this._headerIcon.lineTo(26, 25);
			this._headerIcon.lineTo(22, 25);
			this._headerIcon.lineTo(22, 29);
			this._headerIcon.lineTo(18, 29);
			this._headerIcon.lineTo(18, 22);
			this._headerIcon.lineTo(16, 22);
			this._headerIcon.lineTo(24, 15);
			this._headerIcon.endFill();
		} else {
			this._headerIcon.lineStyle(1, draft ? nirnlab.map.MarkerCard.SILVER : nirnlab.map.MarkerCard.GOLD, 100);
			this._headerIcon.moveTo(24, 15);
			this._headerIcon.lineTo(31, 22);
			this._headerIcon.lineTo(24, 29);
			this._headerIcon.lineTo(17, 22);
			this._headerIcon.lineTo(24, 15);
			if (!draft) {
				this._headerIcon.moveTo(24, 19);
				this._headerIcon.lineTo(24, 25);
			}
		}
		this._details._visible = hasDetails;
		this._details._y = y + 4;
		this._factionLabel._visible = hasDetails && !user;
		this._factionLabel._y = this._details._y;
		var detailsFormat: TextFormat = new TextFormat();
		detailsFormat.align = user ? "left" : "right";
		this._details.setTextFormat(detailsFormat);
		this._feedLabel._visible = hasFeed;
		this._feedLabel._y = y + 5;
		var feedFormat: TextFormat = new TextFormat();
		feedFormat.align = user ? "right" : "left";
		this._feedLabel.setTextFormat(feedFormat);
		if (hasDetails)
			y += 27;
		if (!user)
			this._feedLabel._y = y + 5;
		var feedPadding: Number = user ? 3 : 26;
		this._feed.setLayout(hasFeed, y + feedPadding);
		if (hasFeed)
			y += this._feedHeight + feedPadding + 7;
		this._nameLabel._visible = draft;
		this._title._visible = draft;
		this._nameLabel._y = y + 5;
		this._title._y = y + 29;
		if (draft)
			y += 73;
		this._commentLabel._visible = draft;
		this._input._visible = this._expanded;
		this._commentLabel._y = y + 5;
		this._input._y = y + (draft ? 29 : 9);
		this._input._width = draft ? 298 : 203;
		this._input._height = draft ? 61 : Math.max(31, Math.min(88, this._input.textHeight + 8));
		this._placeholder._y = this._input._y + 4;
		this.updatePlaceholder();

		this._expand._visible = !this._expanded;
		this._closeButton._visible = this._expanded;
		this._remove._visible = this._expanded && this._canDelete;
		this._send._visible = this._expanded;
		var inputBottom: Number = this._input._y + this._input._height;
		var footerY: Number = draft ? inputBottom + 10 : y;
		this._send._y = draft ? footerY + 8 : inputBottom - 31;
		this._status._y = draft ? footerY + 6 : inputBottom + 5;
		this._status._width = draft ? 168 : 298;
		this._status._visible = this._expanded && this._status.text.length > 0;
		this._height = !this._expanded ? y + 6 : draft ? footerY + 47 :
			inputBottom + (this._status._visible ? 37 : 10);
		this.drawBackground(headerHeight, footerY);
		this.onResize();
	}

	private function drawBackground(a_headerHeight: Number, a_footerY: Number)
	{
		var width: Number = nirnlab.map.MarkerCard.WIDTH;
		this._background.clear();
		nirnlab.map.MarkerCard.rect(this._background, 0, 0, width, this._height, 0x151C1D, nirnlab.map.MarkerCard.FRAME);
		nirnlab.map.MarkerCard.rect(this._background, 1, 1, width - 2, a_headerHeight - 1, 0x222A2A);
		this._background.lineStyle(1, nirnlab.map.MarkerCard.RULE, 100);
		this._background.moveTo(1, a_headerHeight);
		this._background.lineTo(width - 1, a_headerHeight);
		if (this._expanded) {
			this._background.moveTo(1, a_footerY);
			this._background.lineTo(width - 1, a_footerY);
		}
	}

	private function button(a_name: String, a_depth: Number, a_x: Number, a_width: Number, a_handler: String, a_style: String)
	{
		var clip: MovieClip = this._clip.createEmptyMovieClip(a_name, a_depth);
		clip._x = a_x;
		clip.tabEnabled = false;
		var card: nirnlab.map.MarkerCard = this;
		if (a_style == "expand" || a_style == "close" || a_style == "remove") {
			this.paintButton(clip, a_width, a_style, false);
		} else {
			var label: TextField = nirnlab.map.MarkerCard.addText(clip, "textField", 1, 1, 5, a_width - 2, 24, 13, "$CClub_Font");
			var format: TextFormat = label.getNewTextFormat();
			format.align = a_style == "quiet" ? "left" : "center";
			format.color = a_style == "quiet" ? 0xEBB9B1 : nirnlab.map.MarkerCard.GOLD;
			label.setNewTextFormat(format);
			this.paintButton(clip, a_width, a_style, false);
		}
		clip.onRollOver = function() { card.paintButton(clip, a_width, a_style, !clip.disabled); };
		clip.onRollOut = function() { card.paintButton(clip, a_width, a_style, false); };
		clip.onReleaseOutside = clip.onRollOut;
		clip.onRelease = function() { if (!clip.disabled) card[a_handler](); };
		return clip;
	}

	private function paintButton(a_clip: MovieClip, a_width: Number, a_style: String, a_hover: Boolean)
	{
		a_clip.clear();
		var gold: Number = nirnlab.map.MarkerCard.GOLD;
		var iconButton: Boolean = a_style == "expand" || a_style == "close" || a_style == "remove";
		var fill: Number = a_hover ? 0x4A4130 : a_style == "primary" ? 0x332D23 : 0x222A2A;
		var edge: Number = a_hover ? gold : a_style == "primary" ? 0x857456 : nirnlab.map.MarkerCard.RULE;
		nirnlab.map.MarkerCard.rect(a_clip, 0, 0, a_width, 31, fill, edge);
		if (!iconButton)
			return;
		a_clip.lineStyle(1.7, a_hover || a_style == "expand" ? gold : nirnlab.map.MarkerCard.SILVER, 100, true);
		var x: Number = a_width / 2;
		if (a_style == "expand") {
			a_clip.moveTo(x - 6, 13);
			a_clip.lineTo(x, 19);
			a_clip.lineTo(x + 6, 13);
		} else if (a_style == "remove") {
			a_clip.lineStyle(1, 0xE4ADA4, 100, true);
			a_clip.moveTo(x - 6, 11);
			a_clip.lineTo(x + 6, 11);
			a_clip.moveTo(x - 2, 9);
			a_clip.lineTo(x + 2, 9);
			a_clip.moveTo(x - 4, 13);
			a_clip.lineTo(x - 3, 20);
			a_clip.lineTo(x + 3, 20);
			a_clip.lineTo(x + 4, 13);
		} else {
			a_clip.moveTo(x - 4, 11);
			a_clip.lineTo(x + 4, 19);
			a_clip.moveTo(x + 4, 11);
			a_clip.lineTo(x - 4, 19);
		}
	}

	private static function blank(a_text: String)
	{
		for (var i: Number = 0; i < a_text.length; i++) {
			if (a_text.charCodeAt(i) > 32)
				return false;
		}
		return true;
	}

	private static function editable(a_text: TextField, a_edit: Boolean)
	{
		a_text.type = a_edit ? "input" : "dynamic";
		a_text.selectable = a_edit;
		a_text.background = a_edit;
		a_text.backgroundColor = 0x101718;
		a_text.border = a_edit;
		a_text.borderColor = 0x67736D;
	}

	private static function rect(a_target: MovieClip, a_x: Number, a_y: Number, a_width: Number, a_height: Number,
		a_color: Number, a_border: Number)
	{
		if (a_border == undefined)
			a_target.lineStyle();
		else
			a_target.lineStyle(1, a_border, 100);
		a_target.beginFill(a_color, 100);
		a_target.moveTo(a_x, a_y);
		a_target.lineTo(a_x + a_width, a_y);
		a_target.lineTo(a_x + a_width, a_y + a_height);
		a_target.lineTo(a_x, a_y + a_height);
		a_target.lineTo(a_x, a_y);
		a_target.endFill();
	}
}
