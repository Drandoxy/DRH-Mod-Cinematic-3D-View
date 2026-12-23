package mods.cinematic_3d_view;

import brain.starling.StarlingLayerManager;
import brain.starling.StarlingScenerySprite;
import distributedObjects.DistributedDungeonFloor;
import openfl.geom.Rectangle;
import openfl.geom.Vector3D;
import starling.StarlingView;
import starling.display.Image;

/**
 * What lies beyond a floor's edge. The game puts one tile of scenery around the rooms, enough for its own view; a
 * wider one would show black past it. There go copies of the same scenery: pictures only, nothing of the game's.
 */
class Beyond {
	static inline final TILE = 900;

	static inline final GROUND = 5;

	static inline final SORTED = 20;

	var floor:DistributedDungeonFloor;

	/** The ground, and the pictures standing on it, that the floor has around its rooms. */
	var grounds:Array<Image> = [];

	var pictures:Array<Image> = [];

	/** Where in its tile each picture is: x and y in turn. */
	var places:Array<Float> = [];

	var made:Array<StarlingView> = [];

	var done = new Map<String, Int>();

	var spot = new Vector3D();

	var calls = 0;

	public function new() {}

	/** Fills what `seen` (a part of the floor) shows beyond the tiles of `now`. */
	public function fill(now:DistributedDungeonFloor, seen:Rectangle, manager:StarlingLayerManager):Void {
		if (now != floor) {
			clear();
			floor = now;
		}
		if (now == null || now.isDestroyed || now.tileGrid == null || now.dungeonFloorFactory == null)
			return;
		// Its pictures come one after the other
		calls++;
		if (calls < 5)
			return;
		if (pictures.length == 0 || grounds.length == 0)
			look(manager);
		if (grounds.length == 0 || pictures.length == 0 && calls < 20)
			return;
		for (row in Math.floor(seen.y / TILE)...Math.ceil(seen.bottom / TILE))
			for (column in Math.floor(seen.x / TILE)...Math.ceil(seen.right / TILE)) {
				var name = column + "," + row;
				if (done.exists(name))
					continue;
				spot.x = column * TILE + 1;
				spot.y = row * TILE + 1;
				if (now.tileGrid.getTileAtPosition(spot) == null)
					put(now, column, row, manager);
				done.set(name, 1);
			}
	}

	function look(manager:StarlingLayerManager):Void {
		grounds = find(manager, GROUND, null);
		if (grounds.length > 0) {
			places = [];
			pictures = find(manager, SORTED, places);
		}
	}

	/** The large pictures of a layer that are named as filling. */
	function find(manager:StarlingLayerManager, index:Int, where:Array<Float>):Array<Image> {
		var found:Array<Image> = [];
		var names:Array<String> = [];
		var layer = manager.getLayer(index);
		for (i in 0...layer.numChildren) {
			var piece = Std.downcast(layer.getChildAt(i), StarlingScenerySprite);
			if (piece == null || piece.numChildren != 1)
				continue;
			var image = Std.downcast(piece.getChildAt(0), Image);
			if (image == null || image.name == null || image.texture == null || image.name.indexOf("FILLER") < 0 || image.height < 700 || image.width < 450)
				continue;
			// Each place it has in a tile counts as another
			var x = piece.x - Math.floor(piece.x / TILE) * TILE;
			var y = piece.y - Math.floor(piece.y / TILE) * TILE;
			var name = image.name + " " + Math.round(x) + " " + Math.round(y) + " " + image.scaleX;
			if (names.indexOf(name) >= 0)
				continue;
			names.push(name);
			found.push(image);
			if (where != null) {
				where.push(x);
				where.push(y);
			}
		}
		return found;
	}

	function put(now:DistributedDungeonFloor, column:Int, row:Int, manager:StarlingLayerManager):Void {
		// Not the same one everywhere, but always the same one here
		var turn = column * 7 + row * 13;
		if (turn < 0)
			turn = -turn;
		copy(now, grounds[turn % grounds.length], (column + 0.5) * TILE, (row + 0.5) * TILE, GROUND, "none", manager);
		if (pictures.length > 0) {
			var which = turn % pictures.length;
			copy(now, pictures[which], column * TILE + places[which * 2], row * TILE + places[which * 2 + 1], SORTED, null, manager);
		}
	}

	function copy(now:DistributedDungeonFloor, image:Image, x:Float, y:Float, index:Int, blend:String, manager:StarlingLayerManager):Void {
		if (image.texture == null)
			return;
		var factory = now.dungeonFloorFactory.tileFactory.starlingViewFactory;
		var view = factory.onTextureAssetLoaded(image.texture, image.name, x, y, image.scaleX, image.scaleY, 0, true, index, blend);
		if (view == null)
			return;
		if (index == GROUND)
			manager.getLayer(index).setChildIndex(view, 0);
		made.push(view);
	}

	public function clear():Void {
		for (view in made)
			if (view.parent != null)
				view.removeFromParent(true);
		made = [];
		grounds = [];
		pictures = [];
		places = [];
		done = new Map<String, Int>();
		floor = null;
		calls = 0;
	}
}
