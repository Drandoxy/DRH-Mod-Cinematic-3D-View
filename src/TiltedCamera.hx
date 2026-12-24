package mods.cinematic_3d_view;

import brain.camera.Camera;
import brain.facade.Facade;
import brain.render.tweens.TweenHandle;
import openfl.Lib;
import openfl.geom.Vector3D;

/** The game's camera, which also knows the lean: a click means the place on the floor that is seen there. */
class TiltedCamera extends Camera {
	public var tilt:Tilt;

	public function new(facade:Facade, tilt:Tilt) {
		super(facade, null, null);
		this.tilt = tilt;
	}

	/** What the mod zooms by. */
	var by = 1.0;

	/** The game's own normal zoom, without the mod. */
	var normal = 1.0;

	/** The normal zoom as the mod last left it with the game, which goes back to it after its zoom effects. */
	var ours = 1.0;

	/** When the game's way back to the normal zoom is over, in milliseconds. */
	var backAt = Math.POSITIVE_INFINITY;

	public function zoomTo(factor:Float):Void {
		if (Math.isNaN(mDefaultZoom))
			return;
		if (mDefaultZoom != ours)
			// The game set a new one
			normal = mDefaultZoom;
		by = factor;
		var wanted = normal * by;
		var over = Lib.getTimer() > backAt;
		if (over) {
			backAt = Math.POSITIVE_INFINITY;
			killTweenZooms();
		}
		if ((over || mZoom == mDefaultZoom) && mZoom != wanted) {
			mZoom = wanted;
			mTransformDirty = true;
		}
		mDefaultZoom = wanted;
		ours = wanted;
	}

	/** Leaves the game's own zoom behind, also in the middle of a zoom effect. */
	public function release():Void {
		backAt = Math.NEGATIVE_INFINITY;
		zoomTo(1);
	}

	/** The game's zoom effects are meant from its normal zoom: they get as much closer from the mod's. */
	override public function tweenZoom(duration:Float, value:Float, setAsDefault:Bool = false):TweenHandle {
		var back = setAsDefault || value == mDefaultZoom;
		if (setAsDefault) {
			normal = value;
			ours = normal * by;
			mDefaultZoom = ours;
		}
		backAt = back ? Lib.getTimer() + duration * 1000 + 100 : Math.POSITIVE_INFINITY;
		return super.tweenZoom(duration, back ? mDefaultZoom : value * by, false);
	}

	override public function getWorldCoordinateFromMouse(mouseX:Float, mouseY:Float):Vector3D {
		if (tilt == null || tilt.flat())
			return super.getWorldCoordinateFromMouse(mouseX, mouseY);
		return super.getWorldCoordinateFromMouse(tilt.flatX(mouseX, mouseY), tilt.flatY(mouseX, mouseY));
	}
}
