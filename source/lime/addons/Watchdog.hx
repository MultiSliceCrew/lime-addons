package lime.addons;

import haxe.Timer;

class Watchdog
{
	public static var timeoutSeconds:Float = 4;
	public static var running(default, null):Bool = false;
	public static var stalled(default, null):Bool = false;
	public static var stalls(default, null):Int = 0;
	public static var longestStallMs(default, null):Float = 0;
	public static var onStall:Null<Float->Void> = null;
	public static var onRecover:Null<Float->Void> = null;
	public static var label:String = "";

	static var lastBeat:Float = 0;
	static var stallStart:Float = 0;
	static var listener:Null<Float->Void> = null;
	#if target.threaded
	static var lock:sys.thread.Mutex = new sys.thread.Mutex();
	#end

	public static function start():Void
	{
		if (running) return;
		running = true;
		stalled = false;
		lastBeat = Timer.stamp();
		#if lime
		var app = lime.app.Application.current;
		if (app != null)
		{
			listener = function(_:Float):Void beat();
			app.onUpdate.add(listener);
		}
		#end
		#if target.threaded
		sys.thread.Thread.create(watch);
		#end
	}

	public static function stop():Void
	{
		running = false;
		#if lime
		var app = lime.app.Application.current;
		if (app != null && listener != null) app.onUpdate.remove(listener);
		#end
		listener = null;
	}

	public static function beat():Void
	{
		var now = Timer.stamp();
		#if target.threaded
		lock.acquire();
		#end
		var wasStalled = stalled;
		var duration = (now - stallStart) * 1000;
		stalled = false;
		lastBeat = now;
		#if target.threaded
		lock.release();
		#end
		if (wasStalled)
		{
			if (duration > longestStallMs) longestStallMs = duration;
			if (onRecover != null) onRecover(duration);
		}
	}

	public static function check(now:Float):Bool
	{
		var fire:Bool = false;
		var waited:Float = 0;
		#if target.threaded
		lock.acquire();
		#end
		waited = (now - lastBeat) * 1000;
		if (!stalled && waited >= timeoutSeconds * 1000)
		{
			stalled = true;
			stallStart = lastBeat;
			stalls++;
			fire = true;
		}
		#if target.threaded
		lock.release();
		#end
		if (fire && onStall != null) onStall(waited);
		return fire;
	}

	#if target.threaded
	static function watch():Void
	{
		while (running)
		{
			Sys.sleep(Math.max(0.05, Math.min(0.5, timeoutSeconds / 4)));
			check(Timer.stamp());
		}
	}
	#end
}
