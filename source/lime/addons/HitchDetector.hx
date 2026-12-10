package lime.addons;

import haxe.Timer;

typedef Hitch =
{
	var time:Float;
	var durationMs:Float;
	var label:String;
}

class HitchDetector
{
	public static var thresholdMs:Float = 50;
	public static var windowSeconds:Float = 60;
	public static var maxStored:Int = 64;
	public static var running(default, null):Bool = false;
	public static var label(default, null):String = "";
	public static var onHitch:Null<Hitch->Void> = null;
	public static var hitches(default, null):Array<Hitch> = [];

	static var last:Float = -1;
	static var listener:Null<Float->Void> = null;

	public static function start():Void
	{
		if (running) return;
		running = true;
		last = -1;
		#if lime
		var app = lime.app.Application.current;
		if (app != null)
		{
			listener = function(_:Float):Void tick();
			app.onUpdate.add(listener);
		}
		#end
	}

	public static function stop():Void
	{
		if (!running) return;
		running = false;
		#if lime
		var app = lime.app.Application.current;
		if (app != null && listener != null) app.onUpdate.remove(listener);
		#end
		listener = null;
	}

	public static function mark(name:String):Void
	{
		label = name == null ? "" : name;
	}

	public static function tick(?frameMs:Float):Void
	{
		var now = Timer.stamp();
		var elapsed:Float = frameMs != null ? frameMs : (last < 0 ? 0 : (now - last) * 1000);
		last = now;
		if (elapsed >= thresholdMs) record(now, elapsed);
		prune(now);
	}

	public static function record(time:Float, durationMs:Float, ?name:String):Hitch
	{
		var hitch:Hitch = {time: time, durationMs: durationMs, label: name != null ? name : label};
		hitches.push(hitch);
		while (hitches.length > maxStored)
			hitches.shift();
		if (onHitch != null) onHitch(hitch);
		return hitch;
	}

	public static function count(?now:Float):Int
	{
		prune(now != null ? now : Timer.stamp());
		return hitches.length;
	}

	public static function worst():Null<Hitch>
	{
		var result:Null<Hitch> = null;
		for (hitch in hitches)
			if (result == null || hitch.durationMs > result.durationMs) result = hitch;
		return result;
	}

	public static function byLabel():Map<String, {count:Int, totalMs:Float, worstMs:Float}>
	{
		var result:Map<String, {count:Int, totalMs:Float, worstMs:Float}> = [];
		for (hitch in hitches)
		{
			var key = hitch.label.length > 0 ? hitch.label : "(none)";
			var entry = result.get(key);
			if (entry == null)
			{
				entry = {count: 0, totalMs: 0, worstMs: 0};
				result.set(key, entry);
			}
			entry.count++;
			entry.totalMs += hitch.durationMs;
			if (hitch.durationMs > entry.worstMs) entry.worstMs = hitch.durationMs;
		}
		return result;
	}

	public static function report():String
	{
		if (hitches.length == 0) return 'No hitches over ${thresholdMs} ms';
		var groups = byLabel();
		var names = [for (key in groups.keys()) key];
		names.sort((a, b) -> Reflect.compare(groups.get(b).totalMs, groups.get(a).totalMs));
		var lines = ['${hitches.length} hitches over ${thresholdMs} ms in the last ${windowSeconds} s'];
		for (name in names)
		{
			var entry = groups.get(name);
			lines.push('  $name: ${entry.count}x, worst ${Math.round(entry.worstMs)} ms, total ${Math.round(entry.totalMs)} ms');
		}
		return lines.join("\n");
	}

	public static function clear():Void
	{
		hitches = [];
		last = -1;
	}

	static function prune(now:Float):Void
	{
		while (hitches.length > 0 && now - hitches[0].time > windowSeconds)
			hitches.shift();
	}
}
