package mods.cinematic_3d_view;

import openfl.Vector;
import openfl.geom.Matrix3D;
import starling.core.Starling;
import starling.filters.FragmentFilter;
import starling.rendering.FilterEffect;
import starling.rendering.Painter;
import starling.rendering.Program;

/** Other colours for the dungeon, not for the HUD: one of three filters, as strong as wanted. One pass over the picture. */
class Look {
	static inline final NAME = "cinematic_3d_view_look";

	/** The program's name for a plain texture (the game adds the kind of texture to it). */
	static inline final PROGRAM = "cinematic_3d_view_look#1";

	/** Its numbers start here. Registers are shared by all programs, so they are given right before the filter draws. */
	static inline final FIRST = 20;

	var starling:Starling;

	var holder:LookWorld;

	var filter:FragmentFilter;

	/** Sixteen numbers each, from a matrix: a mod that makes a Vector itself is not compiled by the game. */
	var first:Vector<Float> = new Matrix3D().rawData;

	var second:Vector<Float> = new Matrix3D().rawData;

	var now = "off";

	var nowStrength = -1.0;

	public function new(starling:Starling, holder:LookWorld) {
		this.starling = starling;
		this.holder = holder;
	}

	/** Before each frame: "off" or a filter's name, and 0 to 1. */
	public function show(wanted:String, strength:Float):Void {
		if (strength <= 0)
			wanted = "off";
		if (wanted != now || strength != nowStrength) {
			var before = now;
			now = wanted;
			nowStrength = strength;
			if (wanted == "off") {
				detach();
			} else {
				numbers(wanted, strength);
				if (filter == null)
					make();
				if (before == "off")
					attach();
			}
		}
		if (now == "off")
			return;
		var painter = starling.painter_instance;
		if (!painter.hasProgram(PROGRAM))
			painter.registerProgram(PROGRAM, program());
	}

	/**
	 * Between the dungeon and the filter: what draws the dungeon (the game or another mod) may set the same
	 * registers, so numbers set before it would not be ours any more.
	 */
	public function give(painter:Painter):Void {
		painter.context.setProgramConstantsFromVector("fragment", FIRST, first);
		painter.context.setProgramConstantsFromVector("fragment", FIRST + 4, second);
	}

	function attach():Void {
		holder.numbers = this;
		filter.setTarget(holder);
		holder.look = filter;
	}

	function detach():Void {
		holder.look = null;
		if (filter != null)
			filter.setTarget(null);
		holder.setRequiresRedraw();
	}

	function make():Void {
		filter = new FragmentFilter();
		var effect = new FilterEffect();
		@:privateAccess effect.programBaseName = NAME;
		@:privateAccess filter._effect = effect;
	}

	/**
	 * For each filter: how colourful; what is added where green is stronger than red; contrast; the light in dark
	 * places, and in bright ones; and what is added everywhere.
	 */
	function numbers(name:String, strength:Float):Void {
		var one = switch (name) {
			case "vivid": [1.35, 0, 0, 0, 0.65, 0.95, 0.95, 0.97, 1.04, 1.01, 0.97, 0, 0, 0];
			case "moonlight": [0.72, -0.05, -0.1, 0.12, 0.6, 0.42, 0.55, 0.85, 0.86, 0.98, 1.12, 0, 0.008, 0.03];
			default: [0.95, 0.42, -0.1, 0.03, 0.75, 0.74, 0.5, 0.42, 1.12, 0.98, 0.7, 0.035, 0.006, 0.008];
		}
		first[0] = 0.299;
		first[1] = 0.587;
		first[2] = 0.114;
		first[3] = one[0];
		first[4] = one[1];
		first[5] = one[2];
		first[6] = one[3];
		first[7] = one[4];
		first[8] = one[5];
		first[9] = one[6];
		first[10] = one[7];
		first[11] = strength;
		first[12] = one[8] - one[5];
		first[13] = one[9] - one[6];
		first[14] = one[10] - one[7];
		first[15] = 3;
		second[0] = one[11];
		second[1] = one[12];
		second[2] = one[13];
	}

	function program():Program {
		var vertex = "m44 op, va0, vc0 \nmov v0, va1";
		var lines = [
			"tex ft0, v0, fs0 <2d, rgba>",
			"mov ft1, ft0",
			// Greens
			"sub ft2.x, ft0.y, ft0.x",
			"sat ft2.x, ft2.x",
			"mul ft2.xyz, ft2.xxx, fc21.xyz",
			"add ft1.xyz, ft1.xyz, ft2.xyz",
			// Colour
			"dp3 ft3.x, ft1.xyz, fc20.xyz",
			"sub ft1.xyz, ft1.xyz, ft3.xxx",
			"mul ft1.xyz, ft1.xyz, fc20.www",
			"add ft1.xyz, ft1.xyz, ft3.xxx",
			"sat ft1.xyz, ft1.xyz",
			// Contrast: darker dark and brighter bright, on a curve
			"sub ft2.xyz, fc23.www, ft1.xyz",
			"sub ft2.xyz, ft2.xyz, ft1.xyz",
			"mul ft2.xyz, ft2.xyz, ft1.xyz",
			"mul ft2.xyz, ft2.xyz, ft1.xyz",
			"sub ft2.xyz, ft2.xyz, ft1.xyz",
			"mul ft2.xyz, ft2.xyz, fc21.www",
			"add ft1.xyz, ft1.xyz, ft2.xyz",
			// The light
			"dp3 ft3.x, ft1.xyz, fc20.xyz",
			"mul ft2.xyz, ft3.xxx, fc23.xyz",
			"add ft2.xyz, ft2.xyz, fc22.xyz",
			"mul ft1.xyz, ft1.xyz, ft2.xyz",
			"add ft1.xyz, ft1.xyz, fc24.xyz",
			// How much of it
			"sub ft1.xyz, ft1.xyz, ft0.xyz",
			"mul ft1.xyz, ft1.xyz, fc22.www",
			"add ft0.xyz, ft0.xyz, ft1.xyz",
			"sat ft0, ft0",
			"mov oc, ft0"
		];
		return Program.fromSource(vertex, lines.join("\n"));
	}

	public function destroy():Void {
		detach();
		now = "off";
		if (filter != null)
			filter.dispose();
		filter = null;
	}
}
