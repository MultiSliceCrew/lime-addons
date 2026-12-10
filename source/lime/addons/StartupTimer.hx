package lime.addons;

import haxe.Timer;

typedef StartupPhase =
{
	var name:String;
	var at:Float;
	var durationMs:Float;
}

class StartupTimer
{
	public static var origin(default, null):Float = Timer.stamp();
	public static var phases(default, null):Array<StartupPhase> = [];
	public static var finished(default, null):Bool = false;
	public static var onFinish:Null<Float->Void> = null;

	static var previous:Float = -1;

	public static function reset(?at:Float):Void
	{
		origin = at != null ? at : Timer.stamp();
		phases = [];
		finished = false;
		previous = -1;
	}

	public static function mark(name:String, ?at:Float):StartupPhase
	{
		var now = at != null ? at : Timer.stamp();
		var start = previous < 0 ? origin : previous;
		var phase:StartupPhase = {name: name, at: (now - origin) * 1000, durationMs: (now - start) * 1000};
		phases.push(phase);
		previous = now;
		return phase;
	}

	public static function finish(?at:Float):Float
	{
		if (finished) return total();
		mark("ready", at);
		finished = true;
		var value = total();
		if (onFinish != null) onFinish(value);
		return value;
	}

	public static function total():Float
	{
		return phases.length == 0 ? 0 : phases[phases.length - 1].at;
	}

	public static function slowest():Null<StartupPhase>
	{
		var result:Null<StartupPhase> = null;
		for (phase in phases)
			if (result == null || phase.durationMs > result.durationMs) result = phase;
		return result;
	}

	public static function report():String
	{
		var lines = ['Startup ${Math.round(total())} ms'];
		for (phase in phases)
			lines.push('  ${phase.name}: ${Math.round(phase.durationMs)} ms (at ${Math.round(phase.at)} ms)');
		return lines.join("\n");
	}
}
