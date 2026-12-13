// The player's markers on the world map, and the one being placed. The game sends the markers of the shown
// world space with MapMarkers.setMarkers and writes their stage positions into the positions array every frame,
// then calls MapMarkers.refreshMarkers, the way it feeds MapMenu.MarkerData and RefreshMarkers.
class nirnlab.map.MarkerPins
{
  /* CONSTANTS */

	private static var PIN_HIT_RADIUS = 14;

  /* PUBLIC VARIABLES */

	// [shown, x, y] per pin in setMarkers order, then the draft. The array object stays: the game holds its path.
	public var positions: Array;

	// Called after setMarkers.
	public var onMarkersChanged: Function;

  /* PRIVATE VARIABLES */

	private var _clip: MovieClip;
	private var _pins: Array;
	private var _draft: MovieClip;

  /* INITIALIZATION */

	public function MarkerPins(a_parent: MovieClip)
	{
		this._clip = a_parent.createEmptyMovieClip("NirnLabMarkerPins", a_parent.getNextHighestDepth());
		this.positions = [];
		this._pins = [];
	}

  /* PUBLIC FUNCTIONS */

	// a_markers: [{id, name}]; a_hasDraft: a pin for the marker being placed follows them.
	public function setMarkers(a_markers: Array, a_hasDraft: Boolean)
	{
		var i: Number;
		for (i = 0; i < this._pins.length; i++)
			this._pins[i].removeMovieClip();
		this._pins = [];
		this._draft.removeMovieClip();
		this._draft = undefined;

		for (i = 0; i < a_markers.length; i++) {
			var pin: MovieClip = this.createPin("Pin" + i, i + 1, 0xD8B25A, 100);
			pin.markerId = a_markers[i].id;
			var label: TextField = nirnlab.map.MarkerCard.addText(pin, "label", 1, -70, 10, 140, 20, 14);
			label.autoSize = "center";
			label.text = a_markers[i].name;
			this._pins.push(pin);
		}
		if (a_hasDraft)
			this._draft = this.createPin("Draft", 0, 0xEEE9DC, 70);

		this.positions.length = (this._pins.length + (a_hasDraft ? 1 : 0)) * 3;
		this.onMarkersChanged();
	}

	public function refresh()
	{
		for (var i: Number = 0; i < this._pins.length; i++)
			this.place(this._pins[i], i * 3);
		if (this._draft != undefined)
			this.place(this._draft, this._pins.length * 3);
	}

	public function hasMarker(a_id: String)
	{
		return this.pin(a_id) != undefined;
	}

	public function pin(a_id: String)
	{
		for (var i: Number = 0; i < this._pins.length; i++) {
			if (this._pins[i].markerId == a_id)
				return this._pins[i];
		}
		return undefined;
	}

	public function draftPin()
	{
		return this._draft;
	}

	// Id of the closest pin drawn near a stage point.
	public function markerAt(a_x: Number, a_y: Number)
	{
		var closest: Number = nirnlab.map.MarkerPins.PIN_HIT_RADIUS * nirnlab.map.MarkerPins.PIN_HIT_RADIUS;
		var found: String;
		for (var i: Number = 0; i < this._pins.length; i++) {
			var pin: MovieClip = this._pins[i];
			if (!pin._visible)
				continue;
			var dx: Number = pin._x - a_x;
			var dy: Number = pin._y - a_y;
			if (dx * dx + dy * dy < closest) {
				closest = dx * dx + dy * dy;
				found = pin.markerId;
			}
		}
		return found;
	}

  /* PRIVATE FUNCTIONS */

	private function place(a_pin: MovieClip, a_offset: Number)
	{
		a_pin._visible = this.positions[a_offset] != 0;
		if (a_pin._visible) {
			a_pin._x = this.positions[a_offset + 1];
			a_pin._y = this.positions[a_offset + 2];
		}
	}

	private function createPin(a_name: String, a_depth: Number, a_color: Number, a_alpha: Number)
	{
		var pin: MovieClip = this._clip.createEmptyMovieClip(a_name, a_depth);
		pin._visible = false;
		pin.lineStyle(1, 0x2A2116, 100);
		pin.beginFill(a_color, a_alpha);
		pin.moveTo(0, -10);
		pin.lineTo(7, 0);
		pin.lineTo(0, 10);
		pin.lineTo(-7, 0);
		pin.lineTo(0, -10);
		pin.endFill();
		return pin;
	}
}
