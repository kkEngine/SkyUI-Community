// The comment feed of the marker card: SkyUI's ScrollingList, one entry per text line, since the list
// scrolls by entries of one height.
class nirnlab.map.CommentFeed
{
  /* CONSTANTS */

	private static var LINE_HEIGHT = 20;
	private static var TEXT_COLOR = 0xEEE9DC;
	private static var AUTHOR_COLOR = 0xC4CBC7;
	private static var EMPTY_COLOR = 0xADB6B1;

  /* PRIVATE VARIABLES */

	private var _list: MovieClip;
	private var _measure: TextField;
	private var _lineWidth: Number;
	private var _maxHeight: Number;

  /* INITIALIZATION */

	public function CommentFeed(a_parent: MovieClip, a_depth: Number, a_x: Number, a_y: Number, a_width: Number, a_height: Number)
	{
		this._maxHeight = a_height;
		// The list sizes itself from entryHeight in its constructor and attaches entryRenderer clips from the
		// library, which has no entry for this feed: the lines are built here.
		this._list = a_parent.attachMovie("ScrollingList", "feed", a_depth,
			{_x: a_x, _y: a_y, entryHeight: nirnlab.map.CommentFeed.LINE_HEIGHT, entryRenderer: "FeedLine", disableSelection: true});
		this._list.listEnumeration = new skyui.components.list.BasicEnumeration(this._list.entryList);
		this._list.listHeight = a_height;
		this._list._maxListIndex = Math.floor(a_height / nirnlab.map.CommentFeed.LINE_HEIGHT);
		this._list.background._width = a_width;
		this._list.background._alpha = 0;
		this._list.scrollbar._x = a_width - this._list.scrollbar._width;
		this._lineWidth = this._list.scrollbar._x - 4;
		var feed: nirnlab.map.CommentFeed = this;
		this._list.attachMovie = function(a_id: String, a_name: String, a_entryDepth: Number)
		{
			return feed.createLine(a_name, a_entryDepth);
		};

		a_parent.createTextField("feedMeasure", a_depth + 1, 0, 0, this._lineWidth, nirnlab.map.CommentFeed.LINE_HEIGHT);
		this._measure = a_parent.feedMeasure;
		this._measure.setNewTextFormat(new TextFormat("$CClub_Font", 14));
		this._measure.noTranslate = true;
		this._measure._visible = false;
	}

  /* PUBLIC FUNCTIONS */

	public function setLayout(a_visible: Boolean, a_y: Number)
	{
		this._list._visible = a_visible;
		this._list._y = a_y;
	}

	// a_comments: [{author, text}], oldest first. Shows the newest at the bottom.
	public function setComments(a_comments: Array, a_emptyText: String, a_unknownAuthor: String)
	{
		var lines: Array = this._list.entryList;
		this._list.clearList();
		for (var i: Number = 0; i < a_comments.length; i++) {
			if (i > 0)
				lines.push({text: "", color: nirnlab.map.CommentFeed.TEXT_COLOR});
			var author: String = a_comments[i].author;
			lines.push({text: author ? author : a_unknownAuthor, color: nirnlab.map.CommentFeed.AUTHOR_COLOR});
			this.wrap(a_comments[i].text, lines);
		}
		if (lines.length == 0)
			lines.push({text: a_emptyText, color: nirnlab.map.CommentFeed.EMPTY_COLOR});
		this._list.listHeight = Math.min(this._maxHeight, lines.length * nirnlab.map.CommentFeed.LINE_HEIGHT);
		this._list.InvalidateData();
		this._list.scrollPosition = this._list.maxScrollPosition;
		return this._list.listHeight;
	}

	// Scrolls by lines; positive delta scrolls up.
	public function scroll(a_delta: Number)
	{
		this._list.scrollPosition = Math.min(Math.max(this._list.scrollPosition - a_delta, 0), this._list.maxScrollPosition);
	}

	public function contains(a_x: Number, a_y: Number)
	{
		return this._list._visible && this._list.background.hitTest(a_x, a_y, true);
	}

  /* PRIVATE FUNCTIONS */

	private function createLine(a_name: String, a_depth: Number)
	{
		var line: MovieClip = this._list.createEmptyMovieClip(a_name, a_depth);
		var text: TextField = nirnlab.map.MarkerCard.addText(line, "textField", 1, 0, 0, this._lineWidth,
			nirnlab.map.CommentFeed.LINE_HEIGHT, 14, "$CClub_Font");
		line.initialize = function() {};
		line.setEntry = function(a_entry: Object)
		{
			text.text = a_entry.text;
			text.textColor = a_entry.color;
		};
		return line;
	}

	// Splits text into lines that fit the feed, breaking at spaces where it can.
	private function wrap(a_text: String, a_lines: Array)
	{
		var paragraphs: Array = a_text.split("\r").join("\n").split("\n");
		for (var p: Number = 0; p < paragraphs.length; p++) {
			var words: Array = paragraphs[p].split(" ");
			var line: String = "";
			for (var w: Number = 0; w < words.length; w++) {
				var candidate: String = line.length ? line + " " + words[w] : words[w];
				if (this.fits(candidate)) {
					line = candidate;
					continue;
				}
				if (line.length)
					a_lines.push({text: line, color: nirnlab.map.CommentFeed.TEXT_COLOR});
				line = words[w];
				while (line.length > 1 && !this.fits(line)) {
					var count: Number = line.length - 1;
					while (count > 1 && !this.fits(line.substr(0, count)))
						count--;
					a_lines.push({text: line.substr(0, count), color: nirnlab.map.CommentFeed.TEXT_COLOR});
					line = line.substr(count);
				}
			}
			a_lines.push({text: line, color: nirnlab.map.CommentFeed.TEXT_COLOR});
		}
	}

	private function fits(a_text: String)
	{
		this._measure.text = a_text;
		return this._measure.textWidth <= this._lineWidth - 4;
	}
}
