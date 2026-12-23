package mods.cinematic_3d_view;

import dungeon.Tile;
import dungeon.TileGrid;
import openfl.Vector;
import openfl.geom.Rectangle;

/**
 * A floor's rooms, with what is seen of them while the view leans: more than the game's flat view, and more at once
 * than it expects (it would write a warning every frame). The rooms themselves are the game's.
 */
class TiltedGrid extends TileGrid {
	var tilt:Tilt;

	var game:TileGrid;

	static inline final PART = 1800;

	var all = new Rectangle();

	var part = new Rectangle();

	public function new(game:TileGrid, tilt:Tilt) {
		super();
		this.game = game;
		this.tilt = tilt;
		mGridWidth = @:privateAccess game.mGridWidth;
		mGridHeight = @:privateAccess game.mGridHeight;
		mTiles = @:privateAccess game.mTiles;
		mEmptyTileColliders = @:privateAccess game.mEmptyTileColliders;
	}

	override public function getVisibleTiles(rect:Rectangle):Vector<Tile> {
		if (tilt.flat())
			return super.getVisibleTiles(rect);
		tilt.shown(rect, all);
		// In parts, none with more than the game expects
		var columns = Math.ceil(all.width / PART);
		var rows = Math.ceil(all.height / PART);
		var found:Vector<Tile> = null;
		for (row in 0...rows)
			for (column in 0...columns) {
				part.setTo(all.x + column * PART, all.y + row * PART, Math.min(PART, all.width - column * PART), Math.min(PART, all.height - row * PART));
				var more = super.getVisibleTiles(part);
				if (found == null) {
					found = more;
					continue;
				}
				for (i in 0...more.length) {
					var tile = more[i];
					if (found.indexOf(tile) < 0)
						found.push(tile);
				}
			}
		return found;
	}

	/** The game's own is the one to end: the game may end that itself too, and it bears that. */
	override public function destroy():Void {
		game.destroy();
		mTiles = null;
		mEmptyTileColliders = null;
	}
}
