package mods.cinematic_3d_view;

import brain.camera.Camera;
import brain.starling.StarlingLayerManager;
import brain.starling.StarlingWorld;
import distributedObjects.DistributedDungeonFloor;
import facade.DBFacade;
import mods.api.Context;
import mods.api.Mod;
import mods.api.settings.Flag;
import mods.api.settings.Slider;
import openfl.Lib;
import openfl.events.Event;
import starling.core.Starling;
import starling.display.Sprite;

/** Cinematic 3D View: the dungeon leaned back so it looks 3D, and colour filters. Only the picture: the game stays flat. */
class Main extends Mod {
	/** The layers of what stands on the floor: the sorted one (walls, trees, heroes, monsters), and the one above a fade. */
	static final STANDING = [20, 35];

	/** How far the view goes back at most, in percent. */
	static inline final MOST_AWAY = 40;

	var ctx:Context;

	var facade:DBFacade;

	var on:Flag;

	var strength:Slider;

	var sway:Flag;

	var objects:Slider;

	var filter:mods.api.settings.Choice;

	var filterStrength:Slider;

	var away:Slider;

	var camera:TiltedCamera;

	var beyond = new Beyond();

	var seen = new openfl.geom.Rectangle();

	var nextFill = 0;

	/** Around the world, for the look: the world's own filter is the game's (grey when knocked out). */
	var look:Look;

	var standingFloor = 0;

	var tilt = new Tilt();

	var upright = new Upright();

	var world:TiltedWorld;

	var starling:Starling;

	/** The lean now, on its way to the wanted one. */
	var lean = 0.0;

	/** -1 to 1: to which side the hero walks, smoothed. */
	var side = 0.0;

	var lastX = 0.0;

	var lastFloor = 0;

	var lastTime = 0;

	var errors = 0;

	override public function init(ctx:Context):Void {
		this.ctx = ctx;
		on = ctx.settings.flag("tilted", "3D view", "Leans the dungeon's floor back so it looks 3D.", true);
		strength = ctx.settings.slider("strength", "Strength", "How far the floor leans back, in percent.", 10, 100, 5, 70);
		objects = ctx.settings.slider("objects", "Object lean", "How much walls and trees lean with the floor, in percent. 0: upright.", 0, 100, 5, 50);
		away = ctx.settings.slider("away", "Zoom out", "How much more of the dungeon the leaned view shows, in percent.", 0, MOST_AWAY, 2, 20);
		var looks:Array<Dynamic> = [
			{value: "off", label: "Off"},
			{value: "golden", label: "Golden"},
			{value: "vivid", label: "Vivid"},
			{value: "moonlight", label: "Moonlight"}
		];
		filter = ctx.settings.choice("filter", "Filter", "Other colours for the dungeon. The HUD keeps its own.", looks, "golden");
		filterStrength = ctx.settings.slider("filterStrength", "Filter strength", "How strong the filter is, in percent.", 5, 100, 5, 65);
		sway = ctx.settings.flag("sway", "Camera sway", "The view leans a little to the side you walk to.", true);
	}

	override public function ready(ctx:Context):Void {
		facade = ctx.core.facade;
		ctx.overlay.addEventListener(Event.ENTER_FRAME, frame);
	}

	function frame(_:Event):Void {
		if (errors > 3)
			return;
		try {
			var now = Lib.getTimer();
			var passed = Math.min(100, now - lastTime);
			lastTime = now;
			if (world == null && !take())
				return;
			takeGrid();
			move(passed);
		} catch (e:Dynamic) {
			failed("frame", e);
		}
	}

	/** Puts the leaning container and camera in the place of the game's. */
	function take():Bool {
		var manager:StarlingLayerManager = facade.starlingLayerManager;
		if (manager == null || !manager.isReady() || manager.getLayer(20) == null)
			return false;
		var old:StarlingWorld = @:privateAccess manager.mWorld;
		if (old == null || old.parent == null)
			return false;
		var made = new TiltedWorld(tilt);
		var root:Sprite = cast old.parent;
		var around = new LookWorld();
		root.addChildAt(around, root.getChildIndex(old));
		around.addChild(made);
		while (old.numChildren > 0)
			made.addChild(old.getChildAt(0));
		var filter = old.filter;
		if (filter != null) {
			old.filter = null;
			made.filter = filter;
		}
		old.removeFromParent();
		@:privateAccess manager.mWorld = made;
		world = made;
		starling = manager.starlingInstance;
		look = new Look(starling, around);
		starling.addEventListener("render", beforeDrawing);
		starling.addEventListener("renderComplete", afterDrawing);
		takeCamera();
		ctx.log("ready");
		return true;
	}

