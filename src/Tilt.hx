package mods.cinematic_3d_view;

import openfl.geom.Matrix3D;
import openfl.geom.Rectangle;

/**
 * The view leaned back. For a point of the flat picture at u, v from the pivot, with w = 1 - pitch * v - yaw * u, it
 * shows at zoom * u / w and zoom * squash * v / w: above the pivot w grows, so things get smaller, and the leaned
 * floor is lower than the flat one, as a real one is.
 */
class Tilt {
	/** The strongest lean, and how much lower the floor is then. */
	static inline final MOST = 0.3;

	static inline final LOWER = 0.25;

	/** The strongest lean to a side. */
	static inline final SWAY = 0.03;

	static inline final FARTHEST = 0.2;

	/** The game keeps what is this far outside its flat view ready (256), a little less for safety. */
	static inline final SPARE = 245.0;

	public var pitch = 0.0;

	public var yaw = 0.0;

	public var squash = 1.0;

	/** Closer when the lean would show more than the game has ready. */
	public var zoom = 1.0;

	/** What the game's camera is to zoom by. */
	public var camera = 1.0;

	public var pivotX = 960.0;

	public var pivotY = 540.0;

	var matrix = new Matrix3D();

	public function new() {}

	public function flat():Bool {
		return pitch == 0 && yaw == 0;
	}

	/**
	 * Leans by `strength` (0 to 1), and to a side by `sway` (-1 to 1), for a view of that size. `size` is how large
	 * things in the middle are to be: what the lean needs closer, the game's camera (`camera`) makes up for, and then
	 * the game has more ready.
	 */
	public function set(strength:Float, sway:Float, size:Float, width:Float, height:Float):Void {
		pivotX = width / 2;
		pivotY = height / 2;
		pitch = strength * MOST / pivotY;
		yaw = sway * strength * SWAY / pivotX;
		squash = 1 - strength * LOWER;
		zoom = 1;
		// What the top corners show of the flat picture must be within what is ready. For the strongest sway, so that
		// walking changes nothing here
		var low = 1.0;
		var high = 3.0;
		if (!fits(1, strength, size)) {
			for (i in 0...14) {
				var middle = (low + high) / 2;
				if (fits(middle, strength, size))
					high = middle;
				else
					low = middle;
			}
			zoom = high;
		}
		// Farther than this and there is too much to draw
		camera = Math.max(size / zoom, FARTHEST);
	}

	function fits(close:Float, strength:Float, size:Float):Bool {
		var left = 1 - (strength * MOST / squash + strength * SWAY) / close;
		if (left <= 0)
			return false;
		var spare = SPARE * Math.min(1, Math.max(size / close, FARTHEST));
		return pivotX / (left * close) <= pivotX + spare && pivotY / (left * close * squash) <= pivotY + spare;
	}

	/** For the graphics card: from the flat picture to the leaned one, before the game's own projection. */
	public function projection():Matrix3D {
		var all = 1 + pitch * pivotY + yaw * pivotX;
		var tall = zoom * squash;
		var raw = matrix.rawData;
		raw[0] = zoom - pivotX * yaw;
		raw[1] = -pivotY * yaw;
		raw[2] = 0;
		raw[3] = -yaw;
		raw[4] = -pivotX * pitch;
		raw[5] = tall - pivotY * pitch;
		raw[6] = 0;
		raw[7] = -pitch;
		raw[8] = 0;
		raw[9] = 0;
		raw[10] = 1;
		raw[11] = 0;
		raw[12] = pivotX * (all - zoom);
		raw[13] = pivotY * (all - tall);
		raw[14] = 0;
		raw[15] = all;
		matrix.rawData = raw;
		return matrix;
	}

	/** Where in the flat picture a point of the screen is. */
	public function flatX(screenX:Float, screenY:Float):Float {
		return pivotX + (screenX - pivotX) * depth(screenX, screenY) / zoom;
	}

	public function flatY(screenX:Float, screenY:Float):Float {
		return pivotY + (screenY - pivotY) * depth(screenX, screenY) / (zoom * squash);
	}

	/** The part of the floor that shows, `flat` being what would without the lean. */
	public function shown(flat:Rectangle, out:Rectangle):Void {
		var size = flat.width / (2 * pivotX);
		var left = flat.x + flatX(0, 0) * size;
		var top = flat.y + Math.min(flatY(0, 0), flatY(2 * pivotX, 0)) * size;
		out.setTo(left, top, flat.x + flatX(2 * pivotX, 0) * size - left, flat.bottom - top);
	}

	function depth(screenX:Float, screenY:Float):Float {
		return 1 / (1 + (pitch * (screenY - pivotY) / squash + yaw * (screenX - pivotX)) / zoom);
	}
}
