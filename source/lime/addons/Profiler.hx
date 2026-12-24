package lime.addons;

import haxe.Timer;

typedef ProfileEntry =
{
	var label:String;
	var calls:Int;
	var totalMs:Float;
	var averageMs:Float;
	var worstMs:Float;
	var lastMs:Float;
}

/**
 * Measures how long parts of the game take.
 *
 * ```haxe
 * Profiler.begin("ai");
 * updateEnemies();
 * Profiler.end("ai");
 *
 * Profiler.measure("load", () -> loadLevel());
 * trace(Profiler.report());
 * ```
 */
class Profiler
{
	public static var enabled:Bool = true;

	static var entries:Map<String, ProfileEntry> = [];
	static var started:Map<String, Float> = [];

	public static function begin(label:String):Void
	{
		if (!enabled) return;
		started.set(label, Timer.stamp());
	}

	/**
	 * Stops a measure started with `begin()`.
	 *
	 * @return The time in milliseconds, or `0` when it was not started.
	 */
	public static function end(label:String):Float
	{
		if (!enabled || !started.exists(label)) return 0;
		var start = started.get(label);
		var ms = (Timer.stamp() - start) * 1000;
		started.remove(label);
		TraceRecorder.add(label, start, ms / 1000);
		add(label, ms);
		return ms;
	}

	public static function measure<T>(label:String, work:Void->T):T
	{
		if (!enabled) return work();
		var start = Timer.stamp();
		var result = work();
		var ms = (Timer.stamp() - start) * 1000;
		TraceRecorder.add(label, start, ms / 1000);
		add(label, ms);
		return result;
	}

	/**
	 * Records a time measured somewhere else.
	 */
	public static function add(label:String, ms:Float):Void
	{
		var entry = entries.get(label);
		if (entry == null)
		{
			entry = {label: label, calls: 0, totalMs: 0, averageMs: 0, worstMs: 0, lastMs: 0};
			entries.set(label, entry);
		}
		entry.calls++;
		entry.totalMs += ms;
		entry.lastMs = ms;
		if (ms > entry.worstMs) entry.worstMs = ms;
		entry.averageMs = entry.totalMs / entry.calls;
	}

	public static function get(label:String):Null<ProfileEntry>
	{
		return entries.get(label);
	}

	/**
	 * Every entry, slowest total first.
	 */
	public static function list():Array<ProfileEntry>
	{
		var result = [for (entry in entries) entry];
		result.sort((a, b) -> a.totalMs > b.totalMs ? -1 : (a.totalMs < b.totalMs ? 1 : 0));
		return result;
	}

	public static function report():String
	{
		var lines = [];
		for (entry in list())
			lines.push('${entry.label}: ${entry.calls} calls, avg ${round(entry.averageMs)} ms, worst ${round(entry.worstMs)} ms, total ${round(entry.totalMs)} ms');
		return lines.join("\n");
	}

	public static function reset():Void
	{
		entries.clear();
		started.clear();
	}

	static function round(value:Float):Float
	{
		return Math.round(value * 100) / 100;
	}
}
