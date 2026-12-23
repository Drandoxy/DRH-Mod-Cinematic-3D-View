package mods.cinematic_3d_view;

import brain.camera.Camera;
import brain.facade.Facade;
import openfl.geom.Vector3D;

/** The game's camera, which also knows the lean: a click means the place on the floor that is seen there. */
class TiltedCamera extends Camera {
	public var tilt:Tilt;

	public function new(facade:Facade, tilt:Tilt) {
		super(facade, null, null);
		this.tilt = tilt;
	}

	/** The mod's own zoom now. The game's zoom effects go from its normal zoom and back to it, so that is moved too. */
	var ours = 1.0;

	public function zoomTo(wanted:Float):Void {
		if (mDefaultZoom != ours && mDefaultZoom != 1)
			return;
		if (mZoom == mDefaultZoom && mZoom != wanted) {
			mZoom = wanted;
			mTransformDirty = true;
		}
		mDefaultZoom = wanted;
		ours = wanted;
	}

	override public function getWorldCoordinateFromMouse(mouseX:Float, mouseY:Float):Vector3D {
		if (tilt == null || tilt.flat())
			return super.getWorldCoordinateFromMouse(mouseX, mouseY);
		return super.getWorldCoordinateFromMouse(tilt.flatX(mouseX, mouseY), tilt.flatY(mouseX, mouseY));
	}
}
