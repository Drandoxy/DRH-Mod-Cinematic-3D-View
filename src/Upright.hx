package mods.cinematic_3d_view;

import actor.starlingConvertedOverlay.StarlingOverlayRoot;
import brain.starling.StarlingLayer;
import brain.starling.StarlingScenerySprite;
import openfl.geom.Matrix;
import openfl.geom.Rectangle;
import starling.display.DisplayObjectContainer;
import starling.display.DisplayObject;

/**
 * Only the floor leans. What stands on it (walls, towers, trees, heroes, monsters) stays straight: while a frame is
 * drawn each gets the opposite of what the lean does to it at its feet, and its own shape right after.
 */
class Upright {
	/** Less than this makes no difference that shows. */
	static inline final SMALL = 0.0005;

	var objects:Array<DisplayObject> = [];

	/** For each: 1 when its shape is kept as a matrix (scenery), 0 when as single values. */
	var kinds:Array<Int> = [];

	/** Nine numbers for each: a matrix, or place, pivot, scales, skews and rotation. */
	var kept:Array<Float> = [];

	var count = 0;

	/** How high the walls are drawn. */
	static inline final WALL = 126.0;

	static inline final LIES = 0;

	static inline final STANDS = 1;

	static inline final AWAY = 2;

	/** How tall a hero is. */
	static inline final TALL = 100.0;

	/** How far above the feet the game starts a damage number. */
	static inline final ABOVE = 80.0;

	/** 0 to 1: how much of the floor's lean the scenery takes over. Heroes and monsters always stand straight. */
	public var lean = 0.0;

	/**
	 * For a piece of scenery, from its own place: where it stands (the middle of its picture's lower edge), and its
	 * picture's box, as x and y of the foot, left, right, top and bottom, what it is
	 * (STANDS or AWAY), and how high it is as a part of a wall across (0: it is none). Empty for what leans with the floor.
	 */
	var feet = new haxe.ds.ObjectMap<StarlingScenerySprite, Array<Float>>();

	static final bounds = new Rectangle();

	var shape = new Matrix();

	public function new() {}

	public function stand(layer:StarlingLayer, tilt:Tilt):Void {
		if (layer == null || !layer.visible)
			return;
		var view = layer.transformationMatrix;
		var total = layer.numChildren;
		for (i in 0...total) {
			var one = layer.getChildAt(i);
			var piece = Std.downcast(one, StarlingScenerySprite);
			if (piece == null) {
				if (one.visible)
					straighten(one, false, view, tilt);
			} else if (!@:privateAccess piece.mCulled && one.visible) {
				// The game does not draw the others: most of a floor
				straighten(one, true, view, tilt);
			}
		}
	}

	/** Names, health bars and damage numbers: above their hero or monster, not sunk into it, and not flattened. */
	public function standAbove(layer:StarlingLayer, tilt:Tilt):Void {
		if (layer == null || !layer.visible)
			return;
		for (i in 0...layer.numChildren) {
			var root = Std.downcast(layer.getChildAt(i), StarlingOverlayRoot);
			if (root == null)
				continue;
			// A name has its place at the feet of its owner, a number where it started, above them
			standAll(root.tags, 0, layer.transformationMatrix, tilt);
			standAll(root.floaters, ABOVE, layer.transformationMatrix, tilt);
		}
	}

	function standAll(all:DisplayObjectContainer, below:Float, view:Matrix, tilt:Tilt):Void {
		for (i in 0...all.numChildren) {
			var one = all.getChildAt(i);
			if (one.visible)
				straighten(one, false, view, tilt, below);
		}
	}

	/** Another floor: other scenery. */
	public function forget():Void {
		feet = new haxe.ds.ObjectMap();
	}

	/**
	 * A room's long walls have their place at the room's corner, far from their picture: straightened there they
	 * would move away. Null while its picture is not there yet.
	 */
	function standsAt(piece:StarlingScenerySprite):Array<Float> {
		if (feet.exists(piece))
			return feet.get(piece);
		var at:Array<Float> = [];
		if (!named(piece, "BRIDGE")) {
			piece.getBounds(piece.parent, bounds);
			// Its picture is still loading: asked again
			if (bounds.width <= 0 || bounds.height <= 0)
				return null;
			var kind = standing(piece);
			if (kind != LIES) {
				at.push(bounds.x + bounds.width / 2 - piece.x);
				at.push(bounds.bottom - piece.y);
				at.push(bounds.x - piece.x);
				at.push(bounds.right - piece.x);
				at.push(bounds.y - piece.y);
				at.push(bounds.bottom - piece.y);
				at.push(kind);
				at.push(kind == STANDS && partOfWall(piece) ? Math.min(150, bounds.height) : 0);
			}
		}
		feet.set(piece, at);
		return at;
	}

	/**
	 * Pictures of a whole tile (what is outside the walls, and the largest rocks) overlap others like them: each made
	 * straight for itself, they would slide over one another, so they lie on the floor. Walls that lead away from you
	 * are a kind of their own.
	 */
	static function standing(piece:DisplayObjectContainer):Int {
		if (piece.numChildren > 0 && (bounds.height > 700 || partOfWall(piece))) {
			var picture = piece.getChildAt(0);
			if (picture.height > picture.width * 2.5)
				return AWAY;
		}
		return bounds.height > 700 ? LIES : STANDS;
	}

	static function partOfWall(piece:DisplayObjectContainer):Bool {
		return named(piece, "WALL") && !named(piece, "TOWER");
	}