	/** Each floor's rooms, once they are there, and what is beyond them. */
	function takeGrid():Void {
		var floor = ctx.state.floor;
		var native:DistributedDungeonFloor = null;
		if (floor != null && facade.gameObjectManager != null) {
			var id:Int = cast floor.id;
			native = Std.downcast(facade.gameObjectManager.getReferenceFromId(id), DistributedDungeonFloor);
		}
		if (native == null) {
			beyond.clear();
			return;
		}
		var grid = @:privateAccess native.mTileGrid;
		if (grid != null && !Std.isOfType(grid, TiltedGrid))
			@:privateAccess native.mTileGrid = new TiltedGrid(grid, tilt);
		var now = Lib.getTimer();
		if (now < nextFill || lean == 0 || camera.targetObject == null || camera.targetObject.parent == null)
			return;
		nextFill = now + 300;
		tilt.shown(camera.visibleRectangle, seen);
		seen.inflate(400, 400);
		beyond.fill(native, seen, facade.starlingLayerManager);
	}

	/** The game's camera with everything it holds; what follows the hero asks the game for it each time. */
	function takeCamera():Void {
		var old:Camera = facade.camera;
		var made = new TiltedCamera(facade, tilt);
		for (name in Type.getInstanceFields(Camera)) {
			if (!StringTools.startsWith(name, "m") || name.charAt(1) != name.charAt(1).toUpperCase())
				continue;
			Reflect.setField(made, name, Reflect.field(old, name));
		}
		@:privateAccess facade.mCamera = made;
		camera = made;
	}

	function move(passed:Float):Void {
		var floor = ctx.state.floor;
		var wanted = on.value && floor != null ? strength.value / 100 : 0.0;
		var step = Math.min(1, passed / 250);
		lean = Math.abs(wanted - lean) < 0.002 ? wanted : lean + (wanted - lean) * step;
		var to = 0.0;
		if (floor != null && sway.value)
			for (hero in ctx.state.heroes)
				if (hero.local) {
					var id:Int = cast floor.id;
					if (id == lastFloor && passed > 0)
						// A hero's walk is about 0.35 a millisecond
						to = Math.max(-1, Math.min(1, (hero.x - lastX) / passed / 0.35));
					lastFloor = id;
					lastX = hero.x;
				}
		side = Math.abs(to - side) < 0.002 ? to : side + (to - side) * Math.min(1, passed / 450);
		// The camera goes back as the view leans
		var size = 1 - Math.min(MOST_AWAY, away.value) / 100 * Math.min(1, lean * 100 / strength.value);
		tilt.set(lean, side, size, starling.stage.stageWidth, starling.stage.stageHeight);
		camera.zoomTo(tilt.camera);
	}

	function beforeDrawing(_:Dynamic):Void {
		if (errors > 3)
			return;
		try {
			var floor = ctx.state.floor;
			look.show(floor == null ? "off" : filter.value, filterStrength.value / 100);
			if (tilt.flat())
				return;
			var id:Int = floor == null ? 0 : cast floor.id;
			if (id != standingFloor) {
				standingFloor = id;
				upright.forget();
			}
			upright.lean = objects.value / 100;
			var manager:StarlingLayerManager = facade.starlingLayerManager;
			for (index in STANDING)
				upright.stand(manager.getLayer(index), tilt);
			upright.standAbove(manager.starlingOverlayLayer, tilt);
		} catch (e:Dynamic) {
			failed("before drawing", e);
		}
	}

	function afterDrawing(_:Dynamic):Void {
		try {
			upright.release();
		} catch (e:Dynamic) {
			failed("after drawing", e);
		}
	}

	function failed(what:String, error:Dynamic):Void {
		errors = errors + 1;
		ctx.log(what + " failed: " + Std.string(error));
		if (errors > 3) {
			tilt.set(0, 0, 1, 1920, 1080);
			if (camera != null)
				camera.release();
			if (look != null)
				look.destroy();
			ctx.log("the view stays flat");
		}
	}

	override public function dispose():Void {
		tilt.set(0, 0, 1, 1920, 1080);
		if (camera != null)
			camera.release();
		errors = 100;
		if (ctx != null)
			ctx.overlay.removeEventListener(Event.ENTER_FRAME, frame);
		if (starling != null) {
			starling.removeEventListener("render", beforeDrawing);
			starling.removeEventListener("renderComplete", afterDrawing);
			look.destroy();
			beyond.clear();
		}
	}
}
