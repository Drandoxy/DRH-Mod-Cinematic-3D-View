package mods.cinematic_3d_view;

import brain.starling.StarlingWorld;
import openfl.geom.Matrix3D;
import starling.rendering.Painter;

/** The dungeon's own container (its layers, names and damage numbers, not the HUD), drawn leaned back. */
class TiltedWorld extends StarlingWorld {
	public var tilt:Tilt;

	var leaned = new Matrix3D();

	public function new(tilt:Tilt) {
		super();
		this.tilt = tilt;
	}

	override public function render(painter:Painter):Void {
		if (tilt == null || tilt.flat()) {
			super.render(painter);
			return;
		}
		// What was collected before is drawn with the flat view, and the world with its own
		painter.finishMeshBatch();
		painter.pushState();
		var state = painter.state;
		leaned.copyFrom(state.projectionMatrix3D);
		leaned.prepend(tilt.projection());
		state.projectionMatrix3D = leaned;
		super.render(painter);
		painter.finishMeshBatch();
		painter.excludeFromCache(this);
		painter.popState();
	}
}