	/** By the name of its picture. A bridge's ropes are pieces of their own, and stay on their bridge, which is floor. */
	static function named(piece:DisplayObjectContainer, part:String):Bool {
		if (piece.numChildren == 0)
			return false;
		var name = piece.getChildAt(0).name;
		return name != null && name.indexOf(part) >= 0;
	}

	function straighten(one:DisplayObject, scenery:Bool, view:Matrix, tilt:Tilt, below:Float = 0):Void {
		var x = one.x;
		var y = one.y;
		var footX = x;
		var footY = y + below;
		var left = x;
		var right = x;
		var top = y;
		var bottom = y;
		var kind = STANDS;
		var wall = 0.0;
		if (scenery) {
			var foot = standsAt(cast one);
			if (foot == null || foot.length == 0)
				return;
			footX = x + foot[0];
			footY = y + foot[1];
			left = x + foot[2];
			right = x + foot[3];
			top = y + foot[4];
			bottom = y + foot[5];
			kind = Std.int(foot[6]);
			wall = foot[7];
		}
		var u = view.a * footX + view.c * footY + view.tx - tilt.pivotX;
		var v = view.b * footX + view.d * footY + view.ty - tilt.pivotY;
		// All of its picture far outside the view: not seen. By the picture, not the foot: a large one would jump
		if (view.a * right + view.tx - tilt.pivotX < -1500 || view.a * left + view.tx - tilt.pivotX > 1500
			|| view.d * bottom + view.ty - tilt.pivotY < -1000 || view.d * top + view.ty - tilt.pivotY > 1100)
			return;
		var across = 1 - u * tilt.yaw;
		var slant = -u * tilt.pitch / tilt.squash * (scenery ? 1 - lean : 1);
		var turn = -v * tilt.yaw;
		var up = (1 - v * tilt.pitch) / tilt.squash;
		if (scenery) {
			// The parts of a wall across meet at its top too, which is moved aside more the farther it is from the middle
			across += wall * view.a * tilt.pitch / tilt.squash * (1 - lean);
			if (kind == STANDS && Math.abs(slant) < SMALL && Math.abs(up - 1) < SMALL && Math.abs(turn) < SMALL && Math.abs(across - 1) < SMALL)
				return;
		} else {
			// What stands reaches away from its feet, where the lean makes things lower still
			up = up / Math.max(0.5, 1 - TALL * view.d * tilt.pitch / tilt.squash);
		}
		var from = one.transformationMatrix;
		var a = from.a;
		var b = from.b;
		var c = from.c;
		var d = from.d;
		var pivotX = one.pivotX;
		var pivotY = one.pivotY;
		var at = count * 9;
		objects[count] = one;
		if (scenery && pivotX == 0 && pivotY == 0) {
			kinds[count] = 1;
			kept[at] = a;
			kept[at + 1] = b;
			kept[at + 2] = c;
			kept[at + 3] = d;
			kept[at + 4] = from.tx;
			kept[at + 5] = from.ty;
		} else {
			kinds[count] = 0;
			kept[at] = x;
			kept[at + 1] = y;
			kept[at + 2] = pivotX;
			kept[at + 3] = pivotY;
			kept[at + 4] = one.scaleX;
			kept[at + 5] = one.scaleY;
			kept[at + 6] = one.skewX;
			kept[at + 7] = one.skewY;
			kept[at + 8] = one.rotation;
		}
		count = count + 1;
		if (kind == AWAY) {
			// The top of a wall that leads away is the floor under it, raised by the wall's height as anything that
			// stands there would be. That depends only on the place, so the wall's pieces and its towers stay together
			var part = WALL * tilt.pitch / tilt.squash;
			var aside = part * (1 - lean);
			var wide = 1 + aside * view.a;
			var tall = 1 + part * view.d;
			shape.a = wide * a;
			shape.b = tall * b;
			shape.c = wide * c;
			shape.d = tall * d;
			shape.tx = wide * from.tx + aside * (view.tx - tilt.pivotX);
			shape.ty = tall * from.ty - WALL * ((1 - (view.ty - tilt.pivotY + WALL * view.d) * tilt.pitch) / tilt.squash - 1);
			one.transformationMatrix = shape;
			return;
		}
		shape.a = across * a + slant * b;
		shape.b = turn * a + up * b;
		shape.c = across * c + slant * d;
		shape.d = turn * c + up * d;
		// Its feet stay where they are
		var fromX = x - footX;
		var fromY = y - footY;
		shape.tx = footX + across * fromX + slant * fromY - shape.a * pivotX - shape.c * pivotY;
		shape.ty = footY + turn * fromX + up * fromY - shape.b * pivotX - shape.d * pivotY;
		one.transformationMatrix = shape;
	}

	/** Every one as the game left it. */
	public function release():Void {
		for (i in 0...count) {
			var one = objects[i];
			var at = i * 9;
			if (kinds[i] == 1) {
				shape.setTo(kept[at], kept[at + 1], kept[at + 2], kept[at + 3], kept[at + 4], kept[at + 5]);
				one.transformationMatrix = shape;
			} else {
				one.pivotX = kept[at + 2];
				one.pivotY = kept[at + 3];
				one.scaleX = kept[at + 4];
				one.scaleY = kept[at + 5];
				one.skewX = kept[at + 6];
				one.skewY = kept[at + 7];
				one.rotation = kept[at + 8];
				one.x = kept[at];
				one.y = kept[at + 1];
			}
			objects[i] = null;
		}
		count = 0;
	}
}
