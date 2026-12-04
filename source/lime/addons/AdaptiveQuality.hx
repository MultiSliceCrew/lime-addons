package lime.addons;

class AdaptiveQuality
{
	public static var level(default, null):Int = 0;
	public static var levels(default, null):Int = 3;
	public static var targetFps:Float = 60;
	public static var lowerBelow:Float = 0.85;
	public static var raiseAbove:Float = 0.97;
	public static var lowerAfter:Float = 2;
	public static var raiseAfter:Float = 8;
	public static var cooldown:Float = 3;
	public static var running(default, null):Bool = false;
	public static var averageFps(default, null):Float = 0;
	public static var onChange:Null<(level:Int, previous:Int) -> Void> = null;

	static var lowTime:Float = 0;
	static var highTime:Float = 0;
	static var sinceChange:Float = 0;
	static var hooked:Bool = false;

	public static function start(levelCount:Int = 3, fps:Float = 60, ?startLevel:Int):Void
	{
		levels = levelCount < 1 ? 1 : levelCount;
		targetFps = fps > 0 ? fps : 60;
		level = clampLevel(startLevel != null ? startLevel : levels - 1);
		averageFps = targetFps;
		lowTime = highTime = sinceChange = 0;
		running = true;
		hook();
	}

	public static function stop():Void
	{
		running = false;
	}

	public static function setLevel(value:Int):Void
	{
		change(clampLevel(value));
	}

	public static function tick(seconds:Float):Void
	{
		if (!running || seconds <= 0 || seconds > 1) return;
		var fps = 1 / seconds;
		averageFps += (fps - averageFps) * Math.min(1, seconds * 2);
		sinceChange += seconds;
		if (averageFps < targetFps * lowerBelow)
		{
			lowTime += seconds;
			highTime = 0;
		}
		else if (averageFps >= targetFps * raiseAbove)
		{
			highTime += seconds;
			lowTime = 0;
		}
		else
		{
			lowTime = 0;
			highTime = 0;
		}
		if (sinceChange < cooldown) return;
		if (lowTime >= lowerAfter && level > 0)
			change(level - 1);
		else if (highTime >= raiseAfter && level < levels - 1)
			change(level + 1);
	}

	static function change(value:Int):Void
	{
		if (value == level) return;
		var previous = level;
		level = value;
		lowTime = highTime = sinceChange = 0;
		averageFps = targetFps;
		if (onChange != null) onChange(level, previous);
	}

	static function clampLevel(value:Int):Int
	{
		return value < 0 ? 0 : (value >= levels ? levels - 1 : value);
	}

	static function hook():Void
	{
		if (hooked) return;
		#if lime
		var app = lime.app.Application.current;
		if (app == null) return;
		hooked = true;
		app.onUpdate.add(function(deltaTime:Int):Void tick(deltaTime / 1000));
		#end
	}
}
