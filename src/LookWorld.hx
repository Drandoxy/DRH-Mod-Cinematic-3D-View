package mods.cinematic_3d_view;

import brain.starling.StarlingWorld;
import starling.filters.FragmentFilter;
import starling.rendering.Painter;

/**
 * Around the dungeon, for the look. It draws its filter itself: with one set the usual way the game would no longer
 * prepare the dungeon on several threads, nor keep what did not change, which costs far more than the filter.
 */
class LookWorld extends StarlingWorld {
	public var look:FragmentFilter;

	/** Whose numbers the filter draws with; set before the filter is. */
	public var numbers:Look;

	var inside = 0;

	public function new() {
		super();
		name = "Cinematic3DViewLook";
	}

	override public function render(painter:Painter):Void {
		if (look == null) {
			super.render(painter);
			return;
		}
		if (inside == 0) {
			inside = 1;
			painter.finishMeshBatch();
			look.render(painter);
			painter.excludeFromCache(this);
			inside = 0;
			return;
		}
		// The filter asks for its picture, with the cache off
		var cache = painter.cacheEnabled;
		painter.cacheEnabled = true;
		super.render(painter);
		painter.finishMeshBatch();
		numbers.give(painter);
		painter.cacheEnabled = cache;
	}
}
