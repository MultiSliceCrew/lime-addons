package lime.addons;

import haxe.Timer;

class FrameStats
{
	public static var sampleSize:Int = 240;
	public static var spikeThreshold:Float = 2.5;
	public static var running(default, null):Bool = false;
	public static var fps(get, never):Float;
	public static var averageFrameTime(get, never):Float;
	public static var worstFrameTime(get, never):Float;
	public static var onePercentLow(get, never):Float;
	public static var spikes(default, null):Int = 0;
	public static var frames(default, null):Int = 0;
	public static var onSpike:Float->Void;

	static var samples:Array<Float> = [];
	static var cursor:Int = 0;
	static var total:Float = 0;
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

	public static function reset():Void
	{
		samples = [];
		cursor = 0;
		total = 0;
		spikes = 0;
		frames = 0;
		last = -1;
	}

	public static function tick(?frameTime:Float):Void
	{
		var now = Timer.stamp() * 1000;
		var elapsed = frameTime;

		if (elapsed == null)
		{
			if (last < 0)
			{
				last = now;
				return;
			}
			elapsed = now - last;
			last = now;
		}

		if (elapsed <= 0) return;

		var average = averageFrameTime;
		if (samples.length >= 30 && average > 0 && elapsed > average * spikeThreshold)
		{
			spikes++;
			if (onSpike != null) onSpike(elapsed);
		}

		if (samples.length < sampleSize)
		{
			samples.push(elapsed);
		}
		else
		{
			total -= samples[cursor];
			samples[cursor] = elapsed;
			cursor = (cursor + 1) % sampleSize;
		}

		total += elapsed;
		frames++;
	}

	public static function summary():String
	{
		return Std.int(fps + 0.5) + " FPS, " + round(averageFrameTime) + " ms avg, " + round(worstFrameTime) + " ms worst, 1% low " + Std.int(onePercentLow + 0.5)
			+ " FPS, " + spikes + " spikes";
	}

	static function round(value:Float):Float
	{
		return Math.round(value * 100) / 100;
	}

	static function get_averageFrameTime():Float
	{
		return samples.length == 0 ? 0 : total / samples.length;
	}

	static function get_fps():Float
	{
		var average = averageFrameTime;
		return average <= 0 ? 0 : 1000 / average;
	}

	static function get_worstFrameTime():Float
	{
		var worst = 0.0;
		for (sample in samples)
			if (sample > worst) worst = sample;
		return worst;
	}

	static function get_onePercentLow():Float
	{
		if (samples.length == 0) return 0;
		var sorted = samples.copy();
		sorted.sort((a, b) -> a < b ? 1 : (a > b ? -1 : 0));
		var count = Std.int(Math.max(1, Math.ceil(sorted.length * 0.01)));
		var sum = 0.0;
		for (i in 0...count)
			sum += sorted[i];
		var worst = sum / count;
		return worst <= 0 ? 0 : 1000 / worst;
	}
}
